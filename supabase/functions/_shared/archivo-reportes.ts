import { crearFichaPdf, adaptarAbastecimiento } from "../generar-ficha-pdf/plantilla.ts";
import { server } from "./drive-central.ts";

export type Reporte = {
  id: string; tipo: string; registro_id: string; codigo: string; estado_final: string;
  estado: string; datos: Record<string, unknown>; creado_en: string;
  fecha_cierre: string | null; tipo_carpeta: string; drive_id: string | null; ultimo_error: string | null;
};
export const nombreReporte = (r: Reporte) => `${r.codigo.replace(/[^A-Za-z0-9_-]/g, "_")}.pdf`;
export function rutaReporte(r: Reporte) {
  if (!r.fecha_cierre) throw new Error("Falta fecha de cierre; no se inventará un mes para el archivo.");
  const mes = new Intl.DateTimeFormat("sv-SE", { timeZone: "America/Lima", year: "numeric", month: "2-digit" }).format(new Date(r.fecha_cierre));
  return ["SITRA-Luz", mes, r.tipo_carpeta];
}
export async function pdfReporte(r: Reporte) {
  const db = server(), path = `${r.id}.pdf`;
  const { data: existing, error: reading } = await db.storage.from("reportes-cierre").download(path);
  if (existing) return new Uint8Array(await existing.arrayBuffer());
  if (reading && !["404", "400"].includes(String(reading.statusCode ?? "")) && !reading.message.toLowerCase().includes("not found")) throw new Error("No se pudo consultar el PDF archivado. Reintenta.");
  const abastecimiento = r.tipo === "ABASTECIMIENTO";
  const ficha = abastecimiento ? adaptarAbastecimiento(r.datos.pedido as Record<string, unknown>, r.datos.historial) : r.datos;
  if (!Array.isArray(ficha.items) || !Array.isArray(ficha.historial)) throw new Error("La captura del cierre no contiene su detalle completo. Requiere revisión administrativa.");
  const bytes = await crearFichaPdf(ficha, { abastecimiento, emitido: new Date(r.creado_en) });
  const { error: upload } = await db.storage.from("reportes-cierre").upload(path, bytes, { contentType: "application/pdf", upsert: false });
  if (!upload) return bytes;
  // Si la vista previa y el trabajador coincidieron, usar el primer archivo guardado.
  const { data: winner } = await db.storage.from("reportes-cierre").download(path);
  if (winner) return new Uint8Array(await winner.arrayBuffer());
  throw new Error("No se pudo conservar el PDF generado. La ficha no se ha modificado.");
}
