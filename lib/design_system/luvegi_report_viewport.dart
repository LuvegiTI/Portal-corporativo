import 'package:flutter/material.dart';

/// Envuelve el layout de un reporte para que la tabla nunca quede aplastada
/// en pantallas de poca altura (p. ej. laptops).
///
/// - Si el alto disponible alcanza [altoMinimo], deja el layout tal cual
///   (la tabla usa `Expanded` y llena la pantalla).
/// - Si hay menos alto, da al layout un alto fijo [altoMinimo] dentro de un
///   scroll vertical, garantizando un area comoda para la tabla.
class LuvegiReportViewport extends StatelessWidget {
  final Widget child;
  final bool enabled;
  final double altoMinimo;

  const LuvegiReportViewport({
    super.key,
    required this.child,
    this.enabled = true,
    this.altoMinimo = 860,
  });

  @override
  Widget build(BuildContext context) {
    if (!enabled) return child;

    return LayoutBuilder(
      builder: (context, constraints) {
        if (!constraints.hasBoundedHeight ||
            constraints.maxHeight >= altoMinimo) {
          return child;
        }

        return SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: SizedBox(height: altoMinimo, child: child),
        );
      },
    );
  }
}
