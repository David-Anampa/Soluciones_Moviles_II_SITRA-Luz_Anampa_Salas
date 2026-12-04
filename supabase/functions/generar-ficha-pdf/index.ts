import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import { cors, json, server } from "../_shared/drive-central.ts";
import { adaptarAbastecimiento } from "./plantilla.ts";
import { pdfReporte, nombreReporte, rutaReporte, Reporte } from "../_shared/archivo-reportes.ts";

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return json(405, { error: "Método no permitido." });
  try {
    const client = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_ANON_KEY")!, {
      global: { headers: { Authorization: req.headers.get("Authorization") ?? "" } }, auth: { persistSession: false, autoRefreshToken: false },
    });
    const { data: session, error } = await client.auth.getUser();
    if (error || !session.user) return json(401, { error: "Inicia sesión para consultar el reporte." });
    const db = server();
    const { data: profile } = await db.from("profiles").select("rol,activo").eq("id", session.user.id).single();
    if (!profile?.activo || !["ADMINISTRADOR", "FARMACIA", "ENFERMERIA", "JEFATURA_FARMACIA", "ALMACEN"].includes(profile.rol)) return json(403, { error: "No tienes permiso para exportar reportes." });
    const raw = await req.text();
    if (raw.length > 512) return json(413, { error: "Solicitud demasiado grande." });
    let input;
    try { input = JSON.parse(raw); } catch { return json(400, { error: "Solicitud no válida." }); }
    if (!input || typeof input.ficha_id !== "string" || !/^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i.test(input.ficha_id)) return json(400, { error: "Ficha no válida." });
    if (input.tipo != null && !["FICHA", "ABASTECIMIENTO"].includes(input.tipo)) return json(400, { error: "Tipo de reporte no válido." });
    const abastecimiento = input.tipo === "ABASTECIMIENTO";
    let ficha;
    if (abastecimiento) {
      const { data: pedidos, error: denied } = await client.rpc("consultar_abastecimiento_periodo_arrastre", { p_inicio: null, p_fin: null, p_pedido_id: input.ficha_id, p_incluir_arrastre: false, p_desde: 0, p_limite: 1 });
      const pedido = pedidos?.[0];
      if (denied || !pedido) return json(403, { error: "No se pudo consultar este pedido con tus permisos." });
      if (!["COMPLETADO", "CANCELADO", "RECHAZADO"].includes(pedido.estado)) return json(409, { error: "El abastecimiento todavía no ha terminado su ciclo." });
      const { data: historial, error: historyError } = await client.rpc("historial_pedido_abastecimiento", { p_pedido_id: input.ficha_id });
      if (historyError) return json(503, { error: "No se pudo obtener la trazabilidad completa. Reintenta." });
      ficha = adaptarAbastecimiento(pedido, historial);
    } else {
      // Usa el JWT del lector: la RPC impone sus áreas y permisos existentes.
      const { data, error: denied } = await client.rpc("obtener_detalle_ficha_hu007", { p_ficha_id: input.ficha_id });
      if (denied || !data) return json(403, { error: "No se pudo consultar esta ficha con tus permisos." });
      ficha = data;
    }
    if (!["ENTREGADO", "CANCELADO"].includes(ficha.estado)) return json(409, { error: "La ficha todavía no ha terminado su ciclo." });
    const tipo = abastecimiento ? "ABASTECIMIENTO" : "FICHA";
    let query = db.from("reportes_cierre").select("*").eq("tipo", tipo).eq("registro_id", input.ficha_id);
    if (input.reporte_id != null) {
      if (typeof input.reporte_id !== "string" || !/^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i.test(input.reporte_id)) return json(400, { error: "Reporte no válido." });
      query = query.eq("id", input.reporte_id);
    } else query = query.eq("estado_final", ficha.estado_reporte ?? ficha.estado);
    const { data: found, error: finding } = await query.order("creado_en", { ascending: false }).limit(1).maybeSingle();
    if (finding) return json(503, { error: "No se pudo consultar el archivo del cierre." });
    let reporte = found as Reporte | null;
    if (!reporte && input.reporte_id) return json(403, { error: "El reporte no corresponde a este registro." });
    if (!reporte) {
      const { data: id, error: capturing } = await db.rpc("capturar_reporte_cierre_servidor", { p_tipo: tipo, p_id: input.ficha_id, p_origen: "EXPORTACION_MANUAL" });
      if (capturing || !id) return json(503, { error: "No se pudo conservar el cierre para generar su PDF." });
      const { data } = await db.from("reportes_cierre").select("*").eq("id", id).single();
      reporte = data as Reporte;
    }
    const bytes = await pdfReporte(reporte!);
    const filename = nombreReporte(reporte!);
    const { error: audit } = await db.from("auditoria_trazabilidad").insert({ tipo_evento: "FICHA_PDF_GENERADO", usuario_id: session.user.id, entidad_referencia_id: input.ficha_id, tabla_referencia: "reportes_pdf", descripcion: "Reporte PDF A4 de registro cerrado generado para consulta", detalles_extra: { reporte_ficha_id: input.ficha_id, tipo_reporte: abastecimiento ? "ABASTECIMIENTO" : "FICHA", archivo: filename, plantilla: "1.1", estado: ficha.estado_reporte ?? ficha.estado } });
    if (audit) return json(503, { error: "No se pudo registrar la generación del reporte. Reintenta." });
    let base64 = "";
    for (let i = 0; i < bytes.length; i += 24576) base64 += btoa(String.fromCharCode(...bytes.subarray(i, i + 24576)));
    return json(200, { archivo: filename, pdf: base64,
      reporte_id: reporte!.id, estado_archivo: reporte!.estado, advertencia_archivo: reporte!.ultimo_error,
      carpeta: reporte!.fecha_cierre ? rutaReporte(reporte!) : ["SITRA-Luz", null, reporte!.tipo_carpeta],
      enlace: reporte!.estado === "SUBIDO" && reporte!.drive_id ? `https://drive.google.com/file/d/${reporte!.drive_id}/view` : null,
      subida_automatica: true });
  } catch {
    return json(503, { error: "No se pudo generar el PDF completo. No se alteró la ficha ni sus existencias." });
  }
});
