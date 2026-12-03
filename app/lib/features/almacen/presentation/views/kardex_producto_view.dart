import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/paleta_alertas_stock.dart';
import '../../../../core/theme/tema_pedidos.dart';
import '../../../../core/widgets/diseno_adaptable.dart';
import '../../../../core/widgets/menu_modulos.dart';
import '../../../../core/widgets/mensajes_app.dart';
import '../../../auth/presentation/viewmodels/auth_viewmodel.dart';
import '../../../auth/domain/entities/user_entity.dart';
import '../../../fichas/data/repositories/fichas_repository.dart';
import '../../data/repositories/kardex_repository.dart';
import '../../domain/entities/stock_ubicacion_entity.dart';
import '../widgets/kardex_presentacion.dart';
import 'ingresos_correcciones_view.dart';
import 'movimientos_kardex_view.dart';
import '../widgets/editar_costo_lote.dart';

class KardexProductoView extends StatefulWidget {
  final StockUbicacionEntity? producto;
  final String? medicamentoId;
  final bool soloLectura;
  const KardexProductoView({
    super.key,
    this.producto,
    this.medicamentoId,
    this.soloLectura = false,
  }) : assert(producto != null || medicamentoId != null);
  @override
  State<KardexProductoView> createState() => _KardexProductoState();
}

class _KardexProductoState extends State<KardexProductoView> {
  final _repo = const KardexRepository();
  Map<String, dynamic>? _producto;
  List<Map<String, dynamic>> _lotes = [];
  List<DateTime> _meses = [];
  bool _cargando = true;
  String? _error;
  String _filtro = 'TODOS';
  String get _id => widget.medicamentoId ?? widget.producto!.id;
  bool get _lectura =>
      widget.soloLectura ||
      ![
        'ADMINISTRADOR',
        'ALMACEN',
      ].contains(context.read<AuthViewModel>().currentUser?.rol.dbValue);
  String get _rol =>
      widget.soloLectura ||
          context.read<AuthViewModel>().currentUser?.rol.dbValue ==
              'JEFATURA_FARMACIA'
      ? 'JEFATURA_FARMACIA'
      : 'ALMACEN';
  Color get _color => TemaPedidos.colorRol(_rol);
  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    setState(() {
      _cargando = true;
      _error = null;
    });
    try {
      final datos = await _repo.producto(_id);
      if (mounted) {
        setState(() {
          _producto = Map<String, dynamic>.from(datos['producto'] as Map);
          _lotes = (datos['lotes'] as List)
              .map((l) => Map<String, dynamic>.from(l as Map))
              .toList();
          _cargando = false;
          _meses = (datos['meses'] as List)
              .map((m) => DateTime.parse(m as String))
              .toList();
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = FichasRepository.mensajeError(e);
          _cargando = false;
        });
      }
    }
  }

  int _sumar(String campo) =>
      _lotes.fold(0, (s, l) => s + enteroKardex(l[campo]));
  bool _coincideLote(Map<String, dynamic> lote) {
    final total =
        enteroKardex(lote['almacen_fisico']) +
        enteroKardex(lote['farmacia_fisico']) +
        enteroKardex(lote['en_transito']);
    return _filtro == 'TODOS' ||
        (_filtro == 'CON_STOCK' && total > 0) ||
        (_filtro == 'AGOTADOS' && total == 0) ||
        (_filtro == 'VENCIDOS' && enteroKardex(lote['dias_vencimiento']) <= 0);
  }

  Future<void> _movimientos([String? lote]) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => MovimientosKardexView(
          producto: _producto!,
          lotes: _lotes,
          loteInicial: lote,
          rolVisual: _rol,
          meses: _meses,
        ),
      ),
    );
    if (mounted) await _cargar();
  }

  Future<void> _corregir(Map<String, dynamic> lote) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            IngresosCorreccionesView(loteIdInicial: lote['id'] as String),
      ),
    );
    if (mounted) await _cargar();
  }

  @override
  Widget build(BuildContext context) => Theme(
    data: TemaPedidos.aplicar(context, _rol),
    child: Builder(
      builder: (context) => Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: const Text('Kardex del producto'),
          actions: [
            IconButton(
              tooltip: 'Actualizar existencias y lotes',
              onPressed: _cargando ? null : _cargar,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),
        body: SafeArea(
          child: ContenidoAdaptable(
            padding: EdgeInsets.zero,
            child: RefreshIndicator(
              onRefresh: _cargar,
              color: _color,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (_cargando)
                    const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (_error != null)
                    SeccionMenu(
                      titulo: 'Consulta no disponible',
                      icono: Icons.cloud_off_outlined,
                      color: _color,
                      children: [
                        Text(_error!),
                        FilledButton(
                          onPressed: _cargar,
                          child: const Text('Reintentar'),
                        ),
                      ],
                    )
                  else if (_producto != null) ...[
                    CabeceraProductoKardex(
                      producto: _producto!,
                      color: _color,
                      cantidadLotes: _lotes.length,
                    ),
                    const SizedBox(height: 14),
                    SeccionMenu(
                      titulo: 'Existencias del producto',
                      icono: Icons.warehouse_outlined,
                      color: _color,
                      children: [
                        StockKardex(
                          almacen: _sumar('almacen_fisico'),
                          farmacia: _sumar('farmacia_fisico'),
                          transito: _sumar('en_transito'),
                          color: _color,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Stock físico · ${_producto!['unidad_presentacion']}',
                          style: const TextStyle(fontSize: 12),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Disponibles: Almacén ${_sumar('almacen_disponible')} · Farmacia ${_sumar('farmacia_disponible')}',
                          style: const TextStyle(fontSize: 12),
                        ),
                        if (_lotes.any(
                          (l) => l['pendiente_conciliacion'] == true,
                        ))
                          const Text(
                            'Hay un traslado anterior pendiente de conciliación.',
                            style: TextStyle(color: AppColors.error),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    FilledButton.icon(
                      onPressed: () => _movimientos(),
                      icon: const Icon(Icons.history_rounded),
                      label: const Text('Ver movimientos del producto'),
                    ),
                    const SizedBox(height: 14),
                    SeccionMenu(
                      titulo: 'Lotes por vencimiento',
                      icono: Icons.inventory_2_outlined,
                      color: _color,
                      children: [
                        FiltrosKardex(
                          valor: _filtro,
                          color: _color,
                          opciones: const [
                            ('TODOS', 'Todos', Icons.apps_rounded),
                            ('CON_STOCK', 'Stock', Icons.inventory_2_outlined),
                            (
                              'AGOTADOS',
                              'Agotados',
                              Icons.remove_shopping_cart_outlined,
                            ),
                            ('VENCIDOS', 'Vencidos', Icons.event_busy_outlined),
                          ],
                          onChanged: (v) => setState(() => _filtro = v),
                        ),
                        const SizedBox(height: 12),
                        if (_lotes.isEmpty)
                          const Text(
                            'Este producto aún no tiene lotes registrados.',
                          ),
                        if (_lotes.isNotEmpty && !_lotes.any(_coincideLote))
                          const Text(
                            'No hay lotes que coincidan con este filtro.',
                          ),
                        for (final l in _lotes.where(_coincideLote))
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: _lote(l),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _lote(Map<String, dynamic> l) {
    final dias = enteroKardex(l['dias_vencimiento']);
    final estado = l['activo'] != true
        ? 'Deshabilitado'
        : dias <= 0
        ? 'No dispensable'
        : dias <= 30
        ? 'Vence en $dias días'
        : 'Vigente';
    final semantico = l['activo'] != true
        ? const Color(0xFF64646D)
        : dias <= 0
        ? AppColors.error
        : dias <= 30
        ? PaletaAlertasStock.fefo
        : _color;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _color.withValues(alpha: .18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: CodigoKardex(
                    codigo: l['numero_lote']?.toString(),
                    etiqueta: 'Lote ${l['numero_lote']}',
                    color: _color,
                  ),
                ),
              ),
              if (!_lectura)
                IconButton.filledTonal(
                  tooltip: 'Editar costo del lote',
                  onPressed: () async {
                    final cambio = await showDialog<bool>(
                      context: context,
                      barrierDismissible: false,
                      builder: (_) =>
                          EditarCostoLote(medicamentoId: _id, lote: l),
                    );
                    if (cambio == true && mounted) {
                      MensajesApp.mostrar(context, 'Costo corregido.');
                      await _cargar();
                    }
                  },
                  icon: const Icon(Icons.edit_outlined),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: semantico.withValues(alpha: .08),
              borderRadius: BorderRadius.circular(12),
              border: Border(left: BorderSide(color: semantico, width: 4)),
            ),
            child: Row(
              children: [
                Icon(Icons.event_outlined, color: semantico, size: 28),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Vencimiento · ${fechaKardex(l['fecha_vencimiento'])}',
                        style: TextStyle(
                          color: semantico,
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                      Text(
                        estado,
                        style: TextStyle(color: semantico, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // Saldos del lote en una franja compacta: no repetir las tarjetas del producto.
          Wrap(
            spacing: 14,
            runSpacing: 8,
            children: [
              for (final d in [
                (Icons.warehouse_outlined, 'Almacén', 'almacen_fisico'),
                (Icons.local_pharmacy_outlined, 'Farmacia', 'farmacia_fisico'),
                (Icons.local_shipping_outlined, 'En tránsito', 'en_transito'),
              ])
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(d.$1, size: 17, color: _color),
                    const SizedBox(width: 5),
                    Text(
                      '${d.$2}: ${enteroKardex(l[d.$3])}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 12),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _precio(
                    'Compra / unidad',
                    l['precio_compra'],
                    Icons.shopping_bag_outlined,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _precio(
                    'Venta / unidad',
                    l['precio_venta'],
                    Icons.sell_outlined,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.schedule_rounded, size: 18, color: _color),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  'Ingreso: ${fechaKardex(l['fecha_ingreso'], hora: true, separadorHora: ' - ')}',
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ],
          ),
          if (l['num_boleta']?.toString().trim().isNotEmpty == true)
            Align(
              alignment: Alignment.centerLeft,
              child: CodigoKardex(
                codigo: l['num_boleta'].toString(),
                color: _color,
              ),
            ),
          const SizedBox(height: 10),
          FilledButton.tonalIcon(
            onPressed: () => _movimientos(l['id'] as String),
            icon: const Icon(Icons.history_rounded),
            label: const Text('Ver movimientos'),
          ),
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            childrenPadding: const EdgeInsets.only(top: 8),
            title: Text(
              'Datos del ingreso',
              style: TextStyle(fontSize: 13, color: _color),
            ),
            children: [
              if (l['fecha_fabricacion'] != null)
                _dato('Fabricación', fechaKardex(l['fecha_fabricacion'])),
              if (l['proveedor'] != null)
                _dato('Proveedor', '${l['proveedor']}'),
              if (l['justificacion'] != null)
                _dato('Motivo del ingreso', '${l['justificacion']}'),
              if (!_lectura)
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.tonalIcon(
                    onPressed: () => _corregir(l),
                    icon: const Icon(Icons.edit_note_rounded),
                    label: const Text('Corregir cantidad con motivo'),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _precio(String titulo, Object? valor, IconData icono) => Container(
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: _color.withValues(alpha: .05),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icono, size: 17, color: _color),
            const SizedBox(width: 5),
            Expanded(child: Text(titulo, style: const TextStyle(fontSize: 12))),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          importeKardex(valor),
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: _color,
          ),
        ),
      ],
    ),
  );

  Widget _dato(String titulo, String valor) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(titulo, style: const TextStyle(fontSize: 12)),
        const SizedBox(height: 3),
        Text(valor, style: const TextStyle(fontSize: 13)),
      ],
    ),
  );
}
