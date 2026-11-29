import 'package:pagosapp/core/error/failures.dart';
import 'package:pagosapp/core/result/result.dart';
import 'package:pagosapp/features/compras/domain/compra.dart';
import 'package:pagosapp/features/historial/domain/operacion.dart';

/// Simula al servidor: NIP correcto 2580, codigo de Google Authenticator 123456 y GestoPago fuera de servicio
/// (toda compra se rechaza sin cargo y devuelve su ticket).
class FakeComprasRepository implements ComprasRepository {
  FakeComprasRepository({this.nip});

  String? nip;
  int intentosFallidos = 0;
  final List<SolicitudCompra> autorizadas = [];
  static const codigoCorrecto = '123456';
  final List<(SolicitudCompra, String, String)> compras = [];
  Failure? fallaCompra;

  @override
  Future<Result<bool>> nipConfigurado() async => Success(nip != null);

  @override
  Future<Result<void>> crearNip(String nip, String confirmacion) async {
    if (this.nip != null) return const ErrorResult(ConflictFailure('Ya tienes un NIP configurado'));
    this.nip = nip;
    return const Success(null);
  }

  @override
  Future<Result<void>> cambiarNip({required String actual, required String nuevo, required String confirmacion}) async {
    if (actual != nip) return const ErrorResult(ValidationFailure('NIP incorrecto. Te quedan 2 intentos'));
    nip = nuevo;
    return const Success(null);
  }

  @override
  Future<Result<AutorizacionCompra>> autorizar(SolicitudCompra compra, String nip) async {
    if (nip != this.nip) {
      intentosFallidos++;
      return ErrorResult(ValidationFailure('NIP incorrecto. Te quedan ${3 - intentosFallidos} intentos'));
    }
    autorizadas.add(compra);
    return const Success(AutorizacionCompra(autorizacionId: 'aut-1', vigencia: Duration(minutes: 3)));
  }

  @override
  Future<Result<Ticket>> comprar(
    SolicitudCompra compra,
    AutorizacionCompra autorizacion, {
    required String codigoAutenticador,
    required String claveIdempotencia,
  }) async {
    compras.add((compra, codigoAutenticador, claveIdempotencia));
    if (fallaCompra != null) return ErrorResult(fallaCompra!);
    if (codigoAutenticador != codigoCorrecto) {
      return const ErrorResult(
        ValidationFailure('El codigo de Google Authenticator es incorrecto. Te quedan 2 intentos'),
      );
    }
    return Success(
      Ticket(
        id: '9b0f2c1e-aaaa-bbbb-cccc-1234567890ab',
        estado: EstadoOperacion.rechazada,
        fecha: DateTime(2026, 11, 27, 12, 30),
        monto: compra.monto,
        motivo: 'El servicio de GestoPago no está disponible en este momento. No se realizó ningún cargo a tu cuenta',
        codigoRespuesta: 'GP-NODIS',
        producto: r'Telcel $100',
        servicio: 'Telcel',
        referencia: '******5678',
        numeroCuenta: '******0009',
        nombreCliente: 'Jose Balderas',
        saldoDisponible: 500,
        upc: '123456789012345',
        leyendaProducto: 'Recarga valida por 30 dias. Consulta terminos en tu operador.',
      ),
    );
  }
}
