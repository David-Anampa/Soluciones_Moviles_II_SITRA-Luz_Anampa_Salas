import 'package:flutter/material.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/tema_area.dart';
import '../../../../core/widgets/menu_modulos.dart';
import '../../../fichas/domain/entities/ficha_catalogo_entities.dart';

typedef ResumenPedidosArea = ({AreaFicha area, int enAtencion, int listas});

class ResumenPedidosAreas extends StatelessWidget {
  final List<ResumenPedidosArea> areas;
  final bool cargando;
  final String? error;
  final VoidCallback onActualizar;
  final void Function(String area, String estado) onAbrir;

  const ResumenPedidosAreas({
    super.key,
    required this.areas,
    required this.cargando,
    required this.error,
    required this.onActualizar,
    required this.onAbrir,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CabeceraMenu(
          titulo: 'Pedidos de mis áreas',
          icono: Icons.assignment_outlined,
          color: AppColors.enfermeriaColor,
          accion: IconButton(
            tooltip: 'Actualizar pedidos',
            onPressed: cargando ? null : onActualizar,
            color: Colors.white,
            disabledColor: Colors.white54,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ),
        const SizedBox(height: 14),
        if (cargando && areas.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(
              child: CircularProgressIndicator(
                color: AppColors.enfermeriaColor,
              ),
            ),
          ),
        if (error != null)
          TextButton.icon(
            onPressed: cargando ? null : onActualizar,
            icon: const Icon(Icons.sync_problem_rounded),
            label: Text(
              areas.isEmpty
                  ? 'No se pudieron consultar los pedidos. Reintentar'
                  : 'Datos anteriores · Reintentar actualización',
            ),
            style: TextButton.styleFrom(
              foregroundColor: AppColors.enfermeriaColor,
            ),
          ),
        if (!cargando && error == null && areas.isEmpty)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text('No tienes áreas asignadas para consultar pedidos.'),
          ),
        CuadriculaPanel(
          esResumen: true,
          children: [for (final resumen in areas) _tarjeta(resumen)],
        ),
      ],
    ),
  );

  Widget _tarjeta(ResumenPedidosArea resumen) {
    final color = TemaArea.desde(resumen.area.temaColor).principal;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: .22)),
      ),
      child: Stack(
        children: [
          Positioned(
            top: -8,
            right: -12,
            child: ExcludeSemantics(
              child: Icon(
                Icons.local_hospital_outlined,
                size: 100,
                color: color.withValues(alpha: .07),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 62),
                  child: Text(
                    resumen.area.nombre,
                    style: TextStyle(
                      color: color,
                      fontSize: 14,
                      height: 1.4,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                _contador(
                  resumen.area,
                  'En atención',
                  resumen.enAtencion,
                  'EN_ATENCION',
                  Icons.pending_actions_rounded,
                  color,
                  false,
                ),
                const SizedBox(height: 8),
                _contador(
                  resumen.area,
                  'Listos para recoger',
                  resumen.listas,
                  'LISTO_PARA_RECOJO',
                  Icons.shopping_bag_outlined,
                  color,
                  resumen.listas > 0,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _contador(
    AreaFicha area,
    String titulo,
    int cantidad,
    String estado,
    IconData icono,
    Color color,
    bool destacado,
  ) => Material(
    color: destacado ? color : color.withValues(alpha: .08),
    borderRadius: BorderRadius.circular(10),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: () => onAbrir(area.codigo, estado),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icono, size: 20, color: destacado ? Colors.white : color),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '$cantidad',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: destacado ? Colors.white : color,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              titulo,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: destacado ? Colors.white : color,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
