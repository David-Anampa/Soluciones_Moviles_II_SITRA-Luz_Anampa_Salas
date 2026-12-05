# Archivo automático de cierres — HU-026/027

Implementado y desplegado el 04/12/2026 en Sprint-08. La aceptación móvil y la subida real a Google siguen pendientes de autorización del propietario.

## Flujo

1. Ficha ENTREGADO/CANCELADO o abastecimiento COMPLETADO/CANCELADO/RECHAZADO: disparador diferido captura datos, productos, nombres e historial después de completar la transacción clínica.
2. La captura inmutable recibe una clave única por registro/estado/cierre. Los registros antiguos se identifican como HISTORICO_EXISTENTE, recuperados ahora.
3. El trabajador genera y conserva bytes del PDF en el bucket privado reportes-cierre. Exportaciones posteriores reutilizan ese archivo; cambios de catálogo no lo reescriben.
4. Sin cuenta Google autorizada queda en ESPERA_DRIVE, con SHA-256 y auditoría. No se bloquea el flujo clínico.
5. Cron cada minuto, más aviso asíncrono al cierre, archiva en SITRA-Luz / YYYY-MM de cierre en Perú / General, Neonatología, Solicitudes de Farmacia o Envíos de Almacén. Nombre: CODIGO.pdf.
6. IDs de Google se reservan y persisten antes de crear carpetas/archivos. Un reintento consulta el mismo ID y comprueba identidad/contenido; no genera otra copia tras perder una respuesta.
7. Estados, errores y últimos cierres se consultan en Jefatura → Archivo de reportes; reintento manual también disponible para Administración/Jefatura.

## Integridad y acceso

- Cola y archivos privados, sin lectura directa para anon/authenticated; vista previa usa sesión, perfil activo y permisos de detalle del registro original.
- Tokens de Drive permanecen en Vault. El secreto de despacho está en Edge/Vault y en el archivo externo cifrado; no en Flutter/Git.
- Funciones privadas solo para service_role. Endpoint de despacho exige secreto de servidor o sesión de Administración/Jefatura activa.
- Leases evitan trabajadores simultáneos; vencimiento recuperable y reintentos con espera creciente. Una captura fallida queda visible como ERROR_CAPTURA; no se fabrica una traza incompleta.
- Auditoría de captura, preparación, archivo, error y reintento; actor de automatización identificado como sistema, sin atribuirlo a una persona.
- No hay enlaces públicos. Los PDF heredan el acceso de la carpeta central.

## Evidencia

Seis cierres existentes procesados por el servidor: cuatro fichas y dos abastecimientos, todos con PDF privado y SHA-256, en ESPERA_DRIVE. No se modificaron cantidades, movimientos ni estados clínicos.

Plantilla 1.1 A4 vertical: firmas al final del documento; cronología desde hoja nueva, con línea, nodos y tarjetas, dos columnas cuando sea necesario. Se renderizaron e inspeccionaron 14 páginas de seis muestras ficticias. Deno check y flutter analyze --no-pub aprobados.

Migración: docs/supabase/migracion_archivo_automatico_hu027_2026_12_04.sql, incorporada en setup_sitra_luz.sql. Funciones: generar-ficha-pdf y despachar-reportes, ambas desplegadas con fuentes estáticas.

## Paso del propietario y comprobación pendiente

Jefatura → Archivo de reportes → Conectar cuenta central → autorizar sitraluzap@gmail.com → Actualizar. Si Google mantiene OAuth en pruebas, añadir ese correo como usuario de prueba; Drive API debe estar habilitada. No compartir contraseñas.

Comprobar subida de los seis PDF, ruta por mes/tipo, acceso de las jefas, apertura/impresión en A4 y un nuevo cierre real autorizado. Estas pruebas funcionales corresponden al usuario. No marcar HU-026/027 aceptadas antes de comprobarlas.

El usuario compila desde app con flutter build apk --release. No se generó APK en esta entrega.

## Conexión y acceso automático confirmados

El propietario conectó sitraluzap@gmail.com y los seis PDF existentes llegaron a Drive: cuatro fichas y dos abastecimientos, todos SUBIDO, sin errores. El acceso de lectura de las jefaturas activas se concede automáticamente al correo de profiles; no exige compartir manualmente cada ficha o carpeta. La carpeta aparecerá en Compartido conmigo de la cuenta de Jefatura, mientras su propietaria sigue siendo la cuenta central.

La sincronización se ejecuta al conectar/reautorizar y en el trabajador de archivo; una tarea cada cinco minutos la recupera aunque no haya nuevos PDF, por ejemplo tras registrar otra jefa. Solo concede lectura a JEFATURA_FARMACIA activa, conserva permisos manuales y registra intención, confirmación y errores recuperables en drive_accesos_automaticos y auditoría. El traslado de permisos por cambio de correo sigue a cargo del flujo administrativo existente, compartiendo primero el nuevo y retirando después el anterior. La sincronización periódica no revoca permisos manuales.

Migración adicional: migracion_accesos_automaticos_jefatura_drive_2026_12_04.sql. Esta corrección es del servidor, no requiere nuevo APK ni repetir OAuth.
