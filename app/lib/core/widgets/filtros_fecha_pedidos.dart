import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import '../utils/fecha_peru.dart';
import 'menu_modulos.dart';

/// Fechas civiles compartidas: elegir o quitar aplica el filtro inmediatamente.
class FiltrosFechaPedidos extends StatelessWidget {
  final DateTime? inicio, fin;
  final Color color;
  final bool habilitado;
  final ValueChanged<DateTime?> onInicio, onFin;
  final VoidCallback onLimpiar;

  const FiltrosFechaPedidos({
    super.key,
    required this.inicio,
    required this.fin,
    required this.color,
    required this.onInicio,
    required this.onFin,
    required this.onLimpiar,
    this.habilitado = true,
  });

  String _fecha(DateTime? fecha) => fecha == null
      ? 'Seleccionar'
      : '${fecha.day.toString().padLeft(2, '0')}/${fecha.month.toString().padLeft(2, '0')}/${fecha.year}';

  Future<void> _seleccionar(BuildContext context, bool esInicio) async {
    final primera = esInicio
        ? DateTime(1900)
        : DateUtils.dateOnly(inicio ?? DateTime(1900));
    final ultima = esInicio
        ? DateUtils.dateOnly(fin ?? DateTime(2100, 12, 31))
        : DateTime(2100, 12, 31);
    final actual =
        (esInicio ? inicio : fin) ?? FechaPeru.calendario(DateTime.now());
    final inicial = actual.isBefore(primera)
        ? primera
        : actual.isAfter(ultima)
        ? ultima
        : DateUtils.dateOnly(actual);
    final base = Theme.of(context);
    final fecha = await showDatePicker(
      context: context,
      initialDate: inicial,
      firstDate: primera,
      lastDate: ultima,
      helpText: esInicio
          ? 'Fecha de inicio del pedido'
          : 'Fecha de fin del pedido',
      cancelText: 'Cancelar',
      confirmText: 'Seleccionar',
      builder: (ctx, child) => Localizations.override(
        context: ctx,
        locale: const Locale('es'),
        delegates: GlobalMaterialLocalizations.delegates,
        child: Theme(
          data: base.copyWith(
            textButtonTheme: TextButtonThemeData(
              style: TextButton.styleFrom(foregroundColor: color),
            ),
            colorScheme: base.colorScheme.copyWith(
              primary: color,
              onPrimary: Colors.white,
              surfaceTint: Colors.transparent,
            ),
          ),
          child: child!,
        ),
      ),
    );
    if (fecha != null && context.mounted) (esInicio ? onInicio : onFin)(fecha);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      CuadriculaPanel(
        esResumen: true,
        children: [_campo(context, true), _campo(context, false)],
      ),
      const SizedBox(height: 12),
      OutlinedButton.icon(
        onPressed: habilitado ? onLimpiar : null,
        icon: const Icon(Icons.filter_alt_off_rounded),
        label: const Text('Limpiar filtros'),
        style: OutlinedButton.styleFrom(
          foregroundColor: color,
          backgroundColor: color.withValues(alpha: .08),
          side: BorderSide(color: color.withValues(alpha: .30)),
          minimumSize: const Size(48, 48),
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    ],
  );

  Widget _campo(BuildContext context, bool esInicio) {
    final fecha = esInicio ? inicio : fin;
    final etiqueta = esInicio ? 'Fecha de inicio' : 'Fecha de fin';
    final tinta = habilitado ? color : const Color(0xFF94A3B8);
    return Semantics(
      button: true,
      label: '$etiqueta: ${_fecha(fecha)}',
      child: Material(
        color: tinta.withValues(alpha: .07),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: tinta.withValues(alpha: .22)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: ValueKey(esInicio ? 'filtro-fecha-inicio' : 'filtro-fecha-fin'),
          onTap: habilitado ? () => _seleccionar(context, esInicio) : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.calendar_month_outlined, size: 18, color: tinta),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        etiqueta,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: tinta,
                        ),
                      ),
                    ),
                    if (fecha != null)
                      IconButton(
                        tooltip: 'Quitar ${etiqueta.toLowerCase()}',
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                          minWidth: 28,
                          minHeight: 40,
                        ),
                        onPressed: habilitado
                            ? () => (esInicio ? onInicio : onFin)(null)
                            : null,
                        icon: Icon(Icons.close_rounded, size: 18, color: tinta),
                      )
                    else
                      const SizedBox(height: 40),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  _fecha(fecha),
                  style: const TextStyle(
                    fontSize: 14,
                    color: Color(0xFF334155),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
