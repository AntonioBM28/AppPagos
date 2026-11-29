import 'entities/cliente.dart';
import 'entities/entidad_nacimiento.dart';

/// Calcula la CURP y el RFC de persona fisica a partir del nombre, los apellidos, la
/// fecha de nacimiento, el sexo y la entidad de nacimiento.
///
/// * CURP (RENAPO): 4 letras del nombre, fecha AAMMDD, sexo, entidad, 3 consonantes
///   internas, un caracter de diferenciacion y el digito verificador. El caracter 17 lo
///   asigna RENAPO para evitar duplicados; aqui se usa el valor habitual ('0' para
///   nacidos antes de 2000 y 'A' despues), por eso la CURP calculada puede diferir en ese
///   caracter y en el verificador. El campo sigue siendo editable.
/// * RFC (SAT): los mismos 10 primeros caracteres de la CURP, la homoclave de 2
///   caracteres calculada con el nombre completo y el digito verificador.
abstract final class CalculoCurpRfc {
  /// Devuelve la CURP, o null si todavia falta algun dato para calcularla.
  static String? curp({
    required String nombre,
    String? segundoNombre,
    required String apellidoPaterno,
    required String apellidoMaterno,
    required DateTime? fechaNacimiento,
    required Sexo? sexo,
    required EntidadNacimiento? entidad,
  }) {
    if (fechaNacimiento == null || sexo == null || entidad == null) return null;
    final paterno = _palabraPrincipal(apellidoPaterno);
    final materno = _palabraPrincipal(apellidoMaterno);
    final nombreClave = _nombreParaClave(nombre, segundoNombre);
    if (paterno.isEmpty || nombreClave.isEmpty) return null;

    final base17 = '${_letras(paterno, materno, nombreClave)}${_aammdd(fechaNacimiento)}${sexo.codigo}'
        '${entidad.codigo}${_consonanteInterna(paterno)}${_consonanteInterna(materno)}'
        '${_consonanteInterna(nombreClave)}${fechaNacimiento.year < 2000 ? '0' : 'A'}';
    return '$base17${_verificadorCurp(base17)}';
  }

  /// Devuelve el RFC con homoclave, o null si todavia falta algun dato.
  static String? rfc({
    required String nombre,
    String? segundoNombre,
    required String apellidoPaterno,
    required String apellidoMaterno,
    required DateTime? fechaNacimiento,
  }) {
    if (fechaNacimiento == null) return null;
    final paterno = _palabraPrincipal(apellidoPaterno);
    final materno = _palabraPrincipal(apellidoMaterno);
    final nombreClave = _nombreParaClave(nombre, segundoNombre);
    if (paterno.isEmpty || nombreClave.isEmpty) return null;

    final base10 = '${_letras(paterno, materno, nombreClave)}${_aammdd(fechaNacimiento)}';
    final nombreCompleto = [apellidoPaterno, apellidoMaterno, nombre, segundoNombre ?? '']
        .map(_normalizar)
        .where((p) => p.isNotEmpty)
        .join(' ');
    final base12 = '$base10${_homoclave(nombreCompleto)}';
    return '$base12${_verificadorRfc(base12)}';
  }

  // ------------------------------------------------------------------ Primeras 4 letras

  static const _vocales = 'AEIOU';

  /// Particulas que no se toman en cuenta en apellidos y nombres compuestos.
  static const _particulas = {
    'DA', 'DAS', 'DE', 'DEL', 'DER', 'DI', 'DIE', 'DD', 'EL', 'LA', 'LOS', 'LAS', 'LE', 'LES', //
    'MAC', 'MC', 'VAN', 'VON', 'Y',
  };

  /// Con un nombre compuesto que empieza con Maria o Jose se usa el siguiente nombre.
  static const _nombresComunes = {'MARIA', 'MA', 'M', 'JOSE', 'J'};

  /// Combinaciones que RENAPO evita: se cambia la segunda letra por X.
  static const _inconvenientes = {
    'BACA', 'BAKA', 'BUEI', 'BUEY', 'CACA', 'CACO', 'CAGA', 'CAGO', 'CAKA', 'CAKO', 'COGE', 'COGI', //
    'COJA', 'COJE', 'COJI', 'COJO', 'COLA', 'CULO', 'FALO', 'FETO', 'GETA', 'GUEI', 'GUEY', 'JETA', //
    'JOTO', 'KACA', 'KACO', 'KAGA', 'KAGO', 'KAKA', 'KAKO', 'KOGE', 'KOGI', 'KOJA', 'KOJE', 'KOJI', //
    'KOJO', 'KOLA', 'KULO', 'LILO', 'LOCA', 'LOCO', 'LOKA', 'LOKO', 'MAME', 'MAMO', 'MEAR', 'MEAS', //
    'MEON', 'MIAR', 'MION', 'MOCO', 'MOKO', 'MULA', 'MULO', 'NACA', 'NACO', 'PEDA', 'PEDO', 'PENE', //
    'PIPI', 'PITO', 'POPO', 'PUTA', 'PUTO', 'QULO', 'RATA', 'ROBA', 'ROBE', 'ROBO', 'RUIN', 'SENO', //
    'TETA', 'VACA', 'VAGA', 'VAGO', 'VAKA', 'VUEI', 'VUEY', 'WUEI', 'WUEY',
  };

  static String _letras(String paterno, String materno, String nombre) {
    final primeraVocal = paterno.substring(1).split('').firstWhere(_vocales.contains, orElse: () => 'X');
    final letras = '${_sinEnie(paterno[0])}$primeraVocal${materno.isEmpty ? 'X' : _sinEnie(materno[0])}'
        '${_sinEnie(nombre[0])}';
    return _inconvenientes.contains(letras) ? '${letras[0]}X${letras.substring(2)}' : letras;
  }

  /// Primera palabra que no es particula ("DE LA CRUZ" -> "CRUZ").
  static String _palabraPrincipal(String? texto) {
    final palabras = _normalizar(texto).split(' ').where((p) => p.isNotEmpty).toList();
    return palabras.firstWhere((p) => !_particulas.contains(p), orElse: () => palabras.lastOrNull ?? '');
  }

  static String _nombreParaClave(String nombre, String? segundoNombre) {
    final palabras = _normalizar('$nombre ${segundoNombre ?? ''}')
        .split(' ')
        .where((p) => p.isNotEmpty && !_particulas.contains(p))
        .toList();
    if (palabras.isEmpty) return '';
    return palabras.length > 1 && _nombresComunes.contains(palabras.first) ? palabras[1] : palabras.first;
  }

  static String _consonanteInterna(String palabra) {
    if (palabra.length < 2) return 'X';
    final consonante =
        palabra.substring(1).split('').firstWhere((c) => !_vocales.contains(c), orElse: () => 'X');
    return _sinEnie(consonante);
  }

  static String _sinEnie(String letra) => letra == 'Ñ' ? 'X' : letra;

  // ------------------------------------------------------------------ Verificador de la CURP

  static const _alfabetoCurp = '0123456789ABCDEFGHIJKLMNÑOPQRSTUVWXYZ';

  static String _verificadorCurp(String base17) {
    var suma = 0;
    for (var i = 0; i < 17; i++) {
      suma += _alfabetoCurp.indexOf(base17[i]) * (18 - i);
    }
    return ((10 - suma % 10) % 10).toString();
  }

  // ------------------------------------------------------------------ Homoclave del RFC

  static const _caracteresHomoclave = '123456789ABCDEFGHIJKLMNPQRSTUVWXYZ';

  /// Valor de cada caracter del nombre completo segun la tabla del SAT.
  static String _valorHomoclave(String c) {
    if (c == ' ') return '00';
    if (c == '&') return '10';
    if (c == 'Ñ') return '40';
    final codigo = c.codeUnitAt(0);
    if (codigo >= 0x30 && codigo <= 0x39) return '0$c';
    if (c.compareTo('A') >= 0 && c.compareTo('I') <= 0) return '${codigo - 0x41 + 11}';
    if (c.compareTo('J') >= 0 && c.compareTo('R') <= 0) return '${codigo - 0x4A + 21}';
    if (c.compareTo('S') >= 0 && c.compareTo('Z') <= 0) return '${codigo - 0x53 + 32}';
    return '00';
  }

  static String _homoclave(String nombreCompleto) {
    final digitos = '0${nombreCompleto.split('').map(_valorHomoclave).join()}';
    var suma = 0;
    for (var i = 0; i < digitos.length - 1; i++) {
      suma += int.parse(digitos.substring(i, i + 2)) * int.parse(digitos[i + 1]);
    }
    final ultimos3 = suma % 1000;
    return '${_caracteresHomoclave[ultimos3 ~/ 34]}${_caracteresHomoclave[ultimos3 % 34]}';
  }

  // ------------------------------------------------------------------ Verificador del RFC

  static const _alfabetoRfc = '0123456789ABCDEFGHIJKLMN&OPQRSTUVWXYZ Ñ';

  static String _verificadorRfc(String base12) {
    var suma = 0;
    for (var i = 0; i < 12; i++) {
      suma += _alfabetoRfc.indexOf(base12[i]) * (13 - i);
    }
    final residuo = suma % 11;
    if (residuo == 0) return '0';
    final digito = 11 - residuo;
    return digito == 10 ? 'A' : '$digito';
  }

  // ------------------------------------------------------------------ Utilidades

  static const _acentos = {
    'Á': 'A', 'À': 'A', 'Ä': 'A', 'Â': 'A', 'É': 'E', 'È': 'E', 'Ë': 'E', 'Ê': 'E', //
    'Í': 'I', 'Ì': 'I', 'Ï': 'I', 'Î': 'I', 'Ó': 'O', 'Ò': 'O', 'Ö': 'O', 'Ô': 'O', //
    'Ú': 'U', 'Ù': 'U', 'Ü': 'U', 'Û': 'U',
  };

  /// Mayusculas sin acentos (conserva la Ñ), solo letras y un espacio entre palabras.
  static String _normalizar(String? texto) {
    final mayusculas = (texto ?? '').toUpperCase().split('').map((c) => _acentos[c] ?? c).join();
    return mayusculas.replaceAll(RegExp('[^A-ZÑ ]'), '').trim().replaceAll(RegExp(r'\s+'), ' ');
  }

  static String _aammdd(DateTime fecha) => '${(fecha.year % 100).toString().padLeft(2, '0')}'
      '${fecha.month.toString().padLeft(2, '0')}'
      '${fecha.day.toString().padLeft(2, '0')}';
}
