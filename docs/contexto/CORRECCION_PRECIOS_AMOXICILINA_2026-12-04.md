# Corrección de datos — 04/12/2026

Aplicada en Supabase y comprobada mediante consulta de lectura.

- AMOXICILINA 500MG TAB X 100: laboratorio FARMINDUSTRIA, código FARM-MGE0087, categoría MEDICAMENTO.
- Costo de caja S/ 163.62 entre 100 tabletas = S/ 1.6362. El precio de compra unitario del lote L2026-A15 se guarda como S/ 1.64 porque el campo admite dos decimales. El cálculo exacto y el costo de caja constan en auditoría.
- Precio de venta unitario S/ 0.80 y Kairos S/ 1.10.
- Se conservan los demás datos del producto y las cantidades del inventario. La transacción comprueba que el stock de ambos productos no cambie.
- Insulina NPH Humana 100 UI/ml se retira del catálogo activo. No se elimina físicamente: conserva lote, stock y referencias de fichas para trazabilidad.
- Las modificaciones quedan auditadas como actualización asistida, sin atribuir una sesión de administrador inexistente.
- No se recalculan cargos ni costos históricos de fichas. Esta corrección no acredita por sí sola la valorización histórica del dashboard.

SQL aplicado: `docs/supabase/actualizacion_amoxicilina_y_retiro_insulina_2026_12_04.sql`.
