import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pagosapp/core/theme/app_theme.dart';
import 'package:pagosapp/features/clientes/domain/entities/cliente.dart';
import 'package:pagosapp/features/clientes/domain/entities/datos_cliente.dart';
import 'package:pagosapp/features/clientes/presentation/widgets/formulario_cliente.dart';

import '../helpers/fake_clientes_repository.dart';

void main() {
  testWidgets('domicilio con calle limitada a 60 caracteres y laboral con catalogos opcionales', (tester) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(1200, 2400);
    addTearDown(tester.view.reset);
    final repo = FakeClientesRepository();
    // En la edicion se puede ir directo a cualquier paso desde el indicador
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.claro,
        home: Scaffold(
          body: SingleChildScrollView(
            child: FormularioCliente(
              inicial: DatosCliente.desde(clienteDePrueba()),
              esEdicion: true,
              consultarCodigoPostal: repo.consultarCodigoPostal,
              consultarCorreoDisponible: repo.correoDisponible,
              textoBoton: 'Guardar cambios',
              onGuardar: (_, _) async {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Domicilio'));
    await tester.pumpAndSettle();
    final calle = find.widgetWithText(TextFormField, 'Calle');
    await tester.enterText(calle, 'A' * 80);
    await tester.pump();
    expect(tester.widget<TextFormField>(calle).controller!.text, hasLength(60));
    expect(find.text('60/60'), findsOneWidget);
    expect(find.textContaining('Llegaste al máximo de 60 caracteres'), findsOneWidget);

    // Ocupacion e ingreso son desplegables (no texto libre) y se pueden dejar sin especificar
    await tester.tap(find.text('Laboral'));
    await tester.pumpAndSettle();
    expect(find.byType(DropdownButtonFormField<Ocupacion?>), findsOneWidget);
    expect(find.byType(DropdownButtonFormField<RangoIngreso?>), findsOneWidget);
    expect(find.widgetWithText(TextFormField, 'Ingreso mensual'), findsNothing);

    await tester.tap(find.byType(DropdownButtonFormField<RangoIngreso?>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sin especificar').last);
    await tester.pumpAndSettle();
    expect(find.text('Sin especificar'), findsOneWidget);
  });
}
