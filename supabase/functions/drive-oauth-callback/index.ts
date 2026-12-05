import { server, hash, token, drive } from "../_shared/drive-central.ts";
import { sincronizarJefaturasDrive } from "../_shared/drive-jefaturas.ts";

function page(ok: boolean, text: string) {
  // El dominio estándar de Edge devuelve HTML como texto: evitar mostrar etiquetas.
  return new Response(`SITRA-Luz · Google Drive\n\n${ok ? "Drive conectado" : "No se completó la conexión"}\n\n${text}\n\nRegresa a SITRA-Luz y pulsa Actualizar.`, {
    status: ok ? 200 : 400, headers: { "Content-Type": "text/plain; charset=utf-8", "Cache-Control": "no-store", "Referrer-Policy": "no-referrer", "Content-Security-Policy": "default-src 'none'; frame-ancestors 'none'", "X-Content-Type-Options": "nosniff" },
  });
}
Deno.serve(async (req) => {
  if (req.method !== "GET") return page(false, "Solicitud no válida.");
  const url = new URL(req.url), state = url.searchParams.get("state");
  if (!state || !/^[A-Za-z0-9_-]{64}$/.test(state)) return page(false, "La solicitud no es válida o ya venció.");
  try {
    const db = server();
    const { data: pending, error } = await db.rpc("consumir_oauth_drive_servidor", { p_hash: await hash(state) });
    if (error || !pending) return page(false, "La solicitud venció o ya fue utilizada. Inicia nuevamente desde SITRA-Luz.");
    const code = url.searchParams.get("code");
    if (url.searchParams.has("error") || !code) return page(false, "Se canceló la autorización. La cuenta no fue conectada.");
    const credentials = await token({ grant_type: "authorization_code", code, code_verifier: pending.verifier, redirect_uri: Deno.env.get("GOOGLE_DRIVE_REDIRECT_URI")! });
    const identity = await fetch("https://openidconnect.googleapis.com/v1/userinfo", {
      headers: { Authorization: `Bearer ${credentials.access_token}` }, signal: AbortSignal.timeout(12000),
    });
    if (!identity.ok) return page(false, "No se pudo verificar la identidad de la cuenta Google.");
    const user = await identity.json();
    if (user.email_verified !== true || user.email?.toLowerCase() !== pending.email || !user.sub) return page(false, "Selecciona la cuenta propietaria configurada para SITRA-Luz. No se guardó ninguna autorización.");
    if (!credentials.refresh_token) return page(false, "Google no concedió la conexión persistente. Vuelve a iniciar la autorización.");
    const query = new URLSearchParams({ q: "trashed=false and mimeType='application/vnd.google-apps.folder' and appProperties has { key='sitraArchivo' and value='central-v1' }", fields: "files(id,name)", pageSize: "10" });
    const existing = await drive(credentials.access_token, `files?${query}`);
    const folder = existing.files?.[0] ?? await drive(credentials.access_token, "files?fields=id,name", {
      method: "POST", body: JSON.stringify({ name: "SITRA-Luz", mimeType: "application/vnd.google-apps.folder", appProperties: { sitraArchivo: "central-v1" } }),
    });
    const { error: saving } = await db.rpc("guardar_drive_central_servidor", { p_actor: pending.actor, p_email: user.email, p_sub: user.sub, p_refresh: credentials.refresh_token, p_carpeta: folder.id });
    if (saving) return page(false, "No se pudo registrar la conexión o ya existe otra autorización. Consulta el estado en SITRA-Luz.");
    try {
      await sincronizarJefaturasDrive(pending.actor);
      return page(true, "La carpeta central SITRA-Luz está preparada y el acceso de las jefaturas activas fue comprobado con sus correos registrados.");
    } catch {
      return page(true, "La carpeta central está conectada. El acceso automático de las jefaturas se comprobará nuevamente en segundo plano.");
    }
  } catch {
    // No registrar códigos, tokens ni respuestas privadas del proveedor.
    return page(false, "No se pudo completar la conexión con Google. Inténtalo nuevamente desde SITRA-Luz.");
  }
});
