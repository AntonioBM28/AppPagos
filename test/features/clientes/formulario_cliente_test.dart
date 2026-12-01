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

  String texto(WidgetTester tester, String etiqueta) => tester.widget<TextFormField>(campo(etiqueta)).controller!.text;

  Future<void> elegir(WidgetTester tester, String desplegable, String opcion) async {
    await tester.tap(find.text(desplegable).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text(opcion).last);
    await tester.pumpAndSettle();
  }

  /// Llena el paso 1 con datos validos y avanza a Contacto.
  Future<void> irAContacto(WidgetTester tester) async {
    await tester.enterText(campo('Nombre'), 'Pedro');
    await tester.enterText(campo('Apellido paterno'), 'Ramírez');
    await tester.enterText(campo('Apellido materno'), 'Ortega');
    await elegir(tester, 'Sexo', 'Hombre');
    await elegir(tester, 'Estado de nacimiento', 'Aguascalientes');
    await elegir(tester, 'Estado civil', 'Soltero(a)');
    await tester.tap(campo('Fecha de nacimiento'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Siguiente'));
    await tester.pumpAndSettle();
  }

  group('Pasos', () {
    testWidgets('Siguiente no avanza si faltan datos y solo marca los del paso actual', (tester) async {
      await abrirFormulario(tester);
      await tester.enterText(campo('Nombre'), 'Jose');

      await tester.tap(find.text('Siguiente'));
      await tester.pumpAndSettle();

      expect(find.text('El apellido paterno es obligatorio'), findsOneWidget);
      expect(find.text('El sexo es obligatorio'), findsOneWidget);
      expect(find.text('La fecha de nacimiento es obligatoria'), findsOneWidget);
      expect(find.text('Revisa los campos marcados en rojo'), findsOneWidget);
      // Sigue en el paso 1: los campos de contacto no estan en pantalla
      expect(campo('Correo electrónico'), findsNothing);
    });

    testWidgets('con el paso completo avanza a Contacto y puede regresar sin perder lo capturado', (tester) async {
      await abrirFormulario(tester);

      await irAContacto(tester);
      expect(campo('Correo electrónico'), findsOneWidget);
      expect(campo('Nombre'), findsNothing);
      expect(find.text('Contacto'), findsWidgets);

      await tester.tap(find.text('Anterior'));
      await tester.pumpAndSettle();
      expect(texto(tester, 'Nombre'), 'Pedro');
      expect(texto(tester, 'CURP'), hasLength(18));
    });
  });

  group('Retroalimentacion por campo', () {
    testWidgets('al salir de un campo bien llenado lo marca con palomita', (tester) async {
      await abrirFormulario(tester);

      await tester.enterText(campo('Nombre'), 'Jose');
      await tester.pump();
      expect(find.byIcon(Icons.check_circle), findsNothing, reason: 'todavia no sale del campo');

      await tester.tap(campo('Apellido paterno'));
      await tester.pump();
      expect(find.byIcon(Icons.check_circle), findsOneWidget);
    });

    testWidgets('avisa por que no se escribio un caracter no permitido', (tester) async {
      await abrirFormulario(tester);

      await tester.enterText(campo('Nombre'), 'Jo5');
      await tester.pump();

      expect(texto(tester, 'Nombre'), 'Jo');
      expect(find.textContaining('Solo se permiten letras'), findsOneWidget);
      await tester.pump(const Duration(seconds: 4));
      expect(find.textContaining('Solo se permiten letras'), findsNothing, reason: 'el aviso es temporal');
    });
  });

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
      expect(find.text('El sexo es obligatorio'), findsNothing);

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
      await irAContacto(tester);

      await tester.enterText(campo('Correo electrónico'), 'jose@mail.com');
      await tester.pump();
      expect(find.text('Revisando si el correo está disponible...'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pumpAndSettle();

      expect(find.text('Este correo ya está registrado; usa otro o inicia sesión'), findsOneWidget);
    });

    testWidgets('espera a que se deje de escribir y no repite la consulta del mismo correo', (tester) async {
      await abrirFormulario(tester);
      await irAContacto(tester);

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
      await irAContacto(tester);

      await tester.enterText(campo('Correo electrónico'), '${'a' * 120}@mail.com');

      expect(texto(tester, 'Correo electrónico'), hasLength(ValidacionesCliente.maximoCorreo));
    });
  });
}
