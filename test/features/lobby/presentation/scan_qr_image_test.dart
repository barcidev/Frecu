import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/core/design/widgets/fr_icon_button.dart';
import 'package:frecu/core/error/failure.dart';
import 'package:frecu/core/result/result.dart';
import 'package:frecu/features/lobby/domain/repositories/qr_image_picker.dart';
import 'package:frecu/features/lobby/presentation/pages/scan_qr_page.dart';
import 'package:frecu/features/lobby/presentation/providers/qr_image_picker_provider.dart';
import 'package:frecu/i18n/strings.g.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

const _invite = 'frecu://join?h=192.168.43.1&p=47800&r=room-qr&c=4827&n=7';

/// Selector que devuelve lo que le pasa la prueba y cuenta las aperturas.
class _FakePicker implements QrImagePicker {
  _FakePicker(this.answer);

  Result<String?> answer;
  int opened = 0;

  @override
  bool get isSupported => true;

  @override
  Future<Result<String?>> pick() async {
    opened++;
    return answer;
  }
}

BarcodeCapture _capture(String? raw) =>
    BarcodeCapture(barcodes: raw == null ? const [] : [Barcode(rawValue: raw)]);

Finder _pickButton() => find.byWidgetPredicate(
  (widget) =>
      widget is FrIconButton &&
      widget.semanticLabel == t.lobby.join.scan.pickImage,
);

bool _enabled(WidgetTester tester) =>
    tester.widget<FrIconButton>(_pickButton()).onPressed != null;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _FakePicker picker;
  late void Function(ScanCameraIssue? issue) setIssue;

  setUp(() {
    LocaleSettings.setLocaleSync(AppLocale.es);
    picker = _FakePicker(const Result.success('/tmp/qr.png'));
  });

  Future<void> pump(
    WidgetTester tester,
    Future<BarcodeCapture?> Function(String path) analyzer,
  ) async {
    tester.view
      ..physicalSize = const Size(1170, 2532)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [qrImagePickerProvider.overrideWithValue(picker)],
        child: MaterialApp(
          home: ScanQrPage(
            imageAnalyzer: analyzer,
            scannerBuilder: (context, scan, issue) {
              setIssue = issue;
              return const ColoredBox(color: Colors.black);
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tapPick(WidgetTester tester) async {
    await tester.tap(_pickButton());
    await tester.pumpAndSettle();
  }

  group('ScanQrPage con imagen', () {
    testWidgets('AC2: una imagen con invitación abre la tarjeta', (
      tester,
    ) async {
      await pump(tester, (_) async => _capture(_invite));
      await tapPick(tester);
      expect(find.text(t.lobby.join.scan.join), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (w) =>
              w is Text &&
              (w.data ?? '').toLowerCase().contains(
                t.lobby.join.scan.found.toLowerCase(),
              ),
        ),
        findsOneWidget,
      );
    });

    testWidgets('AC3: una imagen sin QR avisa y sigue buscando', (
      tester,
    ) async {
      await pump(tester, (_) async => _capture(null));
      await tapPick(tester);
      expect(find.text(t.lobby.join.scan.noQrInImage), findsOneWidget);
      expect(find.text(t.lobby.join.scan.hint), findsNothing);
      expect(find.text(t.lobby.join.scan.join), findsNothing);
    });

    testWidgets('AC4: un QR ajeno dice que no es de Frecu', (tester) async {
      await pump(tester, (_) async => _capture('https://example.com'));
      await tapPick(tester);
      expect(find.text(t.lobby.join.scan.invalid), findsOneWidget);
      expect(find.text(t.lobby.join.scan.join), findsNothing);
    });

    testWidgets('AC6: sin cámara el botón sigue activo y avisa o abre', (
      tester,
    ) async {
      var capture = _capture(null);
      await pump(tester, (_) async => capture);
      setIssue(ScanCameraIssue.denied);
      await tester.pumpAndSettle();
      expect(_enabled(tester), isTrue);
      await tapPick(tester);
      expect(find.text(t.lobby.join.scan.noQrInImage), findsOneWidget);
      capture = _capture('https://example.com');
      await tapPick(tester);
      expect(find.text(t.lobby.join.scan.invalid), findsOneWidget);
      picker.answer = const Result.failure(Failure.unexpected());
      await tapPick(tester);
      expect(find.text(t.lobby.join.scan.imageUnreadable), findsOneWidget);
      picker.answer = const Result.success('/tmp/qr.png');
      capture = _capture(_invite);
      await tapPick(tester);
      expect(find.text(t.lobby.join.scan.join), findsOneWidget);
    });

    testWidgets('AC7: si falla el selector o el análisis avisa sin cerrar', (
      tester,
    ) async {
      var throws = false;
      await pump(tester, (_) async {
        if (throws) throw StateError('boom');
        return _capture(null);
      });
      picker.answer = const Result.failure(Failure.unexpected());
      await tapPick(tester);
      expect(find.text(t.lobby.join.scan.imageUnreadable), findsOneWidget);
      picker.answer = const Result.success('/tmp/qr.png');
      throws = true;
      await tapPick(tester);
      expect(find.text(t.lobby.join.scan.imageUnreadable), findsOneWidget);
      expect(find.byType(ScanQrPage), findsOneWidget);
    });

    testWidgets('AC5: cancelar la selección no cambia nada', (tester) async {
      var analyzed = 0;
      await pump(tester, (_) async {
        analyzed++;
        return _capture(null);
      });
      picker.answer = const Result.success(null);
      await tapPick(tester);
      expect(analyzed, 0);
      expect(find.text(t.lobby.join.scan.hint), findsOneWidget);
    });

    testWidgets('AC8: en inglés los textos salen en inglés', (tester) async {
      await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.en));
      addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.es));
      await pump(tester, (_) async => _capture(null));
      expect(t.lobby.join.scan.pickImage, 'Choose image');
      await tapPick(tester);
      expect(find.text('There is no QR in that image.'), findsOneWidget);
    });

    testWidgets('AC9: con una invitación leída el botón no responde', (
      tester,
    ) async {
      await pump(tester, (_) async => _capture(_invite));
      expect(_enabled(tester), isTrue);
      await tapPick(tester);
      expect(_enabled(tester), isFalse);
      final opened = picker.opened;
      await tester.tap(_pickButton(), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(picker.opened, opened);
    });
  });
}
