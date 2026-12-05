# Cambio administrativo de correo y acceso a Drive — 04/12/2026

## Regla implementada

Administración puede editar el correo desde Gestionar usuarios > Editar. Confirmación con correo anterior/nuevo y explicación de sincronización. Se conservan UUID, contraseña, roles, historial y referencias. Nombre de usuario sigue editable mediante la RPC existente.

El perfil general se guarda con el mecanismo anterior. El correo usa una operación independiente recuperable porque Auth, SQL y Drive no comparten transacción. No prometer que un fallo revierte todo: la vista distingue datos de perfil ya guardados, correo confirmado y permisos pendientes.

Endpoint cambiar-correo-usuario desplegado: JWT validado con getUser, perfil activo y rol ADMINISTRADOR. Jefatura no puede cambiar correos. Prevalidación de formato, correo utilizado y versión anterior; una operación pendiente por usuario, bloqueo temporal, recuperación por ID, auditoría de solicitud/antes-después/resultados. La API administrativa oficial de Auth cambia el correo sin el flujo de confirmación a ambos buzones; no se escribe directamente en auth.users. SQL comprueba la dirección real de Auth antes de sincronizar profiles.email.

Orden: registrar intención; cambiar/confirmar Auth; actualizar perfil y auditar; comprobar/sincronizar Drive. Si Google no responde, el correo nuevo ya sirve para acceso y la sincronización queda pendiente. No retirar el permiso antiguo hasta conceder y confirmar el nuevo. Conservar ese acceso anterior durante las fallas previas a la retirada. Si una retirada ya ocurrió pero se perdió su respuesta, reintentar consultando los permisos reales, sin afirmar rollback.

Si nunca hubo conexión central, no hay carpeta que sincronizar. Si hay conexión y el correo anterior no tenía permiso, no conceder acceso nuevo. Cuando sí tenía permiso, conservar el nivel del permiso anterior; no rebajar un permiso superior que el destinatario nuevo ya tuviera. No crear enlaces públicos ni enviar correos de compartición. Usar exclusión compartida con la gestión de Jefatura para no modificar permisos simultáneamente.

Excepción propietario: el correo central sitraluzap@gmail.com sigue siendo dueño de la carpeta. Si se cambia el correo de un perfil SITRA que usaba esa dirección, otorgar lectura al nuevo correo y mantener la propiedad de Google intacta, con advertencia visible. Cambiar perfiles no transfiere propiedad ni cambia la credencial central.

## Pendientes y reintento visibles

La operación persiste en cambios_correo_usuario (RLS, sin lectura directa de clientes). Estado visible solo al Administrador. Reabrir Editar recupera el pendiente y muestra Reintentar sincronización. No permitir otro correo hasta resolverlo. Si Auth aún no cambió, se puede cancelar con confirmación; el servidor comprueba que el correo anterior siga vigente y que no haya ejecución en curso. No se permite cancelar fingiendo reversión cuando Auth ya cambió.

Listado de usuarios se relee al regresar del formulario, conservando sus filtros, incluso si hubo un guardado parcial y se salió sin terminar Drive.

## Validación

- flutter analyze --no-pub: sin observaciones.
- deno check de cambiar-correo-usuario: aprobado.
- SQL de lectura: cola privada, funciones de servidor inaccesibles a anon/authenticated, estado/cancelación no disponibles para anon.
- Endpoint sin sesión: HTTP 403.
- No se alteraron correos reales ni se crearon cuentas de prueba.
- Pendiente validación manual por el usuario: correo nuevo/duplicado, acceso posterior, usuario sin Drive, traslado lector a correo nuevo, retirada del anterior, error/reintento y conservar UUID/historial. Para probar Google, autorizar primero la cuenta central y compartir acceso al correo anterior.

Migración migracion_cambio_correo_admin_2026_12_04.sql aplicada, incluida en setup. La conexión central y la automatización PDF siguen siendo ámbitos separados: esto no completa HU-026/027.


## Corrección de correo pendiente — 04/12/2026

Se elimina el bloqueo que impedía corregir un error tipográfico después de cambiar Auth cuando Google rechazaba el acceso. En Editar usuario el campo permanece editable aunque haya cambio pendiente: modificarlo y Guardar cambios presenta confirmación y corrige la misma operación, conservando su ID, correo original y destinos descartados. Reintentar sincronización también detecta texto editado y lleva al guardado con confirmación; nunca ignora la corrección escrita.

El servidor valida Administración activa, formato, duplicados, estado pendiente y ausencia de ejecución concurrente. Relee la operación bajo lease antes de modificar Auth. Conserva su UUID y datos clínicos. La RPC de estado devuelve el correo actual de Auth, sin confundirlo con el nuevo destino todavía no aplicado. Permite incluso volver al original sin borrar el historial.

Después de confirmar el acceso correcto en Google retira el acceso original y los destinos descartados, con auditoría por cada retirada. Protege al propietario central y no retira un destino descartado que pertenezca ahora a otro usuario activo. Si una retirada falla queda pendiente para reintentar. La compartición automática de jefaturas omite usuarios con cambio pendiente, para no conceder en paralelo un correo todavía equivocado.

Migración migracion_corregir_correo_pendiente_2026_12_04.sql aplicada y funciones desplegadas. No se modificó ningún correo real para probar. La corrección incluye formulario Flutter: requiere actualizar el APK, a diferencia del ajuste anterior de compartición automática que era solo de servidor. Validación funcional manual pendiente: error de correo con Drive pendiente, corregir, confirmar, reabrir y verificar acceso nuevo/retirada anterior, duplicado rechazado y reintento si Google falla.
