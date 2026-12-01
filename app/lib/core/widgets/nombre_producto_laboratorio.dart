import 'package:flutter/material.dart';

/// Nombre y laboratorio en una línea de lectura, con salto natural al necesitarlo.
class NombreProductoLaboratorio extends StatelessWidget {
  final String nombre;
  final String? laboratorio;
  final Color color;

  const NombreProductoLaboratorio({
    super.key,
    required this.nombre,
    required this.laboratorio,
    required this.color,
  });

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, limites) => Text.rich(
      TextSpan(
        text: '$nombre - ',
        children: [
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Container(
              constraints: BoxConstraints(maxWidth: limites.maxWidth),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: color.withValues(alpha: .08),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: color.withValues(alpha: .18)),
              ),
              child: Text(
                laboratorio?.trim().isNotEmpty == true
                    ? laboratorio!.trim()
                    : 'Laboratorio no registrado',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: color,
                ),
              ),
            ),
          ),
        ],
      ),
      style: const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: Color(0xFF30343F),
        height: 1.4,
      ),
    ),
  );
}
