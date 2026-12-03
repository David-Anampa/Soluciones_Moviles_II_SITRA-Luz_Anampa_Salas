# Dashboard de Jefatura — diseño aprobado para desarrollar

Fecha: 02/12/2026. Historia: HU-028.
Estado: propuesta visual aprobada; pendiente de implementación con consultas reales.
No marcar HU-028 completa ni usar los valores del mockup como datos de producción.

## Referencia y aspecto

El usuario aprobó la propuesta «Jefatura: actividad mensual, compras y pedidos por
área», posterior a los tres diseños iniciales. Conserva solo el bloque Pedidos del
período del primer diseño e incorpora composición económica/estadística inspirada
en las referencias móviles que adjuntó. No recuperar el primer dashboard entero.

Usar azul de Jefatura (#1A3A6B), tarjetas y paneles blancos, encabezados de sección
en franja azul con iconos y letra blanca, pasteles y tipografía de la aplicación.
Importes en soles, textos completos y composición adaptable a celular. Colores de
áreas coherentes con su identidad en otros módulos, nunca un color aleatorio por mes.

## Secciones aprobadas

1. Período mensual, conectado a la preferencia de la cuenta. El mockup presenta un
   selector para demostrarlo; integrar el calendario compartido existente al desarrollar.
2. Tarjeta destacada Compras registradas en Almacén: suma del valor de ingresos de
   compra del período (cantidad efectivamente ingresada × costo unitario histórico).
3. Tarjetas secundarias Consumo al costo y cantidad de Pedidos de áreas del período.
4. Compras por mes: barras para comparar meses. Al tocar una barra, mostrar mes e
   importe exacto en el cartel/resumen del gráfico; no depender solo de hover.
5. Pedidos de áreas del período: conservar el resumen por estados del mockup
   (Pendientes, En preparación, Listos para recoger, Entregados, Cancelados), con
   cantidades y navegación posterior al origen según permisos de solo lectura.
6. Pedidos por área: dona y resumen que muestra área, cantidad y porcentaje al
   seleccionar un área. Debajo, tabla con encabezado explícito:
   Área | Cantidad | Porcentaje. Nombres largos deben ajustar líneas.
7. Pedidos de Farmacia a Almacén del período: apartado separado, con total y
   desglose por estados del flujo de abastecimiento. Mantener la misma estructura
   visual del bloque de pedidos de áreas, con colores de Jefatura e iconos propios.
   Esta sección se aprobó después del mockup; no crear otro mockup para incorporarla.

## Aclaración de alcance de los pedidos

En el mockup, Pedidos del período representa fichas/pedidos de las áreas a Farmacia.
No representa solicitudes de Farmacia a Almacén. Ante la pregunta del usuario se
aclaró este origen y se renombró Pedidos de áreas del período.
El usuario condicionó el nombre «Pedidos de Farmacia del período» a que fueran
solicitudes hacia Almacén; no aplicar ese nombre a fichas clínicas.
No mezclar ni sumar ambas clases de pedidos. El usuario aprobó posteriormente el
bloque adicional Farmacia → Almacén, que queda definido a continuación.

## Pedidos de Farmacia a Almacén del período

- Mostrar las solicitudes iniciadas por Farmacia (SOLICITUD_FARMACIA), de todos
  sus usuarios, según el alcance de supervisión de Jefatura.
- Total: cantidad de solicitudes del período, no unidades de medicamentos.
- Desglose: Pendientes, En preparación, Por recibir, Completados y Cancelados.
  Reutilizar la clasificación vigente de abastecimiento; Cancelados agrupa
  cancelados/rechazados como en el listado, sin inventar un estado nuevo.
- Por recibir incluye pedidos despachados/listos cuya recepción Farmacia no ha
  confirmado. No llamarlo Entregados ni Completados antes de esa confirmación.
- Total y categorías deben conciliar con la misma cohorte temporal; usar fecha
  de solicitud del pedido y límites del período en America/Lima. No arrastrar
  solicitudes de otro mes como nuevas; conservar la distinción entre estadística
  mensual y arrastre operativo de los listados.
- No incluir en este contador los envíos directos iniciados por Almacén
  (TRASLADO_ALMACEN). Son otro origen y no fueron pedidos por Farmacia.
- No incluir estas solicitudes en la dona Pedidos por área ni sumarlas al total
  de fichas clínicas. Tampoco convertir su traslado en otra compra/consumo.
- Al consultar un estado, navegar al historial de abastecimiento en solo lectura,
  con origen, período y estado correspondientes, respetando permisos de Jefatura.
- Mantener consultas reales, carga/error/vacío y las reglas del resto del dashboard.

## Definición de cifras y controles pendientes de cerrar al implementar

- Compras registradas no equivalen a dinero pagado; no hay evidencia de un módulo
  de pagos/cobranza. No titularlo como flujo de caja.
- Consumo al costo usa cantidades y costos históricos de movimientos legítimos,
  descontando reversiones/devoluciones aplicables. Confirmar el evento contable de
  consumo vigente (preparación lista/entrega) y conservar lo acordado en HU-008/011.
- Traslados internos Almacén → Farmacia y su recepción no son otra compra ni otro
  consumo. Correcciones de stock no deben contarse como compras.
- Pedidos por área cuenta fichas/pedidos, no unidades de medicamentos. La suma de
  áreas debe coincidir con el total para el mismo período, origen y filtros.
- Acordar antes del SQL final el tratamiento de fichas creadas directamente por
  Farmacia con área destino y de canceladas en la distribución. No inventar un
  origen cuando los registros antiguos no lo conservan.
- Definir explícitamente la base de fecha de cada indicador: ingreso de compra,
  evento de consumo y creación del pedido; respetar America/Lima.
- Los gráficos mensuales no deben sumar pendientes del mes anterior como pedidos
  nuevos del mes elegido. El arrastre operativo acordado para los listados/home es
  distinto de la actividad estadística. Identificar cualquier arrastre por separado
  si se decide mostrarlo; no duplicar el mismo pedido en dos meses de actividad.
- No mostrar existencias actuales como si fueran saldos históricos del período.
- Los meses del gráfico, cantidad de meses y filtros adicionales por área se
  concretarán con los datos reales; no crear datos para rellenar meses vacíos.
- Si falta un costo, advertir incompletitud de valoración en lugar de convertirlo
  silenciosamente en cero. No inventar variaciones porcentuales o margen económico.
- Consultas calculadas en servidor, con permisos reales de Jefatura y solo lectura.
- Estados de carga, error y vacío; cantidades cero reales. Actualizar indicadores
  de manera coherente al cambiar período o recargar, sin borrar filtros.
- El mockup demuestra interacción local; aún no está conectado a Supabase ni
  constituye una prueba de implementación o conciliación de HU-028.

## Artefacto de referencia

Mockup de conversación: jefatura-actividad-mensual.html, mostrado en este chat.
Los datos son ilustrativos y no provienen de inventario real.
Diseño del Kardex aprobado por separado en
[el acuerdo de HU-025](ACUERDO_DISENO_KARDEX_SPRINT_8_2026-12-02.md).
