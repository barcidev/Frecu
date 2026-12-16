// AC3: CUANDO Firebase arranca y la app corre en release ENTONCES los errores no atrapados de Flutter (`FlutterError.onError`) y de plataforma (`PlatformDispatcher.onError`) se informan como fatales con su pila y un mensaje sin datos personales; en debug la recolección queda apagada y no se informa nada.
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/bootstrap.dart';
import 'package:frecu/core/logging/crash_reporter.dart';

final class _FakeSink implements CrashSink {
  final records = <(Object, StackTrace?, bool)>[];

  @override
  Future<void> log(String message) async {}

  @override
  Future<void> setCollectionEnabled({required bool enabled}) async {}

  @override
  Future<void> recordError(
    Object error,
    StackTrace? stack, {
    required bool fatal,
  }) async {
    records.add((error, stack, fatal));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FlutterExceptionHandler? previousFlutterHandler;
  late ErrorCallback? previousPlatformHandler;

  setUp(() {
    previousFlutterHandler = FlutterError.onError;
    previousPlatformHandler = PlatformDispatcher.instance.onError;
  });

  void restore() {
    FlutterError.onError = previousFlutterHandler;
    PlatformDispatcher.instance.onError = previousPlatformHandler;
  }

  Future<(_FakeSink, CrashReporter)> started({required bool collect}) async {
    final sink = _FakeSink();
    final reporter = await CrashReporter.start(
      connect: () async => sink,
      collect: collect,
    );
    return (sink, reporter);
  }

  test('AC3: un error de Flutter no atrapado se informa como fatal con su '
      'pila y sin datos personales', () async {
    final (sink, reporter) = await started(collect: true);
    final stack = StackTrace.current;
    installErrorHandlers(() => reporter);
    FlutterError.onError!(
      FlutterErrorDetails(
        exception: StateError("sin sala para 'Ana' en 10.0.0.2"),
        stack: stack,
      ),
    );
    restore();
    await pumpEventQueue();

    final (error, recordedStack, fatal) = sink.records.single;
    expect(error.toString(), isNot(contains('Ana')));
    expect(error.toString(), isNot(contains('10.0.0.2')));
    expect((error as CrashReport).type, 'StateError');
    expect(recordedStack, same(stack));
    expect(fatal, isTrue);
  });

  test('AC3: un error de plataforma no atrapado se informa como fatal y '
      'queda manejado', () async {
    final (sink, reporter) = await started(collect: true);
    final stack = StackTrace.current;
    installErrorHandlers(() => reporter);
    final handled = PlatformDispatcher.instance.onError!(
      Exception('falló en 192.168.1.20'),
      stack,
    );
    restore();
    await pumpEventQueue();

    expect(handled, isTrue);
    final (error, recordedStack, fatal) = sink.records.single;
    expect(error.toString(), isNot(contains('192.168.1.20')));
    expect(recordedStack, same(stack));
    expect(fatal, isTrue);
  });

  test('AC3: en debug no se informa nada', () async {
    final (sink, reporter) = await started(collect: false);
    installErrorHandlers(() => reporter);
    FlutterError.onError!(FlutterErrorDetails(exception: StateError('x')));
    PlatformDispatcher.instance.onError!(StateError('y'), StackTrace.empty);
    restore();
    await pumpEventQueue();

    expect(sink.records, isEmpty);
  });

  test('AC4: shouldCollectCrashReports solo habilita recolección en '
      'release (kReleaseMode)', () {
    expect(shouldCollectCrashReports(releaseMode: true), isTrue);
    expect(shouldCollectCrashReports(releaseMode: false), isFalse);
    expect(shouldCollectCrashReports(), kReleaseMode);
  });
}
