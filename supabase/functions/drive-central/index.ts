import { actor, b64, cors, drive, hash, json, random, server, token, permissions } from "../_shared/drive-central.ts";

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return json(405, { error: "Método no permitido." });
  const uid = await actor(req);
  if (!uid) return json(403, { error: "Solo Administración y Jefatura pueden gestionar el archivo central." });
  let input;
  try {
    const raw = await req.text();
    if (raw.length > 2048) return json(413, { error: "Solicitud demasiado grande." });
    input = JSON.parse(raw);
  } catch { return json(400, { error: "Solicitud no válida." }); }
  const db = server();
  try {
    if (input.accion === "conectar") {
      const state = random(), verifier = random();
      const { error } = await db.rpc("preparar_oauth_drive_servidor", { p_hash: await hash(state), p_actor: uid, p_verifier: verifier });
      if (error) return json(409, { error: "La conexión ya existe o hay una solicitud reciente. Actualiza y vuelve a intentar." });
      const challenge = b64(new Uint8Array(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(verifier))));
      const params = new URLSearchParams({ client_id: Deno.env.get("GOOGLE_DRIVE_CLIENT_ID")!, redirect_uri: Deno.env.get("GOOGLE_DRIVE_REDIRECT_URI")!, response_type: "code", scope: "openid email https://www.googleapis.com/auth/drive.file", access_type: "offline", prompt: "consent select_account", login_hint: "sitraluzap@gmail.com", state, code_challenge: challenge, code_challenge_method: "S256" });
      return json(200, { url: `https://accounts.google.com/o/oauth2/v2/auth?${params}` });
    }
    if (input.accion !== "compartir" && input.accion !== "accesos") return json(400, { error: "Acción no válida." });
    const { data: credential, error: finding } = await db.rpc("credencial_drive_central_servidor");
    if (finding || !credential) return json(409, { error: "Primero conecta la cuenta central de Drive." });
    const access = (await token({ grant_type: "refresh_token", refresh_token: credential.refresh_token })).access_token;
    const folder = encodeURIComponent(credential.carpeta_id);
    if (input.accion === "accesos") return json(200, { accesos: (await permissions(access, folder)).filter((p) => p.type === "user").map((p) => ({ correo: p.emailAddress, rol: p.role })) });
    const email = typeof input.correo === "string" ? input.correo.trim().toLowerCase() : "";
    if (email.length > 254 || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) return json(400, { error: "Escribe un correo válido." });
    const operation = crypto.randomUUID();
    const { data: locked, error: locking } = await db.rpc("bloquear_comparticion_drive_servidor", { p_operacion: operation, p_liberar: false });
    if (locking || !locked) return json(409, { error: "Otra jefa está actualizando el acceso. Intenta nuevamente en unos segundos." });
    try {
      const audit = async (event: string, permission?: string, role = "reader") => {
        const { error } = await db.from("auditoria_trazabilidad").insert({ tipo_evento: event, usuario_id: uid, tabla_referencia: "drive_central", descripcion: "Gestión de acceso a la carpeta central de reportes", detalles_extra: { operacion_id: operation, correo: email, carpeta_id: credential.carpeta_id, permiso: role, permiso_id: permission } });
        if (error) throw new Error("No se pudo registrar la auditoría del acceso. Actualiza la lista antes de reintentar.");
      };
      await audit("DRIVE_COMPARTICION_SOLICITADA");
      // Releer bajo la exclusión evita solicitudes simultáneas de ambas jefaturas.
      const current = await permissions(access, folder);
      let permission = current.find((p) => p.emailAddress?.toLowerCase() === email);
      if (!permission) permission = await drive(access, `files/${folder}/permissions?fields=id&sendNotificationEmail=false`, { method: "POST", body: JSON.stringify({ type: "user", role: "reader", emailAddress: email }) });
      await audit("DRIVE_CARPETA_COMPARTIDA", permission!.id, permission!.role ?? "reader");
      const role = permission!.role ?? "reader";
      return json(200, { mensaje: role === "reader"
        ? "Acceso registrado. La persona puede encontrar la carpeta en Compartido conmigo de Google Drive."
        : "Ese correo ya tenía acceso a la carpeta con otro permiso. No se cambió su acceso; puedes revisarlo en Consultar accesos." });
    } finally { await db.rpc("bloquear_comparticion_drive_servidor", { p_operacion: operation, p_liberar: true }); }
  } catch (e) {
    return json(503, { error: e instanceof Error && !(e.name === "TypeError" || e.name === "TimeoutError") ? e.message : "No se pudo contactar con Google Drive. Actualiza y vuelve a intentar." });
  }
});
