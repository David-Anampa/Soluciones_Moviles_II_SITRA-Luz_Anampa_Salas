import 'package:flutter/material.dart';
import '../../../../core/theme/tema_pedidos.dart';
import '../../../../core/widgets/diseno_adaptable.dart';
import '../../../../core/widgets/menu_modulos.dart';
import '../../../../core/widgets/paginacion_pedidos.dart';
import '../../../../core/widgets/selector_catalogo.dart';
import '../../data/repositories/stock_ubicaciones_repository.dart';
import '../../domain/entities/stock_ubicacion_entity.dart';
import '../widgets/stock_presentacion.dart';
import 'escaner_gtin_view.dart';

/// Consulta de existencias. No permite editar, despachar ni abrir el Kardex.
class StockUbicacionesView extends StatefulWidget {
  final StockUbicacionesRepository repositorio;
  const StockUbicacionesView({
    super.key,
    this.repositorio = const StockUbicacionesRepository(),
  });
  @override
  State<StockUbicacionesView> createState() => _StockUbicacionesViewState();
}

class _StockUbicacionesViewState extends State<StockUbicacionesView> {
  final _buscar = TextEditingController();
  final _scroll = ScrollController();
  List<StockUbicacionEntity> _items = [];
  bool _cargando = true;
  String? _error;
  String _filtro = 'Todos';
  int _pagina = 0;
  static const _porPagina = 5;
  bool _iniciada = false, _consultaAreas = false, _cargandoArea = false;
  int _revisionArea = 0;
  RecepcionesAreaConsulta? _recepciones;
  String? _areaSeleccionada, _errorArea;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_iniciada) {
      _iniciada = true;
      _consultaAreas = TemaPedidos.rolActual(context) == 'ENFERMERIA';
      _cargar();
    }
  }

  Future<void> _cargarArea({String? area}) async {
    final revision = ++_revisionArea;
    setState(() {
      _cargandoArea = true;
      _errorArea = null;
    });
    try {
      final datos = await widget.repositorio.consultarArea(area: area);
      if (!mounted || revision != _revisionArea) return;
      setState(() {
        _recepciones = datos;
        _areaSeleccionada = datos.area;
      });
    } catch (_) {
      if (!mounted || revision != _revisionArea) return;
      setState(() {
        _recepciones = null;
        _areaSeleccionada = null;
        _errorArea =
            'No se pudo consultar el área. Actualiza para comprobar tus permisos y sus recepciones.';
      });
    } finally {
      if (mounted && revision == _revisionArea) {
        setState(() => _cargandoArea = false);
      }
    }
  }

  @override
  void dispose() {
    _buscar.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _cargar() async {
    setState(() {
      _cargando = true;
      _error = null;
    });
    final areaPendiente = _consultaAreas
        ? _cargarArea(area: _areaSeleccionada)
        : Future<void>.value();
    try {
      final datos = await widget.repositorio.cargar(incluirLaboratorio: true);
      datos.sort((a, b) {
        final orden = a.nombre.toLowerCase().compareTo(b.nombre.toLowerCase());
        return orden == 0 ? a.id.compareTo(b.id) : orden;
      });
      if (mounted) setState(() => _items = datos);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'No se pudieron consultar las existencias. Revisa la conexión y vuelve a intentar.',
        );
      }
    } finally {
      await areaPendiente;
      if (mounted) setState(() => _cargando = false);
    }
  }

  Future<void> _escanear() async {
    final codigo = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => EscanerGtinView(
          devolverCodigo: true,
          rolVisual: TemaPedidos.rolActual(context),
        ),
      ),
    );
    if (!mounted || codigo == null || codigo.trim().isEmpty) return;
    setState(() {
      _buscar.text = codigo.trim();
      _pagina = 0;
    });
  }

  void _cambiarPagina(int pagina) {
    setState(() => _pagina = pagina);
    if (_scroll.hasClients) {
      _scroll.animateTo(
        0,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final rol = TemaPedidos.rolActual(context);
    final color = TemaPedidos.colorRol(rol);
    final q = normalizarEtiquetaCatalogo(_buscar.text.trim());
    final filtrados = _items.where((p) {
      if (q.isNotEmpty &&
          ![
            p.nombre,
            p.principioActivo,
            p.gtin,
            p.laboratorio,
          ].any((s) => normalizarEtiquetaCatalogo(s).contains(q))) {
        return false;
      }
      if (_filtro == 'Falta en Farmacia') {
        return p.farmacia == 0 && p.almacen > 0;
      }
      if (_filtro == 'En tránsito') return p.transito > 0;
      return true;
    }).toList();
    final buscando = _buscar.text.trim().isNotEmpty;
    final paginas = (filtrados.length / _porPagina).ceil().clamp(1, 1 << 30);
    final pagina = _pagina.clamp(0, paginas - 1);
    final visibles = buscando
        ? filtrados
        : filtrados.skip(pagina * _porPagina).take(_porPagina).toList();
    return Theme(
      data: TemaPedidos.aplicar(context, rol),
      child: Scaffold(
        backgroundColor: const Color(0xFFF5F6FA),
        appBar: AppBar(
          toolbarHeight: DisenoAdaptable.altoCabecera(
            context,
            base: kToolbarHeight,
          ),
          title: const Text(
            'Consultar existencias',
            style: TextStyle(fontSize: 18),
          ),
          actions: [
            IconButton(
              onPressed: _cargando ? null : _cargar,
              tooltip: 'Actualizar existencias',
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),
        body: SafeArea(
          child: ContenidoAdaptable(
            anchoMaximo: 1100,
            padding: EdgeInsets.zero,
            child: RefreshIndicator(
              onRefresh: _cargar,
              color: color,
              child: ListView(
                controller: _scroll,
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                children: [
                  SeccionMenu(
                    titulo: 'Buscar productos',
                    icono: Icons.manage_search_rounded,
                    color: color,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _buscar,
                              onChanged: (_) => setState(() => _pagina = 0),
                              decoration: InputDecoration(
                                labelText: 'Nombre o código de barras',
                                prefixIcon: Icon(
                                  Icons.search_rounded,
                                  color: color,
                                ),
                                suffixIcon: _buscar.text.isEmpty
                                    ? null
                                    : IconButton(
                                        tooltip: 'Limpiar búsqueda',
                                        icon: const Icon(Icons.close_rounded),
                                        onPressed: () => setState(() {
                                          _buscar.clear();
                                          _pagina = 0;
                                        }),
                                      ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          SizedBox(
                            height: 52,
                            width: 52,
                            child: FilledButton(
                              style: FilledButton.styleFrom(
                                padding: EdgeInsets.zero,
                                minimumSize: const Size(48, 48),
                              ),
                              onPressed: _escanear,
                              child: const Tooltip(
                                message: 'Escanear código de barras',
                                child: Icon(Icons.qr_code_scanner_rounded),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      SelectorCatalogo(
                        value: _filtro,
                        decoration: const InputDecoration(
                          labelText: 'Disponibilidad',
                          prefixIcon: Icon(Icons.filter_alt_outlined),
                        ),
                        items: [
                          for (final f in [
                            'Todos',
                            'Falta en Farmacia',
                            'En tránsito',
                          ])
                            DropdownMenuItem(value: f, child: Text(f)),
                        ],
                        onChanged: (f) {
                          if (f != null) {
                            setState(() {
                              _filtro = f;
                              _pagina = 0;
                            });
                          }
                        },
                      ),
                      const SizedBox(height: 8),
                      if (_consultaAreas) ...[
                        const SizedBox(height: 4),
                        SelectorCatalogo(
                          value: _areaSeleccionada,
                          decoration: const InputDecoration(
                            labelText: 'Área de consulta',
                            prefixIcon: Icon(Icons.domain_outlined),
                          ),
                          items: [
                            for (final area in _recepciones?.areas ?? [])
                              DropdownMenuItem<String>(
                                value: area.codigo,
                                child: Text(area.nombre),
                              ),
                          ],
                          onChanged: _cargandoArea
                              ? null
                              : (area) {
                                  if (area == null) return;
                                  setState(() {
                                    _areaSeleccionada = area;
                                    _pagina = 0;
                                  });
                                  _cargarArea(area: area);
                                },
                        ),
                        const SizedBox(height: 8),
                        if (_cargandoArea) const LinearProgressIndicator(),
                        if (_errorArea != null) Text(_errorArea!),
                        if (!_cargandoArea && _errorArea == null)
                          Text(
                            _areaSeleccionada == null
                                ? 'No tienes áreas activas asignadas.'
                                : 'Recibido por el área: acumulado de recepciones confirmadas, registrado como consumo. No representa stock disponible. El tránsito corresponde a Almacén → Farmacia.',
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFF64748B),
                            ),
                          ),
                      ],
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          onPressed: () {
                            setState(() {
                              _buscar.clear();
                              _filtro = 'Todos';
                              _pagina = 0;
                            });
                            if (_consultaAreas) _cargarArea();
                          },
                          icon: const Icon(Icons.filter_alt_off_outlined),
                          label: const Text('Limpiar filtros'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (_cargando)
                    const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  if (_error != null)
                    SeccionMenu(
                      titulo: 'Consulta no disponible',
                      icono: Icons.error_outline_rounded,
                      color: color,
                      children: [
                        Text(_error!),
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          onPressed: _cargar,
                          icon: const Icon(Icons.refresh_rounded),
                          label: const Text('Reintentar'),
                        ),
                      ],
                    ),
                  if (!_cargando && _error == null) ...[
                    if (visibles.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                          'No hay productos para esta búsqueda o filtro.',
                        ),
                      ),
                    if (buscando && visibles.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Text(
                          '${filtrados.length} coincidencias',
                          style: TextStyle(
                            color: color,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    for (final p in visibles) _producto(p, color),
                    if (!buscando && filtrados.isNotEmpty)
                      PaginacionPedidos(
                        paginaActual: pagina + 1,
                        totalPaginas: paginas,
                        color: color,
                        onAnterior: pagina > 0
                            ? () => _cambiarPagina(pagina - 1)
                            : null,
                        onSiguiente: pagina + 1 < paginas
                            ? () => _cambiarPagina(pagina + 1)
                            : null,
                      ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _producto(StockUbicacionEntity p, Color color) => StockSeccion(
    color: color,
    titulo: p.nombre,
    icono: Icons.medication_outlined,
    children: [
      if (p.laboratorio.isNotEmpty)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            p.laboratorio,
            style: const TextStyle(color: Colors.white, fontSize: 12),
          ),
        ),
      if (p.gtin.isNotEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              Icon(Icons.barcode_reader, size: 18, color: color),
              const SizedBox(width: 6),
              Expanded(child: SelectableText('GTIN: ${p.gtin}')),
            ],
          ),
        ),
      const SizedBox(height: 8),
      StockContadores(
        item: p,
        color: color,
        mostrarArea: _consultaAreas,
        recibidoArea:
            _cargandoArea || _errorArea != null || _areaSeleccionada == null
            ? null
            : _recepciones?.recibidos[p.id] ?? 0,
      ),
      if (p.farmacia == 0 && p.almacen > 0)
        const Padding(
          padding: EdgeInsets.only(top: 10),
          child: Text('Disponible en Almacén; aún no recibido en Farmacia.'),
        ),
      if (p.transito > 0)
        const Padding(
          padding: EdgeInsets.only(top: 8),
          child: Text('En tránsito: todavía no disponible para dispensar.'),
        ),
      if (!p.activo)
        const Text('Producto deshabilitado; se conserva su existencia física.'),
      if (p.almacenFisico != p.almacen || p.farmaciaFisico != p.farmacia)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            'Físico: Almacén ${p.almacenFisico} · Farmacia ${p.farmaciaFisico}. La disponibilidad excluye lotes vencidos o deshabilitados.',
            style: const TextStyle(fontSize: 12),
          ),
        ),
      if (p.pendienteConciliacion)
        const Text('Existe un despacho anterior pendiente de conciliación.'),
    ],
  );
}
