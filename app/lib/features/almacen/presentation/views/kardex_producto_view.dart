import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/tema_pedidos.dart';
import '../../../../core/widgets/diseno_adaptable.dart';
import '../../../../core/widgets/menu_modulos.dart';
import '../../../auth/presentation/viewmodels/auth_viewmodel.dart';
import '../../../auth/domain/entities/user_entity.dart';
import '../../../fichas/data/repositories/fichas_repository.dart';
import '../../data/repositories/kardex_repository.dart';
import '../../domain/entities/stock_ubicacion_entity.dart';
import '../widgets/kardex_presentacion.dart';
import 'ingresos_correcciones_view.dart';
import 'movimientos_kardex_view.dart';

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
                    CabeceraProductoKardex(producto: _producto!, color: _color),
                    const SizedBox(height: 14),
                    SeccionMenu(
                      titulo: 'Existencias actuales',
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
                          'Stock físico · ${_producto!['unidad_presentacion']} · ${_lotes.length} lotes',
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
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final f in {
                              'TODOS': 'Todos',
                              'CON_STOCK': 'Con existencias',
                              'AGOTADOS': 'Agotados',
                              'VENCIDOS': 'Vencidos',
                            }.entries)
                              ChoiceChip(
                                label: Text(f.value),
                                selected: _filtro == f.key,
                                onSelected: (_) =>
                                    setState(() => _filtro = f.key),
                              ),
                          ],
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
        ? 'Vencido / no dispensable'
        : dias <= 30
        ? 'Próximo a vencer'
        : 'Vigente';
    final semantico = dias <= 30 ? AppColors.error : _color;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _color.withValues(alpha: .20)),
      ),
      child: ExpansionTile(
        maintainState: true,
        initiallyExpanded: _lotes.length == 1,
        tilePadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        title: Text(
          'Lote ${l['numero_lote']}',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: _color,
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 6),
            Text(
              'Vence ${fechaKardex(l['fecha_vencimiento'])}',
              style: const TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 5),
            Text(estado, style: TextStyle(fontSize: 12, color: semantico)),
            const SizedBox(height: 8),
            Text(
              'Almacén ${l['almacen_fisico']} · Farmacia ${l['farmacia_fisico']} · Tránsito ${l['en_transito']}',
              style: const TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 16,
              runSpacing: 6,
              children: [
                Text(
                  'Compra: ${importeKardex(l['precio_compra'])}',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: _color,
                  ),
                ),
                Text(
                  'Venta: ${importeKardex(l['precio_venta'])}',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: _color,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Precios por ${_producto!['unidad_presentacion']}',
              style: const TextStyle(fontSize: 12),
            ),
          ],
        ),
        children: [
          const SizedBox(height: 12),
          StockKardex(
            almacen: enteroKardex(l['almacen_fisico']),
            farmacia: enteroKardex(l['farmacia_fisico']),
            transito: enteroKardex(l['en_transito']),
            color: _color,
          ),
          const SizedBox(height: 12),
          _dato('Ingreso', fechaKardex(l['fecha_ingreso'], hora: true)),
          if (l['fecha_fabricacion'] != null)
            _dato('Fabricación', fechaKardex(l['fecha_fabricacion'])),
          if (l['proveedor'] != null) _dato('Proveedor', '${l['proveedor']}'),
          if (l['justificacion'] != null)
            _dato('Motivo del ingreso', '${l['justificacion']}'),
          Align(
            alignment: Alignment.centerLeft,
            child: CodigoKardex(
              codigo: l['num_boleta']?.toString(),
              color: _color,
            ),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: CodigoKardex(
              codigo: l['numero_lote']?.toString(),
              color: _color,
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: FilledButton.tonalIcon(
              onPressed: () => _movimientos(l['id'] as String),
              icon: const Icon(Icons.history_rounded),
              label: const Text('Ver movimientos de este lote'),
            ),
          ),
          if (!_lectura) ...[
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: FilledButton.tonalIcon(
                onPressed: () => _corregir(l),
                icon: const Icon(Icons.edit_note_rounded),
                label: const Text('Corregir ingreso con motivo'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _dato(String titulo, String valor) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: Text(titulo, style: const TextStyle(fontSize: 12))),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            valor,
            textAlign: TextAlign.end,
            style: const TextStyle(fontSize: 13),
          ),
        ),
      ],
    ),
  );
}
