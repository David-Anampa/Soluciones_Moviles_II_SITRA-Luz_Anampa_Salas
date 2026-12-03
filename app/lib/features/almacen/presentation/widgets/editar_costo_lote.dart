import 'package:flutter/material.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/tema_pedidos.dart';
import '../../../../core/widgets/diseno_adaptable.dart';
import '../../../../core/widgets/menu_modulos.dart';
import '../../../fichas/data/repositories/fichas_repository.dart';
import '../../data/repositories/kardex_repository.dart';
import 'kardex_presentacion.dart';

/// Corrige el costo vigente del lote sin reescribir importes históricos.
class EditarCostoLote extends StatefulWidget {
  final String medicamentoId;
  final Map<String, dynamic> lote;
  const EditarCostoLote({
    super.key,
    required this.medicamentoId,
    required this.lote,
  });
  @override
  State<EditarCostoLote> createState() => _EditarCostoLoteState();
}

class _EditarCostoLoteState extends State<EditarCostoLote> {
  final _form = GlobalKey<FormState>();
  late final _costo = TextEditingController(
    text: widget.lote['precio_compra']?.toString() ?? '',
  );
  final _motivo = TextEditingController();
  bool _guardando = false;
  String? _error;
  static const _color = AppColors.almacenColor;
  @override
  void dispose() {
    _costo.dispose();
    _motivo.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (_guardando || !_form.currentState!.validate()) return;
    final nuevo = double.parse(_costo.text.trim().replaceAll(',', '.'));
    if (nuevo == (widget.lote['precio_compra'] as num?)?.toDouble()) {
      Navigator.of(context).pop(false);
      return;
    }
    setState(() {
      _guardando = true;
      _error = null;
    });
    try {
      await const KardexRepository().editar(
        widget.medicamentoId,
        {},
        lote: widget.lote['id'] as String,
        compra: nuevo,
        venta: (widget.lote['precio_venta'] as num?)?.toDouble(),
        anteriores: {
          'compra': widget.lote['precio_compra'],
          'venta': widget.lote['precio_venta'],
        },
        motivo: _motivo.text.trim(),
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _guardando = false;
          _error = FichasRepository.mensajeError(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Theme(
    data: TemaPedidos.aplicar(context, 'ALMACEN'),
    child: PopScope(
      canPop: !_guardando,
      child: AlertaAdaptable(
        title: const CabeceraMenu(
          titulo: 'Corregir costo del lote',
          icono: Icons.edit_outlined,
          color: _color,
        ),
        content: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Lote ${widget.lote['numero_lote']}',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              Text(
                'Costo actual: ${importeKardex(widget.lote['precio_compra'])}',
                style: const TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _costo,
                enabled: !_guardando,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Costo unitario (S/)',
                  prefixIcon: Icon(Icons.shopping_bag_outlined),
                ),
                validator: (v) {
                  final n = double.tryParse(
                    (v ?? '').trim().replaceAll(',', '.'),
                  );
                  return n == null || !n.isFinite || n < 0
                      ? 'Ingresa un costo válido.'
                      : null;
                },
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _motivo,
                enabled: !_guardando,
                minLines: 2,
                maxLines: null,
                maxLength: 1000,
                decoration: const InputDecoration(
                  labelText: 'Justificación',
                  prefixIcon: Icon(Icons.edit_note_rounded),
                ),
                validator: (v) => v == null || v.trim().isEmpty
                    ? 'Indica el motivo de la corrección.'
                    : null,
              ),
              const SizedBox(height: 8),
              const Text(
                'Se corrige únicamente el costo vigente de este lote. Los importes históricos y las cantidades se conservan; el cambio queda en auditoría.',
                style: TextStyle(fontSize: 12),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(
                    _error!,
                    style: const TextStyle(color: AppColors.error),
                  ),
                ),
            ],
          ),
        ),
        actions: [
          FilledButton.tonal(
            onPressed: _guardando
                ? null
                : () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton.icon(
            onPressed: _guardando ? null : _guardar,
            icon: const Icon(Icons.save_outlined),
            label: Text(_guardando ? 'Guardando…' : 'Confirmar corrección'),
          ),
        ],
      ),
    ),
  );
}
