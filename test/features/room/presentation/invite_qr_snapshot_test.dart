// AC1: CUANDO la hoja Invitar muestra el QR ENTONCES el código llega a la pantalla como una sola imagen (un `drawImageRect`) y no como los cientos de `drawCircle` de sus módulos.
// AC2: CUANDO el haz avanza o la hoja se reconstruye con la misma invitación ENTONCES no se crea otra imagen del QR; CUANDO cambia la invitación o el `devicePixelRatio` ENTONCES se crea una sola imagen nueva, a esa densidad, y se libera la anterior.
// AC3: CUANDO el QR sale de la pantalla (se cierra la hoja) ENTONCES se liberan todas las imágenes que creó.
// AC4: CUANDO se compara lo que se ve con lo que pinta `InviteQrPainter` a la misma densidad, con la primera invitación y tras cambiarla, ENTONCES los píxeles coinciden.
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/app/theme/app_theme.dart';
import 'package:frecu/features/room/presentation/widgets/invite_sheet.dart';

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

/// Unos cuadros con el haz avanzando.
Future<void> _frames(WidgetTester tester, [int count = 20]) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

/// Imágenes (`ui.Image`) creadas y liberadas desde ahora hasta el final de la
/// prueba, en orden.
({List<ui.Image> created, List<ui.Image> disposed}) _trackImages() {
  final created = <ui.Image>[];
  final disposed = <ui.Image>[];
  void listener(ObjectEvent event) {
    final object = event.object;
    if (object is! ui.Image) return;
    if (event is ObjectCreated) created.add(object);
    if (event is ObjectDisposed) disposed.add(object);
  }

  FlutterMemoryAllocations.instance.addListener(listener);
  addTearDown(() => FlutterMemoryAllocations.instance.removeListener(listener));
  return (created: created, disposed: disposed);
}

/// Compara, píxel a píxel, el QR que se ve (su `RepaintBoundary`) con lo que
/// pinta su `InviteQrPainter` a la misma densidad.
Future<void> _expectSamePixels(WidgetTester tester) async {
  final painter = tester.widget<CustomPaint>(_code).painter! as InviteQrPainter;
  final side = tester.getSize(_code);
  final ratio = tester.view.devicePixelRatio;
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.ancestor(of: _code, matching: find.byType(RepaintBoundary)).first,
  );
  final pixels = await tester.runAsync(() async {
    final shown = await boundary.toImage(pixelRatio: ratio);
    final recorder = ui.PictureRecorder();
    painter.paint(Canvas(recorder)..scale(ratio), side);
    final picture = recorder.endRecording();
    final expected = await picture.toImage(shown.width, shown.height);
    picture.dispose();
    final bytes = (
      width: shown.width,
      shown: (await shown.toByteData())!.buffer.asUint8List(),
      expected: (await expected.toByteData())!.buffer.asUint8List(),
    );
    shown.dispose();
    expected.dispose();
    return bytes;
  });
  expect(pixels!.width, (side.width * ratio).ceil());
  expect(pixels.shown.length, pixels.expected.length);
  expect(_differentPixels(pixels.shown, pixels.expected), 0);
  expect(_inkPixels(pixels.shown), greaterThan(pixels.shown.length ~/ 40));
}

/// Píxeles RGBA en los que algún canal difiere en más de 2 de 255.
int _differentPixels(Uint8List a, Uint8List b) {
  var count = 0;
  for (var i = 0; i < a.length; i += 4) {
    for (var c = 0; c < 4; c++) {
      if ((a[i + c] - b[i + c]).abs() > 2) {
        count++;
        break;
      }
    }
  }
  return count;
}

/// Píxeles opacos de tinta: que la imagen no esté vacía.
int _inkPixels(Uint8List rgba) {
  var count = 0;
  for (var i = 0; i < rgba.length; i += 4) {
    if (rgba[i + 3] > 250) count++;
  }
  return count;
}

void main() {
  testWidgets('AC1: el QR llega a la pantalla como una sola imagen, sin los '
      'círculos de sus módulos', (tester) async {
    await tester.pumpWidget(_app(_uri));
    await tester.pump();

    final qr = find.byType(InviteQr);
    expect(qr, paintsExactlyCountTimes(#drawImageRect, 1));
    expect(qr, paintsExactlyCountTimes(#drawCircle, 0));
  });

  testWidgets('AC2: el haz avanza y la misma invitación no crean otra imagen', (
    tester,
  ) async {
    final images = _trackImages();
    await tester.pumpWidget(_app(_uri));
    await tester.pump();
    expect(images.created, hasLength(1));

    await _frames(tester);
    await tester.pumpWidget(_app(_uri));
    await _frames(tester, 5);

    expect(images.created, hasLength(1));
    expect(images.disposed, isEmpty);
  });

  testWidgets('AC2: otra invitación crea una sola imagen y libera la '
      'anterior', (tester) async {
    final images = _trackImages();
    await tester.pumpWidget(_app(_uri));
    await tester.pump();
    final first = images.created.single;

    await tester.pumpWidget(_app(_other));
    await _frames(tester, 5);

    expect(images.created, hasLength(2));
    expect(images.disposed, [same(first)]);
  });

  testWidgets('AC2: otro devicePixelRatio crea una sola imagen a esa '
      'densidad y libera la anterior', (tester) async {
    final images = _trackImages();
    await tester.pumpWidget(_app(_uri));
    await tester.pump();
    final first = images.created.single;
    final side = tester.getSize(_code).width;
    expect(first.width, (side * tester.view.devicePixelRatio).ceil());

    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pump();
    await _frames(tester, 5);

    expect(images.created, hasLength(2));
    expect(images.created.last.width, (side * 2).ceil());
    expect(images.created.last.height, (side * 2).ceil());
    expect(images.disposed, [same(first)]);
  });

  testWidgets('AC3: al salir el QR de la pantalla se liberan sus imágenes', (
    tester,
  ) async {
    final images = _trackImages();
    await tester.pumpWidget(_app(_uri));
    await tester.pump();
    await tester.pumpWidget(_app(_other));
    await tester.pump();

    await tester.pumpWidget(const SizedBox());

    expect(images.created, hasLength(2));
    expect(images.disposed, unorderedEquals(images.created.map(same)));
  });

  testWidgets('AC4: lo que se ve es lo que pinta InviteQrPainter, también '
      'tras cambiar la invitación', (tester) async {
    await tester.pumpWidget(_app(_uri));
    await tester.pump();
    await _expectSamePixels(tester);

    await tester.pumpWidget(_app(_other));
    await tester.pump();
    await _expectSamePixels(tester);
  });
}
