# Google Drive por usuario — 04/12/2026

## Acuerdo vigente

Cada usuario conecta su propio Google Drive, usando el mismo correo registrado por Administración en SITRA-Luz. Guardar correo en el perfil no autoriza acceso a Google. La conexión es independiente del inicio de sesión de SITRA; se solicita al necesitar guardar reportes. No bloquear el resto de la app por no conectar Drive.

Destino: carpeta SITRA-Luz en el Drive del usuario, con subcarpetas según tipo de reporte. Reutilizar carpetas/identificadores para evitar duplicados. No usar una cuenta central ni una unidad compartida institucional para esta definición.

## Preparación realizada

- Recibido y validado JSON OAuth de tipo web. Incluye exactamente la URI acordada.
- URI: https://nedeqnvpkalrchswrapr.supabase.co/functions/v1/drive-oauth-callback
- Copia del JSON incorporada al archivo existente SITRA-Luz_Secretos/SITRA-Luz_Secretos.7z, fuera del repositorio. Cifrado y comprobación de integridad correctos. No se registra la contraseña aquí. Original conservado en Descargas.
- Secretos de Edge Functions en nedeqnvpkalrchswrapr: GOOGLE_DRIVE_CLIENT_ID, GOOGLE_DRIVE_CLIENT_SECRET y GOOGLE_DRIVE_REDIRECT_URI. Carga verificada comparando SHA-256 en memoria con las huellas remotas, sin publicar valores.
- Archivo temporal para carga eliminado. Ningún JSON privado ni secreto en Flutter o Git. .gitignore excluye client_secret*.json.

## Pendiente: integración todavía no operativa

No existe aún la función drive-oauth-callback desplegada, ni botón de conexión, ni tokens de acceso de usuarios ni subida PDF. Haber configurado secretos no significa que HU-027 esté implementada.

Implementar inicio OAuth autenticado, state aleatorio de un solo uso ligado a usuario/sesión y con expiración, callback público que valide state e identidad Google correspondiente al correo del perfil. No vincular por parámetros libres ni solo por login_hint. Guardar tokens por usuario cifrados en servidor, nunca en APK, URLs finales ni logs. Permitir desconexión y gestionar revocación/expiración y permisos mínimos.

Definir permisos Google solicitados y comportamiento de cuentas no coincidentes, cancelaciones y pruebas de consentimiento. Si Google está en modo de prueba, añadir correos autorizados en la consola. Programar creación/reutilización de carpetas, subida de PDF HU-026, resultado visible y recuperación de reintentos sin duplicados. No sustituir la autorización por una API key.
