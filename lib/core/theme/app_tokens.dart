import 'package:material_ui/material_ui.dart';

/// Colores de marca. El resto de la paleta la deriva Material 3 a partir de [semilla].
abstract final class AppColors {
  static const Color semilla = Color(0xFF0B5C6B); // verde petroleo
  static const Color exito = Color(0xFF1E7D45);
  static const Color advertencia = Color(0xFF9A6200);

  /// Color principal en tema oscuro (turquesa de la marca) y el texto que va encima
  /// (contraste mayor a 7:1).
  static const Color primarioOscuro = Color(0xFF35C7DA);
  static const Color sobrePrimarioOscuro = Color(0xFF00363D);

  /// En tema oscuro los tonos base no contrastan con el fondo; se usan versiones claras.
  static Color exitoPara(Brightness brillo) => brillo == Brightness.dark ? const Color(0xFF7DDCA0) : exito;
  static Color advertenciaPara(Brightness brillo) => brillo == Brightness.dark ? const Color(0xFFFFC266) : advertencia;
}

/// Espaciados (multiplos de 4). Evita valores sueltos en las pantallas.
abstract final class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
  static const double xxl = 48;
}

/// Radios de esquinas.
abstract final class AppRadius {
  static const double sm = 8;
  static const double md = 12;

  /// Campos de texto y botones.
  static const double campo = 14;
  static const double lg = 20;
}

/// Medidas de accesibilidad y de diseno.
abstract final class AppSizes {
  /// Area tactil minima recomendada (WCAG / Material).
  static const double areaTactilMinima = 48;

  /// Altura de los botones principales: mas comodos de tocar que el minimo.
  static const double alturaBoton = 52;

  /// Ancho maximo del contenido en pantallas grandes, para que formularios y textos
  /// no se estiren de lado a lado.
  static const double anchoMaximoContenido = 720;
  static const double anchoMaximoFormulario = 440;
}

/// Duraciones de animacion (las de la guia de UI/UX de Flutter: escala al presionar
/// 150-250 ms, desvanecer 200-300 ms, deslizar 250-350 ms).
abstract final class AppDurations {
  static const Duration corta = Duration(milliseconds: 150);
  static const Duration media = Duration(milliseconds: 250);
  static const Duration larga = Duration(milliseconds: 350);
}

/// Curvas de animacion: entrar desacelerando y salir acelerando se siente natural.
abstract final class AppCurves {
  static const Curve entrada = Curves.easeOutCubic;
  static const Curve salida = Curves.easeInCubic;
}
