import '../../../../core/error/exceptions.dart';
import '../../domain/entities/desafio_verificacion.dart';

/// Conversion de la respuesta de POST /auth/login.
abstract final class DesafioVerificacionModel {
  static DesafioVerificacion fromJson(Map<String, dynamic> json) {
    final id = json['desafioId'];
    final expira = json['expiraEnSegundos'];
    final vincular = json['requiereVinculacion'] == true;
    final uri = json['otpauthUri'];
    final clave = json['claveManual'];
    if (id is! String || expira is! num) throw const InvalidResponseException();
    // Para vincular, el QR debe ser un otpauth://totp valido
    if (vincular && (uri is! String || !uri.startsWith('otpauth://totp/') || clave is! String)) {
      throw const InvalidResponseException();
    }
    return DesafioVerificacion(
      id: id,
      expiraEn: Duration(seconds: expira.toInt()),
      requiereVinculacion: vincular,
      otpauthUri: vincular ? uri as String : null,
      claveManual: vincular ? clave as String : null,
    );
  }
}
