import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/tema_pedidos.dart';
import '../../../../core/widgets/diseno_adaptable.dart';
import '../../../../core/widgets/menu_modulos.dart';
import '../../../../core/widgets/mensajes_app.dart';
import '../../../../core/widgets/selector_catalogo.dart';
import '../../../fichas/data/repositories/fichas_repository.dart';
import '../../data/models/medicamento_model.dart';
import '../../data/repositories/kardex_repository.dart';
import '../../data/repositories/laboratorios_repository.dart';
import '../../domain/entities/medicamento_entity.dart';
import '../viewmodels/almacen_viewmodel.dart';
import '../widgets/kardex_presentacion.dart';

class EditarMedicamentoView extends StatefulWidget {
  final MedicamentoEntity medicamento;
  const EditarMedicamentoView({super.key, required this.medicamento});
  @override
  State<EditarMedicamentoView> createState() => _EditarMedicamentoState();
}

class _EditarMedicamentoState extends State<EditarMedicamentoView> {
  final _form = GlobalKey<FormState>();
  final _repo = const KardexRepository();
  final _gtin = TextEditingController(),
      _nombre = TextEditingController(),
      _principio = TextEditingController();
  final _codigo = TextEditingController(),
      _rs = TextEditingController(),
      _kairos = TextEditingController();
  final _unidad = TextEditingController(), _cantidad = TextEditingController();
  final _min = TextEditingController(), _max = TextEditingController();
  final _compra = TextEditingController(),
      _venta = TextEditingController(),
      _motivo = TextEditingController();
  List<String> _laboratorios = [];
  List<Map<String, dynamic>> _lotes = [];
  Map<String, dynamic>? _lote;
  String? _laboratorio, _errorLotes;
  late String _presentacion;
  bool _frio = false, _activo = true, _guardando = false, _cargando = true;
  static const _color = AppColors.almacenColor;
  final _formas = [
    'Tableta',
    'Cápsula',
    'Ampolla',
    'Frasco Ampolla',
    'Frasco / Solución',
    'Jarabe',
    'Ungüento',
    'Inhalador',
    'Solución Inyectable',
    'Suspensión Oral',
  ];
  double? _numero(String texto) =>
      double.tryParse(texto.trim().replaceAll(',', '.'));
  bool get _cambioPrecio =>
      _lote != null &&
      (_numero(_compra.text) != (_lote!['precio_compra'] as num?)?.toDouble() ||
          _numero(_venta.text) != (_lote!['precio_venta'] as num?)?.toDouble());
  @override
  void initState() {
    super.initState();
    final m = widget.medicamento;
    _gtin.text = m.gtin;
    _nombre.text = m.nombreComercial;
    _principio.text = m.principioActivo;
    _codigo.text = m.codArt ?? '';
    _rs.text = m.registroSanitario ?? '';
    _kairos.text = m.precioKairos?.toString() ?? '';
    _unidad.text = m.unidadPresentacion;
    _cantidad.text = '${m.cantidadPorPresentacion}';
    _min.text = '${m.temperaturaMin}';
    _max.text = '${m.temperaturaMax}';
    _frio = m.requiereCadenaFrio;
    _activo = m.activo;
    _laboratorio = m.laboratorio;
    _presentacion = m.presentacion;
    if (!_formas.contains(_presentacion)) _formas.add(_presentacion);
    _cargar();
  }

  @override
  void dispose() {
    for (final c in [
      _gtin,
      _nombre,
      _principio,
      _codigo,
      _rs,
      _kairos,
      _unidad,
      _cantidad,
      _min,
      _max,
      _compra,
      _venta,
      _motivo,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _cargar() async {
    setState(() => _cargando = true);
    try {
      final datos = await _repo.producto(widget.medicamento.id);
      if (!mounted) return;
      setState(() {
        _lotes = (datos['lotes'] as List)
            .map((l) => Map<String, dynamic>.from(l as Map))
            .toList();
        _errorLotes = null;
        _cargando = false;
        final anterior = _lote?['id'];
        if (anterior != null && _lotes.any((l) => l['id'] == anterior)) {
          _elegirLote(_lotes.firstWhere((l) => l['id'] == anterior));
        } else if (_lotes.length == 1) {
          _elegirLote(_lotes.first);
        }
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _cargando = false;
          _errorLotes = FichasRepository.mensajeError(e);
        });
      }
    }
    try {
      final labs = await LaboratoriosRepository().listar();
      if (mounted) {
        setState(
          () => _laboratorios = {
            ...labs.map((l) => l.nombre),
            if (_laboratorio != null) _laboratorio!,
          }.toList()..sort(),
        );
      }
    } catch (_) {
      if (mounted && _laboratorio != null) {
        setState(() => _laboratorios = [_laboratorio!]);
      }
    }
  }

  void _elegirLote(Map<String, dynamic>? lote) {
    _lote = lote;
    _compra.text = lote?['precio_compra']?.toString() ?? '';
    _venta.text = lote?['precio_venta']?.toString() ?? '';
    _motivo.clear();
  }

  String? _precioValido(String? v) {
    if (v == null || v.trim().isEmpty) return null;
    final n = _numero(v);
    return n == null || !n.isFinite || n < 0
        ? 'Ingresa un precio válido.'
        : null;
  }

  Future<void> _guardar() async {
    if (_guardando || !_form.currentState!.validate()) return;
    setState(() => _guardando = true);
    try {
      final m = widget.medicamento;
      final actualizado = MedicamentoModel(
        id: m.id,
        gtin: _gtin.text.trim(),
        nombreComercial: _nombre.text.trim(),
        principioActivo: _principio.text.trim(),
        presentacion: _presentacion,
        laboratorio: _laboratorio,
        codArt: _codigo.text.trim(),
        precioKairos: _numero(_kairos.text),
        registroSanitario: _rs.text.trim(),
        unidadPresentacion: _unidad.text.trim(),
        cantidadPorPresentacion: int.parse(_cantidad.text.trim()),
        requiereCadenaFrio: _frio,
        temperaturaMin: _numero(_min.text) ?? 2,
        temperaturaMax: _numero(_max.text) ?? 8,
        categoria: m.categoria,
        activo: _activo,
      );
      await _repo.editar(
        m.id,
        {
          ...actualizado.toMap(),
          'laboratorio': _laboratorio,
          'cod_art': _codigo.text.trim().isEmpty ? null : _codigo.text.trim(),
          'registro_sanitario': _rs.text.trim().isEmpty
              ? null
              : _rs.text.trim(),
          'precio_kairos': _numero(_kairos.text),
        },
        lote: _lote?['id'] as String?,
        compra: _lote == null ? null : _numero(_compra.text),
        venta: _lote == null ? null : _numero(_venta.text),
        anteriores: _lote == null
            ? null
            : {
                'compra': _lote!['precio_compra'],
                'venta': _lote!['precio_venta'],
              },
        motivo: _motivo.text.trim(),
      );
      if (!mounted) return;
      // La escritura ya fue confirmada: una recarga posterior no cambia su resultado.
      context.read<AlmacenViewModel>().cargarInventario(conservarPeriodo: true);
      MensajesApp.mostrar(context, 'Cambios guardados.');
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() => _guardando = false);
        MensajesApp.mostrar(
          context,
          FichasRepository.mensajeError(e),
          tipo: TipoMensaje.error,
        );
      }
    }
  }

  Widget _campo(
    TextEditingController controlador,
    String titulo,
    IconData icono, {
    bool obligatorio = false,
    bool numero = false,
    int? minLines,
    int? maxLines = 1,
    String? Function(String?)? validar,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextFormField(
      controller: controlador,
      enabled: !_guardando,
      minLines: minLines,
      maxLines: maxLines,
      keyboardType: numero
          ? const TextInputType.numberWithOptions(decimal: true)
          : TextInputType.text,
      decoration: InputDecoration(labelText: titulo, prefixIcon: Icon(icono)),
      validator:
          validar ??
          (v) => obligatorio && (v == null || v.trim().isEmpty)
              ? 'Completa este campo.'
              : null,
    ),
  );
  @override
  Widget build(BuildContext context) => Theme(
    data: TemaPedidos.aplicar(context, 'ALMACEN'),
    child: Builder(
      builder: (context) => PopScope(
        canPop: !_guardando,
        child: Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(
            backgroundColor: _color,
            foregroundColor: Colors.white,
            title: const Text(
              'Editar medicamento',
              style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          bottomNavigationBar: SafeArea(
            top: false,
            child: Container(
              color: Colors.white,
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Expanded(
                    child: FilledButton.tonal(
                      onPressed: _guardando
                          ? null
                          : () => Navigator.of(context).pop(),
                      child: const Text('Cancelar'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _guardando ? null : _guardar,
                      icon: const Icon(Icons.save_outlined),
                      label: Text(_guardando ? 'Guardando…' : 'Guardar'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          body: SafeArea(
            child: ContenidoAdaptable(
              padding: EdgeInsets.zero,
              child: Form(
                key: _form,
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    SeccionMenu(
                      titulo: 'Datos del medicamento',
                      icono: Icons.medication_outlined,
                      color: _color,
                      children: [
                        _campo(
                          _nombre,
                          'Nombre completo',
                          Icons.medication_outlined,
                          obligatorio: true,
                          minLines: 1,
                          maxLines: null,
                        ),
                        _campo(
                          _principio,
                          'Principio activo',
                          Icons.science_outlined,
                          obligatorio: true,
                          minLines: 1,
                          maxLines: null,
                        ),
                        SelectorCatalogo(
                          value: _laboratorio,
                          decoration: const InputDecoration(
                            labelText: 'Laboratorio',
                            prefixIcon: Icon(Icons.science_outlined),
                          ),
                          items: [
                            const DropdownMenuItem<String>(
                              value: null,
                              child: Text('Sin laboratorio'),
                            ),
                            for (final l in {
                              ..._laboratorios,
                              if (_laboratorio != null) _laboratorio!,
                            })
                              DropdownMenuItem(value: l, child: Text(l)),
                          ],
                          onChanged: _guardando
                              ? null
                              : (v) => setState(() => _laboratorio = v),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    SeccionMenu(
                      titulo: 'Identificación',
                      icono: Icons.barcode_reader,
                      color: _color,
                      children: [
                        _campo(
                          _gtin,
                          'GTIN',
                          Icons.barcode_reader,
                          obligatorio: true,
                          numero: true,
                          validar: (v) => v == null || v.trim().length < 8
                              ? 'Ingresa un GTIN de al menos 8 caracteres.'
                              : null,
                        ),
                        _campo(
                          _rs,
                          'Registro sanitario',
                          Icons.verified_outlined,
                        ),
                        _campo(
                          _codigo,
                          'Código interno',
                          Icons.confirmation_number_outlined,
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    SeccionMenu(
                      titulo: 'Presentación y conservación',
                      icono: Icons.inventory_2_outlined,
                      color: _color,
                      children: [
                        SelectorCatalogo(
                          value: _presentacion,
                          decoration: const InputDecoration(
                            labelText: 'Presentación',
                            prefixIcon: Icon(Icons.medication_outlined),
                          ),
                          items: [
                            for (final p in _formas)
                              DropdownMenuItem(value: p, child: Text(p)),
                          ],
                          onChanged: _guardando
                              ? null
                              : (v) => setState(
                                  () => _presentacion = v ?? _presentacion,
                                ),
                        ),
                        const SizedBox(height: 12),
                        _campo(
                          _unidad,
                          'Unidad de presentación',
                          Icons.straighten_rounded,
                          obligatorio: true,
                        ),
                        _campo(
                          _cantidad,
                          'Unidades por presentación',
                          Icons.numbers_rounded,
                          numero: true,
                          validar: (v) =>
                              (int.tryParse(v?.trim() ?? '') ?? 0) <= 0
                              ? 'Ingresa una cantidad entera mayor que cero.'
                              : null,
                        ),
                        _campo(
                          _kairos,
                          'Precio de referencia Kairos',
                          Icons.price_check_rounded,
                          numero: true,
                          validar: _precioValido,
                        ),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text(
                            'Cadena de frío',
                            style: TextStyle(fontSize: 14),
                          ),
                          secondary: const Icon(Icons.ac_unit_rounded),
                          value: _frio,
                          onChanged: _guardando
                              ? null
                              : (v) => setState(() => _frio = v),
                        ),
                        if (_frio) ...[
                          _campo(
                            _min,
                            'Temperatura mínima (°C)',
                            Icons.thermostat_outlined,
                            numero: true,
                            validar: (v) => _numero(v ?? '') == null
                                ? 'Ingresa una temperatura válida.'
                                : null,
                          ),
                          _campo(
                            _max,
                            'Temperatura máxima (°C)',
                            Icons.thermostat_outlined,
                            numero: true,
                            validar: (v) {
                              final n = _numero(v ?? '');
                              return n == null || n <= (_numero(_min.text) ?? 0)
                                  ? 'Debe ser mayor que la mínima.'
                                  : null;
                            },
                          ),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final p in [(2, 8), (15, 25)])
                                FilledButton.tonal(
                                  onPressed: _guardando
                                      ? null
                                      : () => setState(() {
                                          _min.text = '${p.$1}';
                                          _max.text = '${p.$2}';
                                        }),
                                  child: Text('${p.$1} a ${p.$2} °C'),
                                ),
                            ],
                          ),
                        ],
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text(
                            'Medicamento habilitado',
                            style: TextStyle(fontSize: 14),
                          ),
                          value: _activo,
                          onChanged: _guardando
                              ? null
                              : (v) => setState(() => _activo = v),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    SeccionMenu(
                      titulo: 'Precios por lote',
                      icono: Icons.sell_outlined,
                      color: _color,
                      accion: IconButton(
                        tooltip: 'Actualizar precios de lotes',
                        onPressed: _cargando || _guardando ? null : _cargar,
                        icon: const Icon(Icons.refresh_rounded),
                        color: Colors.white,
                      ),
                      children: [
                        if (_cargando)
                          const Center(
                            child: Padding(
                              padding: EdgeInsets.all(16),
                              child: CircularProgressIndicator(),
                            ),
                          )
                        else if (_errorLotes != null) ...[
                          Text(_errorLotes!),
                          FilledButton.tonalIcon(
                            onPressed: _cargar,
                            icon: const Icon(Icons.refresh_rounded),
                            label: const Text('Actualizar lotes'),
                          ),
                        ] else if (_lotes.isEmpty)
                          const Text(
                            'Este medicamento aún no tiene lotes registrados.',
                          )
                        else ...[
                          SelectorCatalogo(
                            value: _lote?['id'] as String?,
                            decoration: const InputDecoration(
                              labelText: 'Lote a modificar',
                              prefixIcon: Icon(Icons.inventory_2_outlined),
                            ),
                            items: [
                              const DropdownMenuItem<String>(
                                value: null,
                                child: Text('Seleccionar lote'),
                              ),
                              for (final l in _lotes)
                                DropdownMenuItem(
                                  value: l['id'] as String,
                                  child: Text(
                                    '${l['numero_lote']} · ${fechaKardex(l['fecha_vencimiento'])}',
                                  ),
                                ),
                            ],
                            onChanged: _guardando
                                ? null
                                : (v) => setState(
                                    () => _elegirLote(
                                      v == null
                                          ? null
                                          : _lotes.firstWhere(
                                              (l) => l['id'] == v,
                                            ),
                                    ),
                                  ),
                          ),
                          const SizedBox(height: 10),
                          const Text(
                            'Se actualizan los precios del lote seleccionado. Los demás lotes conservan sus valores.',
                            style: TextStyle(fontSize: 12),
                          ),
                          if (_lote != null) ...[
                            const SizedBox(height: 12),
                            _campo(
                              _compra,
                              'Precio de compra por unidad',
                              Icons.shopping_bag_outlined,
                              numero: true,
                              validar: _precioValido,
                            ),
                            _campo(
                              _venta,
                              'Precio de venta por unidad',
                              Icons.sell_outlined,
                              numero: true,
                              validar: _precioValido,
                            ),
                            _campo(
                              _motivo,
                              'Motivo del cambio de precios',
                              Icons.edit_note_rounded,
                              minLines: 1,
                              maxLines: null,
                              validar: (v) =>
                                  _cambioPrecio &&
                                      (v == null || v.trim().isEmpty)
                                  ? 'Indica el motivo del cambio.'
                                  : v != null && v.trim().length > 1000
                                  ? 'Máximo 1000 caracteres.'
                                  : null,
                            ),
                          ],
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
