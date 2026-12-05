# Archivo central Google Drive — 04/12/2026

## Acuerdo vigente (sustituye Drive personal por usuario)

Cuenta propietaria: sitraluzap@gmail.com, creada por el usuario. Un solo archivo central SITRA-Luz. Administración o Jefatura inicia la autorización de esa cuenta una vez; Supabase actúa automáticamente con su autorización. No pedir contraseña a través del chat ni guardarla en la app.

Ambas jefas conservan sus propios usuarios SITRA. Desde Jefatura > Archivo de reportes pueden consultar el destino y compartir acceso por correo. El servidor concede reader, sin enlaces públicos ni permisos de edición. Las jefas pueden seguir concediendo acceso desde SITRA sin necesitar permisos de edición en Google Drive. No confundir compartir desde SITRA con el permiso nativo de Google para compartir una carpeta como lector. La cuenta propietaria siempre conserva control del Drive.

Se confirma antes de compartir que el destinatario podrá leer/descargar todos los PDF actuales y futuros de esa carpeta. No se envía correo automático: sendNotificationEmail=false. Registrar usuario SITRA, correo destinatario, carpeta, permiso real y operación en auditoría. Si ya había acceso de otro nivel no alterarlo silenciosamente; informar de ello. Comparticiones concurrentes de las jefas se serializan con una exclusión temporal y se consulta el permiso existente antes de crearlo.

## Implementado y desplegado

- Credencial OAuth web y URI https://nedeqnvpkalrchswrapr.supabase.co/functions/v1/drive-oauth-callback verificadas. Secretos GOOGLE_DRIVE_CLIENT_ID, GOOGLE_DRIVE_CLIENT_SECRET y GOOGLE_DRIVE_REDIRECT_URI en Supabase. JSON cifrado en el archivo 7z externo; no incluido en Flutter ni Git.
- Migración migracion_drive_central_2026_12_04.sql aplicada. Tablas con RLS, sin lectura directa de anon/authenticated. Métodos de tokens/estados solo service_role. Estado visible únicamente a Administración/Jefatura activa.
- Funciones drive-central y drive-oauth-callback desplegadas. Inicio OAuth con sesión validada, state aleatorio con hash, caducidad de diez minutos, consumo atómico de un uso y PKCE S256. Verificador temporal y refresh token cifrados en Vault. Limpieza de estados vencidos al iniciar otra conexión. No registrar códigos/tokens en logs.
- Cuenta Google comprobada mediante userinfo, email verificado exactamente igual a la cuenta central. login_hint no se considera validación. Alcance openid email drive.file.
- Creación/reutilización de la carpeta SITRA-Luz marcada con appProperties; guardar ID. Reautorización permite solo el mismo propietario y carpeta. No traslada el archivo a otra cuenta.
- Vista azul Archivo de reportes en menú de Jefatura, disponible también para Administración al entrar en ese módulo. Conectar/reautorizar, abrir carpeta, compartir como lector con confirmación, consultar accesos y actualizar estado. Retorno del navegador con actualización al reanudar y botón Actualizar.
- Respuesta del callback en texto legible: el dominio estándar de Edge transforma HTML a text/plain. No renderizar HTML crudo ni mostrar datos privados en la URL final.

## Comprobaciones y límites

Flutter analyze --no-pub sin observaciones. Deno check de ambas funciones sin errores. Comprobación SQL por lectura: sin acceso directo a tablas, funciones privadas no ejecutables por anon/authenticated, propietario correcto y autorización pendiente. Endpoint sin sesión: 403; callback sin state: 400. No se han ejecutado pruebas de interfaz ni autorizado Google en nombre del usuario.

Todavía falta que el usuario autorice sitraluzap@gmail.com. Si Google OAuth está en modo de prueba, incluir ese correo como usuario de prueba; revisar también que Google Drive API esté habilitada en el proyecto del cliente OAuth. Es un paso manual del propietario, no se pide su contraseña.

La generación privada, captura de cierre, cola, subcarpetas por mes/tipo, subida e idempotencia están implementadas y desplegadas; ver ARCHIVO_AUTOMATICO_HU027_2026-12-04.md. Falta autorizar Google y comprobar la subida real; HU-026/027 siguen pendientes de aceptación. Abrir carpeta en Google requiere que el navegador use una cuenta que tenga permiso; compartir desde SITRA requiere una sesión válida de Jefatura/Administración.

## Cambios de correo de usuarios

Implementada sincronización administrativa por operación recuperable. Ver CAMBIO_CORREO_ADMIN_Y_DRIVE_2026-12-04.md: trasladar solo permisos existentes, confirmar nuevo antes de retirar antiguo, reintento y auditoría. La propiedad central no cambia al editar un perfil.

## Formatos y ruta de archivo — actualización 04/12/2026

Plantillas y vista previa manual disponibles (PLANTILLAS_PDF_HU026_2026-12-04.md); la subida automática está desplegada y espera autorización de Google. La ruta vigente es SITRA-Luz / mes de cierre YYYY-MM en Perú / tipo (General, Neonatología, Solicitudes de Farmacia, Envíos de Almacén). El archivo se llama únicamente con el código del registro y .pdf. No crear duplicados por usuario ni rutas sin mes.


## Actualización: autorización y acceso automático

Propietario conectado; seis PDF archivados en Drive sin errores. Se corrigió la asignación inicial de acceso: las jefaturas activas reciben lectura automáticamente con su correo registrado, al conectar y con recuperación periódica cada cinco minutos. No tienen que añadir su propio correo manualmente. Compartir con otras personas sigue siendo una acción explícita de Jefatura. Ver ARCHIVO_AUTOMATICO_HU027_2026-12-04.md.
