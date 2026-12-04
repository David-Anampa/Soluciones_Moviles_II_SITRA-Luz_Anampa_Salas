import { PDFDocument, PDFFont, PDFPage, rgb } from "npm:pdf-lib@1.17.1";
import fontkit from "npm:@pdf-lib/fontkit@1.1.1";

type Dato = Record<string, unknown>;
const texto = (v: unknown) => v == null ? "" : String(v).replace(/\r\n?/g, "\n").trim();
const lista = (v: unknown): Dato[] => Array.isArray(v) ? v.filter((x) => x && typeof x === "object" && !Array.isArray(x)) : [];
const numero = (v: unknown) => typeof v === "number" && Number.isFinite(v) ? v : 0;
const fecha = (v: unknown) => {
  const d = new Date(texto(v));
  return Number.isNaN(d.valueOf()) ? "No registrada" : new Intl.DateTimeFormat("es-PE", {
    timeZone: "America/Lima", day: "2-digit", month: "2-digit", year: "numeric", hour: "2-digit", minute: "2-digit", hourCycle: "h23",
  }).format(d).replace(",", " -");
};
const nombres: Record<string, string> = {
  ENTREGADO: "Completada", CANCELADO: "Anulada", PARTICULAR: "Particular", SEGURO: "Seguro", CONVENIO: "Convenio",
  DIA: "Día", TARDE: "Tarde", NOCHE: "Noche", NORMAL: "Normal", URGENTE: "Urgente", GENERAL: "General", NEONATOLOGIA: "Neonatología",
  EMERGENCIA: "Emergencia", HOSPITALIZACION: "Hospitalización", OTRO: "Otro", EUTOCICO: "Eutócico", DISTOCICO: "Distócico", CESAREA: "Cesárea",
  ADMINISTRADOR: "Administración", FARMACIA: "Farmacia", ENFERMERIA: "Enfermería / Técnico", JEFATURA_FARMACIA: "Jefatura de Farmacia", ALMACEN: "Almacén",
  FICHA_CREADA: "Ficha registrada", FICHA_ACTUALIZADA: "Ficha actualizada", FICHA_EN_PREPARACION: "Preparación iniciada",
  FICHA_DESPACHO_ACTUALIZADO: "Cantidades de preparación actualizadas", FICHA_LISTA_PARA_RECOJO: "Pedido listo para recoger",
  SALIDA_FARMACIA_PREPARACION: "Salida de Farmacia por lote", CONSUMO_FICHA_AREA: "Movimiento por lote de la ficha",
  FICHA_ENTREGADA: "Recepción confirmada", REINGRESO_ANULACION_FICHA: "Reingreso por anulación",
  FICHA_ANULADA: "Ficha anulada", FICHA_ANULADA_CON_CONTRAASIENTO: "Ficha anulada con reingreso",
  COMPLETADO: "Completado", RECHAZADO: "Rechazado", ENTREGA: "Entrega", RECOJO: "Recojo", RELLENAR_STOCK: "Reposición de stock",
  PEDIDO_CREADO: "Solicitud registrada", PEDIDO_TOMADO: "Solicitud atendida por Almacén", PEDIDO_DESPACHADO: "Despacho a Farmacia",
  PEDIDO_LISTO: "Listo para entrega o recojo", PEDIDO_COMPLETADO: "Recepción en Farmacia confirmada", PEDIDO_CANCELADO: "Pedido cancelado", PEDIDO_RECHAZADO: "Solicitud rechazada",
  ENVIO_DIRECTO_REGISTRADO: "Envío directo registrado",
};
const etiqueta = (v: unknown) => nombres[texto(v)] ?? texto(v).replaceAll("_", " ");
const paleta: Record<string, string> = { ROJO: "C62828", AZUL: "245B8F", CELESTE: "156B97", LAVANDA: "67518C", ROSA: "934261", GRIS_AZUL: "4F6274", VERDE: "2E6F50", TURQUESA: "00796B", INDIGO: "414B8A", MORADO: "7B3F8C", TERRACOTA: "9C4938", AMBAR: "865900", NARANJA: "E65100" };
const color = (hex: string) => rgb(parseInt(hex.slice(0, 2), 16) / 255, parseInt(hex.slice(2, 4), 16) / 255, parseInt(hex.slice(4, 6), 16) / 255);
const tinta = color("253247"), gris = color("637083"), linea = color("DCE2E9"), suave = color("F5F7FA");
const A4: [number, number] = [595.276, 841.89];
const margen = 38, ancho = A4[0] - margen * 2, fondo = 54;

let recursos: Promise<Uint8Array[]> | undefined;
const fuentes = () => recursos ??= Promise.all([
  Deno.readFile(new URL("./assets/NotoSans-Regular.ttf", import.meta.url)),
  Deno.readFile(new URL("./assets/NotoSans-Bold.ttf", import.meta.url)),
]);

/** Plantilla compartida por la vista previa y el futuro archivo automático. A4 fijo. */
export async function crearFichaPdf(ficha: Dato, opciones: { emitido?: Date; ejemplo?: boolean; abastecimiento?: boolean } = {}) {
  if (!["ENTREGADO", "CANCELADO"].includes(texto(ficha.estado))) throw new Error("El PDF de cierre requiere una ficha completada o anulada.");
  const items = lista(ficha.items), eventos = lista(ficha.historial);
  if (items.length > 2000 || eventos.length > 6000) throw new Error("La ficha excede el límite de generación; no se omitieron registros.");
  const doc = await PDFDocument.create(); doc.registerFontkit(fontkit);
  const archivos = await fuentes();
  const regular = await doc.embedFont(archivos[0], { subset: true }), negrita = await doc.embedFont(archivos[1], { subset: true });
  const acento = color(paleta[texto(ficha.area_tema_color)] ?? "C62828");
  const emitido = opciones.emitido ?? new Date(), codigo = texto(ficha.numero_ficha) || "Ficha sin código";
  doc.setTitle(`${codigo} - Reporte de cierre`); doc.setAuthor("SITRA-Luz"); doc.setCreator("SITRA-Luz - Plantilla HU-026 v1.1"); doc.setCreationDate(emitido);
  let pagina!: PDFPage;
  let y = 0, traza = false;
  const abastecimiento = opciones.abastecimiento === true;
  const estadoTexto = abastecimiento && ficha.estado_reporte === "CANCELADO" ? "Cancelado" : etiqueta(ficha.estado_reporte ?? ficha.estado);
  function nueva() {
    pagina = doc.addPage(A4); y = A4[1] - 38;
    pagina.drawRectangle({ x: margen, y: y - 32, width: 4, height: 32, color: acento });
    pagina.drawText("SITRA-Luz", { x: margen + 12, y: y - 13, font: negrita, size: 16, color: acento });
    pagina.drawText(traza ? "TRAZABILIDAD DEL PEDIDO" : abastecimiento ? "REPORTE DE CIERRE DE ABASTECIMIENTO" : "REPORTE DE CIERRE DE FICHA", { x: margen + 12, y: y - 28, font: regular, size: 8, color: gris });
    const etiquetaCodigo = codigo.length > 38 ? `${codigo.slice(0, 35)}...` : codigo;
    pagina.drawText(etiquetaCodigo, { x: A4[0] - margen - negrita.widthOfTextAtSize(etiquetaCodigo, 9), y: y - 14, font: negrita, size: 9, color: tinta });
    y -= 50;
    if (opciones.ejemplo) { pagina.drawText("EJEMPLO VISUAL - DATOS FICTICIOS", { x: margen, y, font: negrita, size: 8, color: color("A32020") }); y -= 18; }
  }
  function cabida(alto: number) { if (y - alto < fondo) nueva(); }
  function envolver(t: string, anchoTexto: number, size: number, font: PDFFont = regular): string[] {
    const resultado: string[] = [];
    for (const parrafo of t.split("\n")) {
      let actual = "";
      for (const palabra of parrafo.split(/\s+/)) {
        if (!palabra) continue;
        const candidato = actual ? `${actual} ${palabra}` : palabra;
        if (font.widthOfTextAtSize(candidato, size) <= anchoTexto) { actual = candidato; continue; }
        if (actual) { resultado.push(actual); actual = ""; }
        for (const letra of palabra) {
          if (actual && font.widthOfTextAtSize(actual + letra, size) > anchoTexto) { resultado.push(actual); actual = ""; }
          actual += letra;
        }
      }
      resultado.push(actual);
    }
    return resultado;
  }
  function escribir(t: string, size = 9, font = regular, c = tinta, sangria = 0) {
    for (const l of envolver(t, ancho - sangria, size, font)) {
      cabida(size + 5);
      pagina.drawText(l, { x: margen + sangria, y: y - size, size, font, color: c }); y -= size + 5;
    }
  }
  function seccion(titulo: string) {
    cabida(52); y -= 4;
    pagina.drawRectangle({ x: margen, y: y - 20, width: ancho, height: 20, color: acento });
    pagina.drawText(titulo, { x: margen + 10, y: y - 13, font: negrita, size: 9, color: rgb(1, 1, 1) }); y -= 27;
  }
  function datos(pares: [string, string][]) {
    const visibles = pares.filter((p) => p[1]);
    for (let i = 0; i < visibles.length; i += 2) {
      const fila = visibles.slice(i, i + 2), columna = (ancho - 18) / 2;
      const textos = fila.map((p) => envolver(p[1], columna, 9));
      // Campos extensos continúan como bloque para no exceder una página.
      if (textos.some((ls) => ls.length > 12)) {
        for (const p of fila) { escribir(p[0], 8, negrita, gris); escribir(p[1]); y -= 7; }
        continue;
      }
      const alto = 16 + Math.max(...textos.map((t) => t.length)) * 12; cabida(alto);
      fila.forEach((p, n) => {
        const x = margen + n * (columna + 18);
        pagina.drawText(p[0], { x, y: y - 8, font: regular, size: 7.5, color: gris });
        textos[n].forEach((l, j) => pagina.drawText(l, { x, y: y - 20 - j * 12, font: negrita, size: 9, color: tinta }));
      }); y -= alto;
    }
  }
  const recibida = (item: Dato): number | null => {
    if (abastecimiento) return typeof item.recibido_abastecimiento === "number" ? item.recibido_abastecimiento : ficha.fecha_entrega || ficha.estado_reporte === "COMPLETADO" ? null : 0;
    if (!texto(ficha.fecha_entrega)) return ficha.estado === "ENTREGADO" ? null : 0;
    const lotes = lista(item.lotes_despachados);
    if (lotes.length) return lotes.reduce((s, l) => s + numero(l.cantidad) - numero(l.cantidad_reingresada), 0);
    return ficha.estado === "CANCELADO" ? null : numero(item.cantidad_entregada);
  };
  function encabezadoTabla(continua = false) {
    cabida(45);
    pagina.drawRectangle({ x: margen, y: y - 22, width: ancho, height: 22, color: suave });
    const columnas: [string, number][] = abastecimiento
      ? [["Producto / Laboratorio", margen + 8], [ficha.envio_directo ? "Programado" : "Solicitado", margen + ancho - 195], ["Despachado", margen + ancho - 130], ["Recibido", margen + ancho - 65]]
      : [[continua ? "Producto / Laboratorio (continuación)" : "Producto / Laboratorio", margen + 8], ["Solicitado", margen + ancho - 132], ["Recibido neto", margen + ancho - 66]];
    for (const [t, x] of columnas) {
      pagina.drawText(t, { x, y: y - 14, font: negrita, size: 7, color: tinta });
    } y -= 24;
  }
  function tabla(titulo: string, registros: Dato[]) {
    seccion(`${titulo} (${registros.length})`);
    if (!registros.length) { escribir(`Sin ${titulo.toLowerCase()} registrados.`, 9, regular, gris); return; }
    encabezadoTabla();
    registros.forEach((item, index) => {
      const contenido = [texto(item.nombre_comercial) || "Producto sin nombre registrado", `Laboratorio: ${texto(item.laboratorio) || "No registrado"}`];
      if (texto(item.observacion_item)) contenido.push(`Observación: ${texto(item.observacion_item)}`);
      if (item.origen_kit === true) contenido.push("Producto procedente de kit");
      const ls = contenido.flatMap((t) => envolver(t, ancho - (abastecimiento ? 220 : 160), 8.5));
      let offset = 0;
      const altoCompleto = Math.max(34, ls.length * 12 + 14);
      if (altoCompleto < 550 && y - altoCompleto < fondo) { nueva(); seccion(`${titulo} (continuación)`); encabezadoTabla(true); }
      while (offset < ls.length) {
        if (y - 42 < fondo) { nueva(); seccion(`${titulo} (continuación)`); encabezadoTabla(true); }
        const capacidad = Math.max(1, Math.floor((y - fondo - 16) / 12));
        const fragmento = ls.slice(offset, offset + capacidad), alto = Math.max(34, fragmento.length * 12 + 14);
        if (index % 2 === 0) pagina.drawRectangle({ x: margen, y: y - alto, width: ancho, height: alto, color: color("FAFBFC") });
        fragmento.forEach((l, j) => pagina.drawText(l, { x: margen + 8, y: y - 13 - j * 12, font: offset === 0 && j === 0 ? negrita : regular, size: 8.5, color: tinta }));
        if (offset === 0) {
          const cantidad = recibida(item);
          pagina.drawText(`${numero(item.cantidad_solicitada)}`, { x: margen + ancho - (abastecimiento ? 180 : 115), y: y - 17, font: negrita, size: 10, color: tinta });
          if (abastecimiento) pagina.drawText(`${numero(item.cantidad_despachada)}`, { x: margen + ancho - 115, y: y - 17, font: negrita, size: 10, color: tinta });
          pagina.drawText(cantidad == null ? "Sin detalle" : `${cantidad}`, { x: margen + ancho - 52, y: y - 17, font: negrita, size: cantidad == null ? 7 : 10, color: acento });
        }
        pagina.drawLine({ start: { x: margen, y: y - alto }, end: { x: margen + ancho, y: y - alto }, thickness: .5, color: linea });
        y -= alto; offset += fragmento.length;
      }
    });
    y -= 8;
  }

  nueva();
  escribir(texto(ficha.area_nombre) || etiqueta(ficha.area_origen), 15, negrita, acento);
  escribir(`${abastecimiento ? 'Constancia de abastecimiento' : ficha.tipo_ficha === "NEONATOLOGIA" ? "Listado de pedido de Neonatología" : "Ficha de pedido por área"} - ${estadoTexto}`, 10, negrita);
  if (ficha.estado === "CANCELADO") escribir(abastecimiento ? "Pedido cerrado por cancelación o rechazo. Lo solicitado no acredita una recepción." : "Este documento acredita la anulación del pedido. Lo solicitado no representa consumo.", 8, regular, color("A32020"));
  seccion("Datos del pedido");
  datos(abastecimiento ? [
    ["Código del pedido", codigo], ["Estado final", estadoTexto],
    ["Fecha y hora de registro", fecha(ficha.fecha_creacion)], ["Fecha y hora de cierre", fecha(ficha.fecha_cierre_abastecimiento)],
    [ficha.envio_directo ? "Área de origen" : "Origen de la solicitud", etiqueta(ficha.area_origen)], [ficha.envio_directo ? "Área de destino" : "Destino de la solicitud", etiqueta(ficha.area_destino)],
    ["Turno", etiqueta(ficha.turno)], ["Modalidad definida por Almacén", etiqueta(ficha.modalidad_entrega)],
    ["Justificación", etiqueta(ficha.justificacion)], ["Responsable de Almacén", texto(ficha.responsable_almacen_nombre)],
    ["Responsable de Farmacia", texto(ficha.responsable_farmacia_nombre)], ["Fecha y hora de despacho", ficha.fecha_despacho ? fecha(ficha.fecha_despacho) : ""],
  ] : [
    ["Código de ficha", codigo], ["Estado final", etiqueta(ficha.estado)],
    ["Fecha y hora de solicitud", fecha(ficha.fecha_creacion)], ["Fecha y hora de cierre", fecha(ficha.estado === "CANCELADO" ? ficha.fecha_anulacion : ficha.fecha_entrega)],
    ["Turno", etiqueta(ficha.turno)], ["Prioridad", etiqueta(ficha.prioridad)],
    ["Tipo de atención", etiqueta(ficha.tipo_atencion)], ["Seguro / convenio", texto(ficha.financiamiento_nombre_aplicado)],
    ["Kit", texto(ficha.kit_nombre)], ["Solicitado desde", etiqueta(ficha.origen_registro)],
  ]);
  if (!abastecimiento) {
   seccion(ficha.tipo_ficha === "NEONATOLOGIA" ? "Datos de Neonatología" : "Datos del paciente");
   datos(ficha.tipo_ficha === "NEONATOLOGIA" ? [
    ["Nombre de la madre", texto(ficha.madre_nombre)], ["Apellidos del recién nacido", texto(ficha.recien_nacido_apellidos)],
    ["Habitación", texto(ficha.habitacion)], ["Tipo de parto", etiqueta(ficha.tipo_parto)], ["Médico a cargo", texto(ficha.doctor_nombre)],
  ] : [
    ["Paciente", texto(ficha.paciente_nombre)], ["Procedencia", texto(ficha.procedencia_detalle) || etiqueta(ficha.procedencia)],
    ["Diagnóstico / motivo", texto(ficha.diagnostico_motivo)], ["Médico a cargo", texto(ficha.doctor_nombre)],
   ]);
  }
  tabla("Medicamentos", items.filter((i) => i.categoria_item !== "DISPOSITIVO_MEDICO"));
  tabla("Insumos y dispositivos", items.filter((i) => i.categoria_item === "DISPOSITIVO_MEDICO"));
  escribir(abastecimiento ? "Cantidades en unidades registradas. Despacho y recepción se presentan por separado. Un traslado no equivale a consumo del paciente." : "Cantidades en unidades registradas. Recibido neto descuenta los reingresos documentados; una preparación no acredita recepción.", 7.5, regular, gris);
  const notas: [string, string][] = [["Observaciones del pedido", texto(ficha.observaciones)], [abastecimiento ? "Notas de Almacén" : "Notas de Farmacia", texto(ficha.notas_farmacia)], ["Observación de recepción", texto(ficha.observacion_entrega)], ["Motivo de cierre", texto(ficha.motivo_anulacion)]];
  if (notas.some((n) => n[1])) { seccion("Observaciones y cierre"); for (const n of notas.filter((n) => n[1])) { escribir(n[0], 8, negrita, gris); escribir(n[1]); y -= 6; } }
  const col = (ancho - 36) / 2;
  const firmas = [
    [0, ficha.envio_directo ? "Registró el envío" : "Solicitó", texto(ficha.solicitado_por_nombre) || "Nombre no registrado", ficha.fecha_creacion],
    [1, "Recibió", texto(ficha.fecha_entrega) ? texto(ficha.recibido_por) || "Nombre no registrado" : "Sin recepción registrada", ficha.fecha_entrega],
  ] as const;
  const lineasFirma = Math.max(...firmas.map((f) => envolver(f[2], col, 8).length));
  cabida(110 + lineasFirma * 11); y -= 38;
  for (const [n, titulo, nombre, momento] of firmas) {
    const x = margen + n * (col + 36);
    pagina.drawLine({ start: { x, y }, end: { x: x + col, y }, thickness: .7, color: gris });
    pagina.drawText(titulo, { x, y: y - 15, font: negrita, size: 9, color: acento });
    envolver(nombre, col, 8).forEach((l, i) => pagina.drawText(l, { x, y: y - 29 - i * 11, font: regular, size: 8, color: tinta }));
    pagina.drawText(momento ? fecha(momento) : "No corresponde", { x, y: y - 36 - lineasFirma * 11, font: regular, size: 7.5, color: gris });
  }
  y -= 57 + lineasFirma * 11;
  escribir("Espacios para firma manuscrita. Los nombres identifican registros del sistema; no constituyen firmas digitales.", 7, regular, gris);

  traza = true; nueva();
  escribir(abastecimiento ? "Trazabilidad del abastecimiento" : "Trazabilidad de la ficha", 16, negrita, acento);
  const usuarios = new Set(eventos.map((e) => texto(e.usuario_id)).filter(Boolean));
  for (const key of ["solicitado_por", "preparado_por", "anulado_por", ...(texto(ficha.fecha_entrega) ? ["receptor_id"] : [])]) if (texto(ficha[key])) usuarios.add(texto(ficha[key]));
  const areas = new Set([texto(ficha.area_origen), ...eventos.flatMap((e) => [texto(e.area_origen), texto(e.area_destino)])].filter(Boolean));
  escribir(`${usuarios.size} usuarios identificados - ${areas.size} áreas documentadas - ${eventos.length} eventos`, 9, negrita);
  escribir(`Áreas: ${[...areas].map(etiqueta).join(" / ")}`, 8, regular, gris);
  escribir("Orden cronológico, del registro al cierre. Fechas y horas de Perú (UTC-05).", 8, regular, gris); y -= 8;
  const ordenados = [...eventos].sort((a, b) => (Date.parse(texto(a.fecha_evento)) || 0) - (Date.parse(texto(b.fecha_evento)) || 0) || texto(a.id).localeCompare(texto(b.id)));
  if (!ordenados.length) escribir("No se encontraron eventos de auditoría. No se reconstruyen acciones por suposición.", 9, regular, gris);
  type Linea = { texto: string; size: number; font: PDFFont; color: ReturnType<typeof rgb> };
  function tarjetas(columnas: number): Linea[][] {
    const anchoColumna = (ancho - (columnas - 1) * 22) / columnas - 30;
    return ordenados.map((e, i) => {
      const r: Linea[] = [];
      const agregar = (t: string, fuerte = false, destacado = false) => {
        const size = fuerte ? (columnas === 1 ? 9 : 8.5) : (columnas === 1 ? 8 : 7.5);
        const font = fuerte ? negrita : regular;
        r.push(...envolver(t, anchoColumna, size, font).map((texto) => ({ texto, size, font, color: destacado ? acento : fuerte ? tinta : gris })));
      };
      agregar(`${i + 1}. ${etiqueta(e.tipo_evento)}`, true, true);
      agregar(fecha(e.fecha_evento));
      agregar(`${texto(e.usuario_nombre) || "Sistema"}${texto(e.usuario_rol) ? ` - ${etiqueta(e.usuario_rol)}` : ""}`, true);
      if (texto(e.area_origen) || texto(e.area_destino)) agregar(`${etiqueta(e.area_origen) || "No registrado"} > ${etiqueta(e.area_destino) || "No registrado"}`);
      const producto = [texto(e.medicamento_nombre), texto(e.numero_lote) ? `Lote ${texto(e.numero_lote)}` : "", e.cantidad != null ? `${numero(e.cantidad)} und.` : ""].filter(Boolean).join(" | ");
      if (producto) agregar(producto);
      if (texto(e.descripcion)) agregar(texto(e.descripcion));
      const extra = e.detalles_extra && typeof e.detalles_extra === "object" ? e.detalles_extra as Dato : {};
      const vistos = new Set([texto(e.descripcion)]);
      for (const k of ["motivo", "justificacion", "observacion", "notas"]) {
        if (typeof extra[k] === "string" && texto(extra[k]) && !vistos.has(texto(extra[k]))) { agregar(`${etiqueta(k)}: ${texto(extra[k])}`); vistos.add(texto(extra[k])); }
      }
      return r;
    });
  }
  const altoTarjeta = (ls: Linea[]) => ls.length * 11 + 17;
  const unaColumna = tarjetas(1);
  const columnas = unaColumna.reduce((n, ls) => n + altoTarjeta(ls), 0) <= y - fondo ? 1 : 2;
  const tarjetasFinales = columnas === 1 ? unaColumna : tarjetas(2);
  if (columnas === 2) { escribir("Lectura: columna izquierda de arriba abajo y después columna derecha.", 7, regular, gris); y -= 3; }
  let inicioColumna = y, columnaActual = 0, cursor = y;
  const anchoColumna = (ancho - (columnas - 1) * 22) / columnas;
  let limite = fondo;
  // Equilibrar las dos columnas cuando todos los eventos caben en una A4.
  if (columnas === 2) {
    const alturas = tarjetasFinales.map(altoTarjeta), total = alturas.reduce((a, b) => a + b, 0), disponible = inicioColumna - fondo;
    let acumulado = 0, mejor = disponible, distancia = Infinity;
    for (const h of alturas) {
      acumulado += h;
      if (acumulado <= disponible && total - acumulado <= disponible && Math.abs(total / 2 - acumulado) < distancia) {
        mejor = acumulado; distancia = Math.abs(total / 2 - acumulado);
      }
    }
    if (distancia < Infinity) limite = inicioColumna - mejor - .1;
  }
  function siguienteColumna() {
    if (++columnaActual < columnas) { cursor = inicioColumna; limite = fondo; return; }
    nueva(); escribir("Continuación de la trazabilidad", 11, negrita, acento); y -= 8;
    columnaActual = 0; inicioColumna = y; cursor = y; limite = fondo;
  }
  for (const ls of tarjetasFinales) {
    const alto = altoTarjeta(ls);
    if (cursor - alto < limite && alto <= inicioColumna - fondo) siguienteColumna();
    let offset = 0;
    while (offset < ls.length) {
      if (cursor - 39 < fondo) siguienteColumna();
      const cantidad = Math.min(ls.length - offset, Math.max(1, Math.floor((cursor - fondo - 17) / 11)));
      const altoParte = cantidad * 11 + 17, x = margen + columnaActual * (anchoColumna + 22);
      pagina.drawLine({ start: { x: x + 5, y: cursor - 5 }, end: { x: x + 5, y: cursor - altoParte + 2 }, thickness: 1.2, color: linea });
      pagina.drawCircle({ x: x + 5, y: cursor - 5, size: 3.6, color: acento, borderColor: rgb(1, 1, 1), borderWidth: 1 });
      pagina.drawRectangle({ x: x + 17, y: cursor - altoParte + 5, width: anchoColumna - 17, height: altoParte - 5, color: suave });
      ls.slice(offset, offset + cantidad).forEach((l, j) => pagina.drawText(l.texto, { x: x + 23, y: cursor - 11 - j * 11, font: l.font, size: l.size, color: l.color }));
      cursor -= altoParte; offset += cantidad;
      if (offset < ls.length) siguienteColumna();
    }
  }
  const paginas = doc.getPages();
  paginas.forEach((p, i) => {
    p.drawLine({ start: { x: margen, y: 40 }, end: { x: A4[0] - margen, y: 40 }, thickness: .5, color: linea });
    p.drawText(`SITRA-Luz | ${fecha(emitido)} | Plantilla 1.1`, { x: margen, y: 27, font: regular, size: 6.5, color: gris });
    const paginacion = `${i + 1} / ${paginas.length}`;
    p.drawText(paginacion, { x: A4[0] - margen - regular.widthOfTextAtSize(paginacion, 8), y: 27, font: negrita, size: 8, color: gris });
  });
  return await doc.save();
}

/** Adapta el contrato existente sin inventar pacientes, seguros o solicitudes previas. */
export function adaptarAbastecimiento(pedido: Dato, historial: unknown): Dato {
  const perfil = (v: unknown): Dato => v && typeof v === "object" ? v as Dato : {};
  const directo = pedido.iniciativa === "TRASLADO_ALMACEN";
  const recepcion = pedido.confirmado_farmacia === true;
  return {
    numero_ficha: pedido.codigo, estado: pedido.estado === "COMPLETADO" ? "ENTREGADO" : "CANCELADO", estado_reporte: pedido.estado,
    area_nombre: directo ? "Envío directo de Almacén a Farmacia" : "Solicitud de Farmacia a Almacén",
    area_origen: pedido.area_origen, area_destino: pedido.area_destino, area_tema_color: directo ? "NARANJA" : "TURQUESA",
    envio_directo: directo, turno: pedido.turno, modalidad_entrega: pedido.modalidad_entrega, justificacion: pedido.justificacion,
    fecha_creacion: pedido.fecha_solicitud, fecha_despacho: pedido.fecha_despacho,
    fecha_cierre_abastecimiento: pedido.estado === "RECHAZADO" ? pedido.fecha_rechazo : pedido.estado === "CANCELADO" ? pedido.fecha_cancelacion : pedido.fecha_completado ?? pedido.fecha_confirmacion_farmacia,
    fecha_entrega: recepcion ? pedido.fecha_confirmacion_farmacia ?? pedido.fecha_completado : null,
    solicitado_por: pedido.solicitante_id, solicitado_por_nombre: perfil(pedido.solicitante).nombre,
    receptor_id: recepcion ? pedido.responsable_farmacia_id : null,
    recibido_por: recepcion ? perfil(pedido.responsable_farmacia).nombre : null,
    preparado_por: pedido.responsable_almacen_id,
    responsable_almacen_nombre: perfil(pedido.responsable_almacen).nombre,
    responsable_farmacia_nombre: perfil(pedido.responsable_farmacia).nombre,
    observaciones: pedido.notas, notas_farmacia: pedido.notas_almacen, observacion_entrega: pedido.observacion_recepcion,
    motivo_anulacion: pedido.motivo_rechazo ?? pedido.motivo_cancelacion,
    items: lista(pedido.items).map((i) => ({ ...i, nombre_comercial: perfil(i.medicamento).nombre_comercial,
      laboratorio: perfil(i.medicamento).laboratorio, recibido_abastecimiento: i.cantidad_recibida })),
    historial: lista(historial).map((e) => ({ id: e.id, tipo_evento: directo && e.evento === "PEDIDO_CREADO" ? "ENVIO_DIRECTO_REGISTRADO" : e.evento, fecha_evento: e.fecha,
      usuario_id: e.usuario_id, usuario_nombre: e.usuario, usuario_rol: e.usuario_rol,
      area_origen: e.area_origen, area_destino: e.area_destino, medicamento_nombre: e.producto,
      numero_lote: e.lote, cantidad: e.cantidad, descripcion: e.descripcion, detalles_extra: { motivo: e.motivo } })),
  };
}
