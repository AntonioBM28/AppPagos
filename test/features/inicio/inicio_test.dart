import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pagosapp/core/error/failures.dart';
import 'package:pagosapp/core/network/api_client.dart';
import 'package:pagosapp/core/network/api_endpoints.dart';
import 'package:pagosapp/core/network/interceptors/error_interceptor.dart';
import 'package:pagosapp/features/catalogo/data/catalogo_repository_impl.dart';
import 'package:pagosapp/features/catalogo/domain/catalogo_repository.dart';
import 'package:pagosapp/features/clientes/domain/usecases/clientes_usecases.dart';
import 'package:pagosapp/features/compras/presentation/pages/compra_page.dart';
import 'package:pagosapp/features/historial/domain/operacion.dart';
import 'package:pagosapp/features/inicio/presentation/inicio_cubit.dart';
import 'package:pagosapp/features/inicio/presentation/widgets/inicio_widgets.dart';

import '../../helpers/app_de_prueba.dart' as prueba;
import '../../helpers/fake_catalogo_repository.dart';
import '../../helpers/fake_clientes_repository.dart';
import '../../helpers/fake_historial_repository.dart';
import '../../helpers/fake_http.dart';

void main() {
  group('CatalogoRepositoryImpl.populares', () {
    test('lee los productos y sus solicitudes', () async {
      final adapter = FakeAdapter(
        (_) async => respuestaJson(200, {
          'codigo': 0,
          'mensaje': 'Exito',
          'productos': [
            {
              'idProducto': 200,
              'idServicio': 79,
              'nombre': r'Telcel $100',
              'servicio': 'Telcel',
              'precio': 100,
              'solicitudes': 12,
            },
            {
              'idProducto': 185,
              'idServicio': 56,
              'nombre': 'Agua',
              'servicio': 'AGUAKAN',
              'precio': 0,
              'solicitudes': 0,
            },
          ],
        }),
      );
      final repo = CatalogoRepositoryImpl(ApiClient(dioDePrueba(adapter, interceptores: [const ErrorInterceptor()])));

      final populares = (await repo.populares()).dataOrNull!;

      expect(adapter.peticiones.single.method, 'GET');
      expect(adapter.peticiones.single.path, ApiEndpoints.productosPopulares);
      expect(populares.map((p) => p.solicitudes), [12, 0]);
      expect(populares.first.destacado, isFalse);
      expect(populares.last.destacado, isTrue);
    });
  });

  group('InicioCubit', () {
    late FakeClientesRepository clientes;
    late FakeCatalogoRepository catalogo;
    late FakeHistorialRepository historial;

    InicioCubit crear({int? clienteId = 7}) => InicioCubit(
      clienteId: clienteId,
      obtenerCliente: ObtenerCliente(clientes),
      consultarPopulares: ConsultarPopulares(catalogo),
      consultarHistorial: ConsultarHistorial(historial),
    );

    setUp(() {
      clientes = FakeClientesRepository()..saldo = 1500;
      catalogo = FakeCatalogoRepository();
      historial = FakeHistorialRepository(comoCliente: true);
    });

    test('cliente: carga saldo, mas solicitados y sus 3 ultimas operaciones', () async {
      final cubit = crear();

      await cubit.cargar();

      expect(cubit.state.saldoTotal, 1500);
      expect(cubit.state.populares.datos, hasLength(2));
      expect(cubit.state.recientes.datos, isNotNull);
      expect(historial.filtros.single.tamanio, InicioCubit.cantidadRecientes);
      expect(cubit.state.cargando, isFalse);
    });

    test('ejecutivo: no consulta cuentas', () async {
      final cubit = crear(clienteId: null);

      await cubit.cargar();

      expect(cubit.state.cliente.datos, isNull);
      expect(cubit.state.populares.datos, isNotNull);
    });

    test('una recarga mientras otra sigue en curso no repite las consultas', () async {
      final cubit = crear();

      await Future.wait([cubit.cargar(), cubit.cargar()]);

      expect(catalogo.consultasPopulares, 1);
    });

    test('si falla una seccion, las demas se muestran y se conservan los datos anteriores', () async {
      final cubit = crear();
      await cubit.cargar();
      catalogo.fallaPopulares = const NetworkFailure('Sin conexión');

      await cubit.cargar();

      expect(cubit.state.populares.error, 'Sin conexión');
      expect(cubit.state.populares.datos, hasLength(2));
      expect(cubit.state.cliente.error, isNull);
    });

    blocTest<InicioCubit, InicioState>(
      'alternarSaldo oculta y muestra el saldo',
      build: crear,
      act: (cubit) => cubit
        ..alternarSaldo()
        ..alternarSaldo(),
      expect: () => [
        isA<InicioState>().having((s) => s.saldoVisible, 'saldoVisible', false),
        isA<InicioState>().having((s) => s.saldoVisible, 'saldoVisible', true),
      ],
    );
  });

  group('InicioPage', () {
    testWidgets('cliente: saldo, ocultar saldo, mas solicitados y actividad reciente', (tester) async {
      final app = await prueba.abrirApp(tester, sesionRemota: prueba.sesionCliente());
      app.clientes.saldo = 2350.5;
      await tester.drag(find.byType(ListView).first, const Offset(0, 400));
      await tester.pumpAndSettle();

      expect(find.text(r'$2,350.50'), findsOneWidget);
      expect(find.textContaining(', Jose'), findsOneWidget);
      expect(find.text('Los más solicitados'), findsOneWidget);
      expect(find.text('#1'), findsOneWidget);
      expect(find.text('Destacado'), findsOneWidget);
      expect(find.text('Actividad reciente'), findsOneWidget);

      await tester.tap(find.byTooltip('Ocultar saldo'));
      await tester.pumpAndSettle();
      expect(find.text(r'$2,350.50'), findsNothing);
      expect(find.byTooltip('Mostrar saldo'), findsOneWidget);
      app.sesion.dispose();
    });

    testWidgets('cliente: tocar un producto popular abre la compra', (tester) async {
      final app = await prueba.abrirApp(tester, sesionRemota: prueba.sesionCliente());

      final tarjeta = find.byType(TarjetaPopular).first;
      await tester.ensureVisible(tarjeta);
      await tester.pumpAndSettle();
      await tester.tap(tarjeta);
      await tester.pumpAndSettle();

      expect(find.byType(CompraPage), findsOneWidget);
      app.sesion.dispose();
    });

    testWidgets('ejecutivo: accesos de administracion y sin tarjeta de saldo', (tester) async {
      final app = await prueba.abrirApp(tester, sesionRemota: prueba.sesionEjecutivo());

      expect(find.text('Panel del ejecutivo'), findsOneWidget);
      expect(find.text('Nuevo cliente'), findsOneWidget);
      expect(find.text('Saldo disponible'), findsNothing);
      expect(find.text('Últimas operaciones'), findsOneWidget);
      app.sesion.dispose();
    });

    testWidgets('en pantallas anchas acomoda el contenido en dos columnas', (tester) async {
      final app = await prueba.abrirApp(tester, sesionRemota: prueba.sesionCliente(), tamano: const Size(1400, 900));

      expect(find.byType(GridView), findsOneWidget);
      expect(tester.takeException(), isNull);
      app.sesion.dispose();
    });
  });
}
