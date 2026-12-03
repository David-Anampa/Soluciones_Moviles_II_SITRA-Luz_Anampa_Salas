import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/utils/fecha_peru.dart';
import '../../../../core/widgets/mensajes_app.dart';
import '../../../../core/widgets/nombre_producto_laboratorio.dart';

int enteroKardex(Object? valor) => (valor as num?)?.toInt() ?? 0;
String importeKardex(Object? valor) =>
    valor is num ? 'S/ ${valor.toStringAsFixed(2)}' : 'No registrado';
String fechaKardex(Object? valor, {bool hora = false}) {
  final fecha = DateTime.tryParse('$valor');
  if (fecha == null) return 'No registrada';
  final d = hora ? FechaPeru.calendario(fecha) : fecha;
  final dia =
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
  return hora
      ? '$dia · ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}'
      : dia;
}

class CodigoKardex extends StatelessWidget {
  final String? codigo;
  final Color color;
  const CodigoKardex({super.key, required this.codigo, required this.color});
  @override
  Widget build(BuildContext context) {
    if (codigo == null || codigo!.trim().isEmpty) {
      return const SizedBox.shrink();
    }
    return ActionChip(
      avatar: Icon(Icons.copy_outlined, size: 16, color: color),
      backgroundColor: color.withValues(alpha: .08),
      side: BorderSide(color: color.withValues(alpha: .2)),
      label: Text(codigo!, style: TextStyle(color: color, fontSize: 12)),
      tooltip: 'Copiar $codigo',
      onPressed: () async {
        await Clipboard.setData(ClipboardData(text: codigo!));
        if (context.mounted) MensajesApp.mostrar(context, 'Código copiado.');
      },
    );
  }
}

class CabeceraProductoKardex extends StatelessWidget {
  final Map<String, dynamic> producto;
  final Color color;
  final bool encuadrar;
  const CabeceraProductoKardex({
    super.key,
    required this.producto,
    required this.color,
    this.encuadrar = true,
  });
  @override
  Widget build(BuildContext context) => Container(
    padding: encuadrar ? const EdgeInsets.all(16) : EdgeInsets.zero,
    decoration: encuadrar
        ? BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: color.withValues(alpha: .15)),
          )
        : null,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        NombreProductoLaboratorio(
          nombre: producto['nombre_comercial']?.toString() ?? '',
          laboratorio: producto['laboratorio']?.toString(),
          color: color,
          separador: ' · ',
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            CodigoKardex(codigo: producto['gtin']?.toString(), color: color),
            CodigoKardex(codigo: producto['cod_art']?.toString(), color: color),
          ],
        ),
      ],
    ),
  );
}

class StockKardex extends StatelessWidget {
  final int almacen, farmacia, transito;
  final Color color;
  const StockKardex({
    super.key,
    required this.almacen,
    required this.farmacia,
    required this.transito,
    required this.color,
  });
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 12),
    decoration: BoxDecoration(
      color: color.withValues(alpha: .07),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final dato in [
          (Icons.warehouse_outlined, 'Almacén', almacen),
          (Icons.local_pharmacy_outlined, 'Farmacia', farmacia),
          (Icons.local_shipping_outlined, 'En tránsito', transito),
        ])
          Expanded(
            child: Column(
              children: [
                Icon(dato.$1, color: color, size: 20),
                const SizedBox(height: 5),
                Text(
                  '${dato.$3}',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w600,
                    color: color,
                  ),
                ),
                Text(
                  dato.$2,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: color),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}
