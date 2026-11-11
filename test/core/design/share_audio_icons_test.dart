// AC17: CUANDO la app está en inglés ENTONCES los textos de la cabecera, la hoja, las franjas, la isla, el aviso y la malla salen en inglés. Ninguno está escrito directo en un widget.
//
// Las piezas del sistema de diseño que usarán esas pantallas: los íconos del
// prototipo `compartir-audio.js` y el botón de ícono apagado.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/app/theme/app_theme.dart';
import 'package:frecu/core/design/icons/fr_icon.dart';
import 'package:frecu/core/design/icons/fr_icon_data.dart';
import 'package:frecu/core/design/icons/fr_icons.dart';
import 'package:frecu/core/design/tokens/fr_colors.dart';
import 'package:frecu/core/design/widgets/fr_icon_button.dart';

Future<void> pumpHost(WidgetTester tester, Widget child) => tester.pumpWidget(
  MaterialApp(
    theme: AppTheme.dark,
    home: Scaffold(body: Center(child: child)),
  ),
);

void main() {
  group('AC17: íconos del audio compartido', () {
    test('cast, music, stop y volOff tienen los trazos del prototipo', () {
      expect(FrIcons.cast.name, 'cast');
      expect(FrIcons.cast.shapes, const [
        FrIconPath(
          'M3.5 9V6.5a2 2 0 0 1 2-2h13a2 2 0 0 1 2 2v11a2 2 0 0 1-2 2H14',
        ),
        FrIconPath('M3.5 12.5a7 7 0 0 1 7 7M3.5 16a3.5 3.5 0 0 1 3.5 3.5'),
        FrIconCircle(3.9, 19.1, .6, filled: true),
      ]);
      expect(FrIcons.music.name, 'music');
      expect(FrIcons.music.shapes, const [
        FrIconPath('M9 18V5.5l11-2V16'),
        FrIconCircle(6.5, 18, 2.5),
        FrIconCircle(17.5, 16, 2.5),
      ]);
      expect(FrIcons.stop.name, 'stop');
      expect(FrIcons.stop.shapes, const [
        FrIconRect(6.5, 6.5, 11, 11, rx: 2.5),
      ]);
      expect(FrIcons.volOff.name, 'volOff');
      expect(FrIcons.volOff.shapes, const [
        FrIconPath('M4 9.5h3.2L12 5.5v13l-4.8-4H4z'),
        FrIconPath('M16 9.5l5 5M21 9.5l-5 5'),
      ]);
    });

    test('se dibujan dentro de la rejilla de 24 y no entran en values', () {
      for (final icon in [
        FrIcons.cast,
        FrIcons.music,
        FrIcons.stop,
        FrIcons.volOff,
      ]) {
        final bounds = icon.geometry.stroke.getBounds();
        expect(bounds.isEmpty, isFalse, reason: icon.name);
        expect(bounds.left, greaterThanOrEqualTo(0), reason: icon.name);
        expect(bounds.top, greaterThanOrEqualTo(0), reason: icon.name);
        expect(bounds.right, lessThanOrEqualTo(24), reason: icon.name);
        expect(bounds.bottom, lessThanOrEqualTo(24), reason: icon.name);
        expect(FrIcons.values, isNot(contains(icon)), reason: icon.name);
      }
      // Solo el punto de transmitir va relleno.
      expect(FrIcons.cast.geometry.fill.computeMetrics(), isNotEmpty);
      expect(FrIcons.music.geometry.fill.computeMetrics(), isEmpty);
    });
  });

  group('AC17: botón de ícono apagado', () {
    testWidgets('muted dibuja el ícono en tx3, a opacidad plena, y responde', (
      tester,
    ) async {
      var taps = 0;
      await pumpHost(
        tester,
        FrIconButton.drawn(
          key: const Key('muted_button'),
          icon: FrIcons.cast,
          semanticLabel: 'Compartir audio',
          variant: FrIconButtonVariant.muted,
          onPressed: () => taps++,
        ),
      );

      final icon = tester.widget<FrIcon>(find.byType(FrIcon));
      expect(icon.icon, FrIcons.cast);
      expect(icon.color, FrColors.dark.tx3);
      final opacity = tester.widget<Opacity>(
        find
            .descendant(
              of: find.byType(FrIconButton),
              matching: find.byType(Opacity),
            )
            .first,
      );
      expect(opacity.opacity, 1);

      await tester.tap(find.byKey(const Key('muted_button')));
      await tester.pumpAndSettle();
      expect(taps, 1);
    });
  });
}
