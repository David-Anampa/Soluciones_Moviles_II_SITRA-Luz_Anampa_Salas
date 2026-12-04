# Cargos y consumo — excepción inicial del 04/12/2026

El usuario autorizó recalcular los pedidos existentes una sola vez, al terminar de cargar precios. Aplicado mediante actualizacion_excepcional_cargos_existentes_2026_12_04.sql: Particular usa Venta; Seguro/Convenio usa Kairos con descuento de su financiamiento cuando el producto está cubierto. Actualiza precios aplicados y referencia Kairos, conservando cantidades, estado, stock y costos históricos de lotes. Los artículos sin precio necesario o sin financiamiento válido no se completan por suposición.

Auditoría por artículo con antes/después, motivo y ficha, más marcador de cierre que impide repetir esta excepción. No se instala ningún mecanismo para actualizar pedidos antiguos cuando cambie el catálogo. En adelante, cada nuevo pedido conserva el precio calculado al registrarse.

Verificación real: FCH-20261201-000007, recibida en noviembre de Perú, tiene 3 unidades a S/ 0.80 = S/ 2.40. La tarjeta Consumo y su consulta de detalle usan cargo aplicado, no costo de compra. Los filtros de período y área se conservan; diciembre no incluye el consumo de noviembre.

El costo histórico de esa entrega sigue en S/ 0.00 por datos antiguos. Esta excepción no corrige costos ni acredita margen real; esa conciliación queda pendiente. Flutter analyze --no-pub sin observaciones; no se ejecutaron pruebas funcionales de interfaz.
