import 'package:flutter/material.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/fecha_peru.dart';
import '../../../../core/widgets/menu_modulos.dart';
import '../../../fichas/data/repositories/fichas_repository.dart';
import '../../data/dashboard_repository.dart';
import '../views/detalle_dashboard_view.dart';
import 'graficos_supervision.dart';

class AlertasInicioJefatura extends StatefulWidget {
  const AlertasInicioJefatura({super.key});
  @override
  State<AlertasInicioJefatura> createState() => _AlertasInicioState();
}

class _AlertasInicioState extends State<AlertasInicioJefatura> {
  Map<String, dynamic>? _datos;
  String? _error;
  bool _cargando = true;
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
      final datos = await const DashboardJefaturaRepository().alertas();
      if (mounted) {
        setState(() {
          _datos = datos;
          _cargando = false;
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

  Future<void> _abrir(String tipo, String titulo) async {
    final hoy = FechaPeru.calendario(DateTime.now());
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DetalleDashboardView(
          tipo: tipo,
          titulo: titulo,
          inicio: hoy,
          fin: hoy,
        ),
      ),
    );
    if (mounted) await _cargar();
  }

  Widget _tarjeta(
    String clave,
    String titulo,
    String nota,
    String tipo,
    IconData icono,
    Color color,
  ) => Material(
    color: color.withValues(alpha: .08),
    borderRadius: BorderRadius.circular(16),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: () => _abrir(tipo, titulo),
      child: Stack(
        children: [
          Positioned(
            right: -18,
            bottom: -22,
            child: IgnorePointer(
              child: Icon(
                icono,
                size: 145,
                color: color.withValues(alpha: .12),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(icono, color: color, size: 24),
                    const Spacer(),
                    Icon(Icons.north_east_rounded, color: color, size: 18),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  '${numeroDashboard(_datos![clave])}',
                  style: TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w700,
                    color: color,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  titulo,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: color,
                  ),
                ),
                const SizedBox(height: 4),
                Text(nota, style: const TextStyle(fontSize: 11)),
              ],
            ),
          ),
        ],
      ),
    ),
  );
  @override
  Widget build(BuildContext context) => SeccionMenu(
    titulo: 'Alertas actuales de inventario',
    icono: Icons.health_and_safety_outlined,
    color: AppColors.jefaturaColor,
    accion: IconButton(
      tooltip: 'Actualizar alertas',
      onPressed: _cargando ? null : _cargar,
      icon: const Icon(Icons.refresh_rounded, color: Colors.white),
    ),
    children: [
      if (_cargando)
        const Padding(
          padding: EdgeInsets.all(20),
          child: Center(
            child: CircularProgressIndicator(color: AppColors.jefaturaColor),
          ),
        )
      else if (_error != null)
        Text(_error!)
      else ...[
        CuadriculaPanel(
          esResumen: true,
          children: [
            _tarjeta(
              'critico',
              'Stock crítico',
              'Productos por ubicación',
              'CRITICO',
              Icons.inventory_2_outlined,
              const Color(0xFFE65100),
            ),
            _tarjeta(
              'fefo',
              'Próximos a vencer',
              'Vencen en 30 días',
              'FEFO',
              Icons.event_available_outlined,
              const Color(0xFF9A6700),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: _tarjeta(
            'vencidos',
            'Lotes vencidos',
            'Con existencias físicas',
            'VENCIDOS',
            Icons.event_busy_outlined,
            const Color(0xFFC62828),
          ),
        ),
        const SizedBox(height: 10),
        const Text(
          'Existencias actuales · independientes del mes seleccionado',
          style: TextStyle(fontSize: 11),
        ),
      ],
    ],
  );
}
