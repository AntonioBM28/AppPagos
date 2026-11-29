import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pagosapp/core/error/failures.dart';
import 'package:pagosapp/core/network/api_client.dart';
import 'package:pagosapp/core/network/interceptors/error_interceptor.dart';
import 'package:pagosapp/core/result/result.dart';
import 'package:pagosapp/features/clientes/domain/entities/cliente.dart';
import 'package:pagosapp/features/compras/data/compras_repository_impl.dart';
import 'package:pagosapp/features/compras/domain/compra.dart';
import 'package:pagosapp/features/compras/presentation/compra_cubit.dart';
import 'package:pagosapp/features/compras/presentation/widgets/teclado_nip.dart';
import 'package:pagosapp/features/historial/domain/operacion.dart';

import '../../helpers/app_de_prueba.dart' as prueba;
import '../../helpers/fake_clientes_repository.dart';
import '../../helpers/fake_compras_repository.dart';
import '../../helpers/fake_http.dart';

Future<void> tocar(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Captura un NIP con el teclado en pantalla.
Future<void> teclear(WidgetTester tester, String nip) async {
  for (final digito in nip.split('')) {
    final tecla = find.descendant(of: find.byType(TecladoNip), matching: find.text(digito));
    await tester.ensureVisible(tecla);
    await tester.tap(tecla);
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

const solicitud = SolicitudCompra(
  numeroCuenta: '1000000009',
  idServicio: 79,
  idProducto: 200,
  monto: 100,
  destino: '5512345678',
);

void main() {
  group('Repositorio', () {
    test('la compra envia el codigo de Google Authenticator y la Idempotency-Key; un rechazo es un ticket', () async {
      final adapter = FakeAdapter(
        (_) async => respuestaJson(200, {
          'codigo': 1,
          'mensaje': 'Operación rechazada; el saldo fue liberado',
          'id': '9b0f2c1e-aaaa-bbbb-cccc-1234567890ab',
          'estado': 'RECHAZADA',
          'monto': 100.0,
          'codigoProveedor': 'GP-NODIS',
          'fechaCreacion': '2026-11-27T18:30:00Z',
          'motivo': 'El servicio de GestoPago no está disponible',
          'producto': r'Telcel $100',
          'servicio': 'Telcel',
          'numeroCuenta': '******0009',
          'saldoDisponible': 500.0,
          'nombreCliente': 'Jose Balderas',
          'upc': '123456789012345',
        }),
      );
      final repo = ComprasRepositoryImpl(ApiClient(dioDePrueba(adapter, interceptores: [const ErrorInterceptor()])));

      final ticket = (await repo.comprar(
        solicitud,
        const AutorizacionCompra(autorizacionId: 'aut-1', vigencia: Duration(minutes: 3)),
        codigoAutenticador: '654321',
        claveIdempotencia: 'clave-123456',
      ))
          .dataOrNull!;

      final peticion = adapter.peticiones.single;
      expect(peticion.path, '/transacciones');
      expect(peticion.headers['Idempotency-Key'], 'clave-123456');
      expect(peticion.data, {
        'numeroCuenta': '1000000009',
        'idServicio': 79,
        'idProducto': 200,
        'monto': 100.0,
        'destino': '5512345678',
        'autorizacionId': 'aut-1',
        'codigoAutenticador': '654321',
      });
      expect(ticket.estado, EstadoOperacion.rechazada);
      expect(ticket.cargoAplicado, 0);
      expect(ticket.motivo, contains('no está disponible'));
      expect(ticket.folioOperacion, '9B0F2C1E');
    });

    test('autorizar envia el NIP junto con los datos de la compra', () async {
      final adapter = FakeAdapter(
        (_) async => respuestaJson(200, {
          'codigo': 0,
          'mensaje': 'ok',
          'autorizacionId': 'aut-1',
          'codigoAutenticador': '654321',
          'vigenciaSegundos': 180,
        }),
      );
      final repo = ComprasRepositoryImpl(ApiClient(dioDePrueba(adapter, interceptores: [const ErrorInterceptor()])));

      final autorizacion = (await repo.autorizar(solicitud, '2580')).dataOrNull!;

      expect(adapter.peticiones.single.path, '/transacciones/autorizacion');
      expect((adapter.peticiones.single.data as Map)['nip'], '2580');
      expect(autorizacion.vigencia, const Duration(minutes: 3));
    });
  });

  group('Cubit', () {
    CompraCubit cubit(FakeComprasRepository repo) => CompraCubit(
          repositorio: repo,
          misCuentas: () async => Success(ClienteDetalle(
            cliente: clienteDePrueba(),
            cuentas: const [CuentaResumen(numeroCuenta: '1000000009', estatus: 'ACTIVA', saldo: 500)],
          )),
        );

    test('sin NIP pide crearlo; si se acaba el tiempo del codigo regresa a confirmar el NIP', () async {
      final repo = FakeComprasRepository();
      final c = cubit(repo);
      await c.iniciar();
      c.continuar(solicitud);
      expect(c.state.paso, PasoCompra.crearNip);

      await c.crearNip('2580', '2580');
      expect(c.state.paso, PasoCompra.nip);

      await c.confirmarNip('2580');
      expect(c.state.paso, PasoCompra.codigo);

      c.autorizacionExpirada();
      expect(c.state.paso, PasoCompra.nip);
      expect(c.state.error, contains('Se terminó el tiempo'));
      await c.close();
    });

    test('reintentar la compra usa la misma Idempotency-Key (no cobra dos veces)', () async {
      final repo = FakeComprasRepository(nip: '2580')..fallaCompra = const NetworkFailure();
      final c = cubit(repo);
      await c.iniciar();
      c.continuar(solicitud);
      await c.confirmarNip('2580');

      await c.autorizarPago('123456');
      expect(c.state.paso, PasoCompra.codigo);
      repo.fallaCompra = null;
      await c.autorizarPago('123456');

      expect(c.state.paso, PasoCompra.ticket);
      expect(repo.compras[0].$3, repo.compras[1].$3);
      await c.close();
    });
  });

  group('Pantallas', () {
    testWidgets('primera compra: crea su NIP, lo confirma, autoriza con Google Authenticator y ve el ticket',
        (tester) async {
      final compras = FakeComprasRepository();
      final app = await prueba.abrirApp(tester, sesionRemota: prueba.sesionCliente(), compras: compras);
      app.clientes.saldo = 500;

      await tocar(tester, find.text('Catálogo').last);
      await tocar(tester, find.text(r'Telcel $100'));
      await tocar(tester, find.widgetWithText(FilledButton, 'Comprar'));

      // Datos: cuenta con su saldo y telefono de 10 digitos
      expect(find.textContaining(r'Saldo disponible: $500.00'), findsOneWidget);
      await tocar(tester, find.text('Continuar'));
      expect(find.text('Escribe un teléfono de 10 dígitos'), findsOneWidget);
      await tester.enterText(find.widgetWithText(TextFormField, 'Número de teléfono'), '5512345678');
      await tocar(tester, find.text('Continuar'));

      // Primera vez: crear el NIP (rechaza uno facil)
      expect(find.text('Crea tu NIP'), findsWidgets);
      await teclear(tester, '1111');
      expect(find.textContaining('muy fácil de adivinar'), findsOneWidget);
      await teclear(tester, '2580');
      expect(find.text('Confirma tu NIP'), findsOneWidget);
      await teclear(tester, '2580');
      expect(compras.nip, '2580');

      // Confirmar la operacion con el NIP (primero uno incorrecto)
      expect(find.text('Ingresa tu NIP'), findsOneWidget);
      await teclear(tester, '0000');
      expect(find.textContaining('NIP incorrecto'), findsOneWidget);
      await teclear(tester, '2580');

      // Codigo de Google Authenticator (valida antes de enviar y deja reintentar si es incorrecto)
      expect(find.text('Confirma con Google Authenticator'), findsOneWidget);
      expect(find.textContaining('para confirmar'), findsOneWidget);
      await tocar(tester, find.text('Autorizar pago'));
      expect(find.text('Escribe los 6 dígitos del código'), findsOneWidget);
      expect(compras.compras, isEmpty);
      await tester.enterText(find.widgetWithText(TextFormField, 'Código de Google Authenticator'), '000000');
      await tocar(tester, find.text('Autorizar pago'));
      expect(find.textContaining('es incorrecto'), findsOneWidget);
      await tester.enterText(find.widgetWithText(TextFormField, 'Código de Google Authenticator'), '123456');
      await tocar(tester, find.text('Autorizar pago'));

      // Ticket
      expect(compras.compras.last.$1.destino, '5512345678');
      expect(compras.compras.last.$2, '123456');
      expect(find.text('Operación rechazada'), findsOneWidget);
      expect(find.text('No se realizó ningún cargo a tu cuenta'), findsOneWidget);
      expect(find.text('Motivo del rechazo'), findsOneWidget);
      expect(find.text('9B0F2C1E'), findsOneWidget);
      expect(find.text('Cargo aplicado'), findsOneWidget);
      expect(find.text(r'$0.00'), findsOneWidget);
      expect(find.text('******0009'), findsOneWidget);
      expect(find.text('LEYENDA'), findsOneWidget);
      expect(find.text('Recarga valida por 30 dias. Consulta terminos en tu operador.'), findsOneWidget);

      await tocar(tester, find.text('Listo'));
      expect(find.text('2 producto(s)'), findsOneWidget);
      app.sesion.dispose();
    });

    testWidgets('sin saldo suficiente no deja continuar', (tester) async {
      final app = await prueba.abrirApp(
        tester,
        sesionRemota: prueba.sesionCliente(),
        compras: FakeComprasRepository(nip: '2580'),
      );
      app.clientes.saldo = 50;

      await tocar(tester, find.text('Catálogo').last);
      await tocar(tester, find.text(r'Telcel $100'));
      await tocar(tester, find.widgetWithText(FilledButton, 'Comprar'));

      expect(find.textContaining('Saldo insuficiente'), findsOneWidget);
      await tester.enterText(find.widgetWithText(TextFormField, 'Número de teléfono'), '5512345678');
      await tocar(tester, find.text('Continuar'));
      expect(find.text('Ingresa tu NIP'), findsNothing);
      app.sesion.dispose();
    });

    testWidgets('el ejecutivo no puede comprar ni ve el NIP de transacciones', (tester) async {
      final app = await prueba.abrirApp(tester, sesionRemota: prueba.sesionEjecutivo());

      await tocar(tester, find.text('Catálogo').last);
      await tocar(tester, find.text(r'Telcel $100'));
      expect(find.text('Comprar'), findsNothing);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      await tocar(tester, find.text('Perfil'));
      expect(find.text('NIP de transacciones'), findsNothing);
      app.sesion.dispose();
    });

    testWidgets('el cliente configura su NIP desde el perfil', (tester) async {
      final compras = FakeComprasRepository();
      final app = await prueba.abrirApp(tester, sesionRemota: prueba.sesionCliente(), compras: compras);

      await tocar(tester, find.text('Perfil'));
      await tocar(tester, find.text('NIP de transacciones'));
      await teclear(tester, '7391');
      await teclear(tester, '7391');

      expect(find.text('Tu NIP quedó configurado'), findsOneWidget);
      expect(compras.nip, '7391');
      app.sesion.dispose();
    });
  });
}
