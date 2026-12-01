import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/security/session_data.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_feedback.dart';
import '../../../../core/widgets/responsive_layout.dart';
import '../../../auth/presentation/cubit/verificacion_cubit.dart';

/// Datos de la sesion, accesos de la cuenta y cierre de sesion.
class PerfilPage extends StatelessWidget {
  const PerfilPage({required this.sesion, this.onMisDatos, this.onNip, super.key});

  final SessionData? sesion;

  /// Solo para el CLIENTE: abre sus datos para consultarlos y editarlos.
  final VoidCallback? onMisDatos;

  /// NIP de transacciones (solo CLIENTE).
  final VoidCallback? onNip;

  Future<void> _cerrarSesion(BuildContext context) async {
    final cubit = context.read<CerrarSesionCubit>();
    final confirmado = await ConfirmDialog.mostrar(
      context,
      titulo: 'Cerrar sesión',
      mensaje: '¿Quieres cerrar tu sesión en este dispositivo?',
      textoConfirmar: 'Cerrar sesión',
      esDestructiva: true,
    );
    if (confirmado) await cubit.cerrar();
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final c = tema.colorScheme;
    final datos = sesion;
    final opciones = [
      if (onMisDatos != null)
        _Opcion(
          icono: Icons.badge_outlined,
          titulo: 'Mis datos',
          descripcion: 'Consulta y actualiza tu información',
          onTap: onMisDatos!,
        ),
      if (onNip != null)
        _Opcion(
          icono: Icons.pin_outlined,
          titulo: 'NIP de transacciones',
          descripcion: 'El NIP con el que confirmas tus compras',
          onTap: onNip!,
        ),
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('Perfil')),
      body: ContenidoCentrado(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (datos != null) _Encabezado(datos: datos),
            if (opciones.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.lg),
              Padding(
                padding: const EdgeInsets.only(left: AppSpacing.xs, bottom: AppSpacing.sm),
                child: Semantics(
                  header: true,
                  child: Text('Tu cuenta', style: tema.textTheme.titleSmall?.copyWith(color: c.onSurfaceVariant)),
                ),
              ),
              Card(
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    for (var i = 0; i < opciones.length; i++) ...[
                      if (i > 0) const Divider(height: 1, indent: 72),
                      opciones[i],
                    ],
                  ],
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.xl),
            // Accion destructiva en rojo y separada de las demas
            Theme(
              data: tema.copyWith(
                outlinedButtonTheme: OutlinedButtonThemeData(
                  style: tema.outlinedButtonTheme.style?.copyWith(
                    foregroundColor: WidgetStatePropertyAll(c.error),
                    side: WidgetStatePropertyAll(BorderSide(color: c.error.withValues(alpha: 0.6))),
                  ),
                ),
              ),
              child: BlocBuilder<CerrarSesionCubit, bool>(
                builder: (context, cerrando) => AppButton(
                  texto: 'Cerrar sesión',
                  icono: Icons.logout,
                  variante: AppButtonVariante.secundario,
                  expandir: true,
                  cargando: cerrando,
                  // Sin devolver el Future: el boton no debe mostrarse "procesando" mientras el
                  // dialogo espera la confirmacion; el estado del Cubit lo indica al cerrar.
                  onPressed: () => unawaited(_cerrarSesion(context)),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Solo puedes tener una sesión abierta a la vez.',
              textAlign: TextAlign.center,
              style: tema.textTheme.bodySmall?.copyWith(color: c.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

/// Avatar con la inicial del usuario, su correo y su rol.
class _Encabezado extends StatelessWidget {
  const _Encabezado({required this.datos});

  final SessionData datos;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final c = tema.colorScheme;
    final inicial = datos.usuario.isEmpty ? '?' : datos.usuario[0].toUpperCase();
    final rol = datos.esEjecutivo ? 'Ejecutivo' : 'Cliente';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Row(
          children: [
            ExcludeSemantics(
              child: Container(
                width: 60,
                height: 60,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [c.primary, Color.lerp(c.primary, c.tertiary, 0.55)!],
                  ),
                ),
                child: Text(inicial, style: tema.textTheme.headlineSmall?.copyWith(color: c.onPrimary)),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Sesión activa', style: tema.textTheme.labelMedium?.copyWith(color: c.onSurfaceVariant)),
                  const SizedBox(height: 2),
                  Semantics(
                    label: 'Usuario ${datos.usuario}',
                    excludeSemantics: true,
                    child: Text(
                      datos.usuario,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tema.textTheme.titleMedium,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 2),
                    decoration: BoxDecoration(
                      color: c.secondaryContainer,
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          datos.esEjecutivo ? Icons.verified_user_outlined : Icons.person_outline,
                          size: 14,
                          color: c.onSecondaryContainer,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Flexible(
                          child: Text(
                            'Rol: $rol',
                            overflow: TextOverflow.ellipsis,
                            style: tema.textTheme.labelMedium?.copyWith(color: c.onSecondaryContainer),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Opcion de la cuenta: icono en un circulo, titulo, explicacion y flecha.
class _Opcion extends StatelessWidget {
  const _Opcion({required this.icono, required this.titulo, required this.descripcion, required this.onTap});

  final IconData icono;
  final String titulo;
  final String descripcion;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return ListTile(
      onTap: onTap,
      shape: const RoundedRectangleBorder(),
      contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.xs),
      leading: CircleAvatar(
        backgroundColor: c.primaryContainer,
        foregroundColor: c.onPrimaryContainer,
        child: Icon(icono),
      ),
      title: Text(titulo),
      subtitle: Text(descripcion),
      trailing: const Icon(Icons.chevron_right),
    );
  }
}
