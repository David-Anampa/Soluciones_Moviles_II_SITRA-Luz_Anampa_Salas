# Plan de confirmaciones electrónicas internas

Estado: propuesta conservada por petición del usuario; NO implementar en esta entrega. Se prioriza Consultar existencias. No declarar los PDF actuales como firmados.

## Objetivo y límites

Identificar quién solicita, prepara/despacha y recibe fichas o abastecimientos, con consentimiento explícito y evidencia protegida. SHA-256 detecta cambios, pero no identifica por sí solo al firmante. El sello criptográfico del servidor acredita el registro de SITRA-Luz; no equivale a un certificado personal ni a una firma digital certificada IOFE. No se dibujan ni inventan firmas.

## Flujo propuesto

| Operación | Confirmación del responsable | Confirmación de contraparte |
| --- | --- | --- |
| Solicitud del área a Farmacia | Técnico acepta productos/cantidades solicitados | Farmacia registra preparación |
| Farmacia al área | Farmacia confirma preparación/listo para recojo | Personal autorizado del área confirma lo realmente recibido |
| Almacén a Farmacia, solicitado o directo | Almacén confirma despacho o disponibilidad según Entrega/Recojo | Farmacia confirma recepción |

Listo para recojo no se presenta como entrega física. Anulación/rechazo conserva responsable y motivo sin inventar recepción.

## Etapas pendientes

1. Acordar acciones exactas que requieren confirmación y mecanismo de reautenticación. Propuesta: contraseña nuevamente; el servidor verifica identidad, perfil activo, rol, pertenencia al área y estado del pedido. No registrar contraseñas en logs ni auditoría.
2. Modal del color del módulo con código, productos, cantidades, observaciones y aceptación explícita. Evaluar separación de actores de entrega/recepción y excepciones administrativas justificadas; Administración nunca firma como otro usuario.
3. Persistir versión inmutable de consentimiento: ID permanente, nombre/rol/área históricos, fecha del servidor, acción, cantidades y motivos. Operación y evidencia en la misma transacción, idempotencia para no duplicar movimientos/descuentos.
4. Canonizar el contenido, calcular SHA-256 y aplicar firma asimétrica del servidor con clave privada protegida y rotación/versionado. Evidencia con sello pendiente no se muestra como sellada. Guardar clave pública/verificador; una imagen o un hash visible no son la firma.
5. Vincular confirmaciones de emisor/receptor y anexarlas al PDF antes de congelarlo. Calcular SHA del PDF final aparte, sin intentar incluir dentro del propio PDF su hash final. QR lleva a verificación autorizada sin exponer datos clínicos; comprobar bytes/documento además de existencia de un código.
6. Verificación de permisos, doble pulsación/reintentos, rechazo de contenido modificado, diferencias de recepción, errores de sellado/exportación y correcciones como nueva evidencia. No firmar retroactivamente archivos históricos ni reescribir PDF archivados.

## Presentación del PDF

Dos bloques de confirmación electrónica: acción, nombre/rol/área, fecha/hora Perú, cantidades e identificador de constancia. Traza con referencias a las confirmaciones. No usar la etiqueta Firma digital certificada ni prometer que Adobe reconocerá certificados con esta alternativa.

## Referencias consultadas

- NIST FIPS 186-5: https://csrc.nist.gov/pubs/fips/186-5/final
- Orientación oficial peruana: https://www.gob.pe/firmadigital

Para una firma digital certificada, definir otra integración con certificado personal y proveedor/mecanismo IOFE, validación y conservación correspondientes. Ese alcance no está aprobado ni desarrollado.
