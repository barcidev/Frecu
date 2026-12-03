// AC2: CUANDO la hoja Invitar está abierta y el haz avanza ENTONCES el QR se codifica una vez por invitación y su pintor no vuelve a pintar con cada tic (prueba que cuenta las llamadas a `paint`), y se ve igual.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/app/theme/app_theme.dart';
import 'package:frecu/core/design/motion/reduced_motion.dart';
import 'package:frecu/features/room/presentation/widgets/invite_sheet.dart';
import 'package:qr_flutter/qr_flutter.dart';

const _uri = 'frecu://join?h=192.168.43.1&p=47800&r=room-abc-123&c=4827';
const _other = 'frecu://join?h=192.168.43.1&p=47800&r=room-xyz-789&c=1357';

/// El QR de [data] solo, con el haz en marcha (sin movimiento reducido).
Widget _app(String data) => MaterialApp(
  theme: AppTheme.light,
  home: Scaffold(
    body: Center(child: InviteQr(data: data)),
  ),
);

final Finder _code = find.byKey(const Key('invite_qr_code'));

/// El haz que recorre el QR: el `CustomPaint` del `FrLoop`.
final Finder _beam = find.descendant(
  of: find.byType(FrLoop),
  matching: find.byType(CustomPaint),
);

InviteQrPainter _painter(WidgetTester tester) =>
    tester.widget<CustomPaint>(_code).painter! as InviteQrPainter;

/// Unos cuadros con el haz avanzando.
Future<void> _frames(WidgetTester tester, [int count = 20]) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

/// Veces que se pintan el QR (cada una es una llamada a
/// `InviteQrPainter.paint`) y el haz mientras corre [body].
Future<({int qr, int beam})> _paints(
  WidgetTester tester,
  Future<void> Function() body,
) async {
  final qr = tester.renderObject(_code);
  final beam = tester.renderObject(_beam);
  var qrPaints = 0;
  var beamPaints = 0;
  debugOnProfilePaint = (object) {
    if (identical(object, qr)) qrPaints++;
    if (identical(object, beam)) beamPaints++;
  };
  try {
    await body();
  } finally {
    debugOnProfilePaint = null;
  }
  return (qr: qrPaints, beam: beamPaints);
}

void main() {
  testWidgets('AC2: el haz avanza y el pintor del QR no vuelve a pintar', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_uri));
    await tester.pump();
    expect(_beam, findsOneWidget);

    final paints = await _paints(tester, () => _frames(tester));

    expect(paints.beam, greaterThanOrEqualTo(20));
    expect(paints.qr, 0);
  });

  testWidgets(
    'AC2: al reconstruirse con la misma invitación no se codifica ni se '
    'pinta otra vez',
    (tester) async {
      await tester.pumpWidget(_app(_uri));
      await tester.pump();
      final before = _painter(tester);

      final paints = await _paints(tester, () async {
        await tester.pumpWidget(_app(_uri));
        await _frames(tester, 5);
      });

      final after = _painter(tester);
      expect(after, isNot(same(before)));
      expect(after.image, same(before.image));
      expect(after.shouldRepaint(before), isFalse);
      expect(paints.qr, 0);
    },
  );

  testWidgets('AC2: otra invitación se codifica y se pinta de nuevo', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_uri));
    await tester.pump();
    final before = _painter(tester).image;

    final paints = await _paints(tester, () async {
      await tester.pumpWidget(_app(_other));
      await _frames(tester, 5);
    });

    final image = _painter(tester).image;
    expect(image, isNot(same(before)));
    final expected = QrImage(
      QrCode.fromData(data: _other, errorCorrectLevel: QrErrorCorrectLevel.H),
    );
    expect(image.moduleCount, expected.moduleCount);
    for (var row = 0; row < expected.moduleCount; row++) {
      for (var col = 0; col < expected.moduleCount; col++) {
        expect(image.isDark(row, col), expected.isDark(row, col));
      }
    }
    expect(paints.qr, 1);
  });
}
