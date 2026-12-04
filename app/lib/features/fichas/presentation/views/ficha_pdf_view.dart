import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/theme/tema_pedidos.dart';
import '../../../../core/widgets/mensajes_app.dart';
import '../../data/repositories/fichas_repository.dart';

class FichaPdfView extends StatefulWidget {
  final String fichaId;
  final Color color;
  final bool abastecimiento;
  final String? reporteId;
  const FichaPdfView({
    super.key,
    required this.fichaId,
    required this.color,
    this.abastecimiento = false,
    this.reporteId,
  });
  @override
  State<FichaPdfView> createState() => _FichaPdfState();
}

class _FichaPdfState extends State<FichaPdfView> {
  Uint8List? _pdf;
  String _archivo = 'Ficha.pdf';
  String? _error;
  String? _estadoArchivo;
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
      final respuesta = await Supabase.instance.client.functions.invoke(
        'generar-ficha-pdf',
        body: {
          'ficha_id': widget.fichaId,
          'tipo': widget.abastecimiento ? 'ABASTECIMIENTO' : 'FICHA',
          if (widget.reporteId != null) 'reporte_id': widget.reporteId,
        },
      );
      if (respuesta.data is! Map) {
        throw Exception('Respuesta de PDF no válida.');
      }
      final datos = Map<String, dynamic>.from(respuesta.data as Map);
      final contenido = base64Decode(datos['pdf'] as String);
      if (contenido.length < 5 ||
          String.fromCharCodes(contenido.take(5)) != '%PDF-') {
        throw Exception('El archivo recibido no es un PDF válido.');
      }
      if (!mounted) return;
      setState(() {
        _pdf = contenido;
        _archivo = datos['archivo'] as String;
        _estadoArchivo = switch (datos['estado_archivo']) {
          'SUBIDO' => 'Archivado en Google Drive',
          'ERROR' ||
          'ERROR_CAPTURA' => 'Archivo pendiente de revisión en Jefatura',
          _ => 'En cola de archivo automático',
        };
        _cargando = false;
      });
    } on FunctionException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.details is Map
            ? '${e.details['error'] ?? 'No se pudo generar el reporte.'}'
            : 'No se pudo contactar con el servicio de PDF.';
        _cargando = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = FichasRepository.mensajeError(e);
        _cargando = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) => Theme(
    data: TemaPedidos.aplicar(
      context,
      TemaPedidos.rolActual(context),
      colorPrincipal: widget.color,
    ),
    child: Scaffold(
      appBar: AppBar(
        title: const Text('PDF de cierre · A4'),
        actions: [
          IconButton(
            tooltip: 'Actualizar estado del archivo',
            onPressed: _cargando ? null : _cargar,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
        bottom: _estadoArchivo == null
            ? null
            : PreferredSize(
                preferredSize: const Size.fromHeight(30),
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(
                    _estadoArchivo!,
                    style: const TextStyle(color: Colors.white, fontSize: 12),
                  ),
                ),
              ),
      ),
      body: _cargando
          ? Center(child: CircularProgressIndicator(color: widget.color))
          : _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    MensajesApp.nota(_error!, tipo: TipoMensaje.error),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: _cargar,
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('Reintentar'),
                    ),
                  ],
                ),
              ),
            )
          : PdfPreview(
              build: (_) async => _pdf!,
              pdfFileName: _archivo,
              canChangeOrientation: false,
              canChangePageFormat: false,
              allowPrinting: true,
              allowSharing: true,
              canDebug: false,
            ),
    ),
  );
}
