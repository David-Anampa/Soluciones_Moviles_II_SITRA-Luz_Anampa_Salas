import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/utils/fecha_peru.dart';

/// Solo eventos auditados del pedido. Nunca reconstruye acciones no registradas.
class HistorialPedidoAbastecimiento extends StatefulWidget {
  final String pedidoId;
  final int revision;
  final Color color;
  const HistorialPedidoAbastecimiento({
    super.key,
    required this.pedidoId,
    required this.revision,
    required this.color,
  });
  @override
  State<HistorialPedidoAbastecimiento> createState() => _HistorialPedidoState();
}

class _HistorialPedidoState extends State<HistorialPedidoAbastecimiento> {
  List<Map<String, dynamic>>? _eventos;
  bool _cargando = true;
  String? _error;
  int _consulta = 0;
  @override
  void initState() {
    super.initState();
    _cargar();
  }

  @override
  void didUpdateWidget(covariant HistorialPedidoAbastecimiento oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pedidoId != widget.pedidoId ||
        oldWidget.revision != widget.revision) {
      if (oldWidget.pedidoId != widget.pedidoId) _eventos = null;
      _cargar();
    }
  }

  Future<void> _cargar() async {
    final revision = ++_consulta;
    setState(() {
      _cargando = true;
      _error = null;
    });
    try {
      final datos = await Supabase.instance.client.rpc(
        'historial_pedido_abastecimiento',
        params: {'p_pedido_id': widget.pedidoId},
      );
      if (!mounted || revision != _consulta) return;
      setState(() {
        _eventos = (datos as List)
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
        _cargando = false;
      });
    } catch (_) {
      if (mounted && revision == _consulta) {
        setState(() {
          _error = 'No se pudo consultar la trazabilidad. Reintentar';
          _cargando = false;
        });
      }
    }
  }

  String _fecha(Object? valor) {
    final fecha = FechaPeru.interpretar(valor);
    if (fecha == null) return 'Fecha no disponible';
    String dos(int n) => n.toString().padLeft(2, '0');
    return '${dos(fecha.day)}/${dos(fecha.month)}/${fecha.year} · ${dos(fecha.hour)}:${dos(fecha.minute)}';
  }

  String _titulo(String evento) => switch (evento) {
    'CREACION_PEDIDO' => 'Pedido registrado',
    'TOMA_PEDIDO' => 'Preparación iniciada',
    'CANCELACION_PEDIDO' => 'Pedido cancelado',
    'RECHAZO_PEDIDO' => 'Solicitud rechazada',
    'DESPACHO_PEDIDO' => 'Despacho confirmado',
    'RECEPCION_PEDIDO' => 'Recepción completada',
    'SALIDA_A_TRANSITO' => 'Salida de Almacén',
    'RECEPCION_LOTE_FARMACIA' => 'Lote recibido en Farmacia',
    'DEVOLUCION_EN_RECEPCION' => 'Unidades devueltas a Almacén',
    'SECCIONES_PEDIDO' => 'Productos organizados',
    'PEDIDO_EN_PREPARACION' => 'Preparación iniciada',
    'PEDIDO_LISTO' => 'Pedido listo',
    'PEDIDO_COMPLETADO' => 'Recepción completada',
    'PEDIDO_CANCELADO' => 'Pedido cancelado',
    'PEDIDO_RECHAZADO' => 'Solicitud rechazada',
    'DIFERENCIA_REPORTAR' => 'Diferencia reportada',
    'DIFERENCIA_RESOLVER' => 'Diferencia resuelta',
    'DIFERENCIA_RECHAZAR' => 'Reporte rechazado',
    'DIFERENCIA_CANCELAR' => 'Reporte cancelado',
    'DIFERENCIA_CONFIRMAR' => 'Corrección confirmada',
    'DIFERENCIA_DEVOLVER_PROPUESTA' => 'Propuesta devuelta para revisión',
    'CONCILIACION_LOTE' => 'Lote conciliado',
    _ => evento.toLowerCase().replaceAll('_', ' '),
  };
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (_cargando && _eventos == null)
        Padding(
          padding: const EdgeInsets.all(20),
          child: Center(child: CircularProgressIndicator(color: widget.color)),
        ),
      if (_error != null)
        TextButton.icon(
          onPressed: _cargando ? null : _cargar,
          icon: const Icon(Icons.sync_problem_rounded),
          label: Text(_error!),
          style: TextButton.styleFrom(foregroundColor: widget.color),
        ),
      if (!_cargando && _error == null && (_eventos?.isEmpty ?? true))
        const Text('Este pedido no tiene eventos de auditoría disponibles.'),
      for (final evento in _eventos ?? <Map<String, dynamic>>[]) ...[
        Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: widget.color.withValues(alpha: .05),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: widget.color.withValues(alpha: .16)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.history_rounded, color: widget.color, size: 22),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _titulo(evento['evento'] as String),
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: widget.color,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                '${evento['usuario']} · ${_fecha(evento['fecha'])}',
                style: const TextStyle(
                  fontSize: 12,
                  height: 1.4,
                  color: Color(0xFF626675),
                ),
              ),
              if ((evento['descripcion'] as String? ?? '').isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  evento['descripcion'] as String,
                  style: const TextStyle(fontSize: 14, height: 1.4),
                ),
              ],
              if ((evento['motivo'] as String? ?? '').isNotEmpty &&
                  evento['motivo'] != evento['descripcion']) ...[
                const SizedBox(height: 6),
                Text(
                  'Motivo: ${evento['motivo']}',
                  style: const TextStyle(fontSize: 13, height: 1.4),
                ),
              ],
              if (evento['producto'] != null) ...[
                const SizedBox(height: 6),
                Text(
                  '${evento['producto']}${evento['lote'] == null ? '' : ' · Lote ${evento['lote']}'}${evento['cantidad'] == null ? '' : ' · ${evento['cantidad']} unidades'}',
                  style: const TextStyle(fontSize: 12, height: 1.4),
                ),
              ],
            ],
          ),
        ),
      ],
    ],
  );
}
