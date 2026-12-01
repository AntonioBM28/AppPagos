import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_tokens.dart';

/// Encabezado comun de las pantallas de inicio de sesion: marca de la app (logotipo con
/// degradado y nombre), titulo y explicacion breve.
class EncabezadoAuth extends StatelessWidget {
  const EncabezadoAuth({
    required this.icono,
    required this.titulo,
    required this.subtitulo,
    super.key,
  });

  final IconData icono;
  final String titulo;
  final String subtitulo;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final c = tema.colorScheme;
    return Column(
      children: [
        ExcludeSemantics(
          child: Container(
            width: 68,
            height: 68,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.lg),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [c.primary, Color.lerp(c.primary, c.tertiary, 0.55)!],
              ),
              boxShadow: [
                BoxShadow(color: c.primary.withValues(alpha: 0.3), blurRadius: 20, offset: const Offset(0, 8)),
              ],
            ),
            child: Icon(icono, size: 34, color: c.onPrimary),
          ),
        ),
        const SizedBox(height: AppSpacing.sm + 4),
        Text(
          'PagosApp',
          style: tema.textTheme.labelLarge?.copyWith(color: c.primary, letterSpacing: 0.5),
        ),
        const SizedBox(height: AppSpacing.md),
        Semantics(
          header: true,
          child: Text(titulo, style: tema.textTheme.headlineSmall, textAlign: TextAlign.center),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          subtitulo,
          style: tema.textTheme.bodyMedium?.copyWith(color: c.onSurfaceVariant),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

/// Contenedor de los formularios de acceso: en celular el formulario ocupa la pantalla; en
/// pantallas anchas se presenta dentro de una tarjeta para que no flote en el vacio.
class PanelAuth extends StatelessWidget {
  const PanelAuth({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final ancho = MediaQuery.sizeOf(context).width >= 600;
    if (!ancho) return child;
    return Card(
      child: Padding(padding: const EdgeInsets.all(AppSpacing.xl), child: child),
    );
  }
}
