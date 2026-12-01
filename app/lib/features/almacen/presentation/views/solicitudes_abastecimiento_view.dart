import '../../data/repositories/stock_ubicaciones_repository.dart';
import '../../domain/entities/stock_ubicacion_entity.dart';
import '../../../../core/widgets/existencias_producto.dart';
import '../../../../core/widgets/producto_editable.dart';
import '../../../../core/widgets/selector_catalogo.dart';
import '../../../../core/widgets/dialogo_motivo_pedido.dart';
import '../../../../core/theme/tema_pedidos.dart';
import 'dart:math';
import '../../../../core/widgets/diseno_adaptable.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../domain/entities/pedido_abastecimiento_entity.dart';
import '../states/almacen_state.dart';
import '../viewmodels/almacen_viewmodel.dart';
import 'crear_solicitud_abastecimiento_view.dart';
import 'diferencias_abastecimiento_view.dart';

/// HU-029 / HU-030: Visualización, despacho y seguimiento de solicitudes de abastecimiento.
/// Utilizable tanto por Almacén General (HU-030) como por Farmacia Central.
class SolicitudesAbastecimientoView extends StatefulWidget {
  final bool esModoFarmacia;
  final String? solicitudId;
  final StockUbicacionesRepository existenciasRepository;

  const SolicitudesAbastecimientoView({
    super.key,
    this.esModoFarmacia = false,
    this.solicitudId,
    this.existenciasRepository = const StockUbicacionesRepository(),
  });

  @override
  State<SolicitudesAbastecimientoView> createState() =>
      _SolicitudesAbastecimientoViewState();
}

class _SolicitudesAbastecimientoViewState
    extends State<SolicitudesAbastecimientoView> {
  String? _solicitudEnfocada;
  Map<String, StockUbicacionEntity> _stock = {};
  bool _cargandoStock = true;
  String? _errorStock;

  Future<void> _cargarStock() async {
    try {
      final datos = await widget.existenciasRepository.cargar();
      if (mounted) {
        setState(() {
          _stock = {for (final p in datos) p.id: p};
          _errorStock = null;
          _cargandoStock = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _errorStock = 'No se pudieron actualizar las existencias.';
          _cargandoStock = false;
        });
      }
    }
  }

  Future<void> _actualizar() async {
    await Future.wait([
      context.read<AlmacenViewModel>().cargarInventario(),
      _cargarStock(),
    ]);
  }

  Widget _existencias(String id, {int? cantidad}) {
    if (_cargandoStock) return const Text('Consultando existencias…');
    if (_errorStock != null) return Text(_errorStock!);
    final producto = _stock[id];
    if (producto == null) {
      return const Text('Existencias no disponibles para este producto.');
    }
    return ExistenciasProducto(
      farmacia: producto.farmacia,
      almacen: producto.almacen,
      color: _acento,
      almacenPrevisto: cantidad == null ? null : producto.almacen - cantidad,
    );
  }

  final _buscar = TextEditingController();
  String _origen = 'TODOS';
  DateTime? _fechaInicio, _fechaFin;
  int _pagina = 0;
  static const _porPagina = 10;

  @override
  void dispose() {
    _buscar.dispose();
    super.dispose();
  }

  Future<void> _fecha(bool inicio) async {
    final fecha = await showDatePicker(
      context: context,
      initialDate: (inicio ? _fechaInicio : _fechaFin) ?? DateTime.now(),
      firstDate: inicio ? DateTime(2020) : (_fechaInicio ?? DateTime(2020)),
      lastDate: inicio ? (_fechaFin ?? DateTime(2100)) : DateTime(2100),
      builder: (ctx, child) => Theme(data: _temaPedidos(ctx), child: child!),
    );
    if (fecha != null && mounted) {
      setState(() {
        if (inicio) {
          _fechaInicio = fecha;
        } else {
          _fechaFin = fecha;
        }
        _pagina = 0;
      });
    }
  }

  Future<void> _verPedido(PedidoAbastecimientoEntity item) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SolicitudesAbastecimientoView(
          esModoFarmacia: widget.esModoFarmacia,
          solicitudId: item.id,
          existenciasRepository: widget.existenciasRepository,
        ),
      ),
    );
  }

  String _etiquetaEstado(PedidoAbastecimientoEntity item) =>
      switch (item.estado) {
        'PENDIENTE' => 'Pendiente',
        'EN_PREPARACION' => 'En preparación',
        'LISTO' =>
          item.modalidadEntrega == 'RECOJO'
              ? 'Listo para recojo'
              : 'Enviado a Farmacia',
        'COMPLETADO' => 'Completado',
        'CANCELADO' => 'Cancelado',
        'RECHAZADO' => 'Rechazado',
        _ => item.estado,
      };

  Widget _resumen(PedidoAbastecimientoEntity item) {
    final envio = item.iniciativa == 'TRASLADO_ALMACEN';
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _acento.withValues(alpha: .2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                envio
                    ? Icons.local_shipping_outlined
                    : Icons.receipt_long_outlined,
                color: _acento,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  item.codigo,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              Chip(label: Text(_etiquetaEstado(item))),
              Chip(
                label: Text(
                  envio ? 'Envío de Almacén' : 'Solicitud de Farmacia',
                ),
              ),
            ],
          ),
          _datoPedido(
            Icons.person_outline_rounded,
            envio ? 'Enviado por' : 'Solicitado por',
            item.solicitanteNombre,
          ),
          _datoPedido(
            Icons.schedule_rounded,
            'Fecha y hora',
            _fechaHora(
              envio
                  ? item.fechaDespacho ?? item.fechaSolicitud
                  : item.fechaSolicitud,
            ),
          ),
          _datoPedido(Icons.wb_twilight_rounded, 'Turno', switch (item.turno) {
            'DIA' => 'Día',
            'TARDE' => 'Tarde',
            'NOCHE' => 'Noche',
            _ => item.turno,
          }),
          const SizedBox(height: 6),
          Text(
            '${item.items.length} productos · ${envio ? item.items.fold<int>(0, (n, i) => n + i.cantidadDespachada) : item.totalUnidadesSolicitadas} unidades ${envio ? 'enviadas' : 'solicitadas'}',
            style: const TextStyle(fontSize: 14),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: () => _verPedido(item),
            icon: const Icon(Icons.receipt_long_outlined),
            label: const Text('Ver pedido'),
          ),
        ],
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _solicitudEnfocada = widget.solicitudId;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _actualizar();
    });
  }

  Color get _acento =>
      TemaPedidos.colorRol(widget.esModoFarmacia ? 'FARMACIA' : 'ALMACEN');
  Color get _rojo => _acento;
  Color get _rojoSuave => _acento.withValues(alpha: .08);
  static const _grisFondo = Color(0xFFF4F6FB);
  static const _grisBorde = Color(0xFFE5E7EB);
  static const _blanco = Colors.white;
  static const _texto = Color(0xFF27272A);
  static const _textoSecundario = Color(0xFF6B7280);
  Color get _azulMarino => _acento;
  final Map<String, GlobalKey> _filtroKeys = {
    for (final estado in [
      'TODOS',
      'PENDIENTES',
      'EN CURSO',
      'COMPLETADOS',
      'ARCHIVADOS',
    ])
      estado: GlobalKey(),
  };

  // Estilo local: mantiene las demás pantallas y unifica las vistas de pedidos.
  ThemeData _temaPedidos(BuildContext context) {
    final base = Theme.of(context);
    final botones = ButtonStyle(
      minimumSize: const WidgetStatePropertyAll(Size(0, 48)),
      padding: const WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      ),
      textStyle: const WidgetStatePropertyAll(
        TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      ),
      shape: WidgetStatePropertyAll(
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
    return TemaPedidos.aplicar(
      context,
      widget.esModoFarmacia ? 'FARMACIA' : 'ALMACEN',
      base: base.copyWith(
        colorScheme: base.colorScheme.copyWith(
          primary: _rojo,
          onPrimary: _blanco,
          secondary: _rojo,
          onSecondary: _blanco,
          surface: _blanco,
          surfaceTint: Colors.transparent,
          onSurface: _texto,
          error: const Color(0xFFC62828),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: botones.copyWith(
            backgroundColor: WidgetStateProperty.resolveWith(
              (states) =>
                  states.contains(WidgetState.disabled) ? _grisBorde : _rojo,
            ),
            foregroundColor: const WidgetStatePropertyAll(_blanco),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: botones.copyWith(
            foregroundColor: WidgetStatePropertyAll(_rojo),
            side: const WidgetStatePropertyAll(
              BorderSide(color: Color(0xFFEF9A9A)),
            ),
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: botones.copyWith(
            foregroundColor: const WidgetStatePropertyAll(_textoSecundario),
          ),
        ),
        chipTheme: base.chipTheme.copyWith(
          backgroundColor: _blanco,
          selectedColor: _acento.withValues(alpha: .10),
          checkmarkColor: _acento,
          side: const BorderSide(color: _grisBorde),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          labelStyle: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: _texto,
          ),
        ),
        inputDecorationTheme: base.inputDecorationTheme.copyWith(
          filled: true,
          fillColor: _grisFondo,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 16,
          ),
          labelStyle: const TextStyle(fontSize: 13, color: _textoSecundario),
          hintStyle: const TextStyle(fontSize: 13, color: _textoSecundario),
          errorStyle: TextStyle(fontSize: 12, color: _rojo),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: _grisBorde),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: _rojo, width: 1.5),
          ),
          errorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: _rojo),
          ),
          focusedErrorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: _rojo, width: 1.5),
          ),
        ),
      ),
    );
  }

  Future<T?> _mostrarModal<T>(Widget Function(BuildContext) contenido) =>
      showDialog<T>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => Theme(data: _temaPedidos(ctx), child: contenido(ctx)),
      );

  String _filtroEstado =
      'PENDIENTES'; // 'PENDIENTES', 'EN CURSO', 'COMPLETADOS', 'ARCHIVADOS'

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AlmacenViewModel>();
    final state = vm.state;

    final themeColor = _acento;

    return Theme(
      data: _temaPedidos(context),
      child: Scaffold(
        backgroundColor: _grisFondo,
        appBar: AppBar(
          toolbarHeight: DisenoAdaptable.altoCabecera(
            context,
            base: kToolbarHeight,
          ),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.esModoFarmacia
                    ? 'Solicitudes y recepción'
                    : widget.solicitudId != null
                    ? 'Detalle del abastecimiento'
                    : 'Abastecimiento de Farmacia',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ],
          ),
          backgroundColor: themeColor,
          foregroundColor: Colors.white,
          iconTheme: const IconThemeData(color: Colors.white),
          elevation: 0,
          actions: [
            IconButton(
              tooltip: 'Actualizar',
              onPressed: vm.isSaving ? null : _actualizar,
              icon: const Icon(Icons.refresh_rounded),
            ),
            IconButton(
              tooltip: 'Diferencias e historial',
              icon: const Icon(Icons.fact_check_outlined),
              onPressed: () async {
                await Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => DiferenciasAbastecimientoView(
                      esFarmacia: widget.esModoFarmacia,
                    ),
                  ),
                );
                if (mounted) await _actualizar();
              },
            ),
          ],
        ),
        floatingActionButton: widget.esModoFarmacia
            ? FloatingActionButton.extended(
                backgroundColor: _acento,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                icon: const Icon(Icons.add_shopping_cart_rounded),
                label: const Text(
                  'Nueva Solicitud',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const CrearSolicitudAbastecimientoView(),
                    ),
                  );
                },
              )
            : null,
        body: ContenidoAdaptable(
          anchoMaximo: 1100,
          padding: EdgeInsets.zero,
          child: SafeArea(
            child: state is AlmacenLoaded
                ? _buildBody(context, state, vm.isSaving, themeColor)
                : state is AlmacenError
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.cloud_off_rounded,
                            size: 40,
                            color: _textoSecundario,
                          ),
                          const SizedBox(height: 12),
                          Text(state.message, textAlign: TextAlign.center),
                          const SizedBox(height: 12),
                          FilledButton(
                            onPressed: vm.cargarInventario,
                            child: const Text('Reintentar'),
                          ),
                        ],
                      ),
                    ),
                  )
                : Center(child: CircularProgressIndicator(color: themeColor)),
          ),
        ),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    AlmacenLoaded loaded,
    bool isSaving,
    Color themeColor,
  ) {
    final solicitudes = loaded.solicitudes;
    if (widget.solicitudId != null) {
      final encontrados = solicitudes.where((s) => s.id == widget.solicitudId);
      return RefreshIndicator(
        onRefresh: _actualizar,
        child: ListView(
          padding: const EdgeInsets.all(16),
          physics: const AlwaysScrollableScrollPhysics(),
          children: encontrados.isEmpty
              ? [
                  const Text(
                    'No se encontró el pedido. Actualiza para volver a consultar.',
                  ),
                ]
              : [
                  _buildSolicitudCard(
                    context,
                    encontrados.first,
                    loaded,
                    isSaving,
                    numero: 1,
                  ),
                ],
        ),
      );
    }

    final filtradas = solicitudes.where((s) {
      if (_solicitudEnfocada != null) return s.id == _solicitudEnfocada;
      if (_origen != 'TODOS' && s.iniciativa != _origen) return false;
      final texto = _buscar.text.trim().toLowerCase();
      if (!('${s.codigo} ${s.solicitanteNombre}'.toLowerCase().contains(
        texto,
      ))) {
        return false;
      }
      final fecha = s.iniciativa == 'TRASLADO_ALMACEN'
          ? s.fechaDespacho ?? s.fechaSolicitud
          : s.fechaSolicitud;
      final local = fecha.toLocal();
      if (_fechaInicio != null && local.isBefore(_fechaInicio!)) return false;
      if (_fechaFin != null &&
          !local.isBefore(_fechaFin!.add(const Duration(days: 1)))) {
        return false;
      }

      if (_filtroEstado == 'PENDIENTES') return s.esPendiente;
      if (_filtroEstado == 'EN CURSO') {
        return s.esEnPreparacion || (s.esListo && !s.confirmadoFarmacia);
      }
      if (_filtroEstado == 'COMPLETADOS') return s.esCompletado;
      if (_filtroEstado == 'ARCHIVADOS') return s.esCancelado || s.esRechazado;
      return true;
    }).toList();

    final paginas = max(1, (filtradas.length / _porPagina).ceil());
    final pagina = min(_pagina, paginas - 1);
    final visibles = filtradas
        .skip(pagina * _porPagina)
        .take(_porPagina)
        .toList();
    return RefreshIndicator(
      color: themeColor,
      onRefresh: _actualizar,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 100),
        children: [
          const FranjaPedidos(
            titulo: 'Estado de solicitudes',
            icono: Icons.filter_list_rounded,
          ),
          const SizedBox(height: 12),
          // 1. Selector de Filtros
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Wrap(
              alignment: WrapAlignment.start,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                _buildFilterChip('TODOS', 'Todos', _acento),
                _buildFilterChip('PENDIENTES', 'Pendientes', _acento),
                _buildFilterChip('EN CURSO', 'En curso', _acento),
                _buildFilterChip('COMPLETADOS', 'Completados', _acento),
                _buildFilterChip(
                  'ARCHIVADOS',
                  'Cancelados / Rechazados',
                  _textoSecundario,
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          if (_solicitudEnfocada != null) ...[
            TextButton.icon(
              onPressed: () => setState(() => _solicitudEnfocada = null),
              icon: const Icon(Icons.list_alt_rounded),
              label: const Text('Mostrar todas las solicitudes'),
            ),
            const SizedBox(height: 12),
          ],
          TextField(
            controller: _buscar,
            onChanged: (_) => setState(() => _pagina = 0),
            decoration: const InputDecoration(
              labelText: 'Buscar código o usuario',
              prefixIcon: Icon(Icons.search_rounded),
            ),
          ),
          const SizedBox(height: 12),
          SelectorCatalogo(
            value: _origen,
            mostrarBorde: true,
            decoration: const InputDecoration(
              labelText: 'Origen',
              prefixIcon: Icon(Icons.swap_horiz_rounded),
            ),
            items: const [
              DropdownMenuItem(
                value: 'TODOS',
                child: Text('Solicitudes y envíos'),
              ),
              DropdownMenuItem(
                value: 'SOLICITUD_FARMACIA',
                child: Text('Solicitudes de Farmacia'),
              ),
              DropdownMenuItem(
                value: 'TRASLADO_ALMACEN',
                child: Text('Envíos de Almacén'),
              ),
            ],
            onChanged: (v) => setState(() {
              _origen = v ?? 'TODOS';
              _pagina = 0;
            }),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: () => _fecha(true),
                icon: const Icon(Icons.date_range_rounded),
                label: Text(
                  _fechaInicio == null
                      ? 'Fecha de inicio'
                      : _fechaHora(_fechaInicio).split(' • ').first,
                ),
              ),
              OutlinedButton.icon(
                onPressed: () => _fecha(false),
                icon: const Icon(Icons.event_rounded),
                label: Text(
                  _fechaFin == null
                      ? 'Fecha de fin'
                      : _fechaHora(_fechaFin).split(' • ').first,
                ),
              ),
              TextButton.icon(
                onPressed: () => setState(() {
                  _buscar.clear();
                  _origen = 'TODOS';
                  _filtroEstado = 'TODOS';
                  _fechaInicio = null;
                  _fechaFin = null;
                  _pagina = 0;
                }),
                icon: const Icon(Icons.filter_alt_off_rounded),
                label: const Text('Limpiar filtros'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            '${filtradas.length} pedidos encontrados',
            style: const TextStyle(fontSize: 14),
          ),
          const SizedBox(height: 12),
          // 2. Lista de Solicitudes
          if (filtradas.isEmpty)
            Container(
              padding: const EdgeInsets.all(32),
              decoration: BoxDecoration(
                color: _blanco,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: _grisBorde),
              ),
              child: Column(
                children: [
                  Icon(
                    Icons.inbox_outlined,
                    size: 48,
                    color: Colors.grey.shade400,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'No hay solicitudes en esta categoría',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                ],
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: visibles.length,
              separatorBuilder: (_, __) => const SizedBox(height: 16),
              itemBuilder: (context, index) {
                return _resumen(visibles[index]);
              },
            ),
          if (filtradas.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                OutlinedButton.icon(
                  onPressed: pagina == 0
                      ? null
                      : () => setState(() => _pagina = pagina - 1),
                  icon: const Icon(Icons.chevron_left_rounded),
                  label: const Text('Anterior'),
                ),
                Text('Página ${pagina + 1} de $paginas'),
                OutlinedButton.icon(
                  onPressed: pagina + 1 >= paginas
                      ? null
                      : () => setState(() => _pagina = pagina + 1),
                  icon: const Icon(Icons.chevron_right_rounded),
                  label: const Text('Siguiente'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildFilterChip(String valor, String etiqueta, Color color) {
    final activo = _solicitudEnfocada == null && _filtroEstado == valor;
    return ChoiceChip(
      key: _filtroKeys[valor],
      label: Text(etiqueta),
      selected: activo,
      selectedColor: _acento.withValues(alpha: .10),
      checkmarkColor: _acento,
      labelStyle: TextStyle(
        color: activo ? color : _textoSecundario,
        fontWeight: activo ? FontWeight.bold : FontWeight.normal,
        fontSize: 12,
      ),
      onSelected: (_) => _seleccionarFiltro(valor),
    );
  }

  void _seleccionarFiltro(String estado) {
    if (!mounted) return;
    setState(() {
      _filtroEstado = estado;
      _pagina = 0;
      _solicitudEnfocada = null;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final filtroContext = _filtroKeys[estado]?.currentContext;
      if (filtroContext != null) {
        Scrollable.ensureVisible(
          filtroContext,
          alignment: 0.5,
          duration: const Duration(milliseconds: 250),
        );
      }
    });
  }

  Widget _datoPedido(IconData icono, String etiqueta, String valor) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icono, size: 18, color: _textoSecundario),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                etiqueta,
                style: const TextStyle(fontSize: 11, color: _textoSecundario),
              ),
              const SizedBox(height: 3),
              Text(
                valor,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: _texto,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _cantidadPedido(
    String etiqueta,
    int cantidad, {
    bool devolucion = false,
  }) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Row(
      children: [
        Expanded(
          child: Text(
            etiqueta,
            style: const TextStyle(fontSize: 12, color: _textoSecundario),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          '$cantidad unid.',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: devolucion ? _rojo : _texto,
          ),
        ),
      ],
    ),
  );

  /// Numera la posición en el filtro actual sin cambiar el código ni el ID del pedido.
  Widget _buildSolicitudCard(
    BuildContext context,
    PedidoAbastecimientoEntity item,
    AlmacenLoaded loaded,
    bool isSaving, {
    required int numero,
  }) {
    final esPendiente = item.esPendiente;
    final esEnPreparacion = item.esEnPreparacion;
    final esListo = item.esListo;
    final esCompletado = item.esCompletado;
    final esCancelado = item.esCancelado;
    final esRechazado = item.esRechazado;

    Color estadoColor = _textoSecundario;
    IconData estadoIcon = Icons.info_outline;

    if (esPendiente) {
      estadoColor = _rojo;
      estadoIcon = Icons.new_releases_rounded;
    } else if (esEnPreparacion) {
      estadoColor = _rojo;
      estadoIcon = Icons.inventory_2_rounded;
    } else if (esListo) {
      estadoColor = _rojo;
      estadoIcon = Icons.local_shipping_rounded;
    } else if (esCompletado) {
      estadoColor = _rojo;
      estadoIcon = Icons.check_circle_rounded;
    } else if (esCancelado) {
      estadoColor = _textoSecundario;
      estadoIcon = Icons.cancel_outlined;
    } else if (esRechazado) {
      estadoColor = _rojo;
      estadoIcon = Icons.highlight_off_rounded;
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _blanco,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: esPendiente ? _rojo.withValues(alpha: 0.2) : _grisBorde,
          width: esPendiente ? 1.5 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Código y estado ocupan filas independientes para evitar recortes.
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: estadoColor.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '#$numero',
                      semanticsLabel: 'Solicitud número $numero',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: estadoColor,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  item.codigo,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: _texto,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: estadoColor.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(estadoIcon, size: 16, color: estadoColor),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    esCompletado && item.observacionRecepcion != null
                        ? 'Completado con observación'
                        : switch (item.estado) {
                            'PENDIENTE' => 'Pendiente',
                            'EN_PREPARACION' => 'En preparación',
                            'LISTO' => 'Listo para entrega o recojo',
                            'COMPLETADO' => 'Completado',
                            'CANCELADO' => 'Cancelado',
                            'RECHAZADO' => 'Rechazado',
                            _ => item.estado,
                          },
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: estadoColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _datoPedido(
            Icons.person_outline_rounded,
            item.iniciativa == 'TRASLADO_ALMACEN'
                ? 'Envío iniciado por Almacén'
                : 'Solicitado por',
            item.solicitanteNombre,
          ),
          _datoPedido(
            Icons.schedule_rounded,
            'Fecha de solicitud',
            _fechaHora(item.fechaSolicitud),
          ),
          _datoPedido(Icons.wb_twilight_rounded, 'Turno', switch (item.turno) {
            'DIA' => 'Día',
            'TARDE' => 'Tarde',
            'NOCHE' => 'Noche',
            _ => item.turno,
          }),
          _datoPedido(
            Icons.assignment_outlined,
            'Justificación',
            item.justificacion == 'STOCK_CERO'
                ? 'Stock cero'
                : 'Reposición de stock',
          ),

          if (item.notas != null && item.notas!.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: _grisFondo,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                '${item.iniciativa == 'TRASLADO_ALMACEN' ? 'Motivo del envío' : 'Nota de Farmacia'}: ${item.notas}',
                style: const TextStyle(
                  fontSize: 12,
                  fontStyle: FontStyle.italic,
                  color: _textoSecundario,
                ),
              ),
            ),
          ],

          if (item.motivoCancelacion != null &&
              item.motivoCancelacion!.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: _grisFondo,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _grisBorde),
              ),
              child: Text(
                'Cancelado por ${item.canceladoPorNombre ?? "Farmacia"}\n${item.motivoCancelacion}\n${_fechaHora(item.fechaCancelacion)}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: _textoSecundario,
                ),
              ),
            ),
          ],

          if (item.motivoRechazo != null && item.motivoRechazo!.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: _rojoSuave,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFFFCDD2)),
              ),
              child: Text(
                'Rechazado por ${item.rechazadoPorNombre ?? "Almacén"}\n${item.motivoRechazo}\n${_fechaHora(item.fechaRechazo)}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: _rojo,
                ),
              ),
            ),
          ],

          if (item.observacionRecepcion != null) ...[
            const SizedBox(height: 8),
            _aviso(
              Icons.assignment_return_rounded,
              'Recepción con observación',
              item.observacionRecepcion!,
              _rojo,
            ),
          ],
          if (item.modalidadEntrega != null) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(
                  item.modalidadEntrega == 'ENTREGA'
                      ? Icons.local_shipping_rounded
                      : Icons.directions_walk_rounded,
                  size: 16,
                  color: _rojo,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    item.modalidadEntrega == 'ENTREGA'
                        ? 'Almacén entrega en Farmacia'
                        : 'Farmacia recoge en Almacén',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: _rojo,
                    ),
                  ),
                ),
              ],
            ),
          ],

          const SizedBox(height: 12),
          const Divider(height: 1),
          const SizedBox(height: 12),

          // Lista de ítems solicitados
          const Text(
            'Medicamentos Solicitados:',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: _texto,
            ),
          ),
          const SizedBox(height: 6),

          ...item.items.map(
            (it) => Container(
              width: double.infinity,
              margin: const EdgeInsets.only(top: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: _grisBorde.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    it.nombreMedicamento,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: _texto,
                      height: 1.4,
                    ),
                  ),
                  if (it.formaFarmaceutica?.isNotEmpty ?? false) ...[
                    const SizedBox(height: 4),
                    Text(
                      it.formaFarmaceutica!,
                      style: const TextStyle(
                        fontSize: 12,
                        color: _textoSecundario,
                      ),
                    ),
                  ],
                  const SizedBox(height: 6),
                  _cantidadPedido('Solicitado', it.cantidadSolicitada),
                  if (item.esListo || item.esCompletado)
                    _cantidadPedido('Despachado', it.cantidadDespachada),
                  if (it.cantidadRecibida != null)
                    _cantidadPedido('Aceptado', it.cantidadRecibida!),
                  if (it.cantidadDevuelta > 0)
                    _cantidadPedido(
                      'Devuelto',
                      it.cantidadDevuelta,
                      devolucion: true,
                    ),
                  const SizedBox(height: 10),
                  _existencias(it.medicamentoId),
                ],
              ),
            ),
          ),

          const SizedBox(height: 20),
          if (esPendiente || esEnPreparacion || esListo) ...[
            const Divider(height: 1, color: _grisBorde),
            const SizedBox(height: 16),
          ],

          // Acciones en modo Farmacia
          if (widget.esModoFarmacia) ...[
            if (esPendiente)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _aviso(
                    Icons.hourglass_top_rounded,
                    'En espera de atención',
                    'Si hay un error, cancele este pedido y cree una nueva solicitud.',
                    _rojo,
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: _acento,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: isSaving
                          ? null
                          : () => _mostrarDialogoCancelar(item),
                      icon: const Icon(Icons.cancel_outlined, size: 18),
                      label: const Text('Cancelar Solicitud'),
                    ),
                  ),
                ],
              )
            else if (esListo && !item.confirmadoFarmacia)
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: _acento,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  onPressed: isSaving
                      ? null
                      : () => _mostrarDialogoRecepcion(item),
                  icon: isSaving
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(
                          Icons.check_circle_outline_rounded,
                          size: 18,
                        ),
                  label: const Text('Confirmar recepción física'),
                ),
              )
            else if (esEnPreparacion)
              _aviso(
                Icons.inventory_2_outlined,
                'Almacén está preparando el pedido',
                'Si necesita cancelarlo, comuníquese físicamente con Almacén. Su personal puede rechazar la solicitud.',
                _rojo,
              )
            else if (esCompletado)
              Wrap(
                alignment: WrapAlignment.start,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  Icon(Icons.verified_rounded, color: _rojo, size: 16),
                  Text(
                    'Recepción completada el ${item.fechaCompletado?.day ?? ""}/${item.fechaCompletado?.month ?? ""}',
                    style: TextStyle(
                      fontSize: 12,
                      color: _rojo,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
          ] else ...[
            // HU-030: Acciones en modo Almacén.
            if (esPendiente || esEnPreparacion) ...[
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (esPendiente)
                    FilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: _rojo),
                      onPressed: isSaving
                          ? null
                          : () =>
                                _cambiarEstadoPedido(item.id, 'EN_PREPARACION'),
                      icon: const Icon(Icons.back_hand_rounded, size: 18),
                      label: const Text('Tomar pedido'),
                    ),
                  if (esEnPreparacion)
                    FilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: _rojo),
                      onPressed: isSaving
                          ? null
                          : () => _mostrarDialogoDespacho(item, loaded),
                      icon: const Icon(Icons.local_shipping_rounded, size: 18),
                      label: const Text('Preparar despacho'),
                    ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(foregroundColor: _rojo),
                    onPressed: isSaving
                        ? null
                        : () => _mostrarDialogoRechazo(item),
                    icon: const Icon(Icons.highlight_off_rounded, size: 18),
                    label: const Text('Rechazar solicitud'),
                  ),
                ],
              ),
            ] else if (esListo && !item.confirmadoFarmacia)
              _aviso(
                Icons.hourglass_top_rounded,
                item.modalidadEntrega == 'RECOJO'
                    ? 'Listo para recojo'
                    : 'Pedido enviado',
                'Esperando la confirmación de recepción física de Farmacia.',
                _rojo,
              )
            else if (esCompletado)
              Wrap(
                alignment: WrapAlignment.start,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  Icon(Icons.verified_rounded, color: _rojo, size: 16),
                  Text(
                    'Completado bilateralmente el ${item.fechaCompletado?.day}/${item.fechaCompletado?.month}',
                    style: TextStyle(
                      fontSize: 11,
                      color: _rojo,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
          ],
        ],
      ),
    );
  }

  Future<void> _cambiarEstadoPedido(String pedidoId, String nuevoEstado) async {
    final vm = context.read<AlmacenViewModel>();
    if (vm.isSaving) return;
    if (nuevoEstado == 'EN_PREPARACION') {
      final confirmar = await _mostrarModal<bool>(
        (ctx) => AlertaAdaptable(
          backgroundColor: _blanco,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
          contentPadding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
          actionsPadding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          title: Row(
            children: [
              Icon(Icons.inventory_2_outlined, color: _rojo),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Confirmar toma de pedido',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          content: const Text(
            '¿Desea tomar este pedido y comenzar a prepararlo? Farmacia ya no podrá cancelarlo directamente.',
            style: TextStyle(
              fontSize: 13,
              height: 1.5,
              color: _textoSecundario,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('No'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Sí, tomar pedido'),
            ),
          ],
        ),
      );
      if (confirmar != true || !mounted) return;
      final exito = await vm.tomarPedidoAbastecimiento(pedidoId);
      if (exito && mounted) {
        _seleccionarFiltro('EN CURSO');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Pedido tomado en preparación.'),
            backgroundColor: _acento,
          ),
        );
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(vm.errorMessage ?? 'No se pudo tomar el pedido.'),
            backgroundColor: _acento,
          ),
        );
      }
    }
  }

  String _fechaHora(DateTime? fecha) {
    if (fecha == null) return '';
    String dos(int n) => n.toString().padLeft(2, '0');
    return '${dos(fecha.day)}/${dos(fecha.month)}/${fecha.year} • ${dos(fecha.hour)}:${dos(fecha.minute)}';
  }

  Widget _aviso(IconData icono, String titulo, String texto, Color color) =>
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.2)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icono, size: 20, color: color),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    titulo,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: color,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    texto,
                    style: const TextStyle(
                      fontSize: 12,
                      color: _textoSecundario,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );

  Future<void> _mostrarDialogoCancelar(PedidoAbastecimientoEntity item) async {
    await _mostrarDialogoMotivo(item, cancelar: true);
  }

  Future<bool> _mostrarDialogoRechazo(PedidoAbastecimientoEntity item) =>
      _mostrarDialogoMotivo(item, cancelar: false);

  Future<bool> _mostrarDialogoMotivo(
    PedidoAbastecimientoEntity item, {
    required bool cancelar,
  }) async {
    final opciones = cancelar
        ? [
            'Error en cantidad digitada',
            'Ítem equivocado',
            'Duplicado de turno',
            'Otro motivo',
          ]
        : [
            'Ruptura total de stock',
            'Medicamento en cuarentena',
            'Cancelación coordinada con Farmacia',
            'Solicitud duplicada o errónea',
            'Otro motivo',
          ];
    final vm = context.read<AlmacenViewModel>();
    final resultado = await _mostrarModal<String>(
      (_) => DialogoMotivoPedido(
        titulo: cancelar ? 'Cancelar solicitud' : 'Rechazar solicitud',
        color: _acento,
        mensaje:
            '${item.codigo}\n\n${cancelar ? 'La solicitud quedará archivada. Para corregir cantidades o medicamentos, cree una nueva solicitud.' : 'Se informará a Farmacia y el pedido quedará archivado con su motivo.'}',
        accion: cancelar ? 'Cancelar pedido' : 'Rechazar pedido',
        opciones: opciones,
        validar: (motivo) =>
            motivo.trim().isEmpty ? 'Escriba el motivo para continuar.' : null,
        ejecutar: (motivo) async {
          final exito = cancelar
              ? await vm.cancelarPedidoAbastecimiento(
                  pedidoId: item.id,
                  motivo: motivo,
                )
              : await vm.rechazarPedidoAbastecimiento(
                  pedidoId: item.id,
                  motivo: motivo,
                );
          return exito ? null : vm.errorMessage ?? 'Intente nuevamente.';
        },
      ),
    );
    if (resultado != null && mounted) {
      _seleccionarFiltro('ARCHIVADOS');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            cancelar
                ? 'Solicitud cancelada. Puede crear una nueva.'
                : 'Solicitud rechazada y archivada.',
          ),
          backgroundColor: _acento,
          action: cancelar
              ? SnackBarAction(
                  label: 'Crear nueva',
                  textColor: Colors.white,
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const CrearSolicitudAbastecimientoView(),
                    ),
                  ),
                )
              : null,
        ),
      );
    }
    return resultado != null;
  }

  Future<void> _mostrarDialogoRecepcion(PedidoAbastecimientoEntity item) async {
    bool abrirReporte = false;
    final cantidades = {
      for (final it in item.items)
        it.id: TextEditingController(text: '${it.cantidadDespachada}'),
    };
    final motivo = TextEditingController();
    final vm = context.read<AlmacenViewModel>();
    final form = GlobalKey<FormState>();
    bool devolver = false;
    bool guardando = false;
    String? error;
    final resultado = await _mostrarModal<bool>(
      (ctx) => StatefulBuilder(
        builder: (ctx, actualizar) {
          final totalDevuelto = devolver
              ? item.items.fold<int>(
                  0,
                  (total, it) =>
                      total +
                      max(
                        0,
                        it.cantidadDespachada -
                            (int.tryParse(cantidades[it.id]!.text) ??
                                it.cantidadDespachada),
                      ),
                )
              : 0;
          return PopScope(
            canPop: !guardando,
            child: AlertaAdaptable(
              backgroundColor: _blanco,
              surfaceTintColor: Colors.transparent,
              insetPadding: const EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 24,
              ),
              titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
              contentPadding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
              actionsPadding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
              actionsOverflowButtonSpacing: 12,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              title: Row(
                children: [
                  Icon(Icons.fact_check_outlined, color: _rojo),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Confirmar recepción física',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              content: SizedBox(
                width: 520,
                child: SingleChildScrollView(
                  child: Form(
                    key: form,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.codigo,
                          style: TextStyle(
                            color: _rojo,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Cuente físicamente las unidades. Solo lo aceptado quedará disponible en Farmacia; las diferencias requieren un motivo.',
                          style: TextStyle(
                            fontSize: 13,
                            color: _textoSecundario,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            ChoiceChip(
                              label: const Text('Aceptar conforme'),
                              showCheckmark: false,
                              avatar: const Icon(
                                Icons.check_circle_outline,
                                size: 18,
                              ),
                              selected: !devolver,
                              onSelected: guardando
                                  ? null
                                  : (_) => actualizar(() {
                                      devolver = false;
                                      error = null;
                                    }),
                            ),
                            ChoiceChip(
                              label: const Text('Devolver exceso'),
                              showCheckmark: false,
                              avatar: const Icon(
                                Icons.assignment_return_outlined,
                                size: 18,
                              ),
                              selected: devolver,
                              onSelected: guardando
                                  ? null
                                  : (_) => actualizar(() {
                                      devolver = true;
                                      error = null;
                                    }),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        ...item.items.map((it) {
                          final aceptado = devolver
                              ? int.tryParse(cantidades[it.id]!.text)
                              : it.cantidadDespachada;
                          return Container(
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: _grisBorde.withValues(alpha: 0.4),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: _grisBorde),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  it.nombreMedicamento,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 16,
                                  runSpacing: 6,
                                  children: [
                                    Text(
                                      'Despachado: ${it.cantidadDespachada}',
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                    Text(
                                      'Aceptado: ${aceptado ?? "—"}',
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                    Text(
                                      'Devuelto: ${aceptado == null ? "—" : max(0, it.cantidadDespachada - aceptado)}',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: devolver
                                            ? _rojo
                                            : _textoSecundario,
                                      ),
                                    ),
                                  ],
                                ),
                                if (devolver) ...[
                                  const SizedBox(height: 12),
                                  TextFormField(
                                    style: const TextStyle(
                                      fontSize: 14,
                                      color: _texto,
                                    ),
                                    controller: cantidades[it.id],
                                    enabled: !guardando,
                                    keyboardType: TextInputType.number,
                                    decoration: InputDecoration(
                                      labelText: 'Unidades aceptadas',
                                      isDense: false,
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(12),
                                        borderSide: const BorderSide(
                                          color: _grisBorde,
                                        ),
                                      ),
                                    ),
                                    onChanged: (_) => actualizar(() {}),
                                    validator: (texto) {
                                      final valor = int.tryParse(texto ?? '');
                                      if (valor == null ||
                                          valor < 0 ||
                                          valor > it.cantidadDespachada) {
                                        return 'Ingrese de 0 a ${it.cantidadDespachada} unidades.';
                                      }
                                      return null;
                                    },
                                  ),
                                ],
                              ],
                            ),
                          );
                        }),
                        if (devolver) ...[
                          _aviso(
                            Icons.assignment_return_rounded,
                            '$totalDevuelto unidades a devolver',
                            'Entregue físicamente el exceso a Almacén. Se registrará el retorno al inventario al confirmar.',
                            _rojo,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            style: const TextStyle(fontSize: 14, color: _texto),
                            controller: motivo,
                            enabled: !guardando,
                            maxLines: 2,
                            decoration: InputDecoration(
                              labelText: 'Motivo de devolución',
                              hintText:
                                  'Exceso solicitado por error de guardia',
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(color: _grisBorde),
                              ),
                            ),
                            validator: (texto) => (texto ?? '').trim().isEmpty
                                ? 'Indique el motivo de devolución.'
                                : null,
                          ),
                        ] else
                          _aviso(
                            Icons.verified_outlined,
                            'Recepción conforme',
                            'Se aceptarán todas las unidades despachadas y el pedido quedará completado.',
                            _rojo,
                          ),
                        if (error != null) ...[
                          const SizedBox(height: 12),
                          _aviso(
                            Icons.info_outline,
                            'Revise antes de continuar',
                            error!,
                            _rojo,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              actions: [
                if (item.despachoEnTransito)
                  OutlinedButton.icon(
                    onPressed: guardando
                        ? null
                        : () {
                            abrirReporte = true;
                            Navigator.of(ctx).pop(false);
                          },
                    icon: const Icon(Icons.report_problem_outlined),
                    label: const Text('Reportar diferencia'),
                  ),
                TextButton(
                  onPressed: guardando
                      ? null
                      : () => Navigator.of(ctx).pop(false),
                  child: const Text('Volver'),
                ),
                FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: _rojo),
                  icon: guardando
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Icon(
                          devolver
                              ? Icons.assignment_return_rounded
                              : Icons.check_circle_outline,
                          size: 18,
                        ),
                  label: Text(
                    devolver ? 'Confirmar devolución' : 'Aceptar conforme',
                  ),
                  onPressed: guardando
                      ? null
                      : () async {
                          if (!form.currentState!.validate()) {
                            return;
                          }
                          if (devolver && totalDevuelto == 0) {
                            actualizar(
                              () => error =
                                  'Reduzca la cantidad aceptada o seleccione Aceptar conforme.',
                            );
                            return;
                          }
                          actualizar(() {
                            guardando = true;
                            error = null;
                          });
                          final exito = devolver
                              ? await vm.confirmarRecepcionConAjuste(
                                  pedidoId: item.id,
                                  cantidadesAceptadas: {
                                    for (final it in item.items)
                                      it.id: int.parse(cantidades[it.id]!.text),
                                  },
                                  motivoObservacion: motivo.text.trim(),
                                )
                              : await vm.marcarConfirmacionFarmacia(item.id);
                          if (!ctx.mounted) return;
                          if (exito) {
                            Navigator.of(ctx).pop(true);
                          } else {
                            actualizar(() {
                              guardando = false;
                              error =
                                  vm.errorMessage ??
                                  'No se pudo confirmar la recepción.';
                            });
                          }
                        },
                ),
              ],
            ),
          );
        },
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 250));
    motivo.dispose();
    for (final controller in cantidades.values) {
      controller.dispose();
    }
    if (abrirReporte && mounted) {
      final registrado = await reportarDiferencia(context, item);
      if (registrado && mounted) await vm.cargarInventario();
      return;
    }
    if (resultado == true && mounted) {
      await _cargarStock();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            devolver
                ? 'Recepción completada con observación. Devolución registrada.'
                : 'Recepción conforme. Pedido completado.',
          ),
          backgroundColor: _acento,
        ),
      );
    }
  }

  /// Almacén elige la modalidad y confirma el despacho real de stock.
  Future<void> _mostrarDialogoDespacho(
    PedidoAbastecimientoEntity item,
    AlmacenLoaded loaded,
  ) async {
    int disponible(String medicamentoId) => loaded.inventario
        .where(
          (s) =>
              s.medicamento.id == medicamentoId &&
              s.areaCodigo == 'ALMACEN' &&
              s.lote.activo &&
              s.lote.diasParaVencer > 0,
        )
        .fold(0, (total, s) => total + s.cantidad);
    final cantidades = {
      for (final it in item.items)
        it.id: TextEditingController(
          text: '${min(it.cantidadSolicitada, disponible(it.medicamentoId))}',
        ),
    };
    final notas = TextEditingController();
    final form = GlobalKey<FormState>();
    final vm = context.read<AlmacenViewModel>();
    String modalidad = item.modalidadEntrega ?? 'RECOJO';
    bool guardando = false;
    bool hayFaltantes = item.items.any(
      (it) => disponible(it.medicamentoId) < it.cantidadSolicitada,
    );
    String? error;
    final resultado = await _mostrarModal<bool>(
      (ctx) => StatefulBuilder(
        builder: (ctx, actualizar) => PopScope(
          canPop: !guardando,
          child: AlertaAdaptable(
            backgroundColor: _blanco,
            surfaceTintColor: Colors.transparent,
            insetPadding: const EdgeInsets.symmetric(
              horizontal: 20,
              vertical: 24,
            ),
            titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
            contentPadding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
            actionsPadding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            actionsOverflowButtonSpacing: 12,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            title: Row(
              children: [
                Icon(Icons.local_shipping_outlined, color: _rojo),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Preparar despacho',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: 520,
              child: SingleChildScrollView(
                child: Form(
                  key: form,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.codigo,
                        style: TextStyle(
                          color: _rojo,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Indique las unidades alistadas y cómo llegarán a Farmacia.',
                        style: TextStyle(fontSize: 13, color: _textoSecundario),
                      ),
                      const SizedBox(height: 16),
                      if (hayFaltantes) ...[
                        _aviso(
                          Icons.inventory_2_outlined,
                          'Stock insuficiente para completar el pedido',
                          'Puede ajustar las unidades a despachar o rechazar la solicitud indicando un motivo.',
                          _azulMarino,
                        ),
                        const SizedBox(height: 16),
                      ],
                      ...item.items.map(
                        (it) => Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: _grisBorde.withValues(alpha: 0.4),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: _grisBorde),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                it.nombreMedicamento,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Solicitado: ${it.cantidadSolicitada}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: _textoSecundario,
                                ),
                              ),
                              const SizedBox(height: 12),
                              CantidadProducto(
                                cantidad:
                                    int.tryParse(cantidades[it.id]!.text) ?? 0,
                                minimo: 0,
                                maximo: disponible(it.medicamentoId),
                                color: _acento,
                                habilitada: !guardando,
                                etiqueta: 'Cantidad a despachar',
                                onChanged: (n) => actualizar(
                                  () => cantidades[it.id]!.text = '$n',
                                ),
                              ),
                              const SizedBox(height: 10),
                              _existencias(
                                it.medicamentoId,
                                cantidad:
                                    int.tryParse(cantidades[it.id]!.text) ?? 0,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Modalidad de entrega',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          ChoiceChip(
                            label: const Text('Farmacia recoge'),
                            showCheckmark: false,
                            avatar: const Icon(
                              Icons.directions_walk_rounded,
                              size: 18,
                            ),
                            selected: modalidad == 'RECOJO',
                            onSelected: guardando
                                ? null
                                : (_) => actualizar(() => modalidad = 'RECOJO'),
                          ),
                          ChoiceChip(
                            label: const Text('Almacén entrega'),
                            showCheckmark: false,
                            avatar: const Icon(
                              Icons.local_shipping_outlined,
                              size: 18,
                            ),
                            selected: modalidad == 'ENTREGA',
                            onSelected: guardando
                                ? null
                                : (_) =>
                                      actualizar(() => modalidad = 'ENTREGA'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        style: const TextStyle(fontSize: 14, color: _texto),
                        controller: notas,
                        enabled: !guardando,
                        maxLines: 2,
                        decoration: InputDecoration(
                          labelText: 'Observaciones de despacho (opcional)',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(color: _grisBorde),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      _aviso(
                        Icons.inventory_2_outlined,
                        'Confirmación de Almacén',
                        'Al confirmar se transfiere el stock y el pedido queda listo. Farmacia confirmará la recepción física.',
                        _rojo,
                      ),
                      if (error != null) ...[
                        const SizedBox(height: 12),
                        _aviso(
                          Icons.info_outline,
                          'No se pudo despachar',
                          error!,
                          _rojo,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: guardando
                    ? null
                    : () => Navigator.of(ctx).pop(false),
                child: const Text('Volver'),
              ),
              if (hayFaltantes)
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: _azulMarino,
                      foregroundColor: _blanco,
                    ),
                    icon: const Icon(Icons.highlight_off_rounded, size: 18),
                    label: const Text('Rechazar'),
                    onPressed: guardando
                        ? null
                        : () async {
                            actualizar(() => guardando = true);
                            final rechazado = await _mostrarDialogoRechazo(
                              item,
                            );
                            if (!ctx.mounted) return;
                            if (rechazado) {
                              Navigator.of(ctx).pop(false);
                            } else {
                              actualizar(() => guardando = false);
                            }
                          },
                  ),
                ),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: _rojo),
                  icon: guardando
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Icon(
                          modalidad == 'RECOJO'
                              ? Icons.inventory_2_outlined
                              : Icons.local_shipping_outlined,
                          size: 18,
                        ),
                  label: Text(
                    modalidad == 'RECOJO'
                        ? 'Marcar listo para recojo'
                        : 'Confirmar despacho',
                  ),
                  onPressed: guardando
                      ? null
                      : () async {
                          if (!form.currentState!.validate()) {
                            return;
                          }
                          final valores = {
                            for (final it in item.items)
                              it.id: int.parse(cantidades[it.id]!.text),
                          };
                          if (valores.values.every(
                            (cantidad) => cantidad == 0,
                          )) {
                            actualizar(
                              () => error =
                                  'No hay unidades a despachar. Si no puede atender el pedido, utilice Rechazar solicitud.',
                            );
                            return;
                          }
                          actualizar(() {
                            guardando = true;
                            error = null;
                          });
                          final exito = await vm.despacharPedidoAbastecimiento(
                            pedidoId: item.id,
                            cantidadesDespachadas: valores,
                            modalidadEntrega: modalidad,
                            notasDespacho: notas.text.trim(),
                          );
                          if (!ctx.mounted) return;
                          if (exito) {
                            Navigator.of(ctx).pop(true);
                          } else {
                            actualizar(() {
                              guardando = false;
                              error =
                                  vm.errorMessage ??
                                  'Actualice el stock e intente nuevamente.';
                              hayFaltantes =
                                  hayFaltantes ||
                                  error!.toLowerCase().contains('stock');
                            });
                          }
                        },
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 250));
    notas.dispose();
    for (final controller in cantidades.values) {
      controller.dispose();
    }
    if (resultado == true && mounted) {
      await _cargarStock();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'Pedido listo. Stock transferido y modalidad informada a Farmacia.',
          ),
          backgroundColor: _acento,
        ),
      );
    }
  }
}
