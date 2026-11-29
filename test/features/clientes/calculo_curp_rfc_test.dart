import 'package:flutter_test/flutter_test.dart';
import 'package:pagosapp/features/clientes/domain/calculo_curp_rfc.dart';
import 'package:pagosapp/features/clientes/domain/entities/cliente.dart';
import 'package:pagosapp/features/clientes/domain/entities/entidad_nacimiento.dart';
import 'package:pagosapp/features/clientes/domain/validaciones_cliente.dart';

String? _curp(
  String nombre,
  String paterno,
  String materno,
  DateTime fecha,
  Sexo sexo,
  EntidadNacimiento entidad, {
  String? segundoNombre,
}) =>
    CalculoCurpRfc.curp(
      nombre: nombre,
      segundoNombre: segundoNombre,
      apellidoPaterno: paterno,
      apellidoMaterno: materno,
      fechaNacimiento: fecha,
      sexo: sexo,
      entidad: entidad,
    );

String? _rfc(String nombre, String paterno, String materno, DateTime fecha, {String? segundoNombre}) =>
    CalculoCurpRfc.rfc(
      nombre: nombre,
      segundoNombre: segundoNombre,
      apellidoPaterno: paterno,
      apellidoMaterno: materno,
      fechaNacimiento: fecha,
    );

void main() {
  group('CURP', () {
    test('ejemplo oficial de RENAPO, con digito verificador', () {
      expect(
        _curp('Gloria', 'Hernández', 'García', DateTime(1956, 4, 27), Sexo.m, EntidadNacimiento.veracruz),
        'HEGG560427MVZRRL04',
      );
    });

    test('con Maria o Jose y segundo nombre se usa el segundo nombre', () {
      final curp = _curp('María', 'López', 'Ramírez', DateTime(1990, 1, 15), Sexo.m, EntidadNacimiento.jalisco,
          segundoNombre: 'Fernanda');
      expect(curp!.substring(0, 4), 'LORF');
      expect(curp.substring(13, 16), 'PMR');
    });

    test('ignora particulas de los apellidos', () {
      final curp = _curp('Ana', 'de la Cruz', 'del Valle', DateTime(1985, 3, 2), Sexo.m, EntidadNacimiento.puebla);
      expect(curp!.substring(0, 4), 'CUVA');
    });

    test('la Ñ se cambia por X', () {
      final curp = _curp('Juan', 'Ñúñez', 'Peña', DateTime(1992, 7, 9), Sexo.h, EntidadNacimiento.sonora);
      expect(curp!.substring(0, 4), 'XUPJ');
      expect(curp.substring(13, 16), 'XXN');
    });

    test('palabras inconvenientes cambian la segunda letra por X', () {
      final curp = _curp('Ofelia', 'Pérez', 'Domínguez', DateTime(1980, 5, 5), Sexo.m, EntidadNacimiento.guanajuato);
      expect(curp!.substring(0, 4), 'PXDO'); // PEDO
    });

    test('nacidos desde el 2000 usan letra en la posicion 17 y extranjeros NE', () {
      final curp = _curp('Luis', 'Soto', 'Gil', DateTime(2003, 11, 30), Sexo.h, EntidadNacimiento.extranjero);
      expect(curp!.substring(10, 13), 'HNE');
      expect(curp[16], 'A');
    });

    test('la CURP calculada pasa las validaciones del formulario', () {
      final fecha = DateTime(1990, 5, 12);
      final curp = _curp('José', 'Balderas', 'Martínez', fecha, Sexo.h, EntidadNacimiento.guanajuato,
          segundoNombre: 'Antonio');
      expect(curp, startsWith('BAMA900512HGTLRN'));
      expect(ValidacionesCliente.curp(curp, fechaNacimiento: fecha, sexo: Sexo.h), isNull);
    });

    test('sin fecha, sexo o entidad no se calcula', () {
      expect(
        CalculoCurpRfc.curp(
          nombre: 'Ana',
          apellidoPaterno: 'Soto',
          apellidoMaterno: 'Gil',
          fechaNacimiento: DateTime(1990),
          sexo: Sexo.m,
          entidad: null,
        ),
        isNull,
      );
    });
  });

  group('RFC', () {
    test('homoclave y verificador del SAT', () {
      expect(_rfc('Juan', 'Barrios', 'Fernández', DateTime(1970, 12, 13)), 'BAFJ701213SBA');
      expect(_rfc('Emma', 'Gómez', 'Díaz', DateTime(1956, 12, 31)), 'GODE561231GR8');
    });

    test('coincide con los primeros 10 caracteres de la CURP y pasa las validaciones', () {
      final fecha = DateTime(1995, 8, 20);
      final curp = _curp('Pedro', 'Ramírez', 'Ortega', fecha, Sexo.h, EntidadNacimiento.ciudadDeMexico)!;
      final rfc = _rfc('Pedro', 'Ramírez', 'Ortega', fecha)!;
      expect(rfc.substring(0, 10), curp.substring(0, 10));
      expect(ValidacionesCliente.rfc(rfc, curp: curp), isNull);
    });
  });
}
