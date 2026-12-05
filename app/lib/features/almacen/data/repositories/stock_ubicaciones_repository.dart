import 'package:supabase_flutter/supabase_flutter.dart';
import '../../domain/entities/stock_ubicacion_entity.dart';
import '../../../fichas/domain/entities/ficha_catalogo_entities.dart';

class RecepcionesAreaConsulta {
  final List<AreaFicha> areas;
  final String? area;
  final Map<String, int> recibidos;
  RecepcionesAreaConsulta(Map<String, dynamic> datos)
    : areas = (datos['areas'] as List)
          .map((a) => AreaFicha.fromMap(Map<String, dynamic>.from(a as Map)))
          .toList(),
      area = datos['area'] as String?,
      recibidos = (datos['recibidos'] as Map).map(
        (id, cantidad) => MapEntry(id as String, (cantidad as num).toInt()),
      );
}

/// Lee únicamente cantidades reales; una falta de conexión nunca genera stock ficticio.
class StockUbicacionesRepository {
  final SupabaseClient? client;
  const StockUbicacionesRepository({this.client});
  Future<RecepcionesAreaConsulta> consultarArea({String? area}) async {
    final datos = await (client ?? Supabase.instance.client).rpc(
      'consultar_recepciones_area_existencias',
      params: {'p_area': area},
    );
    return RecepcionesAreaConsulta(Map<String, dynamic>.from(datos as Map));
  }

  Future<List<DateTime>> mesesAbastecimiento(String origen) async {
    final datos = await (client ?? Supabase.instance.client).rpc(
      'meses_disponibles_pedidos',
      params: {'p_tipo': 'ABASTECIMIENTO', 'p_origen': origen},
    );
    return (datos as List).map((d) => DateTime.parse(d as String)).toList();
  }

  Future<List<StockUbicacionEntity>> cargar({
    bool incluirLaboratorio = false,
  }) async {
    final datos = <StockUbicacionEntity>[];
    final db = client ?? Supabase.instance.client;
    final laboratorios = <String, String>{};
    if (incluirLaboratorio) {
      for (var offset = 0; ; offset += 500) {
        final rows = await db
            .from('medicamentos')
            .select('id,laboratorio')
            .order('id')
            .range(offset, offset + 499);
        for (final row in rows) {
          laboratorios[row['id'] as String] =
              (row['laboratorio'] as String? ?? '').trim();
        }
        if (rows.length < 500) break;
      }
    }
    for (var desde = 0; ; desde += 200) {
      final rows = await db.rpc(
        'consultar_stock_ubicaciones',
        params: {'p_busqueda': '', 'p_desde': desde, 'p_limite': 200},
      );
      final page = (rows as List).cast<Map<String, dynamic>>();
      datos.addAll(
        page.map(
          (m) => StockUbicacionEntity.fromMap({
            ...m,
            'laboratorio': laboratorios[m['medicamento_id']] ?? '',
          }),
        ),
      );
      if (page.length < 200) break;
    }
    return datos;
  }
}
