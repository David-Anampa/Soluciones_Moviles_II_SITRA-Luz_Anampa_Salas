# Plantillas de cierre A4 — HU-026 — 04/12/2026

## Alcance aprobado

Referencia: formatos físicos facilitados por el usuario. Adaptar a campos que realmente registra SITRA-Luz; no copiar fotografías ni datos personales de los ejemplos al repositorio. Formato A4 vertical (210 x 297 mm), márgenes imprimibles, encabezados/pies y paginación. No añadir dosis, DNI/HC, CIE-10, anestesia, alquileres, especialidades u otros campos ajenos al modelo actual.

Cuatro variantes con el mismo motor:

1. General: nombre real del área, datos del pedido, paciente/procedencia/diagnóstico-motivo y médico disponibles.
2. Neonatología: madre, apellidos del recién nacido, habitación, tipo de parto y médico disponibles.
3. Solicitud de Farmacia a Almacén: origen y destino de la solicitud, modalidad decidida por Almacén, fechas, turno, justificación y responsables; solicitado/despachado/recibido separados.
4. Envío directo de Almacén a Farmacia: no inventar solicitud previa; cantidades programadas/despachadas/recibidas y responsables reales.

Orden obligatorio: cabecera y datos agrupados, medicamentos, otro apartado de insumos/dispositivos, observaciones de cierre y espacios para firmas manuscritas con los nombres registrados de Solicitó/Recibió (Registró el envío/Recibió para envío directo). No generar firmas digitales o manuscritas ficticias. Traza en una hoja NUEVA después de toda esa parte, continuando en páginas adicionales cuando corresponda. No forzar todos los productos a una sola página ni cortar filas normales.

Fecha/hora en Perú. Solo ENTREGADO/CANCELADO en fichas clínicas; COMPLETADO/CANCELADO/RECHAZADO en abastecimiento. Mostrar estado y motivo reales. No convertir preparado o despachado en recibido. Recepción neta descuenta reingresos documentados; cuando falta información no presentar cero como dato conocido. Un traslado de Almacén a Farmacia no es consumo del paciente.

Archivo: CODIGO_DEL_REGISTRO.pdf (sin nombres de pacientes ni prefijo Ficha_). Destino implementado: SITRA-Luz / YYYY-MM del cierre en Perú / TIPO DE FICHA. Tipos: General, Neonatología, Solicitudes de Farmacia y Envíos de Almacén. Si falta fecha de cierre, no inventar mes para archivar.

## Implementado

Motor compartido en supabase/functions/generar-ficha-pdf/plantilla.ts, pdf-lib y Noto Sans embebida (regular/negrita, licencia OFL en assets). No depende de descargar fuentes durante cada generación. Colores del área clínica y del origen Farmacia/Almacén. Tablas separadas con nombres completos/laboratorio y cantidades; encabezados de continuación. Firmas con espacio y nombres, no estampas.

Cronología en hoja separada: acciones, fecha/hora, usuario/rol, áreas, producto/lote/cantidad, descripción y motivos disponibles. Cuenta usuarios por ID, no por nombre ni suposición; un receptor solo preasignado no se cuenta como participante si no hay recepción. No inventar acciones. Historial de abastecimiento incorpora ID/rol/áreas con la migración migracion_historial_abastecimiento_pdf_2026_12_04.sql, preservando permisos y claves existentes.

Endpoint generar-ficha-pdf desplegado: getUser + perfil activo y consulta con JWT del lector, usando las RPC existentes de detalle/historial para respetar áreas y roles. El cliente solo envía ID/tipo, nunca el contenido de la ficha. No admite registros en curso. Auditoría de generación con responsable; no modifica stock ni estado. Retorna PDF, nombre y ruta de archivo y estado de la cola, con subida_automatica=true.

Vista previa con printing: icono PDF en detalle de ficha clínica cerrada y en detalle de abastecimiento cerrado (vista compartida de Almacén/Farmacia/Jefatura). A4 fijo, posibilidad de imprimir o compartir localmente. Los fallos se muestran y permiten reintentar. Se añadió plugin nativo: volver a ejecutar flutter run, no solo hot reload.

## Evidencia y pendientes

- flutter analyze --no-pub sin observaciones.
- deno check aprobado y función desplegada con ambas fuentes estáticas.
- Endpoint sin sesión HTTP 401.
- Ejemplos externos al repositorio, con datos ficticios, generados con el mismo motor. Cuatro muestras de dos páginas A4 y una variante anulada/extensa de cuatro páginas. Todas las páginas renderizadas e inspeccionadas: separación, nombres largos, cantidades, firmas, continuación y traza en hoja nueva. No hubo pruebas funcionales de la app ni cambios en fichas reales.

Pendiente: aceptación visual y recorrido móvil de impresión/compartición; autorización central de Google y subida real. No cerrar HU-026/027 sin esa validación.

## Archivo automático y cronología 1.1 — 04/12/2026

Captura inmutable al cierre con disparadores diferidos, PDF privado persistido y cola automática desplegados. Las siguientes exportaciones reutilizan los mismos bytes, aunque cambie el catálogo. La traza tiene línea vertical, nodos y tarjetas; usa dos columnas si no cabe en una, manteniendo todos los eventos y continuando en otra A4 cuando sea necesario. Inspección visual de 14 páginas de seis muestras ficticias, incluida una cronología de diez eventos en dos columnas.

Se prepararon en servidor los seis cierres existentes (cuatro fichas y dos abastecimientos), marcados como recuperación histórica actual, sin afirmar captura en la fecha original. Estado ESPERA_DRIVE y SHA-256 registrado en los seis. No se modificaron stock ni estados clínicos. Véase ARCHIVO_AUTOMATICO_HU027_2026-12-04.md.
