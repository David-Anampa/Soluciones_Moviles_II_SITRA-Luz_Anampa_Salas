import { drive, permissions, server, token } from "./drive-central.ts";

// Solo concede lectura a las jefaturas activas; no altera permisos manuales.
export async function sincronizarJefaturasDrive(actor: string | null = null) {
  const db = server();
  const { data: credential, error } = await db.rpc("credencial_drive_central_servidor");
  if (error) throw new Error("No se pudo consultar la conexión central.");
  if (!credential) return;
  const lease = crypto.randomUUID();
  const { data: locked, error: lockError } = await db.rpc("bloquear_comparticion_drive_servidor", { p_operacion: lease, p_liberar: false });
  if (lockError || !locked) throw new Error("Sincronización de accesos pendiente: carpeta ocupada.");
  try {
    const { data: profiles, error: reading } = await db.from("profiles").select("id,email").eq("rol", "JEFATURA_FARMACIA").eq("activo", true);
    if (reading) throw new Error("No se pudo consultar las jefaturas activas.");
    const access = (await token({ grant_type: "refresh_token", refresh_token: credential.refresh_token })).access_token;
    const folder = encodeURIComponent(credential.carpeta_id);
    const current = await permissions(access, folder);
    const { data: pending, error: pendingError } = await db.from("cambios_correo_usuario").select("usuario_id").in("estado", ["PENDIENTE_AUTH", "PENDIENTE_DRIVE"]);
    if (pendingError) throw new Error("No se pudo comprobar los cambios de correo pendientes.");
    const changing = new Set((pending ?? []).map((p) => p.usuario_id));
    let failed = false;
    for (const profile of profiles ?? []) {
      // El flujo administrativo controla destinos erróneos y retirada de permisos.
      if (changing.has(profile.id)) continue;
      const email = (profile.email ?? "").trim().toLowerCase();
      if (email === credential.email) continue;
      const key = { usuario_id: profile.id, correo: email };
      const save = async (estado: string, permiso: string | null, message: string | null) => {
        const { error } = await db.from("drive_accesos_automaticos").upsert({ ...key, estado, permiso_id: permiso, ultimo_error: message, comprobado_en: new Date().toISOString() });
        if (error) throw new Error("No se pudo conservar el estado del acceso automático.");
      };
      try {
        if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) throw new Error("La jefatura no tiene un correo válido registrado.");
        let permission = current.find((p) => p.type === "user" && p.emailAddress?.toLowerCase() === email);
        const { data: previous, error: previousError } = await db.from("drive_accesos_automaticos").select("estado,permiso_id").match(key).maybeSingle();
        if (previousError) throw new Error("No se pudo consultar el acceso automático anterior.");
        if (!permission || previous?.estado !== "CONFIRMADO" || previous?.permiso_id !== permission.id) {
          // Persistir intención antes de Google permite recuperar una respuesta perdida.
          await save("PENDIENTE", permission?.id ?? null, null);
          if (!permission) {
            permission = await drive(access, `files/${folder}/permissions?fields=id,role&sendNotificationEmail=false`, {
              method: "POST", body: JSON.stringify({ type: "user", role: "reader", emailAddress: email }),
            });
            current.push({ ...permission!, emailAddress: email, type: "user" });
          }
          const confirmed = await drive(access, `files/${folder}/permissions/${encodeURIComponent(permission!.id)}?fields=id,role`);
          if (!confirmed?.id) throw new Error("Google no confirmó el permiso de lectura.");
          const { error: auditError } = await db.from("auditoria_trazabilidad").insert({
            tipo_evento: "DRIVE_JEFATURA_ACCESO_AUTOMATICO", usuario_id: actor, entidad_referencia_id: profile.id,
            tabla_referencia: "drive_central", descripcion: "Acceso automático de Jefatura a la carpeta central confirmado",
            detalles_extra: { correo: email, carpeta_id: credential.carpeta_id, permiso_id: confirmed.id, rol: confirmed.role },
          });
          if (auditError) throw new Error("El permiso existe; falta confirmar su auditoría.");
          await save("CONFIRMADO", confirmed.id, null);
        }
      } catch (e) {
        failed = true;
        await save("ERROR", null, e instanceof Error && !["TypeError", "TimeoutError"].includes(e.name) ? e.message : "Google no respondió; se reintentará automáticamente.");
      }
    }
    if (failed) throw new Error("Hay accesos automáticos pendientes. Se reintentarán en segundo plano.");
  } finally { await db.rpc("bloquear_comparticion_drive_servidor", { p_operacion: lease, p_liberar: true }); }
}
