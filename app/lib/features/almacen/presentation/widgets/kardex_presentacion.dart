import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/utils/fecha_peru.dart';
import '../../../../core/theme/paleta_alertas_stock.dart';
import '../../../../core/widgets/menu_modulos.dart';
import '../../../../core/widgets/mensajes_app.dart';

int enteroKardex(Object? valor) => (valor as num?)?.toInt() ?? 0;
String importeKardex(Object? valor) =>
    valor is num ? 'S/ ${valor.toStringAsFixed(2)}' : 'No registrado';
String fechaKardex(
  Object? valor, {
  bool hora = false,
  String separadorHora = ' · ',
}) {
  final fecha = DateTime.tryParse('$valor');
  if (fecha == null) return 'No registrada';
  final d = hora ? FechaPeru.calendario(fecha) : fecha;
  final dia =
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
  return hora
      ? '$dia$separadorHora${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}'
      : dia;
}

class CodigoKardex extends StatelessWidget {
  final String? codigo, etiqueta;
  final Color color;
  final IconData icono;
  final bool compacto;
  final bool destacado;
  const CodigoKardex({
    super.key,
    required this.codigo,
    required this.color,
    this.etiqueta,
    this.compacto = false,
    this.destacado = false,
    this.icono = Icons.confirmation_number_outlined,
  });
  @override
  Widget build(BuildContext context) {
    if (codigo == null || codigo!.trim().isEmpty) {
      return const SizedBox.shrink();
    }
    return ActionChip(
      avatar: Icon(icono, size: 17, color: destacado ? Colors.white : color),
      backgroundColor: destacado ? color : color.withValues(alpha: .07),
      side: BorderSide(color: color.withValues(alpha: .18)),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      label: Text(
        etiqueta ?? codigo!,
        maxLines: compacto ? 1 : null,
        overflow: compacto ? TextOverflow.ellipsis : null,
        style: TextStyle(
          color: destacado ? Colors.white : color,
          fontSize: destacado ? 14 : 12,
          fontWeight: destacado ? FontWeight.w700 : FontWeight.w400,
        ),
      ),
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
  String _valor(String campo) {
    final texto = producto[campo]?.toString().trim() ?? '';
    return texto.isEmpty ? 'No registrado' : texto;
  }

  Widget _laboratorio() => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: color.withValues(alpha: .25)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.science_outlined, size: 16, color: Colors.white),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            _valor('laboratorio'),
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
        ),
      ],
    ),
  );
  @override
  Widget build(BuildContext context) => Container(
    clipBehavior: encuadrar ? Clip.antiAlias : Clip.none,
    decoration: encuadrar
        ? BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: color.withValues(alpha: .25), width: 1.5),
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: .06),
                blurRadius: 14,
                offset: const Offset(0, 4),
              ),
            ],
          )
        : null,
    child: Stack(
      children: [
        if (encuadrar)
          Positioned(
            bottom: -12,
            right: -22,
            child: ExcludeSemantics(
              child: IgnorePointer(
                child: Icon(
                  Icons.medication_rounded,
                  size: 176,
                  color: color.withValues(alpha: .045),
                ),
              ),
            ),
          ),
        Padding(
          padding: encuadrar ? const EdgeInsets.all(16) : EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (encuadrar) ...[
                Text(
                  _valor('nombre_comercial'),
                  style: const TextStyle(
                    fontSize: 14,
                    height: 1.45,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF30343F),
                  ),
                ),
                const SizedBox(height: 10),
                Align(alignment: Alignment.centerLeft, child: _laboratorio()),
                const SizedBox(height: 12),
                Divider(height: 1, color: color.withValues(alpha: .12)),
                const SizedBox(height: 6),
              ] else
                LayoutBuilder(
                  builder: (context, limites) => Text.rich(
                    TextSpan(
                      text: '${_valor('nombre_comercial')} | ',
                      children: [
                        WidgetSpan(
                          alignment: PlaceholderAlignment.middle,
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: limites.maxWidth,
                            ),
                            child: _laboratorio(),
                          ),
                        ),
                      ],
                    ),
                    style: const TextStyle(
                      fontSize: 14,
                      height: 1.4,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF30343F),
                    ),
                  ),
                ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Flexible(
                    flex: 6,
                    child: CodigoKardex(
                      codigo: producto['gtin']?.toString(),
                      etiqueta: 'GTIN: ${_valor('gtin')}',
                      compacto: true,
                      color: color,
                      icono: Icons.barcode_reader,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    flex: 5,
                    child: CodigoKardex(
                      codigo:
                          producto['registro_sanitario']
                                  ?.toString()
                                  .trim()
                                  .isNotEmpty ==
                              true
                          ? producto['registro_sanitario'].toString()
                          : 'No registrado',
                      etiqueta:
                          'R.S.: ${_valor('registro_sanitario').replaceFirst(RegExp(r'^R\.?\s*S\.?\s*[:\-]?\s*', caseSensitive: false), '')}',
                      compacto: true,
                      color: color,
                      icono: Icons.verified_outlined,
                    ),
                  ),
                ],
              ),
              if (producto['cod_art']?.toString().trim().isNotEmpty ==
                  true) ...[
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.centerLeft,
                  child: CodigoKardex(
                    codigo: producto['cod_art'].toString(),
                    color: color,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    ),
  );
}

/// Tres celdas del mismo ancho/alto con separación uniforme; sin repetir etiquetas.
class StockKardex extends StatelessWidget {
  final int almacen, farmacia, transito;
  final int? lotes;
  final bool compacto;
  final Color color;
  const StockKardex({
    super.key,
    required this.almacen,
    required this.farmacia,
    required this.transito,
    this.lotes,
    this.compacto = false,
    required this.color,
  });
  @override
  Widget build(BuildContext context) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final dato in [
          (Icons.warehouse_outlined, 'Almacén', almacen),
          (Icons.local_pharmacy_outlined, 'Farmacia', farmacia),
          (Icons.local_shipping_outlined, 'En tránsito', transito),
          if (lotes != null) (Icons.inventory_2_outlined, 'Lotes', lotes!),
        ].indexed) ...[
          if (dato.$1 > 0) const SizedBox(width: 8),
          Expanded(
            child: Container(
              padding: EdgeInsets.symmetric(
                horizontal: 4,
                vertical: compacto ? 7 : 10,
              ),
              decoration: BoxDecoration(
                color: color.withValues(alpha: .07),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: color.withValues(alpha: .16)),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(dato.$2.$1, size: compacto ? 17 : 21, color: color),
                  const SizedBox(height: 6),
                  Text(
                    '${dato.$2.$3}',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: compacto ? 16 : 20,
                      fontWeight: FontWeight.w600,
                      color: color,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    dato.$2.$2,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: compacto ? 10 : 11,
                      color: color,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    ),
  );
}

class FiltrosKardex extends StatelessWidget {
  final List<(String, String, IconData)> opciones;
  final String valor;
  final ValueChanged<String> onChanged;
  final Color color;
  const FiltrosKardex({
    super.key,
    required this.opciones,
    required this.valor,
    required this.onChanged,
    required this.color,
  });
  Color _acento(String clave) => clave == 'FEFO'
      ? PaletaAlertasStock.fefo
      : clave == 'FRIO'
      ? PaletaAlertasStock.frio
      : color;
  Color _fondo(String clave) => clave == 'FEFO'
      ? PaletaAlertasStock.fefoFondo
      : clave == 'FRIO'
      ? PaletaAlertasStock.frioFondo
      : color.withValues(alpha: .07);
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, limites) {
      final botones = [
        for (final o in opciones)
          Semantics(
            selected: valor == o.$1,
            child: FilledButton(
              onPressed: () => onChanged(o.$1),
              style: FilledButton.styleFrom(
                backgroundColor: valor == o.$1 ? _acento(o.$1) : _fondo(o.$1),
                foregroundColor: valor == o.$1 ? Colors.white : _acento(o.$1),
                side: BorderSide(
                  color: _acento(
                    o.$1,
                  ).withValues(alpha: valor == o.$1 ? 1 : .2),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 4,
                  vertical: 10,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(o.$3, size: 21),
                  const SizedBox(height: 6),
                  Text(
                    o.$2,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
      ];
      if (limites.maxWidth / opciones.length < 52 ||
          MediaQuery.textScalerOf(context).scale(14) > 19) {
        return CuadriculaPanel(esResumen: true, children: botones);
      }
      return IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final b in botones.indexed) ...[
              if (b.$1 > 0) const SizedBox(width: 6),
              Expanded(child: b.$2),
            ],
          ],
        ),
      );
    },
  );
}
