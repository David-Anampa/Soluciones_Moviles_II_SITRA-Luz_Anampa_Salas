# Productos y cantidades en fichas y kits — 29/11/2026

## Acuerdo implementado

Nueva ficha: pestañas Desde un kit / Pedido individual. La primera se deshabilita
si el área elegida no tiene kits activos. Cambiar pestaña solo cambia el método
de incorporación: no borra productos ni modifica el kit original.

Desde un kit abre la lista existente de kits del área; se mantiene la confirmación
para kit incompleto. Si hay productos y se desmarca Conservar existentes, pide
confirmación antes de reemplazar. Pedido individual abre Agregar productos,
con pestañas Medicamentos / Insumos y dispositivos en el mismo modal.
Ambas pestañas muestran el mismo catálogo; el usuario elige la sección de destino.
No filtrar ni forzar esa elección usando el tipo del catálogo maestro.

`ProductoEditable` comparte nombre completo, presentación y laboratorio pequeño,
stock/información y acciones en menú de opciones. `CantidadProducto` comparte
una fila − / cantidad escrita / +. Retirar y mover de sección están fuera de esa
fila: ya no hay intercambio mezclado con los controles numéricos. Mínimo 1;
para retirar se usa explícitamente la opción del producto. Texto ampliable y
pestañas que se apilan con poco ancho; no se bloquea escala tipográfica.

En crear/editar kits se usan las mismas tarjetas y controles, agrupados en dos
secciones visuales. Consultar composición también muestra ambos encabezados.
No se cambia stock, flujo de solicitud, variantes ni reglas de permisos.
Farmacia verde, Enfermería celeste y demás módulos según las reglas vigentes.

## Datos y límites preservados

La categoría de medicamentos ya existe (`categoria`, MEDICAMENTO o
DISPOSITIVO_MEDICO). Las RPC de kits no la incluían en sus respuestas: el
repositorio añade una lectura por lotes de IDs al catálogo existente, bajo RLS.
No hay columnas ni migraciones nuevas. Las entidades conservan la categoría al
editar/copiar cantidades; guardar un kit sigue enviando solo producto y cantidad.

Ficha: producto individual no supera el stock disponible en Farmacia. Un ítem
copiado de kit conserva la posibilidad de cantidad superior con la confirmación
de faltante y validación existentes. Kit: las cantidades de plantilla siguen
siendo positivas y no reservan ni consumen stock. Los precios/descuentos de la
ficha permanecen visibles. La selección individual mantiene el catálogo y límite
de carga que ya tenía la vista; esto no implementa búsqueda remota adicional.

## Comprobación pendiente con el usuario

- Enfermería/Técnico: crear ficha en celeste; Farmacia: repetir en verde.
- Sin kits activos: pestaña Kit deshabilitada; selección individual disponible.
- Añadir un medicamento y un insumo desde el mismo modal y comprobar que cada
  pestaña muestra el mismo catálogo y respeta la sección elegida. Buscar por nombre/laboratorio sigue disponible.
- Escribir cantidades, usar −/+ y retirar por Opciones; comprobar nombres largos,
  teclado y desplazamiento sin superposición. Un valor vacío se restaura al salir
  del campo y el formulario de kit conserva su validación.
- Cambiar entre las pestañas sin perder productos. Aplicar kit conservando los
  existentes; reemplazar pide confirmación y Cancelar conserva lo anterior.
- Kit incompleto: sigue exigiendo confirmación; producto individual sin stock
  sigue deshabilitado. Confirmar que el kit original no cambia por editar ficha.
- Crear/editar/duplicar un kit mixto y revisar ambas secciones en su consulta.
  Recargar para confirmar categoría y cantidades, sin tipos nuevos en Supabase.

`flutter analyze --no-pub`: sin observaciones el 29/11/2026. No se ejecutan pruebas funcionales, ni se
crean pedidos, kits o pacientes de prueba automáticamente. No cerrar historias
por esta entrega visual antes de registrar la aceptación real.


Corrección posterior del mismo día: el filtro por categoría maestro fue retirado
por instrucción del usuario. Fichas conserva la sección elegida en su contrato
existente. En el editor de kits se respeta la elección del ítem en memoria; está
pendiente confirmar con el usuario su persistencia al guardar/reabrir. No darla
por persistida mientras guardar kit solo envíe producto/cantidad.
