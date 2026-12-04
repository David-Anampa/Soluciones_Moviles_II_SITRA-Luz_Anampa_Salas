import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import { cors, json, server } from "../_shared/drive-central.ts";
import { crearFichaPdf, adaptarAbastecimiento } from "./plantilla.ts";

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
    const bytes = await crearFichaPdf(ficha, { abastecimiento });
    const filename = `${String(ficha.numero_ficha).replace(/[^A-Za-z0-9_-]/g, "_")}.pdf`;
    const { error: audit } = await db.from("auditoria_trazabilidad").insert({ tipo_evento: "FICHA_PDF_GENERADO", usuario_id: session.user.id, entidad_referencia_id: input.ficha_id, tabla_referencia: "reportes_pdf", descripcion: "Reporte PDF A4 de registro cerrado generado para consulta", detalles_extra: { reporte_ficha_id: input.ficha_id, tipo_reporte: abastecimiento ? "ABASTECIMIENTO" : "FICHA", archivo: filename, plantilla: "1.0", estado: ficha.estado_reporte ?? ficha.estado } });
    if (audit) return json(503, { error: "No se pudo registrar la generación del reporte. Reintenta." });
    let base64 = "";
    for (let i = 0; i < bytes.length; i += 24576) base64 += btoa(String.fromCharCode(...bytes.subarray(i, i + 24576)));
    const cierre = new Date(String(ficha.fecha_cierre_abastecimiento ?? (ficha.estado === "CANCELADO" ? ficha.fecha_anulacion : ficha.fecha_entrega)));
    const mes = Number.isNaN(cierre.valueOf()) ? null : new Intl.DateTimeFormat("sv-SE", { timeZone: "America/Lima", year: "numeric", month: "2-digit" }).format(cierre);
    return json(200, { archivo: filename, pdf: base64, carpeta: ["SITRA-Luz", mes,
      abastecimiento ? ficha.envio_directo ? "Envíos de Almacén" : "Solicitudes de Farmacia" : ficha.tipo_ficha === "NEONATOLOGIA" ? "Neonatología" : "General"], subida_automatica: false });
  } catch {
    return json(503, { error: "No se pudo generar el PDF completo. No se alteró la ficha ni sus existencias." });
  }
});
