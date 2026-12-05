import { actor, cors, json, server, token } from "../_shared/drive-central.ts";
import { nombreReporte, pdfReporte, Reporte, rutaReporte } from "../_shared/archivo-reportes.ts";
import { createHash } from "node:crypto";
import { sincronizarJefaturasDrive } from "../_shared/drive-jefaturas.ts";

declare const EdgeRuntime: { waitUntil(promise: Promise<unknown>): void };

const iguales = (a: string, b: string) => {
  if (!a || !b || a.length !== b.length) return false;
  let diferencia = 0; for (let i = 0; i < a.length; i++) diferencia |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return diferencia === 0;
};
async function google(access: string, path: string, options: RequestInit = {}, missing = false) {
  const r = await fetch(`https://www.googleapis.com/drive/v3/${path}`, { ...options, headers: { Authorization: `Bearer ${access}`, "Content-Type": "application/json", ...options.headers }, signal: AbortSignal.timeout(12000) });
  if (missing && r.status === 404) return null;
  if (!r.ok) throw new Error(`Drive no confirmó la operación (HTTP ${r.status}). El archivo queda pendiente.`);
  return await r.json();
}
async function idNuevo(access: string) {
  const result = await google(access, "files/generateIds?count=1&space=drive");
  if (!result.ids?.[0]) throw new Error("Google no reservó el identificador del archivo.");
  return result.ids[0] as string;
}
async function carpeta(access: string, parent: string, name: string) {
  const db = server();
  const { data: existing, error } = await db.from("reportes_carpetas").select("drive_id").eq("parent_id", parent).eq("nombre", name).maybeSingle();
  if (error) throw new Error("No se pudo consultar la carpeta del archivo.");
  let id = existing?.drive_id as string | undefined;
  if (!id) {
    const { data, error: reserving } = await db.rpc("reservar_carpeta_reporte_servidor", { p_parent: parent, p_nombre: name, p_drive: await idNuevo(access) });
    if (reserving || !data) throw new Error("No se pudo reservar la carpeta del reporte.");
    id = data;
  }
  let file = await google(access, `files/${encodeURIComponent(id!)}?fields=id,name,mimeType,parents,trashed`, {}, true);
  if (!file) {
    try {
      file = await google(access, "files?fields=id,name,mimeType,parents,trashed", { method: "POST", body: JSON.stringify({ id, name, parents: [parent], mimeType: "application/vnd.google-apps.folder" }) });
    } catch (error) {
      // Una creación pudo confirmarse aunque se perdiera su respuesta.
      file = await google(access, `files/${encodeURIComponent(id!)}?fields=id,name,mimeType,parents,trashed`, {}, true);
      if (!file) throw error;
    }
  }
  if (file.trashed || file.mimeType !== "application/vnd.google-apps.folder" || !file.parents?.includes(parent) || file.name !== name) throw new Error("La carpeta del archivo fue movida, renombrada o eliminada. Requiere revisión.");
  return id!;
}
async function subir(access: string, id: string, parent: string, r: Reporte, bytes: Uint8Array) {
  const existing = await google(access, `files/${encodeURIComponent(id)}?fields=id,name,mimeType,md5Checksum,parents,appProperties,trashed`, {}, true);
  if (existing) {
    if (existing.trashed || existing.appProperties?.sitraReporte !== r.id || !existing.parents?.includes(parent) || existing.name !== nombreReporte(r) || existing.mimeType !== "application/pdf" || existing.md5Checksum !== createHash("md5").update(bytes).digest("hex")) throw new Error("El archivo reservado tiene otro contenido, nombre o ubicación. No se creará un duplicado.");
    return;
  }
  const boundary = `sitra_${crypto.randomUUID().replaceAll("-", "")}`, encoder = new TextEncoder();
  const metadata = { id, name: nombreReporte(r), mimeType: "application/pdf", parents: [parent], appProperties: { sitraReporte: r.id, codigo: r.codigo } };
  const start = encoder.encode(`--${boundary}\r\nContent-Type: application/json; charset=UTF-8\r\n\r\n${JSON.stringify(metadata)}\r\n--${boundary}\r\nContent-Type: application/pdf\r\n\r\n`);
  const end = encoder.encode(`\r\n--${boundary}--\r\n`), body = new Uint8Array(start.length + bytes.length + end.length);
  body.set(start); body.set(bytes, start.length); body.set(end, start.length + bytes.length);
  const response = await fetch("https://www.googleapis.com/upload/drive/v3/files?uploadType=multipart&fields=id", {
    method: "POST", headers: { Authorization: `Bearer ${access}`, "Content-Type": `multipart/related; boundary=${boundary}` }, body, signal: AbortSignal.timeout(20000),
  });
  if (!response.ok) throw new Error(`Google no confirmó la subida (HTTP ${response.status}). Se comprobará el mismo ID al reintentar.`);
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return json(405, { error: "Método no permitido." });
  let uid: string | null = null;
  try {
    if (!iguales(req.headers.get("x-sitra-reportes") ?? "", Deno.env.get("REPORTES_DESPACHO_SECRET") ?? "")) {
      uid = await actor(req);
      if (!uid) return json(403, { error: "Sin permiso para procesar reportes." });
    }
    const db = server();
    const { data: credential, error: credentialError } = await db.rpc("credencial_drive_central_servidor");
    if (credentialError) return json(503, { error: "No se pudo consultar la conexión de Drive." });
    const lease = crypto.randomUUID();
    const { data: locked, error: lockError } = await db.rpc("bloquear_reportes_worker", { p_lease: lease, p_liberar: false });
    if (lockError || !locked) return json(202, { mensaje: "Hay una ejecución en curso.", procesados: 0 });
    const trabajo = async () => {
    let procesados = 0, errores = 0;
    try {
      // La compartición tiene su propia exclusión; un fallo no detiene los PDF.
      if (credential) await sincronizarJefaturasDrive(uid).catch(() => undefined);
      const started = Date.now();
      for (let i = 0; i < 2 && Date.now() - started < 25000; i++) {
        const { data, error: claiming } = await db.rpc("reclamar_reporte_servidor", { p_lease: lease });
        if (claiming) throw new Error("No se pudo reservar el siguiente reporte.");
        if (!data) break;
        const r = data as Reporte;
        try {
          const bytes = await pdfReporte(r);
          const hash = [...new Uint8Array(await crypto.subtle.digest("SHA-256", new Uint8Array(bytes)))].map((n) => n.toString(16).padStart(2, "0")).join("");
          if (!credential) {
            const { error } = await db.rpc("pdf_listo_sin_drive_servidor", { p_id: r.id, p_lease: lease, p_sha: hash });
            if (error) throw new Error("No se pudo confirmar el PDF preparado. Se reintentará con el mismo archivo.");
            procesados++;
            continue;
          }
          const access = (await token({ grant_type: "refresh_token", refresh_token: credential.refresh_token })).access_token;
          const ruta = rutaReporte(r), mes = await carpeta(access, credential.carpeta_id, ruta[1]);
          const destino = await carpeta(access, mes, ruta[2]);
          let fileId = r.drive_id;
          if (!fileId) {
            const { data: reserved, error } = await db.rpc("reservar_drive_id_reporte", { p_id: r.id, p_lease: lease, p_drive: await idNuevo(access) });
            if (error || !reserved) throw new Error("No se pudo reservar el ID del PDF.");
            fileId = reserved;
          }
          await subir(access, fileId!, destino, r, bytes);
          const { error } = await db.rpc("finalizar_reporte_servidor", { p_id: r.id, p_lease: lease, p_error: null, p_ruta: [...ruta, nombreReporte(r)].join(" / "), p_sha: hash, p_actor: uid });
          if (error) throw new Error("Google recibió el PDF; falta confirmar la auditoría. El reintento usará el mismo ID.");
          procesados++;
        } catch (e) {
          errores++;
          const message = e instanceof Error && !["TypeError", "TimeoutError"].includes(e.name) ? e.message : "El servidor no recibió confirmación. Se reintentará sin cambiar la ficha.";
          await db.rpc("finalizar_reporte_servidor", { p_id: r.id, p_lease: lease, p_error: message, p_actor: uid });
        }
      }
    } finally { await db.rpc("bloquear_reportes_worker", { p_lease: lease, p_liberar: true }); }
    return { procesados, errores };
    };
    const ejecucion = trabajo();
    if (typeof EdgeRuntime !== "undefined") {
      EdgeRuntime.waitUntil(ejecucion.catch(() => undefined));
      return json(202, { mensaje: credential ? "Procesamiento iniciado. Actualiza el estado en unos segundos; los pendientes se reintentan automáticamente." : "Preparando PDF privados. Conecta sitraluzap@gmail.com para enviarlos a Drive." });
    }
    return json(200, { mensaje: "Procesamiento finalizado.", ...await ejecucion });
  } catch { return json(503, { error: "No se pudo completar el procesamiento. Los archivos siguen en la cola de reintentos." }); }
});
