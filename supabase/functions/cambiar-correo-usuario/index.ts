import { actor, cors, drive, json, permissions, server, token } from "../_shared/drive-central.ts";

const uuid = /^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i;
type Operation = {
  id: string; usuario_id: string; anterior: string; nuevo: string; estado: string;
  auth_actualizado: boolean; drive_evaluado: boolean; ultimo_error: string | null;
  permiso_anterior_id?: string | null; permiso_anterior_rol?: string | null;
  correos_descartados?: string[];
  correo_actual?: string;
};
Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return json(405, { error: "Método no permitido." });
  try {
    const uid = await actor(req), db = server();
    if (!uid) return json(403, { error: "Solo Administración puede cambiar correos." });
    const { data: profile } = await db.from("profiles").select("rol").eq("id", uid).single();
    if (profile?.rol !== "ADMINISTRADOR") return json(403, { error: "Solo Administración puede cambiar correos." });
    const raw = await req.text();
    if (raw.length > 2048) return json(413, { error: "Solicitud demasiado grande." });
    let input;
    try { input = JSON.parse(raw); } catch { return json(400, { error: "Solicitud no válida." }); }
    if (!input || typeof input !== "object" || Array.isArray(input)) return json(400, { error: "Solicitud no válida." });
    let operation: Operation;
    if (typeof input.operacion_id === "string" && uuid.test(input.operacion_id)) {
      const { data, error } = await db.from("cambios_correo_usuario").select("*").eq("id", input.operacion_id).single();
      if (error || !data) return json(404, { error: "No se encontró la operación pendiente." });
      operation = data;
      if (input.nuevo !== undefined) {
        if (typeof input.nuevo !== "string" || input.nuevo.length > 254 || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(input.nuevo.trim())) return json(400, { error: "Escribe un correo válido para corregir el cambio pendiente." });
        const { data: corrected, error: correcting } = await db.rpc("corregir_cambio_correo_servidor", { p_operacion: operation.id, p_admin: uid, p_nuevo: input.nuevo });
        if (correcting) return json(409, { error: "No se pudo corregir: correo utilizado, operación en curso o ya finalizada. Actualiza el estado y vuelve a intentar." });
        operation = corrected;
      }
    } else {
      const validEmail = (s: unknown) => typeof s === "string" && s.length <= 254 && /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(s);
      if (typeof input.id !== "string" || !uuid.test(input.id) || !validEmail(input.anterior) || !validEmail(input.nuevo)) return json(400, { error: "Usuario o correo no válido." });
      const { data, error } = await db.rpc("iniciar_cambio_correo_servidor", { p_admin: uid, p_usuario: input.id, p_anterior: input.anterior, p_nuevo: input.nuevo });
      if (error) return json(409, { error: "El correo está utilizado, cambió en otra sesión o existe otro cambio pendiente. Actualiza el usuario antes de reintentar." });
      operation = data;
    }
    const response = (op: Operation) => json(200, { operacion_id: op.id, actualizado: op.auth_actualizado, pendiente: op.estado !== "COMPLETADO", correo: op.correo_actual ?? (op.auth_actualizado ? op.nuevo : op.anterior), advertencia: op.ultimo_error });
    if (operation.estado === "CANCELADO") return json(409, { error: "El cambio fue cancelado. Actualiza el usuario." });
    if (operation.estado === "COMPLETADO") return response(operation);
    const lease = crypto.randomUUID();
    const { data: locked, error: lockError } = await db.rpc("bloquear_cambio_correo_servidor", { p_operacion: operation.id, p_lease: lease, p_liberar: false });
    if (lockError || !locked) return json(409, { error: "Otro cambio está en curso. Actualiza antes de reintentar." });
    const finish = async (state: string, message: string | null = null) => {
      const { data, error } = await db.rpc("resultado_cambio_correo_servidor", { p_operacion: operation.id, p_admin: uid, p_estado: state, p_error: message });
      if (error) throw new Error("No se pudo confirmar la sincronización del perfil. Consulta la operación pendiente antes de reintentar.");
      operation = data;
      return response(operation);
    };
    try {
      // Releer después de reservar evita reintentar un destino que otra sesión corrigió.
      const { data: refreshed, error: refreshError } = await db.from("cambios_correo_usuario").select("*").eq("id", operation.id).single();
      if (refreshError || !refreshed) throw new Error("No se pudo actualizar el cambio pendiente.");
      operation = refreshed;
      const { data: before, error: reading } = await db.auth.admin.getUserById(operation.usuario_id);
      if (reading || !before.user) return await finish("PENDIENTE_AUTH", "No se pudo consultar la cuenta de acceso. Reintenta la operación.");
      const actual = before.user.email?.toLowerCase();
      if (![operation.anterior, operation.nuevo, ...(operation.correos_descartados ?? [])].includes(actual ?? "")) return await finish("PENDIENTE_AUTH", "La cuenta fue modificada fuera de esta operación. Requiere revisión administrativa.");
      if (actual !== operation.nuevo) {
        // API administrativa oficial: no escribir directamente en auth.users.
        // Conserva ID, contraseña e historial; no envía un flujo de cambio a ambos correos.
        const { error } = await db.auth.admin.updateUserById(operation.usuario_id, { email: operation.nuevo });
        if (error) {
          const { data: check } = await db.auth.admin.getUserById(operation.usuario_id);
          if (check.user?.email?.toLowerCase() !== operation.nuevo) return await finish("PENDIENTE_AUTH", "Auth no confirmó el nuevo correo. Comprueba que no esté utilizado y reintenta.");
        }
      }
      await finish("PENDIENTE_DRIVE", "Correo de acceso actualizado. Falta comprobar o sincronizar el acceso a Drive.");
      try {
        const { data: credential, error: credentialError } = await db.rpc("credencial_drive_central_servidor");
        if (credentialError) throw new Error("No se pudo consultar la conexión central de Drive.");
        if (!credential) return await finish("COMPLETADO");
        const access = (await token({ grant_type: "refresh_token", refresh_token: credential.refresh_token })).access_token;
        const folder = encodeURIComponent(credential.carpeta_id), driveLease = crypto.randomUUID();
        const { data: exclusive, error: exclusiveError } = await db.rpc("bloquear_comparticion_drive_servidor", { p_operacion: driveLease, p_liberar: false });
        if (exclusiveError || !exclusive) throw new Error("La carpeta se está actualizando desde otra sesión. Reintenta la sincronización.");
        try {
          const current = await permissions(access, folder);
          if (!operation.drive_evaluado) {
            const old = current.find((p) => p.type === "user" && p.emailAddress?.toLowerCase() === operation.anterior);
            const { error } = await db.rpc("acceso_anterior_cambio_correo_servidor", { p_operacion: operation.id, p_permiso: old?.id ?? null, p_rol: old?.role ?? null });
            if (error) throw new Error("No se pudo registrar el acceso anterior. No se retiró ningún permiso.");
            operation.drive_evaluado = true; operation.permiso_anterior_id = old?.id; operation.permiso_anterior_rol = old?.role;
          }
          const { data: targetProfile, error: profileError } = await db.from("profiles").select("rol,activo").eq("id", operation.usuario_id).single();
          if (profileError) throw new Error("No se pudo consultar el permiso del usuario.");
          const esJefatura = targetProfile?.activo && targetProfile.rol === "JEFATURA_FARMACIA";
          // Jefatura tiene acceso automático; otros roles solo trasladan uno previo.
          if (!operation.permiso_anterior_id && !esJefatura) return await finish("COMPLETADO");
          const role = operation.permiso_anterior_rol === "owner" ? "reader" : operation.permiso_anterior_rol ?? "reader";
          if (!["reader", "commenter", "writer"].includes(role)) throw new Error("El permiso anterior requiere revisión manual. No se retiró el acceso.");
          const audit = async (event: string, extra: Record<string, unknown>) => {
            const { error } = await db.from("auditoria_trazabilidad").insert({ tipo_evento: event, usuario_id: uid, entidad_referencia_id: operation.usuario_id, tabla_referencia: "profiles", descripcion: "Sincronización de acceso a Drive por cambio de correo", detalles_extra: { operacion_id: operation.id, anterior: operation.anterior, nuevo: operation.nuevo, carpeta_id: credential.carpeta_id, ...extra } });
            if (error) throw new Error("Falta confirmar la auditoría del acceso. Consulta los permisos antes de reintentar.");
          };
          await audit("DRIVE_CAMBIO_CORREO_INICIADO", { permiso_anterior_id: operation.permiso_anterior_id, rol: role });
          let target = current.find((p) => p.type === "user" && p.emailAddress?.toLowerCase() === operation.nuevo);
          if (!target) target = await drive(access, `files/${folder}/permissions?fields=id,role&sendNotificationEmail=false`, { method: "POST", body: JSON.stringify({ type: "user", role, emailAddress: operation.nuevo }) });
          else {
            const rank: Record<string, number> = { reader: 1, commenter: 2, writer: 3, owner: 4 };
            if ((rank[target.role] ?? 0) < rank[role]) target = await drive(access, `files/${folder}/permissions/${encodeURIComponent(target.id)}?fields=id,role`, { method: "PATCH", body: JSON.stringify({ role }) });
          }
          // No retirar el permiso anterior hasta comprobar que el nuevo existe.
          const confirmed = await drive(access, `files/${folder}/permissions/${encodeURIComponent(target!.id)}?fields=id,role`);
          if (!confirmed?.id) throw new Error("No se confirmó el acceso nuevo. El permiso anterior se conserva.");
          await audit("DRIVE_ACCESO_NUEVO_CONFIRMADO", { permiso_nuevo_id: confirmed.id, rol: confirmed.role });
          for (const discarded of operation.correos_descartados ?? []) {
            if (discarded === operation.nuevo || discarded === credential.email || discarded === operation.anterior) continue;
            const stale = current.find((p) => p.type === "user" && p.emailAddress?.toLowerCase() === discarded && p.role !== "owner");
            if (!stale || stale.id === confirmed.id) continue;
            const { data: otherUsers, error: checking } = await db.from("profiles").select("id").eq("email", discarded).eq("activo", true).neq("id", operation.usuario_id).limit(1);
            if (checking) throw new Error("No se pudo comprobar el permiso del correo descartado.");
            if (otherUsers?.length) continue;
            await drive(access, `files/${folder}/permissions/${encodeURIComponent(stale.id)}`, { method: "DELETE" });
            await audit("DRIVE_CORREO_DESCARTADO_RETIRADO", { correo_descartado: discarded, permiso_id: stale.id });
          }
          if (operation.permiso_anterior_id && operation.permiso_anterior_rol !== "owner" && operation.permiso_anterior_id !== confirmed.id && current.some((p) => p.id === operation.permiso_anterior_id)) {
            await drive(access, `files/${folder}/permissions/${encodeURIComponent(operation.permiso_anterior_id)}`, { method: "DELETE" });
            await audit("DRIVE_ACCESO_ANTERIOR_RETIRADO", { permiso_anterior_id: operation.permiso_anterior_id });
          }
          return await finish("COMPLETADO", operation.permiso_anterior_rol === "owner" ? "Correo actualizado. El acceso propietario de la cuenta central se conserva; el nuevo correo tiene acceso de lectura." : null);
        } finally { await db.rpc("bloquear_comparticion_drive_servidor", { p_operacion: driveLease, p_liberar: true }); }
      } catch (e) {
        return await finish("PENDIENTE_DRIVE", e instanceof Error && !["TypeError", "TimeoutError"].includes(e.name) ? e.message : "Google Drive no respondió. El correo ya cambió; falta sincronizar los permisos.");
      }
    } finally { await db.rpc("bloquear_cambio_correo_servidor", { p_operacion: operation.id, p_lease: lease, p_liberar: true }); }
  } catch {
    return json(503, { error: "No se pudo confirmar el resultado. Actualiza el usuario y revisa su cambio de correo pendiente; no asumas que fue revertido." });
  }
});
