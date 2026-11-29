import 'package:flutter/material.dart';
import '../../../../core/theme/tema_area.dart';
import '../../../../core/widgets/selector_productos_multiple.dart';
import '../../../administracion/presentation/widgets/catalogo_estilo.dart';
import '../../domain/entities/ficha_catalogo_entities.dart';
import '../../domain/ficha_borrador.dart';

/// Selección múltiple individual: cada cantidad respeta el stock de Farmacia.
class SelectorItemFichaDialog extends StatelessWidget {
  final List<MedicamentoStockFicha> catalogo;
  final String categoriaInicial;
  final Set<String> idsYaSeleccionados;
  final TemaArea tema;
  const SelectorItemFichaDialog({
    super.key,
    required this.catalogo,
    required this.tema,
    this.categoriaInicial = 'MEDICAMENTO',
    this.idsYaSeleccionados = const {},
  });

  @override
  Widget build(BuildContext context) => Theme(
    data: CatalogoEstilo.tema(context, area: tema),
    child: SelectorProductosMultiple(
      tema: tema,
      idsYaSeleccionados: idsYaSeleccionados,
      limitarPorStock: true,
      iniciarEnInsumos: categoriaInicial == 'DISPOSITIVO_MEDICO',
      aviso:
          'Selecciona productos con stock en Farmacia. Las cantidades se validan nuevamente al registrar la ficha.',
      buscar: (consulta) async {
        final q = consulta.trim().toLowerCase();
        return catalogo
            .where(
              (m) =>
                  '${m.nombre} ${m.principioActivo ?? ''} ${m.presentacion ?? ''} ${m.laboratorio ?? ''}'
                      .toLowerCase()
                      .contains(q),
            )
            .map(
              (m) => ProductoParaSeleccion(
                id: m.id,
                nombre: m.nombre,
                presentacion: m.presentacion,
                laboratorio: m.laboratorio,
                farmacia: m.farmaciaDisponible,
                almacen: m.almacenDisponible,
                transito: m.enTransito,
                activo: m.activo,
              ),
            )
            .toList();
      },
      onGuardar: (seleccion) {
        final porId = {for (final m in catalogo) m.id: m};
        Navigator.pop(
          context,
          seleccion.map((item) {
            final med = porId[item.producto.id]!;
            return FichaItemBorrador(
              medicamentoId: med.id,
              nombreComercial: med.nombre,
              presentacion: med.presentacion,
              laboratorio: med.laboratorio,
              unidad: med.unidad,
              categoriaItem: item.esInsumo
                  ? 'DISPOSITIVO_MEDICO'
                  : 'MEDICAMENTO',
              cantidad: item.cantidad,
              farmaciaDisponible: med.farmaciaDisponible,
              precioKairos: med.precioKairos,
              origenKit: false,
              activo: med.activo,
            );
          }).toList(),
        );
      },
    ),
  );
}
