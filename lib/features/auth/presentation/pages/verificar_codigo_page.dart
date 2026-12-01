import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../../core/widgets/responsive_layout.dart';
import '../../domain/usecases/validaciones_auth.dart';
import '../cubit/verificacion_cubit.dart';
import '../widgets/encabezado_auth.dart';
import '../widgets/vincular_autenticador.dart';

/// Paso 2 del inicio de sesion: codigo de 6 digitos de Google Authenticator. La primera vez,
/// antes del codigo, se vincula Google Authenticator con un QR.
///
/// Al verificarse, el SessionManager abre la sesion y el router lleva al inicio.
class VerificarCodigoPage extends StatefulWidget {
  const VerificarCodigoPage({required this.onVolverAlLogin, super.key});

  final VoidCallback onVolverAlLogin;

  @override
  State<VerificarCodigoPage> createState() => _VerificarCodigoPageState();
}

class _VerificarCodigoPageState extends State<VerificarCodigoPage> {
  final _formulario = GlobalKey<FormState>();
  final _codigo = TextEditingController();

  @override
  void dispose() {
    _codigo.dispose();
    super.dispose();
  }

  Future<void> _verificar() async {
    if (!(_formulario.currentState?.validate() ?? false)) return;
    await context.read<VerificacionCubit>().verificar(_codigo.text);
  }

  static String _reloj(int segundos) => '${segundos ~/ 60}:${(segundos % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Volver al inicio de sesión',
          icon: const Icon(Icons.arrow_back),
          onPressed: widget.onVolverAlLogin,
        ),
      ),
      body: SafeArea(
        child: ContenidoCentrado(
          anchoMaximo: AppSizes.anchoMaximoFormulario,
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: BlocConsumer<VerificacionCubit, VerificacionState>(
            listenWhen: (anterior, actual) => actual.error != null && actual.error != anterior.error,
            listener: (context, estado) => _codigo.clear(),
            builder: (context, estado) {
              final desafio = estado.desafio;
              final bloqueado = estado.debeReiniciar || estado.expirado;
              return PanelAuth(
                child: Form(
                  key: _formulario,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      EncabezadoAuth(
                        icono: Icons.phonelink_lock_outlined,
                        titulo: desafio.requiereVinculacion ? 'Vincula Google Authenticator' : 'Verifica que eres tú',
                        subtitulo: desafio.requiereVinculacion
                            ? 'Para proteger tu cuenta, cada vez que inicies sesión te pediremos un código '
                                  'de Google Authenticator.'
                            : 'Abre Google Authenticator y escribe el código de 6 dígitos de PagosApp.',
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      if (desafio.requiereVinculacion) ...[
                        VincularAutenticador(otpauthUri: desafio.otpauthUri!, claveManual: desafio.claveManual!),
                        const SizedBox(height: AppSpacing.lg),
                      ],
                      if (estado.error != null) _Mensaje(texto: estado.error!),
                      AppTextField(
                        etiqueta: 'Código de Google Authenticator',
                        controller: _codigo,
                        icono: Icons.pin_outlined,
                        teclado: TextInputType.number,
                        accion: TextInputAction.done,
                        autofill: const [AutofillHints.oneTimeCode],
                        formatos: [FilteringTextInputFormatter.digitsOnly],
                        longitudMaxima: ValidacionesAuth.longitudCodigo,
                        habilitado: !estado.verificando && !bloqueado,
                        validator: ValidacionesAuth.codigo,
                        onSubmitted: (_) => _verificar(),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      _Temporizador(
                        expirado: estado.expirado,
                        texto: estado.expirado
                            ? 'Se terminó el tiempo. Inicia sesión de nuevo.'
                            : 'Tienes ${_reloj(estado.segundosParaExpirar)} para escribir el código. '
                                  'El código cambia cada 30 segundos.',
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      if (bloqueado)
                        AppButton(
                          texto: 'Iniciar sesión de nuevo',
                          icono: Icons.login,
                          expandir: true,
                          onPressed: widget.onVolverAlLogin,
                        )
                      else
                        AppButton(
                          texto: desafio.requiereVinculacion ? 'Vincular y entrar' : 'Verificar',
                          icono: Icons.verified_user_outlined,
                          expandir: true,
                          cargando: estado.verificando,
                          onPressed: _verificar,
                        ),
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        'Nunca compartas tus códigos. Nadie de PagosApp te los pedirá.',
                        style: tema.textTheme.bodySmall,
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Mensaje extends StatelessWidget {
  const _Mensaje({required this.texto});

  final String texto;

  @override
  Widget build(BuildContext context) {
    final colores = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Semantics(
        liveRegion: true,
        child: Card(
          color: colores.errorContainer,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Row(
              children: [
                Icon(Icons.error_outline, color: colores.onErrorContainer),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(texto, style: TextStyle(color: colores.onErrorContainer)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Tiempo restante para escribir el codigo; se pone en rojo cuando se termina.
class _Temporizador extends StatelessWidget {
  const _Temporizador({required this.expirado, required this.texto});

  final bool expirado;
  final String texto;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final c = tema.colorScheme;
    final (fondo, color) = expirado
        ? (c.errorContainer, c.onErrorContainer)
        : (c.surfaceContainerHighest.withValues(alpha: 0.5), c.onSurfaceVariant);
    return AnimatedContainer(
      duration: AppDurations.media,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
      decoration: BoxDecoration(color: fondo, borderRadius: BorderRadius.circular(AppRadius.md)),
      child: Row(
        children: [
          Icon(expirado ? Icons.timer_off_outlined : Icons.timer_outlined, size: 18, color: color),
          const SizedBox(width: AppSpacing.sm),
          Expanded(child: Text(texto, style: tema.textTheme.bodySmall?.copyWith(color: color))),
        ],
      ),
    );
  }
}
