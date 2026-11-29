import '../../../../core/widgets/producto_editable.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import '../../../../core/widgets/diseno_adaptable.dart';
import '../../../../core/theme/tema_area.dart';
import '../../../administracion/presentation/widgets/catalogo_estilo.dart';
import '../../data/repositories/kits_repository.dart';
import '../../domain/entities/kit_item_entity.dart';
import 'disponibilidad_kit.dart';
import 'laboratorio_medicamento.dart';

class SelectorMedicamentoDialog extends StatefulWidget {
  final KitsRepository repository;
  final Set<String> idsYaSeleccionados;
  final TemaArea tema;
  const SelectorMedicamentoDialog({
    super.key,
    required this.repository,
    this.idsYaSeleccionados = const {},
    this.tema = const TemaArea(
      'ROJO',
      'Rojo institucional',
      Color(0xFFC62828),
      Color(0xFFFFF0F0),
    ),
  });
  @override
  State<SelectorMedicamentoDialog> createState() =>
      _SelectorMedicamentoDialogState();
}

class _SelectorMedicamentoDialogState extends State<SelectorMedicamentoDialog> {
  final _busqueda = TextEditingController(),
      _cantidad = TextEditingController(text: '1');
  Timer? _espera;
  int _revision = 0;
  bool _verMedicamentos = true;
  List<MedicamentoKit> get _visibles => _medicamentos;
  List<MedicamentoKit> _medicamentos = [];
  MedicamentoKit? _seleccionado;
  bool _cargando = true;
  String? _error;
  int get _unidades => int.tryParse(_cantidad.text) ?? 0;

  @override
  void initState() {
    super.initState();
    _buscar();
  }

  @override
  void dispose() {
    _espera?.cancel();
    _busqueda.dispose();
    _cantidad.dispose();
    super.dispose();
  }

  /// Agrupa la escritura y descarta respuestas antiguas para no mostrar otra búsqueda.
  void _programarBusqueda(String texto) {
    _espera?.cancel();
    _revision++;
    setState(() {
      _cargando = true;
      _error = null;
      _seleccionado = null;
    });
    _espera = Timer(const Duration(milliseconds: 300), _buscar);
  }

  /// Obtiene medicamentos y disponibilidad vigentes; no inventa stock ante errores.
  Future<void> _buscar() async {
    final revision = ++_revision;
    setState(() {
      _cargando = true;
      _error = null;
    });
    try {
      final datos = await widget.repository.buscarMedicamentos(
        query: _busqueda.text,
      );
      if (!mounted || revision != _revision) return;
      setState(() {
        _medicamentos = datos.where((m) => m.activo).toList();
        _cargando = false;
      });
    } catch (error) {
      if (!mounted || revision != _revision) return;
      setState(() {
        _error = KitsRepository.mensajeError(error);
        _cargando = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) => Theme(
    data: CatalogoEstilo.tema(context, area: widget.tema),
    child: DialogoAdaptable(
      anchoMaximo: 550,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              children: [
                Icon(Icons.medication_outlined, color: widget.tema.principal),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Agregar productos',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                ),
                IconButton(
                  tooltip: 'Cerrar',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const SizedBox(height: 12),
            PestanasProductos(
              izquierda: _verMedicamentos,
              color: widget.tema.principal,
              onChanged: (v) => setState(() {
                _verMedicamentos = v;
              }),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _busqueda,
              onChanged: _programarBusqueda,
              decoration: const InputDecoration(
                hintText: 'Nombre o principio activo',
                prefixIcon: Icon(Icons.search_rounded),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: (DisenoAdaptable.altoDialogo(context) * .42).clamp(
                80.0,
                320.0,
              ),
              child: _cargando
                  ? const Center(child: CircularProgressIndicator())
                  : _error != null
                  ? SingleChildScrollView(
                      child: Column(
                        children: [
                          CatalogoEstilo.nota(
                            _error!,
                            icono: Icons.error_outline,
                          ),
                          TextButton(
                            onPressed: _buscar,
                            child: const Text('Reintentar'),
                          ),
                        ],
                      ),
                    )
                  : _visibles.isEmpty
                  ? const Center(
                      child: Text('Sin productos para esta búsqueda.'),
                    )
                  : ListView.separated(
                      itemCount: _visibles.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, indice) {
                        final m = _visibles[indice];
                        final agregado = widget.idsYaSeleccionados.contains(
                          m.id,
                        );
                        final seleccionado = _seleccionado?.id == m.id;
                        return Material(
                          color: seleccionado
                              ? widget.tema.suave
                              : const Color(0xFFF8F8F8),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                            side: BorderSide(
                              color: seleccionado
                                  ? widget.tema.principal
                                  : const Color(0xFFE5E5E5),
                            ),
                          ),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: agregado
                                ? null
                                : () => setState(() => _seleccionado = m),
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          m.nombre,
                                          style: const TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                      if (agregado)
                                        const Padding(
                                          padding: EdgeInsets.only(left: 8),
                                          child: Icon(
                                            Icons.playlist_add_check_rounded,
                                            color: Color(0xFF757575),
                                          ),
                                        )
                                      else if (seleccionado)
                                        Icon(
                                          Icons.check_circle_rounded,
                                          color: widget.tema.principal,
                                        ),
                                    ],
                                  ),
                                  LaboratorioMedicamento(
                                    laboratorio: m.laboratorio,
                                  ),
                                  if (m.presentacion.isNotEmpty)
                                    Text(
                                      m.presentacion,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: Color(0xFF757575),
                                      ),
                                    ),
                                  const SizedBox(height: 6),
                                  DisponibilidadKit(
                                    medicamento: m,
                                    cantidad: seleccionado ? _unidades : 1,
                                  ),
                                  if (agregado)
                                    const Text(
                                      'Ya incluido en el kit',
                                      style: TextStyle(fontSize: 12),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            ),
            if (_seleccionado != null) ...[
              const SizedBox(height: 12),
              CantidadProducto(
                cantidad: _unidades < 1 ? 1 : _unidades,
                color: widget.tema.principal,
                onChanged: (n) => setState(() => _cantidad.text = '$n'),
              ),
            ],
            const SizedBox(height: 12),
            AccionesAdaptables(
              acciones: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancelar'),
                ),
                FilledButton.icon(
                  icon: const Icon(Icons.add_rounded, size: 20),
                  label: Text(
                    _verMedicamentos
                        ? 'Agregar a medicamentos'
                        : 'Agregar a insumos',
                  ),
                  onPressed:
                      _cargando ||
                          _error != null ||
                          _seleccionado == null ||
                          _unidades < 1
                      ? null
                      : () {
                          final m = _seleccionado!;
                          Navigator.pop(
                            context,
                            KitItemEntity(
                              id: '',
                              medicamentoId: m.id,
                              medicamentoNombre: m.nombre,
                              presentacion: m.presentacion,
                              laboratorio: m.laboratorio,
                              cantidad: _unidades,
                              categoria: _verMedicamentos
                                  ? 'MEDICAMENTO'
                                  : 'DISPOSITIVO_MEDICO',
                            ),
                          );
                        },
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}
