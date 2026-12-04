# Actualización de inyectables — 04/12/2026

Aplicada en Supabase y verificada por lectura. Todos son MEDICAMENTO. Costos confirmados por unidad, sin división.

| Producto | Laboratorio | Código | Compra unitaria confirmada | Venta | Kairos |
| --- | --- | --- | --- | --- | --- |
| PARACETAMOL 10MG/1ML INY X 10 | FRESENIUS KABI | FARM-AMP0057 | 27.10 | 36.00 | 38.20 |
| CEFTRIAXONA 1GR IM/IV INY X 10 | DANY | FARM-AMP0173 | 10.90 | 15.00 | 15.40 |
| FENTANILO 0.5MG/10ML SOL INY X 10 | VITALIS | Pendiente | 37.60 | 50.00 | 53.00 |

Paracetamol: costo actualizado en el único lote L2025-P02. Ceftriaxona y Fentanilo no tienen lotes; sus costos quedan documentados aquí y en la auditoría para su futuro ingreso. No se crean lotes ni existencias ficticias; la estructura actual guarda compra por lote, no en medicamentos.

Fentanilo: código pendiente de confirmación; el usuario indicó FARM-AMP0173 tanto para Ceftriaxona como para Fentanilo. No inventar otro ni duplicarlo.

Adrenalina: retirada del catálogo activo porque existen referencias. Se conserva el registro y la auditoría. El SQL comprueba todas las claves foráneas antes de decidir entre eliminación física sin vínculos o desactivación con vínculos.

Se conservaron GTIN, otros metadatos, existencias e importes históricos de fichas. Operación auditada como actualización asistida sin suplantar usuario administrador.
