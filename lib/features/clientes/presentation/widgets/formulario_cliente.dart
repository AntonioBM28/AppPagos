import 'dart:async';

import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/result/result.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../core/utils/formateadores.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../domain/calculo_curp_rfc.dart';
import '../../domain/entities/cliente.dart';
import '../../domain/entities/datos_cliente.dart';
import '../../domain/entities/entidad_nacimiento.dart';
import '../../domain/validaciones_cliente.dart';

/// Formulario de cliente para el alta (autoregistro o ejecutivo) y la edicion.
///
/// Se llena por pasos (datos personales, contacto, domicilio, laboral y acceso) para que no
/// se vea todo de golpe; no se avanza si el paso tiene errores. Cada campo se valida al salir
/// de el: se marca en verde si esta bien y en rojo con un mensaje claro si no. Los
/// formateadores impiden escribir caracteres invalidos (por ejemplo, numeros en un nombre) y
/// avisan por que no se escribieron. En el alta la CURP y el RFC se calculan solos con el
/// nombre, los apellidos, la fecha, el sexo y el estado de nacimiento, y el correo se
/// revisa contra el servidor mientras se escribe. En la edicion la CURP y el RFC se
/// muestran pero no se pueden cambiar.
class FormularioCliente extends StatefulWidget {
  const FormularioCliente({
    required this.consultarCodigoPostal,
    required this.consultarCorreoDisponible,
    required this.onGuardar,
    required this.textoBoton,
    this.inicial,
    this.esEdicion = false,
    this.guardando = false,
    super.key,
  });

  final Future<Result<InfoCodigoPostal>> Function(String codigoPostal) consultarCodigoPostal;

  /// true si el correo no esta registrado.
  final Future<Result<bool>> Function(String correo) consultarCorreoDisponible;

  /// En el alta [password] trae la contrasena; en la edicion es null.
  final Future<void> Function(DatosCliente datos, String? password) onGuardar;
  final String textoBoton;
  final DatosCliente? inicial;
  final bool esEdicion;
  final bool guardando;

  @override
  State<FormularioCliente> createState() => _FormularioClienteState();
}

class _FormularioClienteState extends State<FormularioCliente> {
  final _formulario = GlobalKey<FormState>();
  final _claveEncabezado = GlobalKey();
  late final Map<String, TextEditingController> _c;

  /// Paso en pantalla y pasos por los que ya se paso (para marcarlos como completos).
  int _paso = 0;
  final Set<int> _visitados = {};

  DateTime? _fechaNacimiento;
  Sexo? _sexo;
  EstadoCivil? _estadoCivil;
  String? _colonia;
  Ocupacion? _ocupacion;
  RangoIngreso? _rangoIngreso;

  /// Solo en el alta: sirve para calcular la CURP (no se envia; ya va dentro de ella).
  EntidadNacimiento? _entidad;

  /// Ultimos valores calculados. Si el usuario corrige la CURP o el RFC a mano, ya no se
  /// sobrescriben.
  String? _curpCalculada;
  String? _rfcCalculado;

  /// Limite de la calle (el mismo que valida el servidor).
  static const maximoCalle = 60;

  InfoCodigoPostal? _infoCp;
  bool _consultandoCp = false;
  String? _errorCp;

  /// Revision del correo: se espera a que el usuario deje de escribir y cada correo se
  /// consulta una sola vez (true = disponible).
  static const _esperaCorreo = Duration(milliseconds: 600);
  Timer? _temporizadorCorreo;
  final Map<String, bool> _correosRevisados = {};
  final Map<String, Future<void>> _revisionesCorreo = {};

  static const _campos = [
    'nombre',
    'segundoNombre',
    'apellidoPaterno',
    'apellidoMaterno',
    'curp',
    'rfc',
    'nacionalidad',
    'correo',
    'telefonoMovil',
    'telefonoAlternativo',
    'calle',
    'numeroExterior',
    'numeroInterior',
    'codigoPostal',
    'empresa',
    'password',
    'confirmarPassword',
    'fecha',
  ];

  /// Llave de cada campo de texto, para revalidar uno solo cuando cambia algo de lo que depende.
  final Map<String, GlobalKey<FormFieldState<String>>> _llaves = {
    for (final campo in _campos) campo: GlobalKey<FormFieldState<String>>(),
  };

  @override
  void initState() {
    super.initState();
    _c = {for (final campo in _campos) campo: TextEditingController()};
    final d = widget.inicial;
    _c['nacionalidad']!.text = 'MEX';
    if (d != null) {
      _c['nombre']!.text = d.nombre;
      _c['segundoNombre']!.text = d.segundoNombre ?? '';
      _c['apellidoPaterno']!.text = d.apellidoPaterno;
      _c['apellidoMaterno']!.text = d.apellidoMaterno;
      _c['curp']!.text = d.curp;
      _c['rfc']!.text = d.rfc;
      _c['nacionalidad']!.text = d.nacionalidad;
      _c['correo']!.text = d.correo;
      _c['telefonoMovil']!.text = d.telefonoMovil;
      _c['telefonoAlternativo']!.text = d.telefonoAlternativo ?? '';
      _c['calle']!.text = d.calle;
      _c['numeroExterior']!.text = d.numeroExterior;
      _c['numeroInterior']!.text = d.numeroInterior ?? '';
      _c['codigoPostal']!.text = d.codigoPostal;
      _ocupacion = d.ocupacion;
      _c['empresa']!.text = d.empresa ?? '';
      _rangoIngreso = d.rangoIngresoMensual;
      _fechaNacimiento = d.fechaNacimiento;
      _c['fecha']!.text = _formatoFecha(d.fechaNacimiento);
      _sexo = d.sexo;
      _estadoCivil = d.estadoCivil;
      _colonia = d.colonia;
      unawaited(_consultarCp(d.codigoPostal));
    }
  }

  @override
  void dispose() {
    _temporizadorCorreo?.cancel();
    for (final controller in _c.values) {
      controller.dispose();
    }
    super.dispose();
  }

  static String _formatoFecha(DateTime fecha) => DateFormat('dd/MM/yyyy').format(fecha);

  String _t(String campo) => ValidacionesCliente.limpiar(_c[campo]!.text);

  // ------------------------------------------------------------------ Codigo postal

  Future<void> _consultarCp(String codigo) async {
    if (codigo.length != 5) {
      setState(() {
        _infoCp = null;
        _errorCp = null;
      });
      return;
    }
    setState(() {
      _consultandoCp = true;
      _errorCp = null;
    });
    final resultado = await widget.consultarCodigoPostal(codigo);
    if (!mounted || _c['codigoPostal']!.text != codigo) return;
    setState(() {
      _consultandoCp = false;
      resultado.fold(
        (info) {
          _infoCp = info;
          // Si la colonia elegida no existe en el nuevo codigo postal, hay que elegir otra
          if (_colonia != null && !info.colonias.contains(_colonia)) _colonia = null;
          if (info.colonias.length == 1) _colonia = info.colonias.first;
        },
        (falla) {
          _infoCp = null;
          _colonia = null;
          _errorCp = falla.message;
        },
      );
    });
    // Un codigo postal que no existe se avisa al momento; si ya tenia error y ahora es valido, se quita
    final campo = _llaves['codigoPostal']!.currentState;
    if (_errorCp != null) {
      campo?.validate();
    } else {
      _revalidarSiTieneError('codigoPostal');
    }
  }

  // ------------------------------------------------------------------ CURP y RFC

  /// Recalcula la CURP y el RFC cada vez que cambia uno de los datos de los que dependen.
  void _recalcularClaves() {
    if (widget.esEdicion) return;
    final curp = CalculoCurpRfc.curp(
      nombre: _t('nombre'),
      segundoNombre: _t('segundoNombre'),
      apellidoPaterno: _t('apellidoPaterno'),
      apellidoMaterno: _t('apellidoMaterno'),
      fechaNacimiento: _fechaNacimiento,
      sexo: _sexo,
      entidad: _entidad,
    );
    final rfc = CalculoCurpRfc.rfc(
      nombre: _t('nombre'),
      segundoNombre: _t('segundoNombre'),
      apellidoPaterno: _t('apellidoPaterno'),
      apellidoMaterno: _t('apellidoMaterno'),
      fechaNacimiento: _fechaNacimiento,
    );
    _curpCalculada = _autocompletar('curp', curp, _curpCalculada);
    _rfcCalculado = _autocompletar('rfc', rfc, _rfcCalculado);
    // Si la CURP o el RFC ya mostraban un error, se revisan de nuevo con los datos actuales
    _revalidarSiTieneError('curp');
    _revalidarSiTieneError('rfc');
  }

  /// Vuelve a validar un campo solo si ya esta marcado en rojo (para quitar el error en
  /// cuanto se corrige algo de lo que depende), sin marcar campos que el usuario no ha tocado.
  void _revalidarSiTieneError(String campo) {
    final estado = _llaves[campo]!.currentState;
    if (estado != null && estado.hasError) estado.validate();
  }

  /// Escribe el valor calculado solo si el campo esta vacio o conserva el calculo anterior:
  /// no pisa lo que el usuario corrigio a mano. Devuelve el nuevo valor calculado.
  String? _autocompletar(String campo, String? calculado, String? anterior) {
    final controller = _c[campo]!;
    if (controller.text.isNotEmpty && controller.text != anterior) return anterior;
    controller.text = calculado ?? '';
    return calculado;
  }

  // ------------------------------------------------------------------ Correo

  String get _correo => _t('correo').toLowerCase();

  /// Solo se consulta un correo con formato valido, distinto del que ya tenia el cliente.
  bool _correoPorRevisar(String correo) =>
      ValidacionesCliente.correo(correo) == null && correo != widget.inicial?.correo.toLowerCase();

  void _alCambiarCorreo(String _) {
    _temporizadorCorreo?.cancel();
    final correo = _correo;
    if (_correoPorRevisar(correo) && !_correosRevisados.containsKey(correo)) {
      _temporizadorCorreo = Timer(_esperaCorreo, () => unawaited(_revisarCorreo(correo)));
    }
    // Actualiza el mensaje de ayuda (revisando / disponible / ya registrado)
    setState(() {});
  }

  /// Une las consultas repetidas del mismo correo en una sola peticion.
  Future<void> _revisarCorreo(String correo) => _revisionesCorreo[correo] ??= _consultarCorreo(correo);

  Future<void> _consultarCorreo(String correo) async {
    if (mounted) setState(() {});
    final resultado = await widget.consultarCorreoDisponible(correo);
    resultado.fold(
      (disponible) => _correosRevisados[correo] = disponible,
      // Si falla la red no se bloquea el registro: el servidor vuelve a validar al guardar
      (_) => _revisionesCorreo.remove(correo),
    );
    if (!mounted) return;
    setState(() {});
    // "Ya registrado" se muestra al momento, aunque el usuario siga escribiendo en el campo
    if (_correo == correo && _correosRevisados[correo] == false) {
      _llaves['correo']!.currentState?.validate();
    } else {
      _revalidarSiTieneError('correo');
    }
  }

  bool get _revisandoCorreo {
    final correo = _correo;
    return (_temporizadorCorreo?.isActive ?? false) ||
        (_revisionesCorreo.containsKey(correo) && !_correosRevisados.containsKey(correo));
  }

  String? _validarCorreo(String? valor) =>
      ValidacionesCliente.correo(valor) ??
      (_correosRevisados[_correo] == false ? 'Este correo ya está registrado; usa otro o inicia sesión' : null);

  String? get _ayudaCorreo {
    if (_revisandoCorreo) return 'Revisando si el correo está disponible...';
    if (_correosRevisados[_correo] ?? false) return 'Correo disponible';
    return widget.esEdicion ? 'Si lo cambias, también cambia tu usuario para iniciar sesión' : null;
  }

  // ------------------------------------------------------------------ Validaciones

  /// Reglas de cada campo de texto. Las usan los campos (al salir de ellos) y la revision de
  /// cada paso, que tambien cubre los pasos que no estan en pantalla.
  Map<String, FormFieldValidator<String>> get _validadores => {
    'nombre': (v) => ValidacionesCliente.nombre(v, campo: 'El nombre'),
    'segundoNombre': (v) => ValidacionesCliente.nombreOpcional(v, campo: 'El segundo nombre'),
    'apellidoPaterno': (v) => ValidacionesCliente.nombre(v, campo: 'El apellido paterno'),
    'apellidoMaterno': (v) => ValidacionesCliente.nombre(v, campo: 'El apellido materno'),
    if (!widget.esEdicion)
      'curp': (v) => ValidacionesCliente.curp(v, fechaNacimiento: _fechaNacimiento, sexo: _sexo, entidad: _entidad),
    if (!widget.esEdicion) 'rfc': (v) => ValidacionesCliente.rfc(v, curp: _c['curp']!.text),
    'nacionalidad': ValidacionesCliente.nacionalidad,
    'correo': _validarCorreo,
    'telefonoMovil': (v) => ValidacionesCliente.telefono(v, campo: 'El teléfono móvil'),
    'telefonoAlternativo': (v) => ValidacionesCliente.telefonoOpcional(v, campo: 'El teléfono alternativo'),
    'codigoPostal': (v) => ValidacionesCliente.codigoPostal(v) ?? _errorCp,
    'calle': (v) => ValidacionesCliente.texto(v, campo: 'La calle', maximo: maximoCalle),
    'numeroExterior': (v) => ValidacionesCliente.texto(v, campo: 'El número exterior', maximo: 10),
    'numeroInterior': (v) => ValidacionesCliente.texto(v, campo: 'El número interior', maximo: 10, obligatorio: false),
    'empresa': (v) => ValidacionesCliente.texto(v, campo: 'La empresa', maximo: 100, obligatorio: false),
    if (!widget.esEdicion) 'password': ValidacionesCliente.password,
    if (!widget.esEdicion) 'confirmarPassword': (v) => ValidacionesCliente.confirmarPassword(v, _c['password']!.text),
  };

  String? _validarFecha() => ValidacionesCliente.fechaNacimiento(_fechaNacimiento) ?? _coincideConCurpGuardada();
  String? _validarSexo() => ValidacionesCliente.obligatorio(_sexo, campo: 'El sexo') ?? _coincideConCurpGuardada();
  String? _validarEntidad() =>
      widget.esEdicion ? null : ValidacionesCliente.obligatorio(_entidad, campo: 'El estado de nacimiento');
  String? _validarEstadoCivil() => ValidacionesCliente.obligatorio(_estadoCivil, campo: 'El estado civil');
  String? _validarColonia() => _colonia == null ? 'Elige la colonia' : null;

  // ------------------------------------------------------------------ Pasos

  /// El formulario se llena por pasos para que no se vea todo de golpe. Cada paso declara sus
  /// campos (para revisarlo aunque no este en pantalla) y como se dibuja.
  List<_Paso> get _pasos => [
    _Paso(
      titulo: 'Datos personales',
      corto: 'Personales',
      descripcion: widget.esEdicion
          ? 'Nombre, fecha de nacimiento y estado civil'
          : 'Con tu nombre, fecha, sexo y estado de nacimiento calculamos tu CURP y RFC',
      icono: Icons.badge_outlined,
      campos: const ['nombre', 'segundoNombre', 'apellidoPaterno', 'apellidoMaterno', 'curp', 'rfc', 'nacionalidad'],
      otros: () => [_validarFecha(), _validarSexo(), _validarEntidad(), _validarEstadoCivil()],
      construir: _camposPersonales,
    ),
    _Paso(
      titulo: 'Contacto',
      corto: 'Contacto',
      descripcion: widget.esEdicion
          ? 'Correo y teléfonos'
          : 'Tu correo será tu usuario para iniciar sesión y ahí te llegarán tus tickets',
      icono: Icons.contact_phone_outlined,
      campos: const ['correo', 'telefonoMovil', 'telefonoAlternativo'],
      otros: () => const [],
      construir: _camposContacto,
    ),
    _Paso(
      titulo: 'Domicilio',
      corto: 'Domicilio',
      descripcion: 'Escribe tu código postal y elige tu colonia de la lista',
      icono: Icons.home_outlined,
      campos: const ['codigoPostal', 'calle', 'numeroExterior', 'numeroInterior'],
      otros: () => [_validarColonia()],
      construir: _camposDomicilio,
    ),
    _Paso(
      titulo: 'Información laboral',
      corto: 'Laboral',
      descripcion: 'Este paso es opcional: puedes dejarlo sin especificar',
      icono: Icons.work_outline,
      campos: const ['empresa'],
      otros: () => const [],
      construir: _camposLaborales,
    ),
    if (!widget.esEdicion)
      _Paso(
        titulo: 'Acceso',
        corto: 'Acceso',
        descripcion: 'Crea la contraseña con la que iniciarás sesión',
        icono: Icons.lock_outline,
        campos: const ['password', 'confirmarPassword'],
        otros: () => const [],
        construir: _camposAcceso,
      ),
  ];

  /// Revisa un paso con los valores guardados, aunque sus campos no esten en pantalla.
  bool _pasoValido(int indice) {
    final paso = _pasos[indice];
    final validadores = _validadores;
    return paso.campos.every((c) => validadores[c]?.call(_c[c]!.text) == null) &&
        paso.otros().every((error) => error == null);
  }

  int? get _primerPasoInvalido {
    for (var i = 0; i < _pasos.length; i++) {
      if (!_pasoValido(i)) return i;
    }
    return null;
  }

  /// En el alta solo se puede ir a un paso si los anteriores estan completos. En la edicion
  /// todo viene lleno, asi que se puede saltar a cualquiera.
  bool _puedeIrA(int indice) =>
      widget.esEdicion || indice <= _paso || List.generate(indice, (i) => i).every(_pasoValido);

  void _irA(int indice) {
    if (indice == _paso) return;
    setState(() {
      _visitados.add(_paso);
      _paso = indice;
    });
    // Lleva la vista al inicio del paso (en celular el formulario es largo)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final contexto = _claveEncabezado.currentContext;
      if (contexto != null && contexto.mounted) {
        unawaited(Scrollable.ensureVisible(contexto, duration: AppDurations.media));
      }
    });
  }

  /// Valida los campos en pantalla (los marca en rojo si hace falta).
  Future<bool> _validarPasoActual() async {
    if (_pasos[_paso].campos.contains('correo')) await _esperarRevisionCorreo();
    if (!mounted) return false;
    final valido = _formulario.currentState?.validate() ?? false;
    if (!valido) _avisar('Revisa los campos marcados en rojo');
    return valido;
  }

  Future<void> _siguiente() async {
    if (await _validarPasoActual() && mounted) _irA(_paso + 1);
  }

  /// Si el usuario avanza justo despues de escribir el correo, se espera su revision.
  Future<void> _esperarRevisionCorreo() async {
    final correo = _correo;
    if (_correoPorRevisar(correo) && !_correosRevisados.containsKey(correo)) {
      _temporizadorCorreo?.cancel();
      await _revisarCorreo(correo);
    }
  }

  // ------------------------------------------------------------------ Guardar

  Future<void> _guardar() async {
    if (!await _validarPasoActual() || !mounted) return;
    // Revisa tambien los pasos que no estan en pantalla; si alguno falla, lleva a el
    final invalido = _primerPasoInvalido;
    if (invalido != null) {
      _irA(invalido);
      WidgetsBinding.instance.addPostFrameCallback((_) => _formulario.currentState?.validate());
      _avisar('Revisa los datos de "${_pasos[invalido].titulo}"');
      return;
    }
    TextInput.finishAutofillContext();
    final datos = DatosCliente(
      nombre: _t('nombre'),
      segundoNombre: _t('segundoNombre').isEmpty ? null : _t('segundoNombre'),
      apellidoPaterno: _t('apellidoPaterno'),
      apellidoMaterno: _t('apellidoMaterno'),
      fechaNacimiento: _fechaNacimiento!,
      curp: _t('curp').toUpperCase(),
      rfc: _t('rfc').toUpperCase(),
      sexo: _sexo!,
      nacionalidad: _t('nacionalidad').toUpperCase(),
      estadoCivil: _estadoCivil!,
      correo: _t('correo').toLowerCase(),
      telefonoMovil: _t('telefonoMovil'),
      telefonoAlternativo: _t('telefonoAlternativo').isEmpty ? null : _t('telefonoAlternativo'),
      calle: _t('calle'),
      numeroExterior: _t('numeroExterior'),
      numeroInterior: _t('numeroInterior').isEmpty ? null : _t('numeroInterior'),
      colonia: _colonia!,
      codigoPostal: _t('codigoPostal'),
      ocupacion: _ocupacion,
      empresa: _t('empresa').isEmpty ? null : _t('empresa'),
      rangoIngresoMensual: _rangoIngreso,
    );
    await widget.onGuardar(datos, widget.esEdicion ? null : _c['password']!.text);
  }

  void _avisar(String mensaje) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(mensaje)));
  }

  // ------------------------------------------------------------------ Interfaz

  @override
  Widget build(BuildContext context) {
    final pasos = _pasos;
    final paso = pasos[_paso];
    final ultimo = _paso == pasos.length - 1;
    // Sin validacion automatica a nivel formulario: con ella, tocar un solo campo marcaba en
    // rojo todos los demas. Cada campo se valida al salir de el y cada paso al avanzar.
    return Form(
      key: _formulario,
      child: AutofillGroup(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            KeyedSubtree(
              key: _claveEncabezado,
              child: _IndicadorPasos(
                pasos: pasos,
                actual: _paso,
                completado: (i) => i != _paso && (i < _paso || _visitados.contains(i)) && _pasoValido(i),
                habilitado: (i) => !widget.guardando && _puedeIrA(i),
                onTap: _irA,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            _Seccion(
              // La llave hace que cada paso se construya de cero (sin errores del paso anterior)
              key: ValueKey(_paso),
              titulo: paso.titulo,
              descripcion: paso.descripcion,
              icono: paso.icono,
              children: paso.construir(),
            ),
            _botones(ultimo: ultimo),
          ],
        ),
      ),
    );
  }

  Widget _botones({required bool ultimo}) {
    final anterior = _paso == 0
        ? null
        : AppButton(
            texto: 'Anterior',
            icono: Icons.arrow_back,
            variante: AppButtonVariante.secundario,
            onPressed: widget.guardando ? null : () => _irA(_paso - 1),
          );
    final principal = ultimo
        ? AppButton(
            texto: widget.textoBoton,
            icono: Icons.check,
            expandir: true,
            cargando: widget.guardando,
            onPressed: _guardar,
          )
        : AppButton(
            texto: 'Siguiente',
            icono: Icons.arrow_forward,
            expandir: true,
            onPressed: widget.guardando ? null : _siguiente,
          );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            if (anterior != null) ...[anterior, const SizedBox(width: AppSpacing.md)],
            Expanded(child: principal),
          ],
        ),
        // En la edicion se puede guardar desde cualquier paso: casi siempre se cambia un solo dato
        if (widget.esEdicion && !ultimo) ...[
          const SizedBox(height: AppSpacing.sm),
          AppButton(
            texto: widget.textoBoton,
            icono: Icons.save_outlined,
            variante: AppButtonVariante.secundario,
            expandir: true,
            cargando: widget.guardando,
            onPressed: _guardar,
          ),
        ],
      ],
    );
  }

  List<Widget> _camposPersonales() {
    final bloqueado = widget.guardando;
    return [
      _texto(
        'nombre',
        'Nombre',
        Icons.person_outline,
        formatos: Formateadores.soloLetras,
        longitudMaxima: ValidacionesCliente.maximoNombre,
        aviso: _avisoNombre,
        alCambiar: (_) => _recalcularClaves(),
        autofill: const [AutofillHints.givenName],
      ),
      _texto(
        'segundoNombre',
        'Segundo nombre (opcional)',
        Icons.person_outline,
        formatos: Formateadores.soloLetras,
        longitudMaxima: ValidacionesCliente.maximoNombre,
        aviso: _avisoNombre,
        alCambiar: (_) => _recalcularClaves(),
        autofill: const [AutofillHints.middleName],
      ),
      _texto(
        'apellidoPaterno',
        'Apellido paterno',
        Icons.person_outline,
        formatos: Formateadores.soloLetras,
        longitudMaxima: ValidacionesCliente.maximoNombre,
        aviso: _avisoNombre,
        alCambiar: (_) => _recalcularClaves(),
        autofill: const [AutofillHints.familyName],
      ),
      _texto(
        'apellidoMaterno',
        'Apellido materno',
        Icons.person_outline,
        formatos: Formateadores.soloLetras,
        longitudMaxima: ValidacionesCliente.maximoNombre,
        aviso: _avisoNombre,
        alCambiar: (_) => _recalcularClaves(),
      ),
      _campoFecha(bloqueado),
      _desplegable<Sexo>(
        etiqueta: 'Sexo',
        icono: Icons.wc_outlined,
        valor: _sexo,
        opciones: {for (final s in Sexo.values) s: s.etiqueta},
        validar: _validarSexo,
        alCambiar: bloqueado
            ? null
            : (s) => setState(() {
                _sexo = s;
                _recalcularClaves();
              }),
      ),
      if (!widget.esEdicion)
        _desplegable<EntidadNacimiento>(
          etiqueta: 'Estado de nacimiento',
          icono: Icons.place_outlined,
          valor: _entidad,
          opciones: {for (final e in EntidadNacimiento.values) e: e.etiqueta},
          validar: _validarEntidad,
          alCambiar: bloqueado
              ? null
              : (e) => setState(() {
                  _entidad = e;
                  _recalcularClaves();
                }),
        ),
      _texto(
        'curp',
        'CURP',
        Icons.fingerprint,
        formatos: Formateadores.claveMayusculas(18),
        habilitado: !widget.esEdicion,
        aviso: 'La CURP solo lleva letras y números',
        ayuda: widget.esEdicion
            ? 'La CURP no se puede modificar'
            : 'Se calcula con tus datos. Compárala con tu CURP oficial: los 2 últimos caracteres pueden variar',
      ),
      _texto(
        'rfc',
        'RFC',
        Icons.receipt_outlined,
        formatos: Formateadores.claveMayusculas(13),
        habilitado: !widget.esEdicion,
        aviso: 'El RFC solo lleva letras y números',
        ayuda: widget.esEdicion
            ? 'El RFC no se puede modificar'
            : 'Se calcula con tus datos. Verifica la homoclave con tu constancia del SAT',
      ),
      _texto(
        'nacionalidad',
        'Nacionalidad',
        Icons.flag_outlined,
        formatos: Formateadores.claveMayusculas(3, permitirNumeros: false),
        aviso: 'La nacionalidad son 3 letras, sin números',
        ayuda: 'Código de 3 letras, por ejemplo MEX',
      ),
      _desplegable<EstadoCivil>(
        etiqueta: 'Estado civil',
        icono: Icons.favorite_border,
        valor: _estadoCivil,
        opciones: {for (final e in EstadoCivil.values) e: e.etiqueta},
        validar: _validarEstadoCivil,
        alCambiar: bloqueado ? null : (e) => setState(() => _estadoCivil = e),
      ),
    ];
  }

  static const _avisoNombre = 'Solo se permiten letras (sin números ni símbolos) y un espacio entre palabras';
  static const _avisoNumeros = 'Solo se permiten números';
  static const _avisoTextoSeguro = "Ese carácter no está permitido: usa letras, números y . , # / & ( ) ' -";

  List<Widget> _camposContacto() => [
    _texto(
      'correo',
      'Correo electrónico',
      Icons.alternate_email,
      teclado: TextInputType.emailAddress,
      formatos: Formateadores.correo,
      longitudMaxima: ValidacionesCliente.maximoCorreo,
      aviso: 'El correo no lleva espacios',
      ayuda: _ayudaCorreo,
      alCambiar: _alCambiarCorreo,
      autofill: const [AutofillHints.email],
    ),
    _texto(
      'telefonoMovil',
      'Teléfono móvil',
      Icons.smartphone,
      teclado: TextInputType.phone,
      formatos: Formateadores.soloDigitos(10),
      aviso: _avisoNumeros,
      ayuda: '10 dígitos',
      autofill: const [AutofillHints.telephoneNumberNational],
    ),
    _texto(
      'telefonoAlternativo',
      'Teléfono alternativo (opcional)',
      Icons.phone_outlined,
      teclado: TextInputType.phone,
      formatos: Formateadores.soloDigitos(10),
      aviso: _avisoNumeros,
    ),
  ];

  List<Widget> _camposDomicilio() => [
    _texto(
      'codigoPostal',
      'Código postal',
      Icons.markunread_mailbox_outlined,
      teclado: TextInputType.number,
      formatos: Formateadores.soloDigitos(5),
      aviso: _avisoNumeros,
      ayuda: _consultandoCp
          ? 'Buscando colonias...'
          : _infoCp == null
          ? '5 dígitos'
          : '${_infoCp!.municipio}, ${_infoCp!.estado}',
      alCambiar: (v) => unawaited(_consultarCp(v)),
      autofill: const [AutofillHints.postalCode],
    ),
    _campoColonia(widget.guardando),
    _texto(
      'calle',
      'Calle',
      Icons.signpost_outlined,
      formatos: Formateadores.textoSeguro(maximoCalle),
      longitudMaxima: maximoCalle,
      aviso: _avisoTextoSeguro,
      autofill: const [AutofillHints.streetAddressLine1],
    ),
    _texto(
      'numeroExterior',
      'Número exterior',
      Icons.tag,
      formatos: Formateadores.textoSeguro(10),
      aviso: _avisoTextoSeguro,
    ),
    _texto(
      'numeroInterior',
      'Número interior (opcional)',
      Icons.tag,
      formatos: Formateadores.textoSeguro(10),
      aviso: _avisoTextoSeguro,
    ),
  ];

  List<Widget> _camposLaborales() => [
    _opcional<Ocupacion>(
      etiqueta: 'Ocupación',
      icono: Icons.work_outline,
      valor: _ocupacion,
      opciones: {for (final o in Ocupacion.values) o: o.etiqueta},
      alCambiar: (o) => setState(() => _ocupacion = o),
    ),
    _texto(
      'empresa',
      'Empresa (opcional)',
      Icons.business_outlined,
      formatos: Formateadores.textoSeguro(100),
      aviso: _avisoTextoSeguro,
    ),
    _opcional<RangoIngreso>(
      etiqueta: 'Ingreso mensual',
      icono: Icons.payments_outlined,
      valor: _rangoIngreso,
      opciones: {for (final r in RangoIngreso.values) r: r.etiqueta},
      alCambiar: (r) => setState(() => _rangoIngreso = r),
    ),
  ];

  List<Widget> _camposAcceso() => [
    _texto(
      'password',
      'Contraseña',
      Icons.key_outlined,
      esContrasena: true,
      ayuda: 'Mínimo 8 caracteres con mayúscula, minúscula, número y carácter especial',
      // La confirmacion depende de la contrasena: si ya marcaba error, se revisa de nuevo
      alCambiar: (_) => _revalidarSiTieneError('confirmarPassword'),
      autofill: const [AutofillHints.newPassword],
    ),
    _texto('confirmarPassword', 'Confirmar contraseña', Icons.key_outlined, esContrasena: true),
  ];

  Widget _texto(
    String campo,
    String etiqueta,
    IconData icono, {
    List<TextInputFormatter>? formatos,
    TextInputType? teclado,
    String? ayuda,
    String? aviso,
    bool habilitado = true,
    bool esContrasena = false,
    int? longitudMaxima,
    Iterable<String>? autofill,
    ValueChanged<String>? alCambiar,
  }) => AppTextField(
    longitudMaxima: longitudMaxima,
    mostrarContador: longitudMaxima != null,
    etiqueta: etiqueta,
    controller: _c[campo],
    icono: icono,
    validator: _validadores[campo],
    formatos: formatos,
    teclado: teclado,
    ayuda: ayuda,
    avisoCaracterInvalido: aviso,
    esContrasena: esContrasena,
    autofill: autofill,
    accion: TextInputAction.next,
    habilitado: habilitado && !widget.guardando,
    onChanged: alCambiar,
    validarAlSalir: true,
    marcarValido: true,
    campoKey: _llaves[campo],
  );

  /// Decoracion de los campos que no son de texto: en verde cuando ya tienen un valor correcto.
  InputDecoration _decoracion({
    required String etiqueta,
    required IconData icono,
    required bool valido,
    String? ayuda,
  }) {
    final verde = AppColors.exitoPara(Theme.of(context).brightness);
    final borde = OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.md),
      borderSide: BorderSide(color: verde, width: 1.6),
    );
    return InputDecoration(
      labelText: etiqueta,
      prefixIcon: Icon(icono),
      helperText: ayuda,
      helperMaxLines: 2,
      errorMaxLines: 3,
      enabledBorder: valido ? borde : null,
      focusedBorder: valido ? borde.copyWith(borderSide: BorderSide(color: verde, width: 2)) : null,
    );
  }

  Widget _campoFecha(bool bloqueado) {
    final hoy = DateTime.now();
    final limite = DateTime(hoy.year - ValidacionesCliente.edadMinima, hoy.month, hoy.day);
    final valida = _fechaNacimiento != null && _validarFecha() == null;
    // Sin validacion automatica: abrir el calendario quita el foco al campo y marcaria el error
    // antes de elegir. Se valida al avanzar, o de nuevo al elegir una fecha si ya tenia error.
    return TextFormField(
      key: _llaves['fecha'],
      controller: _c['fecha'],
      readOnly: true,
      enabled: !bloqueado,
      decoration: _decoracion(
        etiqueta: 'Fecha de nacimiento',
        icono: Icons.cake_outlined,
        valido: valida,
        ayuda: 'Debes ser mayor de edad',
      ).copyWith(suffixIcon: valida ? _palomita() : null),
      validator: (_) => _validarFecha(),
      onTap: () async {
        final elegida = await showDatePicker(
          context: context,
          initialDate: _fechaNacimiento ?? limite,
          firstDate: DateTime(hoy.year - ValidacionesCliente.edadMaxima),
          lastDate: limite,
          helpText: 'Fecha de nacimiento',
        );
        if (elegida != null && mounted) {
          setState(() {
            _fechaNacimiento = elegida;
            _c['fecha']!.text = _formatoFecha(elegida);
            _recalcularClaves();
          });
          _revalidarSiTieneError('fecha');
        }
      },
    );
  }

  Widget _palomita() => Icon(
    Icons.check_circle,
    color: AppColors.exitoPara(Theme.of(context).brightness),
    semanticLabel: 'Campo correcto',
  );

  Widget _campoColonia(bool bloqueado) {
    final colonias = [...?_infoCp?.colonias];
    if (_colonia != null && !colonias.contains(_colonia)) colonias.insert(0, _colonia!);
    return DropdownButtonFormField<String>(
      key: ValueKey('colonia-${_infoCp?.codigoPostal}'),
      initialValue: _colonia,
      isExpanded: true,
      decoration: _decoracion(
        etiqueta: 'Colonia',
        icono: Icons.location_city_outlined,
        valido: _colonia != null,
        ayuda: colonias.isEmpty ? 'Escribe primero el código postal' : null,
      ),
      items: [
        for (final c in colonias)
          DropdownMenuItem(
            value: c,
            child: Text(c, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: bloqueado || colonias.isEmpty ? null : (c) => setState(() => _colonia = c),
      // Solo se valida al elegir una opcion (o al avanzar), no por tocar otros campos
      autovalidateMode: AutovalidateMode.onUserInteraction,
      validator: (_) => _validarColonia(),
    );
  }

  Widget _desplegable<T>({
    required String etiqueta,
    required IconData icono,
    required T? valor,
    required Map<T, String> opciones,
    required String? Function() validar,
    required ValueChanged<T?>? alCambiar,
  }) => DropdownButtonFormField<T>(
    initialValue: valor,
    isExpanded: true,
    decoration: _decoracion(etiqueta: etiqueta, icono: icono, valido: valor != null && validar() == null),
    items: [for (final o in opciones.entries) DropdownMenuItem(value: o.key, child: Text(o.value))],
    onChanged: alCambiar,
    autovalidateMode: AutovalidateMode.onUserInteraction,
    validator: (_) => validar(),
  );

  /// Desplegable de un catalogo opcional: la primera opcion deja el dato sin especificar.
  Widget _opcional<T extends Object>({
    required String etiqueta,
    required IconData icono,
    required T? valor,
    required Map<T, String> opciones,
    required ValueChanged<T?> alCambiar,
  }) => DropdownButtonFormField<T?>(
    initialValue: valor,
    isExpanded: true,
    decoration: _decoracion(etiqueta: etiqueta, icono: icono, valido: valor != null),
    items: [
      const DropdownMenuItem(child: Text('Sin especificar')),
      for (final o in opciones.entries)
        DropdownMenuItem(
          value: o.key,
          child: Text(o.value, overflow: TextOverflow.ellipsis),
        ),
    ],
    onChanged: widget.guardando ? null : alCambiar,
  );

  /// En la edicion la CURP no cambia, asi que la fecha y el sexo deben seguir coincidiendo con ella.
  String? _coincideConCurpGuardada() {
    if (!widget.esEdicion) return null;
    final error = ValidacionesCliente.curp(_c['curp']!.text, fechaNacimiento: _fechaNacimiento, sexo: _sexo);
    return error != null && error.contains('no coincide') ? error : null;
  }
}

/// Un paso del formulario.
class _Paso {
  const _Paso({
    required this.titulo,
    required this.corto,
    required this.descripcion,
    required this.icono,
    required this.campos,
    required this.otros,
    required this.construir,
  });

  final String titulo;

  /// Nombre corto para el indicador de pasos.
  final String corto;
  final String descripcion;
  final IconData icono;

  /// Campos de texto del paso (sus reglas estan en _validadores).
  final List<String> campos;

  /// Errores de los campos que no son de texto (fecha y desplegables).
  final List<String?> Function() otros;
  final List<Widget> Function() construir;
}

/// Indicador de avance: circulos numerados unidos por una linea. Los pasos completos llevan
/// palomita; en pantallas anchas se muestra el nombre de cada paso y en angostas solo el actual.
class _IndicadorPasos extends StatelessWidget {
  const _IndicadorPasos({
    required this.pasos,
    required this.actual,
    required this.completado,
    required this.habilitado,
    required this.onTap,
  });

  final List<_Paso> pasos;
  final int actual;
  final bool Function(int) completado;
  final bool Function(int) habilitado;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final c = tema.colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: LayoutBuilder(
          builder: (context, restricciones) {
            final conNombres = restricciones.maxWidth >= 560;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var i = 0; i < pasos.length; i++) ...[
                      if (i > 0)
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(top: 17),
                            child: Container(height: 2, color: i <= actual ? c.primary : c.outlineVariant),
                          ),
                        ),
                      _CirculoPaso(
                        numero: i + 1,
                        nombre: conNombres ? pasos[i].corto : null,
                        actual: i == actual,
                        completado: completado(i),
                        onTap: habilitado(i) ? () => onTap(i) : null,
                        etiquetaAccesible: 'Paso ${i + 1} de ${pasos.length}: ${pasos[i].titulo}',
                      ),
                    ],
                  ],
                ),
                if (!conNombres) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'Paso ${actual + 1} de ${pasos.length} · ${pasos[actual].titulo}',
                    textAlign: TextAlign.center,
                    style: tema.textTheme.labelLarge?.copyWith(color: c.onSurfaceVariant),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _CirculoPaso extends StatelessWidget {
  const _CirculoPaso({
    required this.numero,
    required this.nombre,
    required this.actual,
    required this.completado,
    required this.onTap,
    required this.etiquetaAccesible,
  });

  final int numero;
  final String? nombre;
  final bool actual;
  final bool completado;
  final VoidCallback? onTap;
  final String etiquetaAccesible;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final c = tema.colorScheme;
    final verde = AppColors.exitoPara(tema.brightness);
    final (fondo, contenido, borde) = actual
        ? (c.primary, c.onPrimary, c.primary)
        : completado
        ? (verde, tema.brightness == Brightness.dark ? Colors.black : Colors.white, verde)
        : (Colors.transparent, c.onSurfaceVariant, c.outline);
    return Semantics(
      button: onTap != null,
      selected: actual,
      label: '$etiquetaAccesible${completado ? ', completo' : ''}',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedContainer(
                duration: AppDurations.media,
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: fondo,
                  border: Border.all(color: borde, width: 2),
                ),
                alignment: Alignment.center,
                child: completado && !actual
                    ? Icon(Icons.check, size: 20, color: contenido)
                    : Text(
                        '$numero',
                        style: TextStyle(color: contenido, fontWeight: FontWeight.w700),
                      ),
              ),
              if (nombre != null) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  nombre!,
                  style: tema.textTheme.labelMedium?.copyWith(
                    color: actual ? c.primary : c.onSurfaceVariant,
                    fontWeight: actual ? FontWeight.w700 : FontWeight.w400,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Tarjeta de un paso: titulo, descripcion y sus campos. En pantallas anchas acomoda los
/// campos en dos columnas.
class _Seccion extends StatelessWidget {
  const _Seccion({
    required this.titulo,
    required this.descripcion,
    required this.icono,
    required this.children,
    super.key,
  });

  final String titulo;
  final String descripcion;
  final IconData icono;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icono, color: tema.colorScheme.primary),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Semantics(header: true, child: Text(titulo, style: tema.textTheme.titleMedium)),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(descripcion, style: tema.textTheme.bodySmall?.copyWith(color: tema.colorScheme.onSurfaceVariant)),
              const SizedBox(height: AppSpacing.md),
              LayoutBuilder(
                builder: (context, restricciones) {
                  final dosColumnas = restricciones.maxWidth >= 560;
                  final ancho = dosColumnas ? (restricciones.maxWidth - AppSpacing.md) / 2 : restricciones.maxWidth;
                  return Wrap(
                    spacing: AppSpacing.md,
                    runSpacing: AppSpacing.md,
                    children: [for (final c in children) SizedBox(width: ancho, child: c)],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
