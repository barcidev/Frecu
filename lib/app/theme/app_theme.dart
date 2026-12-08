import 'package:flutter/material.dart';
import 'package:frecu/app/theme/component_themes.dart';
import 'package:frecu/core/design/motion/fr_transitions.dart';
import 'package:frecu/core/design/tokens/fr_colors.dart';
import 'package:frecu/core/design/tokens/fr_motion.dart';
import 'package:frecu/core/design/tokens/fr_radii.dart';
import 'package:frecu/core/design/tokens/fr_space.dart';
import 'package:frecu/core/design/tokens/fr_type.dart';

/// Temas claro y oscuro de Portadora, construidos desde los mismos tokens.
///
/// Los componentes Material se sobrescriben para que nada genérico se cuele.
/// La señal (#C4E05C) rellena en ambos temas; todo lo que la usa como letra
/// (botón de texto, foco, cursor) usa `signalFg`, que de día es tinta.
abstract final class AppTheme {
  /// Tema de día.
  static ThemeData get light => _build(FrColors.light, Brightness.light);

  /// Tema de noche.
  static ThemeData get dark => _build(FrColors.dark, Brightness.dark);

  static ThemeData _build(FrColors c, Brightness brightness) {
    const type = FrType.standard;
    const radii = FrRadii.standard;
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: _scheme(c, brightness),
      scaffoldBackgroundColor: c.bg0,
      canvasColor: c.bg0,
      fontFamily: FrFonts.ui,
      textTheme: _textTheme(c, type),
      splashColor: c.touch,
      // Sin la tinta de Material al tocar: cada control lleva su propia luz.
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
      iconTheme: IconThemeData(color: c.tx1),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: c.signalFg,
        selectionColor: c.signal.withValues(alpha: 0.3),
        selectionHandleColor: c.signalFg,
      ),
      extensions: [c, type, FrSpace.standard, radii, FrMotion.standard],
      // Las rutas que no son `FrPageRoute` también entran como Portadora.
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FrPageTransitionsBuilder(),
          TargetPlatform.iOS: FrPageTransitionsBuilder(),
        },
      ),
      appBarTheme: _appBar(c, type),
      filledButtonTheme: FrButtonThemes.filled(c, type, radii),
      elevatedButtonTheme: FrButtonThemes.elevated(c, type, radii),
      outlinedButtonTheme: FrButtonThemes.outlined(c, type, radii),
      textButtonTheme: FrButtonThemes.text(c, type, radii),
      segmentedButtonTheme: FrButtonThemes.segmented(c, type, radii),
      inputDecorationTheme: _input(c, type, radii),
      cardTheme: FrSurfaceThemes.card(c, radii),
      listTileTheme: FrSurfaceThemes.listTile(c, type),
      dividerTheme: DividerThemeData(color: c.line1, thickness: 1),
      bottomSheetTheme: FrSurfaceThemes.bottomSheet(c, radii),
      dialogTheme: FrSurfaceThemes.dialog(c, type, radii),
      snackBarTheme: FrSurfaceThemes.snackBar(c, type, radii),
      chipTheme: FrSurfaceThemes.chip(c, type, radii),
      switchTheme: FrControlThemes.switches(c),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: c.signalFg,
        linearTrackColor: c.bg3,
        circularTrackColor: Colors.transparent,
      ),
    );
  }

  static ColorScheme _scheme(FrColors c, Brightness brightness) {
    return ColorScheme(
      brightness: brightness,
      primary: c.signal,
      onPrimary: c.signalInk,
      primaryContainer: c.signal,
      onPrimaryContainer: c.signalInk,
      secondary: c.bg3,
      onSecondary: c.tx1,
      secondaryContainer: c.bg3,
      onSecondaryContainer: c.tx1,
      tertiary: c.p1,
      onTertiary: c.bg0,
      error: c.alert,
      onError: c.bg1,
      errorContainer: c.alert.withValues(alpha: 0.12),
      onErrorContainer: c.alertTx,
      surface: c.bg1,
      onSurface: c.tx1,
      onSurfaceVariant: c.tx2,
      surfaceDim: c.bg0,
      surfaceBright: c.bg2,
      surfaceContainerLowest: c.bg0,
      surfaceContainerLow: c.bg1,
      surfaceContainer: c.bg2,
      surfaceContainerHigh: c.bg3,
      surfaceContainerHighest: c.bg4,
      outline: c.line2,
      outlineVariant: c.line1,
      shadow: c.shadow,
      scrim: c.scrim,
      inverseSurface: c.tx1,
      onInverseSurface: c.bg1,
      // Sobre la superficie inversa: tinta de noche (fondo claro) y verde de día.
      inversePrimary: brightness == Brightness.dark ? c.signalInk : c.signal,
      surfaceTint: Colors.transparent,
    );
  }

  static TextTheme _textTheme(FrColors c, FrType type) {
    return TextTheme(
      displayLarge: type.display,
      displayMedium: type.display,
      displaySmall: type.display,
      headlineLarge: type.titleL,
      headlineMedium: type.titleL,
      headlineSmall: type.titleL,
      titleLarge: type.title,
      titleMedium: type.title,
      titleSmall: type.body,
      bodyLarge: type.bodyL,
      bodyMedium: type.body,
      bodySmall: type.bodyS,
      labelLarge: type.button,
      labelMedium: type.label,
      labelSmall: type.labelS,
    ).apply(bodyColor: c.tx1, displayColor: c.tx1);
  }

  static AppBarThemeData _appBar(FrColors c, FrType type) {
    return AppBarThemeData(
      backgroundColor: c.bg0,
      foregroundColor: c.tx1,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: type.title.copyWith(color: c.tx1),
    );
  }

  static InputDecorationThemeData _input(
    FrColors c,
    FrType type,
    FrRadii radii,
  ) {
    OutlineInputBorder border(Color color, [double width = 1]) {
      return OutlineInputBorder(
        borderRadius: BorderRadius.circular(radii.m),
        borderSide: BorderSide(color: color, width: width),
      );
    }

    // De noche el foco es verde; de día, el aro de tinta.
    final focus = c.ledRing ?? c.signal;
    return InputDecorationThemeData(
      filled: true,
      fillColor: c.bg2,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
      labelStyle: type.body.copyWith(color: c.tx3),
      floatingLabelStyle: type.body.copyWith(color: c.tx2),
      hintStyle: type.body.copyWith(color: c.tx4),
      helperStyle: type.bodyS.copyWith(color: c.tx3),
      errorStyle: type.bodyS.copyWith(color: c.alertFg),
      prefixIconColor: c.tx3,
      suffixIconColor: c.tx3,
      border: border(c.line1),
      enabledBorder: border(c.line1),
      disabledBorder: border(c.line1),
      focusedBorder: border(focus, 1.25),
      errorBorder: border(c.alert),
      focusedErrorBorder: border(c.alert, 1.25),
    );
  }
}
