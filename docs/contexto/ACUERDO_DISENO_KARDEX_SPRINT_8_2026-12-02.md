# Diseño acordado del Kardex — Sprint 8

Fecha: 02/12/2026. Historia principal: HU-025.
Estado: acuerdo documentado para desarrollar; no implica implementación ni cierre.

## Referencia elegida y recorrido

El usuario eligió el Kardex del mockup «Prioridad clínica»: tarjetas de lotes
ordenadas por vencimiento. No eligió automáticamente su dashboard de Jefatura;
ese diseño sigue pendiente de definición.

Recorrido: lista/búsqueda de medicamentos → Kardex del producto → botón para
abrir una vista independiente de movimientos con línea cronológica vertical.
Reutilizar Gestionar inventario como entrada según el acuerdo previo; revisar su
implementación antes de sustituirla. No crear accesos redundantes en los menús.

## Cabecera del producto

- Toda la cabecera dentro de un box blanco, respetando componentes de la app.
- Nombre completo del medicamento, separador «·» y laboratorio en etiqueta.
- GTIN en otra etiqueta; no anteponer labels como «Medicamento», «Laboratorio»
  o «GTIN». El código mismo debe ser visible y reconocible.
- No truncar nombres largos ni repetir la presentación si ya forma parte del nombre.
- Mantener colores del módulo abierto, tipografía, iconos y espacios acordados.

## Lotes

- Una tarjeta por lote, ordenadas por fecha de vencimiento.
- Mostrar número de lote, vencimiento, stock y precio de compra en cada tarjeta.
  La compra no debe existir únicamente en el historial de movimientos.
- Incluir también precio de venta registrado, conforme al alcance previo.
- Identificar fecha de ingreso separadamente de fecha de vencimiento.
- Distinguir cantidades de Almacén, Farmacia y tránsito; tránsito no es stock
  disponible en Farmacia. No confundir cantidad ingresada con saldo actual.
- Aclarar unidad de cantidades y precios: unidad/caja según dato real. No inventar
  valores ausentes ni representarlos como cero si se desconoce el precio.
- Puede desplegarse información secundaria dentro de la tarjeta, como en el mockup.
- Mantener los lotes agotados accesibles para trazabilidad; presentación/filtro de
  agotados y vencidos se definirá al revisar el listado.

## Vista independiente de movimientos

Botón visible para consultar movimientos del producto. La vista muestra una línea
cronológica vertical: lo más reciente arriba; al retroceder, el ingreso original
con su cantidad y costo. Debe poder consultarse el historial completo mediante
paginación, sin tratar los últimos 150/500 eventos como si fueran todo el Kardex.

Cada movimiento debe mostrar información precisa según su tipo:

- Tipo de evento y cantidad con unidad.
- Fecha/hora de Perú y lote.
- Origen/destino si corresponde.
- Código de traslado, pedido/ficha o documento relacionado, según registro real.
- Usuario que registró, despachó o recibió, según las acciones efectivamente
  realizadas. No mostrar un receptor como confirmado antes de la recepción.
- En ingresos: documento de compra, costo unitario y total cuando estén registrados.
- En correcciones/devoluciones: responsable, motivo y cantidades afectadas.
- Códigos copiables mediante una acción de copiar con icono y aviso breve.

Ejemplos aportados por el usuario (ilustrativos; no son registros reales):

**Traslado a Farmacia · 30 und.**

02 dic., 10:40 · Lote A240  
Almacén → Farmacia | TR-0008  
Despachó: José Pérez · Recibió: Ana Díaz

**Ingreso a Almacén · 160 und.**

02 dic., 09:10 · Lote A240  
Compra · F001-0082 | S/ 384.00  
Registró: José Pérez

No sintetizar actores, documentos, fechas ni precios ausentes. Conservar precios
históricos: cambiar el precio actual del lote no debe reescribir eventos anteriores.
Un traslado interno y su recepción no son dos consumos ni dos compras.

## Lista de medicamentos y familias: siguiente decisión pendiente

El usuario quiere definir después cómo se presentará la lista y sus filtros de
laboratorio/familia. Propone un combobox dinámico con búsqueda por prefijo de
código. Los códigos empiezan por FARM- seguido del grupo; ejemplo FARM-AMP.

Prefijos indicados:

| Código | Significado confirmado por el usuario |
| --- | --- |
| FARM-AMP | Ampollas |
| FARM-SUT | Pendiente de confirmar |
| FARM-GOT | Pendiente de confirmar |
| FARM-MGE | Pendiente de confirmar |
| FARM-MCO | Pendiente de confirmar |
| FARM-VAC | Pendiente de confirmar |
| FARM-DEM | Pendiente de confirmar |
| FARM-PSI | Pendiente de confirmar |
| FARM-PSA | Pendiente de confirmar |
| FARM-DER | Pendiente de confirmar |
| FARM-MAR | Pendiente de confirmar |
| FARM-REF | Refrigerados |

No inventar las expansiones de siglas ni renombrar códigos existentes. Este grupo
de código no debe confundirse automáticamente con familia farmacológica ni con
la separación Medicamentos/Insumos de una ficha o kit.
Antes de programar: comprobar el campo y los prefijos reales del catálogo,
acordar laboratorio y familia como filtros combinables o alternativas y cómo
presentar productos sin código/grupo. No se ha autorizado crear un catálogo nuevo
ni se ha concluido que sea necesaria una migración solo por estos filtros.

## Alcance y controles que se conservan

- Farmacia conserva Consultar existencias sin acceso al Kardex desde ese módulo.
- Jefatura consulta sin editar movimientos; Almacén tendrá correcciones con
  justificación y auditoría conforme al flujo que se definirá al implementarlo.
- Mantener controles de permisos, cantidades, stock y auditoría existentes.
- Verificar contrato de lotes, stock actualizado y metadatos de movimientos en el
  servidor antes de decidir migraciones. No afirmar que el historial carece de
  costos: la revisión previa detectó metadatos que Dart aún no expone.
- Este acuerdo complementa el plan de revisión de HU-025; sus pendientes y pruebas
  siguen abiertos. No marcar HU-025 ni HU-028 como completos por documentar el diseño.
