# Captura de fotografías HU-014 — 30/11/2026

## Flujo y presentación

Tras ingresar o escanear GTIN/GS1 se muestran hasta cuatro fotografías separadas.
Una foto es el mínimo para IA; se recomiendan tres caras de la misma caja.

- **Tomar foto N:** cámara para la siguiente ranura libre. Se oculta al completar
  cuatro; cada tarjeta conserva Cámara/Repetir, Galería y Quitar. Cancelar la
  captura mantiene las fotos anteriores. Bloqueo mientras se abre cámara/galería.
- **Analizar fotos:** deshabilitado sin imágenes válidas; el requisito se muestra
  como ayuda separada. Con fotos indica su cantidad. Al pulsar muestra carga,
  bloquea acciones y lleva los resultados al formulario de revisión. Sin conexión
  recupera opciones, código e imágenes y permite reintentar o continuar manualmente.
- **Continuar con llenado manual:** conserva código GS1, lote/vencimiento cuando
  existan e imágenes. Consulta catálogo o prepara borrador local; **no llama a IA**.
  Corregido el defecto anterior que podía analizar al haber fotos. La carga manual
  indica consulta del catálogo, sin presentarla como análisis de fotografías.

Color de Almacén: naranja #E65100, acción principal sólida/blanco; captura pastel
con icono fuerte; manual secundario con borde/pastel. Tipografía y medidas táctiles
compartidas, separación de 12 px y textos breves. Diálogo GTIN y Galería también
siguen el tema del módulo. Ninguna acción de esta pantalla guarda stock: la revisión
posterior mantiene confirmación y transacción de HU-015.

## Verificación

Seis pruebas externas al proyecto aprobadas en
`C:/Users/ASUS/Documents/Codex/2026-10-25/empe/work/p014_acciones_captura_test.dart`:
servicio manual con fotos sin IA y GS1 offline; análisis deshabilitado/contador/
cancelación/quitar/límite cuatro; navegación manual con fotos conservadas;
bloqueo y recuperación ante fallo sin red; análisis exitoso y revisión; ancho
320 con texto ampliado. Se usaron selectores/servicio simulados y widgets reales;
no equivale a cámara ni permisos físicos Android. `flutter analyze --no-pub`
sin observaciones. Sin cambios de base de datos ni migración nueva.

## Guardado en galería opcional — acuerdo posterior del 30/11

Sustituye el guardado automático anterior. Interruptor **Guardar fotos en galería**
apagado por defecto, antes de las acciones, dentro de su mismo recuadro blanco.
Reutiliza la forma del interruptor de gestión con el color naranja de Almacén.
Se aplica solo a las próximas capturas de cámara; no copia imágenes elegidas desde
Galería ni fotos tomadas antes de activarlo. Las fotografías permanecen adjuntas
para IA/revisión aunque esté apagado. La elección se conserva al pasar entre captura
y formulario; un nuevo flujo independiente empieza apagado.

Misma opción en el panel de fotografías del formulario, sin guardar automáticamente
por otro acceso. Resultado de copia visible dentro del recuadro, sin aviso flotante
que tape las acciones. Fallo de copia no elimina la foto ni impide analizarla.
Seis pruebas dirigidas reejecutadas: incluyen apagado inicial, activación y elección
conservada en el formulario, navegación y ancho 320. La copia física a MediaStore
requiere la comprobación Android; no se certifica con un selector simulado.
