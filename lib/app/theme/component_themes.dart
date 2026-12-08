import 'package:flutter/material.dart';
import 'package:frecu/core/design/tokens/fr_colors.dart';
import 'package:frecu/core/design/tokens/fr_radii.dart';
import 'package:frecu/core/design/tokens/fr_type.dart';

/// Forma continua (superelipse) de Portadora.
OutlinedBorder _shape(double radius, [BorderSide side = BorderSide.none]) {
  return RoundedSuperellipseBorder(
    borderRadius: BorderRadius.circular(radius),
    side: side,
  );
}

/// Botones: 56 dp de alto mínimo, radio `btn` y texto `button`.
abstract final class FrButtonThemes {
  static const Size _minimum = Size(64, 56);
  static const EdgeInsets _padding = EdgeInsets.symmetric(horizontal: 22);

  /// Botón relleno: fondo de señal.
  static FilledButtonThemeData filled(FrColors c, FrType type, FrRadii r) {
    return FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: c.signal,
        foregroundColor: c.signalInk,
        disabledBackgroundColor: c.bg3,
        disabledForegroundColor: c.tx4,
        minimumSize: _minimum,
        padding: _padding,
        textStyle: type.button,
        shape: _shape(r.btn),
      ),
    );
  }

  /// Botón elevado.
  static ElevatedButtonThemeData elevated(FrColors c, FrType type, FrRadii r) {
    return ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: c.bg2,
        foregroundColor: c.tx1,
        elevation: 0,
        minimumSize: _minimum,
        padding: _padding,
        textStyle: type.button,
        shape: _shape(r.btn, BorderSide(color: c.line2)),
      ),
    );
  }

  /// Botón con borde.
  static OutlinedButtonThemeData outlined(FrColors c, FrType type, FrRadii r) {
    return OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: c.tx1,
        side: BorderSide(color: c.line2),
        minimumSize: _minimum,
        padding: _padding,
        textStyle: type.button,
        shape: _shape(r.btn),
      ),
    );
  }

  /// Botón de texto.
  static TextButtonThemeData text(FrColors c, FrType type, FrRadii r) {
    return TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: c.signalFg,
        textStyle: type.button,
        shape: _shape(r.btn),
      ),
    );
  }

  /// Botón segmentado.
  static SegmentedButtonThemeData segmented(
    FrColors c,
    FrType type,
    FrRadii r,
  ) {
    return SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        backgroundColor: c.bg1,
        foregroundColor: c.tx3,
        selectedBackgroundColor: c.bg3,
        selectedForegroundColor: c.tx1,
        side: BorderSide(color: c.line1),
        shape: _shape(r.m),
        textStyle: type.label,
        minimumSize: const Size(48, 48),
      ),
    );
  }
}

/// Superficies: tarjetas, listas, hojas, diálogos, avisos y chips.
abstract final class FrSurfaceThemes {
  /// Tarjetas.
  static CardThemeData card(FrColors c, FrRadii r) {
    return CardThemeData(
      color: c.bg1,
      surfaceTintColor: Colors.transparent,
      shadowColor: Colors.transparent,
      elevation: 0,
      shape: _shape(r.l, BorderSide(color: c.line1)),
    );
  }

  /// Filas de lista.
  static ListTileThemeData listTile(FrColors c, FrType type) {
    return ListTileThemeData(
      iconColor: c.tx2,
      textColor: c.tx1,
      selectedColor: c.signalFg,
      titleTextStyle: type.bodyL.copyWith(color: c.tx1),
      subtitleTextStyle: type.body.copyWith(color: c.tx2),
    );
  }

  /// Hojas inferiores.
  static BottomSheetThemeData bottomSheet(FrColors c, FrRadii r) {
    return BottomSheetThemeData(
      backgroundColor: c.sheetA,
      modalBackgroundColor: c.sheetA,
      surfaceTintColor: Colors.transparent,
      modalBarrierColor: c.scrim,
      dragHandleColor: c.bg4,
      shape: RoundedSuperellipseBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(r.sheet)),
      ),
    );
  }

  /// Diálogos.
  static DialogThemeData dialog(FrColors c, FrType type, FrRadii r) {
    return DialogThemeData(
      backgroundColor: c.sheetA,
      surfaceTintColor: Colors.transparent,
      barrierColor: c.scrim,
      shape: _shape(r.xl),
      titleTextStyle: type.titleL.copyWith(color: c.tx1),
      contentTextStyle: type.body.copyWith(color: c.tx2),
    );
  }

  /// Avisos (snack bars).
  static SnackBarThemeData snackBar(FrColors c, FrType type, FrRadii r) {
    return SnackBarThemeData(
      backgroundColor: c.bg3,
      contentTextStyle: type.body.copyWith(color: c.tx1),
      actionTextColor: c.signalFg,
      behavior: SnackBarBehavior.floating,
      elevation: 0,
      shape: _shape(r.m, BorderSide(color: c.line2)),
    );
  }

  /// Chips.
  static ChipThemeData chip(FrColors c, FrType type, FrRadii r) {
    return ChipThemeData(
      backgroundColor: c.bg2,
      side: BorderSide(color: c.line1),
      labelStyle: type.label.copyWith(color: c.tx2),
      shape: _shape(r.s, BorderSide(color: c.line1)),
    );
  }
}

/// Controles de selección.
abstract final class FrControlThemes {
  /// Interruptores.
  static SwitchThemeData switches(FrColors c) {
    bool on(Set<WidgetState> states) => states.contains(WidgetState.selected);
    return SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => on(states) ? c.signalInk : c.tx3,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => on(states) ? c.signal : c.bg3,
      ),
      trackOutlineColor: WidgetStateProperty.resolveWith(
        (states) => on(states) ? Colors.transparent : c.line2,
      ),
    );
  }
}
