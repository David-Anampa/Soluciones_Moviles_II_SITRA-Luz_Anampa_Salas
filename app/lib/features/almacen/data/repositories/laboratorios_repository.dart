import 'package:supabase_flutter/supabase_flutter.dart';

class LaboratorioCatalogo {
  final String id, nombre;
  const LaboratorioCatalogo({required this.id, required this.nombre});
}

class LaboratoriosRepository {
  Future<List<LaboratorioCatalogo>> listar() async {
    final rows = await Supabase.instance.client.rpc('listar_laboratorios');
    return (rows as List)
        .map(
          (r) => LaboratorioCatalogo(
            id: r['id'] as String,
            nombre: r['nombre'] as String,
          ),
        )
        .toList();
  }

  Future<void> guardar(String nombre, {String? id}) async {
    await Supabase.instance.client.rpc(
      'guardar_laboratorio',
      params: {'p_nombre': nombre, 'p_id': id},
    );
  }
}
