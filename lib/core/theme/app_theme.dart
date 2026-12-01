import 'package:material_ui/material_ui.dart';

import 'app_tokens.dart';

/// Temas claro y oscuro de la app (Material 3).
///
/// Sistema de diseno: el color de marca (verde petroleo) genera la paleta con la variante
/// "fidelity" para que los botones y acentos conserven el tono de la marca en lugar de un
/// pastel deslavado. Tipografia con mas contraste entre titulos y texto, campos rellenos sin
/// borde (el borde aparece al enfocar), botones de 52 px y esquinas redondeadas consistentes.
abstract final class AppTheme {
  static ThemeData get claro => _construir(Brightness.light);
  static ThemeData get oscuro => _construir(Brightness.dark);

  static ThemeData _construir(Brightness brillo) {
    final oscuro = brillo == Brightness.dark;
    final generados = ColorScheme.fromSeed(
      seedColor: AppColors.semilla,
      brightness: brillo,
      dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
    );
    // En oscuro Material usa un tono pastel para el color principal; uno mas vivo de la misma
    // familia le da identidad a los botones sin perder contraste (texto oscuro encima).
    final colores = oscuro
        ? generados.copyWith(primary: AppColors.primarioOscuro, onPrimary: AppColors.sobrePrimarioOscuro)
        : generados;
    final base = ThemeData(useMaterial3: true, brightness: brillo, colorScheme: colores);
    final texto = _tipografia(base.textTheme);

    final radioCampo = BorderRadius.circular(AppRadius.campo);
    OutlineInputBorder bordeCampo(Color color, [double ancho = 1]) => OutlineInputBorder(
      borderRadius: radioCampo,
      borderSide: BorderSide(color: color, width: ancho),
    );
    final formaBoton = RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.campo));
    const tamanoBoton = Size(AppSizes.areaTactilMinima, AppSizes.alturaBoton);
    // Ojo: aqui los estilos aun no tienen tamano (Flutter lo agrega al usar el tema), por eso
    // los que se pasan a componentes llevan fontSize explicito.
    final estiloBoton = texto.labelLarge?.copyWith(fontSize: 15, fontWeight: FontWeight.w600);

    return base.copyWith(
      visualDensity: VisualDensity.standard,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      textTheme: texto,
      scaffoldBackgroundColor: colores.surface,
      appBarTheme: AppBarTheme(
        centerTitle: false,
        backgroundColor: colores.surface,
        foregroundColor: colores.onSurface,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 2,
        titleTextStyle: texto.titleLarge?.copyWith(color: colores.onSurface, fontSize: 22),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        margin: EdgeInsets.zero,
        color: colores.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: BorderSide(color: colores.outlineVariant.withValues(alpha: oscuro ? 0.5 : 0.7)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colores.surfaceContainerHighest.withValues(alpha: oscuro ? 0.45 : 0.55),
        border: bordeCampo(Colors.transparent),
        enabledBorder: bordeCampo(Colors.transparent),
        focusedBorder: bordeCampo(colores.primary, 2),
        errorBorder: bordeCampo(colores.error, 1.5),
        focusedErrorBorder: bordeCampo(colores.error, 2),
        disabledBorder: bordeCampo(Colors.transparent),
        prefixIconColor: colores.onSurfaceVariant,
        suffixIconColor: colores.onSurfaceVariant,
        contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.md),
        helperStyle: texto.bodySmall?.copyWith(color: colores.onSurfaceVariant, fontSize: 12),
        errorStyle: texto.bodySmall?.copyWith(color: colores.error, fontWeight: FontWeight.w500, fontSize: 12),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(minimumSize: tamanoBoton, shape: formaBoton, textStyle: estiloBoton),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: tamanoBoton,
          shape: formaBoton,
          textStyle: estiloBoton,
          side: BorderSide(color: colores.outline),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(AppSizes.areaTactilMinima, AppSizes.areaTactilMinima),
          shape: formaBoton,
          textStyle: estiloBoton,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 72,
        backgroundColor: colores.surfaceContainer,
        surfaceTintColor: Colors.transparent,
        indicatorColor: colores.primaryContainer,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (estados) => texto.labelMedium?.copyWith(
            fontSize: 12,
            fontWeight: estados.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
            color: estados.contains(WidgetState.selected) ? colores.onSurface : colores.onSurfaceVariant,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (estados) => IconThemeData(
            color: estados.contains(WidgetState.selected) ? colores.onPrimaryContainer : colores.onSurfaceVariant,
          ),
        ),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: colores.surfaceContainerLow,
        indicatorColor: colores.primaryContainer,
        selectedIconTheme: IconThemeData(color: colores.onPrimaryContainer),
        selectedLabelTextStyle: texto.labelMedium?.copyWith(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: colores.onSurface,
        ),
        unselectedLabelTextStyle: texto.labelMedium?.copyWith(fontSize: 12, color: colores.onSurfaceVariant),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colores.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colores.surfaceContainerHigh,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        titleTextStyle: texto.titleLarge?.copyWith(color: colores.onSurface, fontSize: 22),
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.sm + 2)),
        side: BorderSide(color: colores.outlineVariant),
        labelStyle: texto.labelLarge?.copyWith(fontSize: 14),
      ),
      listTileTheme: ListTileThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
        iconColor: colores.onSurfaceVariant,
      ),
      dividerTheme: DividerThemeData(color: colores.outlineVariant.withValues(alpha: 0.6), space: 1),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        insetPadding: const EdgeInsets.all(AppSpacing.md),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
      ),
    );
  }

  /// Escala tipografica: titulos con mas peso y numeros grandes para el saldo; el texto de
  /// lectura se mantiene regular para no cansar la vista.
  static TextTheme _tipografia(TextTheme base) => base.copyWith(
    displaySmall: base.displaySmall?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -0.5),
    headlineMedium: base.headlineMedium?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -0.3),
    headlineSmall: base.headlineSmall?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -0.2),
    titleLarge: base.titleLarge?.copyWith(fontWeight: FontWeight.w700),
    titleMedium: base.titleMedium?.copyWith(fontWeight: FontWeight.w600),
    titleSmall: base.titleSmall?.copyWith(fontWeight: FontWeight.w600),
    labelLarge: base.labelLarge?.copyWith(fontWeight: FontWeight.w600),
  );
}
