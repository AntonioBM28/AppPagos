import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../../core/widgets/app_button.dart';
import '../../domain/compra.dart';

/// Confirmacion del pago con el codigo de Google Authenticator, como el token movil de un banco.
/// Muestra el tiempo que queda para confirmar; al terminarse avisa con [alExpirar].
class CodigoAutenticadorView extends StatefulWidget {
  const CodigoAutenticadorView({
    required this.autorizacion,
    required this.emitidoEn,
    required this.resumen,
    required this.alAutorizar,
    required this.alExpirar,
    this.error,
    this.ocupado = false,
    this.reloj = DateTime.now,
    super.key,
  });

  final AutorizacionCompra autorizacion;
  final DateTime emitidoEn;

  /// Monto y producto que se autorizan.
  final Widget resumen;
  final Future<void> Function(String codigo) alAutorizar;
  final VoidCallback alExpirar;
  final String? error;
  final bool ocupado;
  final DateTime Function() reloj;

  @override
  State<CodigoAutenticadorView> createState() => _CodigoAutenticadorViewState();
}

class _CodigoAutenticadorViewState extends State<CodigoAutenticadorView> {
  final _formulario = GlobalKey<FormState>();
  final _codigo = TextEditingController();
  Timer? _timer;
  late Duration _restante = _calcular();

  Duration _calcular() {
    final restante = widget.autorizacion.vigencia - widget.reloj().difference(widget.emitidoEn);
    return restante.isNegative ? Duration.zero : restante;
  }

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      setState(() => _restante = _calcular());
      if (_restante == Duration.zero) {
        _timer?.cancel();
        widget.alExpirar();
      }
    });
  }

  @override
  void didUpdateWidget(CodigoAutenticadorView anterior) {
    super.didUpdateWidget(anterior);
    // Codigo incorrecto: se limpia para escribir el siguiente
    if (widget.error != null && widget.error != anterior.error) _codigo.clear();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _codigo.dispose();
    super.dispose();
  }

  Future<void> _autorizar() async {
    if (!(_formulario.currentState?.validate() ?? false)) return;
    await widget.alAutorizar(_codigo.text);
  }

  static String _reloj(int segundos) => '${segundos ~/ 60}:${(segundos % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final colores = tema.colorScheme;
    final segundos = _restante.inSeconds;
    final urgente = segundos <= 20;

    return Form(
      key: _formulario,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Icon(Icons.phonelink_lock_outlined, size: 40, color: colores.primary),
          const SizedBox(height: AppSpacing.sm),
          Text('Confirma con Google Authenticator', style: tema.textTheme.titleLarge, textAlign: TextAlign.center),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Tu NIP es correcto. Abre Google Authenticator y escribe el código de 6 dígitos de PagosApp.',
            style: tema.textTheme.bodyMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.md),
          widget.resumen,
          const SizedBox(height: AppSpacing.md),
          TextFormField(
            controller: _codigo,
            autofocus: true,
            enabled: !widget.ocupado && segundos > 0,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            autofillHints: const [AutofillHints.oneTimeCode],
            inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
            style: tema.textTheme.headlineMedium?.copyWith(letterSpacing: 8),
            decoration: const InputDecoration(
              labelText: 'Código de Google Authenticator',
              hintText: '000000',
              counterText: '',
            ),
            validator: (v) => RegExp(r'^[0-9]{6}$').hasMatch(v ?? '') ? null : 'Escribe los 6 dígitos del código',
            onFieldSubmitted: (_) => _autorizar(),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.timer_outlined, size: 18, color: urgente ? colores.error : colores.onSurfaceVariant),
              const SizedBox(width: AppSpacing.xs),
              Flexible(
                child: Text(
                  'Tienes ${_reloj(segundos)} para confirmar',
                  style: tema.textTheme.labelLarge?.copyWith(color: urgente ? colores.error : null),
                ),
              ),
            ],
          ),
          if (widget.error != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(widget.error!, style: TextStyle(color: colores.error), textAlign: TextAlign.center),
          ],
          const SizedBox(height: AppSpacing.lg),
          AppButton(
            texto: 'Autorizar pago',
            icono: Icons.lock_open_outlined,
            expandir: true,
            cargando: widget.ocupado,
            onPressed: segundos == 0 ? null : _autorizar,
          ),
        ],
      ),
    );
  }
}
