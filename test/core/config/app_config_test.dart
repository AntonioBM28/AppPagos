import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/foundation.dart';
import 'package:pagosapp/core/config/app_config.dart';

void main() {
  group('AppConfig.resolverUrl', () {
    test('en web una ruta relativa usa el dominio de la pagina (proxy hacia la API)', () {
      expect(
        AppConfig.resolverUrl(
          configurada: '/api',
          esDebug: false,
          isWeb: true,
          plataforma: TargetPlatform.windows,
          origenWeb: 'https://pagosapp.onrender.com',
        ),
        'https://pagosapp.onrender.com/api',
      );
      AppConfig.validateConfig(baseUrl: 'https://pagosapp.onrender.com/api', env: 'prod', isWeb: true);
    });

    test('en movil una ruta relativa no es valida', () {
      final url = AppConfig.resolverUrl(
        configurada: '/api',
        esDebug: false,
        isWeb: false,
        plataforma: TargetPlatform.android,
      );
      expect(() => AppConfig.validateConfig(baseUrl: url, env: 'prod', isWeb: false), throwsStateError);
    });

    test('sin configuracion en debug usa el backend local', () {
      expect(
        AppConfig.resolverUrl(configurada: '', esDebug: true, isWeb: true, plataforma: TargetPlatform.windows),
        'http://localhost:8080',
      );
      expect(
        AppConfig.resolverUrl(configurada: '', esDebug: true, isWeb: false, plataforma: TargetPlatform.android),
        'http://10.0.2.2:8080',
      );
    });

    test('en release no hay valor por defecto y lo configurado siempre gana', () {
      expect(
        AppConfig.resolverUrl(configurada: '', esDebug: false, isWeb: true, plataforma: TargetPlatform.windows),
        '',
      );
      expect(
        AppConfig.resolverUrl(
          configurada: 'https://pwa-n2mh.onrender.com',
          esDebug: true,
          isWeb: true,
          plataforma: TargetPlatform.windows,
        ),
        'https://pwa-n2mh.onrender.com',
      );
    });
  });

  group('AppConfig.validateConfig', () {
    test('en prod rechaza http', () {
      expect(
        () => AppConfig.validateConfig(
          baseUrl: 'http://api.ejemplo.com',
          env: 'prod',
          isWeb: false,
        ),
        throwsStateError,
      );
    });

    test('en prod acepta https', () {
      AppConfig.validateConfig(
        baseUrl: 'https://pwa-n2mh.onrender.com',
        env: 'prod',
        isWeb: false,
      );
    });

    test('en dev acepta http (backend local)', () {
      AppConfig.validateConfig(
        baseUrl: 'http://10.0.2.2:8080',
        env: 'dev',
        isWeb: false,
      );
    });

    test('en web una URL vacia significa mismo origen', () {
      AppConfig.validateConfig(baseUrl: '', env: 'prod', isWeb: true);
    });

    test('en movil la URL es obligatoria', () {
      expect(
        () => AppConfig.validateConfig(baseUrl: '', env: 'dev', isWeb: false),
        throwsStateError,
      );
    });

    test('rechaza URLs mal formadas y ambientes desconocidos', () {
      expect(
        () => AppConfig.validateConfig(
          baseUrl: 'pwa-n2mh.onrender.com',
          env: 'prod',
          isWeb: false,
        ),
        throwsStateError,
      );
      expect(
        () => AppConfig.validateConfig(
          baseUrl: 'https://x.com',
          env: 'qa',
          isWeb: false,
        ),
        throwsStateError,
      );
    });
  });
}
