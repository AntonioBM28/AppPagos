import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_tokens.dart';

/// Campo de texto con etiqueta, validacion y soporte para contrasenas.
class AppTextField extends StatefulWidget {
  const AppTextField({
    required this.etiqueta,
    this.controller,
    this.validator,
    this.ayuda,
    this.icono,
    this.esContrasena = false,
    this.teclado,
    this.accion,
    this.autofill,
    this.formatos,
    this.longitudMaxima,
    this.habilitado = true,
    this.mostrarContador = false,
    this.onSubmitted,
    this.onChanged,
    this.validarAlSalir = false,
    this.marcarValido = false,
    this.avisoCaracterInvalido,
    this.campoKey,
    super.key,
  });

  final String etiqueta;
  final TextEditingController? controller;
  final String? Function(String?)? validator;
  final String? ayuda;
  final IconData? icono;
  final bool esContrasena;
  final TextInputType? teclado;
  final TextInputAction? accion;
  final Iterable<String>? autofill;
  final List<TextInputFormatter>? formatos;
  final int? longitudMaxima;
  final bool habilitado;

  /// Muestra "n/max" debajo del campo (requiere [longitudMaxima]).
  final bool mostrarContador;
  final ValueChanged<String>? onSubmitted;
  final ValueChanged<String>? onChanged;

  /// En formularios largos: el error aparece al salir del campo (no al primer caracter ni
  /// por tocar otro campo). Si el campo ya muestra un error, se vuelve a revisar mientras se
  /// escribe para que desaparezca en cuanto se corrige.
  final bool validarAlSalir;

  /// Al salir de un campo bien llenado lo marca en verde con una palomita.
  final bool marcarValido;

  /// Mensaje que se muestra un momento cuando un formateador no deja escribir un caracter
  /// (por ejemplo, un numero en un nombre), para que el usuario sepa por que no aparecio.
  final String? avisoCaracterInvalido;

  /// Permite al formulario revalidar este campo cuando cambia algo de lo que depende.
  final GlobalKey<FormFieldState<String>>? campoKey;

  @override
  State<AppTextField> createState() => _AppTextFieldState();
}

class _AppTextFieldState extends State<AppTextField> {
  static const _duracionAviso = Duration(seconds: 3);

  late bool _oculto = widget.esContrasena;
  late final GlobalKey<FormFieldState<String>> _campo = widget.campoKey ?? GlobalKey<FormFieldState<String>>();
  final FocusNode _foco = FocusNode();

  /// El usuario ya paso por el campo (lo enfoco y salio): a partir de ahi se marca valido.
  bool _visitado = false;
  String? _aviso;
  Timer? _temporizadorAviso;

  @override
  void initState() {
    super.initState();
    _foco.addListener(_alCambiarFoco);
    widget.controller?.addListener(_redibujar);
  }

  @override
  void didUpdateWidget(AppTextField anterior) {
    super.didUpdateWidget(anterior);
    if (anterior.controller != widget.controller) {
      anterior.controller?.removeListener(_redibujar);
      widget.controller?.addListener(_redibujar);
    }
  }

  @override
  void dispose() {
    _temporizadorAviso?.cancel();
    widget.controller?.removeListener(_redibujar);
    _foco.dispose();
    super.dispose();
  }

  void _alCambiarFoco() {
    if (!_foco.hasFocus && mounted) setState(() => _visitado = true);
  }

  void _redibujar() {
    if (mounted && widget.marcarValido) setState(() {});
  }

  void _alCambiar(String valor) {
    final estado = _campo.currentState;
    if (widget.validarAlSalir && estado != null && estado.hasError) estado.validate();
    widget.onChanged?.call(valor);
  }

  /// Lo llaman los formateadores cuando rechazan lo que se escribio.
  void _avisar(String mensaje) {
    // Los formateadores corren mientras se procesa la tecla: el aviso se pinta despues
    scheduleMicrotask(() {
      if (!mounted) return;
      setState(() => _aviso = mensaje);
      _temporizadorAviso?.cancel();
      _temporizadorAviso = Timer(_duracionAviso, () {
        if (mounted) setState(() => _aviso = null);
      });
    });
  }

  List<TextInputFormatter>? get _formatos => widget.formatos
      ?.map(
        (f) => _FormateadorConAviso(
          f,
          f is LengthLimitingTextInputFormatter
              ? 'Llegaste al máximo de ${f.maxLength} caracteres'
              : widget.avisoCaracterInvalido ?? 'Ese carácter no está permitido en este campo',
          _avisar,
        ),
      )
      .toList();

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final colores = tema.colorScheme;
    final verde = AppColors.exitoPara(tema.brightness);
    final texto = widget.controller?.text ?? '';
    final conError = _campo.currentState?.hasError ?? false;
    final valido =
        widget.marcarValido &&
        widget.habilitado &&
        _visitado &&
        !conError &&
        texto.trim().isNotEmpty &&
        (widget.validator?.call(texto) == null);

    final Widget? iconoEstado = conError
        ? Icon(Icons.error_outline, color: colores.error, semanticLabel: 'Campo con error')
        : valido
        ? Icon(Icons.check_circle, color: verde, semanticLabel: 'Campo correcto')
        : null;
    final Widget? sufijo = widget.esContrasena
        ? Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ?iconoEstado,
              IconButton(
                tooltip: _oculto ? 'Mostrar contraseña' : 'Ocultar contraseña',
                icon: Icon(_oculto ? Icons.visibility : Icons.visibility_off),
                onPressed: () => setState(() => _oculto = !_oculto),
              ),
            ],
          )
        : iconoEstado;

    final bordeValido = OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.md),
      borderSide: BorderSide(color: verde, width: 1.6),
    );
    final colorAviso = AppColors.advertenciaPara(tema.brightness);

    return TextFormField(
      key: _campo,
      focusNode: _foco,
      controller: widget.controller,
      validator: widget.validator,
      enabled: widget.habilitado,
      obscureText: _oculto,
      enableSuggestions: !widget.esContrasena,
      autocorrect: !widget.esContrasena,
      keyboardType: widget.teclado,
      textInputAction: widget.accion,
      autofillHints: widget.autofill,
      inputFormatters: _formatos,
      maxLength: widget.longitudMaxima,
      onFieldSubmitted: widget.onSubmitted,
      onChanged: _alCambiar,
      autovalidateMode: widget.validarAlSalir ? AutovalidateMode.onUnfocus : AutovalidateMode.onUserInteraction,
      decoration: InputDecoration(
        labelText: widget.etiqueta,
        helperText: _aviso == null ? widget.ayuda : null,
        helper: _aviso == null
            ? null
            : Semantics(
                liveRegion: true,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.info_outline, size: 16, color: colorAviso),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: Text(_aviso!, style: tema.textTheme.bodySmall?.copyWith(color: colorAviso)),
                    ),
                  ],
                ),
              ),
        helperMaxLines: 2,
        errorMaxLines: 3,
        counterText: widget.mostrarContador ? null : '',
        prefixIcon: widget.icono == null ? null : Icon(widget.icono),
        suffixIcon: sufijo,
        enabledBorder: valido ? bordeValido : null,
        focusedBorder: valido ? bordeValido.copyWith(borderSide: BorderSide(color: verde, width: 2)) : null,
      ),
    );
  }
}

/// Envuelve un formateador y avisa cuando quita caracteres de lo que se escribio (por ejemplo,
/// un numero en un nombre o un caracter de mas). Cambiar mayusculas/minusculas no cuenta.
class _FormateadorConAviso extends TextInputFormatter {
  _FormateadorConAviso(this._interno, this._mensaje, this._avisar);

  final TextInputFormatter _interno;
  final String _mensaje;
  final void Function(String) _avisar;

  @override
  TextEditingValue formatEditUpdate(TextEditingValue anterior, TextEditingValue nuevo) {
    final resultado = _interno.formatEditUpdate(anterior, nuevo);
    if (nuevo.text.length > anterior.text.length && resultado.text.length < nuevo.text.length) {
      _avisar(_mensaje);
    }
    return resultado;
  }
}
