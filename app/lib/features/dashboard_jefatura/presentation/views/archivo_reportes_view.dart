import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/tema_pedidos.dart';
import '../../../../core/widgets/diseno_adaptable.dart';
import '../../../../core/widgets/menu_modulos.dart';
import '../../../../core/widgets/mensajes_app.dart';
import '../../../fichas/data/repositories/fichas_repository.dart';

class ArchivoReportesView extends StatefulWidget {
  const ArchivoReportesView({super.key});
  @override
  State<ArchivoReportesView> createState() => _ArchivoState();
}

class _ArchivoState extends State<ArchivoReportesView>
    with WidgetsBindingObserver {
  final _correo = TextEditingController();
  final _db = Supabase.instance.client;
  Map<String, dynamic>? _estado;
  List<Map<String, dynamic>>? _accesos;
  String? _error;
  bool _cargando = true, _ocupado = false;
  static const _color = AppColors.jefaturaColor;
  bool get _conectado => _estado?['conectado'] == true;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _cargar();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _correo.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_ocupado && !_cargando) {
      _cargar();
    }
  }

  Future<Map<String, dynamic>> _accion(String accion, {String? correo}) async {
    try {
      final r = await _db.functions.invoke(
        'drive-central',
        body: {'accion': accion, if (correo != null) 'correo': correo},
      );
      final datos = Map<String, dynamic>.from(r.data as Map);
      if (datos['error'] != null) throw Exception(datos['error']);
      return datos;
    } on FunctionException catch (e) {
      final detalle = e.details;
      throw Exception(
        detalle is Map
            ? detalle['error'] ?? 'No se pudo completar la operación.'
            : 'No se pudo contactar con el archivo central.',
      );
    }
  }

  Future<void> _cargar() async {
    if (_cargando && _estado != null) return;
    setState(() {
      _cargando = true;
      _error = null;
    });
    try {
      final estado = Map<String, dynamic>.from(
        await _db.rpc('estado_drive_central') as Map,
      );
      if (mounted) {
        setState(() {
          _estado = estado;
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

  Future<void> _ejecutar(Future<void> Function() tarea) async {
    if (_ocupado) return;
    setState(() => _ocupado = true);
    try {
      await tarea();
    } catch (e) {
      if (mounted) {
        MensajesApp.mostrar(
          context,
          FichasRepository.mensajeError(e),
          tipo: TipoMensaje.error,
        );
      }
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Future<void> _abrir(Uri url) async {
    if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
      throw Exception('No se pudo abrir el navegador.');
    }
  }

  Future<void> _conectar() => _ejecutar(() async {
    final datos = await _accion('conectar');
    final url = Uri.parse(datos['url'] as String);
    if (url.scheme != 'https' || url.host != 'accounts.google.com') {
      throw Exception('Dirección de autorización no válida.');
    }
    await _abrir(url);
  });
  Future<void> _listarAccesos() => _ejecutar(() async {
    final datos = await _accion('accesos');
    if (mounted) {
      setState(
        () => _accesos = (datos['accesos'] as List)
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList(),
      );
    }
  });
  Future<void> _compartir() async {
    final correo = _correo.text.trim().toLowerCase();
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(correo) ||
        correo.length > 254) {
      MensajesApp.mostrar(
        context,
        'Escribe un correo válido.',
        tipo: TipoMensaje.advertencia,
      );
      return;
    }
    final si = await MensajesApp.confirmar(
      context,
      titulo: 'Compartir archivo central',
      accion: 'Compartir',
      colorModulo: _color,
      iconoAccion: Icons.person_add_alt_1_rounded,
      mensaje:
          '$correo podrá consultar y descargar todos los reportes de esta carpeta, incluidos los que se añadan después. No podrá modificarlos. La acción quedará en auditoría.',
    );
    if (!si || !mounted) return;
    await _ejecutar(() async {
      final datos = await _accion('compartir', correo: correo);
      if (!mounted) return;
      _correo.clear();
      setState(() => _accesos = null);
      MensajesApp.mostrar(context, '${datos['mensaje']}');
    });
  }

  @override
  Widget build(BuildContext context) => Theme(
    data: TemaPedidos.aplicar(context, 'JEFATURA_FARMACIA'),
    child: Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Archivo de reportes'),
        actions: [
          IconButton(
            tooltip: 'Actualizar conexión',
            onPressed: _cargando || _ocupado ? null : _cargar,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: ContenidoAdaptable(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_cargando)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(
                      child: CircularProgressIndicator(color: _color),
                    ),
                  ),
                if (_error != null)
                  MensajesApp.nota(_error!, tipo: TipoMensaje.error),
                if (_estado != null) ...[
                  SeccionMenu(
                    titulo: 'Carpeta central',
                    icono: Icons.folder_shared_outlined,
                    color: _color,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: _color.withValues(alpha: .07),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.cloud_done_outlined,
                              size: 44,
                              color: _color,
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'SITRA-Luz',
                                    style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w700,
                                      color: _color,
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  Text('${_estado!['propietario']}'),
                                  const SizedBox(height: 5),
                                  Text(
                                    _conectado
                                        ? 'Cuenta autorizada'
                                        : 'Pendiente de autorización',
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      FilledButton.icon(
                        onPressed: _ocupado ? null : _conectar,
                        icon: const Icon(Icons.link_rounded),
                        label: Text(
                          _conectado
                              ? 'Volver a autorizar cuenta'
                              : 'Conectar cuenta central',
                        ),
                      ),
                      if (_conectado) ...[
                        const SizedBox(height: 10),
                        FilledButton.tonalIcon(
                          onPressed: _ocupado
                              ? null
                              : () => _ejecutar(
                                  () => _abrir(
                                    Uri.https(
                                      'drive.google.com',
                                      '/drive/folders/${_estado!['carpeta_id']}',
                                    ),
                                  ),
                                ),
                          icon: const Icon(Icons.folder_open_rounded),
                          label: const Text('Abrir carpeta'),
                        ),
                      ] else ...[
                        const SizedBox(height: 10),
                        const Text(
                          'Selecciona la cuenta propietaria en Google. Al terminar, regresa a esta vista y pulsa Actualizar.',
                          style: TextStyle(fontSize: 12),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 16),
                  SeccionMenu(
                    titulo: 'Compartir acceso',
                    icono: Icons.people_outline_rounded,
                    color: _color,
                    children: [
                      TextField(
                        controller: _correo,
                        enabled: _conectado && !_ocupado,
                        keyboardType: TextInputType.emailAddress,
                        autocorrect: false,
                        decoration: const InputDecoration(
                          labelText: 'Correo del destinatario',
                          prefixIcon: Icon(Icons.alternate_email_rounded),
                        ),
                      ),
                      const SizedBox(height: 14),
                      FilledButton.icon(
                        onPressed: _conectado && !_ocupado ? _compartir : null,
                        icon: const Icon(Icons.person_add_alt_1_rounded),
                        label: const Text('Compartir como lector'),
                      ),
                      const SizedBox(height: 10),
                      FilledButton.tonalIcon(
                        onPressed: _conectado && !_ocupado
                            ? _listarAccesos
                            : null,
                        icon: const Icon(Icons.manage_accounts_outlined),
                        label: const Text('Consultar accesos'),
                      ),
                      if (_accesos != null) ...[
                        const SizedBox(height: 12),
                        for (final acceso in _accesos!)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(
                              Icons.person_outline_rounded,
                              color: _color,
                            ),
                            title: Text(
                              '${acceso['correo']}',
                              style: const TextStyle(fontSize: 13),
                            ),
                            subtitle: Text(switch (acceso['rol']) {
                              'owner' => 'Propietario',
                              'writer' => 'Editor',
                              'reader' => 'Lector',
                              _ => 'Otro permiso de Google',
                            }),
                          ),
                      ],
                    ],
                  ),
                ],
                if (_ocupado)
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: Center(
                      child: CircularProgressIndicator(color: _color),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
