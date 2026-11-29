import 'package:equatable/equatable.dart';

/// Resultado del primer paso del login: la contrasena fue correcta. Falta el codigo de
/// Google Authenticator; todavia no hay sesion.
class DesafioVerificacion extends Equatable {
  const DesafioVerificacion({
    required this.id,
    required this.expiraEn,
    this.requiereVinculacion = false,
    this.otpauthUri,
    this.claveManual,
  });

  /// Identificador que se envia junto con el codigo. No permite entrar por si solo.
  final String id;

  /// Tiempo para escribir el codigo.
  final Duration expiraEn;

  /// Primera vez: el usuario debe vincular Google Authenticator (escanear el QR).
  final bool requiereVinculacion;

  /// Contenido del codigo QR (otpauth://totp/...). Solo al vincular.
  final String? otpauthUri;

  /// Clave para capturarla a mano en Google Authenticator. Solo al vincular.
  final String? claveManual;

  @override
  List<Object?> get props => [id, expiraEn, requiereVinculacion, otpauthUri, claveManual];
}
