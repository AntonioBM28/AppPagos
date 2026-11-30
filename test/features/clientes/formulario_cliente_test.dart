import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pagosapp/core/theme/app_theme.dart';
import 'package:pagosapp/features/clientes/domain/calculo_curp_rfc.dart';
import 'package:pagosapp/features/clientes/domain/entities/cliente.dart';
import 'package:pagosapp/features/clientes/domain/entities/entidad_nacimiento.dart';
import 'package:pagosapp/features/clientes/domain/validaciones_cliente.dart';
import 'package:pagosapp/features/clientes/presentation/widgets/formulario_cliente.dart';

import '../../helpers/fake_clientes_repository.dart';

void main() {
  late FakeClientesRepository repo;

  Future<void> abrirFormulario(WidgetTester tester) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(1200, 3200);
    addTearDown(tester.view.reset);
    repo = FakeClientesRepository();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.claro,
        home: Scaffold(
          body: SingleChildScrollView(
            child: FormularioCliente(
              consultarCodigoPostal: repo.consultarCodigoPostal,
              consultarCorreoDisponible: repo.correoDisponible,
              textoBoton: 'Crear mi cuenta',
              onGuardar: (_, _) async {},
            ),
          ),
        ),
      ),
    );
  }

  Finder campo(String etiqueta) => find.widgetWithText(TextFormField, etiqueta);

  String texto(WidgetTester tester, String etiqueta) =>
      tester.widget<TextFormField>(campo(etiqueta)).controller!.text;

  Future<void> elegir(WidgetTester tester, String desplegable, String opcion) async {
    await tester.tap(find.text(desplegable).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text(opcion).last);
    await tester.pumpAndSettle();
  }

  group('Nombres', () {
    testWidgets('solo aceptan letras y un espacio entre palabras, hasta 50 caracteres', (tester) async {
      await abrirFormulario(tester);

      await tester.enterText(campo('Nombre'), 'Juan123 #Carlos');
      expect(texto(tester, 'Nombre'), 'Juan Carlos');

      await tester.enterText(campo('Apellido paterno'), 'A' * 80);
      await tester.pump();
      expect(texto(tester, 'Apellido paterno'), hasLength(ValidacionesCliente.maximoNombre));
      expect(find.text('50/50'), findsOneWidget);
    });
  });

  group('Mensajes de error por campo', () {
    testWidgets('escribir en un campo no marca los demas; el error aparece al salir del campo vacio', (tester) async {
      await abrirFormulario(tester);

      await tester.enterText(campo('Nombre'), 'Jose');
      await tester.pump();
      expect(find.text('El apellido paterno es obligatorio'), findsNothing);
      expect(find.text('Sexo es obligatorio'), findsNothing);

      // Pasa por el apellido paterno sin escribir y sigue al materno
      await tester.tap(campo('Apellido paterno'));
      await tester.pump();
      await tester.tap(campo('Apellido materno'));
      await tester.pump();
      expect(find.text('El apellido paterno es obligatorio'), findsOneWidget);
      expect(find.text('El apellido materno es obligatorio'), findsNothing);

      // Al corregirlo, el error se quita mientras escribe
      await tester.enterText(campo('Apellido paterno'), 'Lopez');
      await tester.pump();
      expect(find.text('El apellido paterno es obligatorio'), findsNothing);
    });

    testWidgets('al guardar se marcan todos los campos que faltan', (tester) async {
      await abrirFormulario(tester);
      await tester.enterText(campo('Nombre'), 'Jose');

      await tester.tap(find.text('Crear mi cuenta'));
      await tester.pumpAndSettle();

      expect(find.text('El apellido paterno es obligatorio'), findsOneWidget);
      expect(find.text('Sexo es obligatorio'), findsOneWidget);
      expect(find.text('La fecha de nacimiento es obligatoria'), findsOneWidget);
      expect(find.text('Revisa los campos marcados en rojo'), findsOneWidget);
    });
  });

  group('CURP y RFC', () {
    testWidgets('se calculan al capturar nombre, apellidos, fecha, sexo y estado', (tester) async {
      await abrirFormulario(tester);

      await tester.enterText(campo('Nombre'), 'Pedro');
      await tester.enterText(campo('Apellido paterno'), 'Ramírez');
      await tester.enterText(campo('Apellido materno'), 'Ortega');
      await elegir(tester, 'Sexo', 'Hombre');
      await elegir(tester, 'Estado de nacimiento', 'Aguascalientes');
      expect(texto(tester, 'CURP'), isEmpty, reason: 'sin fecha todavia no se puede calcular');

      await tester.tap(campo('Fecha de nacimiento'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      final hoy = DateTime.now();
      final fecha = DateTime(hoy.year - ValidacionesCliente.edadMinima, hoy.month, hoy.day);
      final esperada = CalculoCurpRfc.curp(
        nombre: 'Pedro',
        apellidoPaterno: 'Ramírez',
        apellidoMaterno: 'Ortega',
        fechaNacimiento: fecha,
        sexo: Sexo.h,
        entidad: EntidadNacimiento.aguascalientes,
      );
      expect(texto(tester, 'CURP'), esperada);
      expect(texto(tester, 'RFC').substring(0, 10), esperada!.substring(0, 10));
      expect(texto(tester, 'RFC'), hasLength(13));
    });

    testWidgets('no sobrescribe una CURP corregida a mano', (tester) async {
      await abrirFormulario(tester);
      await tester.enterText(campo('CURP'), 'RAOP900101HASMRD09');

      await tester.enterText(campo('Nombre'), 'Pedro');
      await tester.enterText(campo('Apellido paterno'), 'Ramírez');
      await tester.enterText(campo('Apellido materno'), 'Ortega');
      await elegir(tester, 'Sexo', 'Hombre');
      await elegir(tester, 'Estado de nacimiento', 'Aguascalientes');

      expect(texto(tester, 'CURP'), 'RAOP900101HASMRD09');
    });
  });

  group('Correo', () {
    testWidgets('avisa al momento que el correo ya esta registrado', (tester) async {
      await abrirFormulario(tester);

      await tester.enterText(campo('Correo electrónico'), 'jose@mail.com');
      await tester.pump();
      expect(find.text('Revisando si el correo está disponible...'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pumpAndSettle();

      expect(find.text('Este correo ya está registrado; usa otro o inicia sesión'), findsOneWidget);
    });

    testWidgets('espera a que se deje de escribir y no repite la consulta del mismo correo', (tester) async {
      await abrirFormulario(tester);

      await tester.enterText(campo('Correo electrónico'), 'nuevo@mail.co');
      await tester.pump(const Duration(milliseconds: 200));
      await tester.enterText(campo('Correo electrónico'), 'nuevo@mail.com');
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pumpAndSettle();

      expect(find.text('Correo disponible'), findsOneWidget);
      expect(repo.correosConsultados, ['nuevo@mail.com']);

      await tester.enterText(campo('Correo electrónico'), 'nuevo@mail.co');
      await tester.pump(const Duration(milliseconds: 700));
      await tester.enterText(campo('Correo electrónico'), 'nuevo@mail.com');
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pumpAndSettle();
      expect(repo.correosConsultados, ['nuevo@mail.com', 'nuevo@mail.co']);
    });

    testWidgets('limita el correo a 100 caracteres', (tester) async {
      await abrirFormulario(tester);

      await tester.enterText(campo('Correo electrónico'), '${'a' * 120}@mail.com');

      expect(texto(tester, 'Correo electrónico'), hasLength(ValidacionesCliente.maximoCorreo));
    });
  });
}
