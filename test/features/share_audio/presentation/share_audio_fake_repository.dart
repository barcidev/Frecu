// Repositorio falso del audio compartido para las pruebas de presentación:
// sin canal nativo ni señalización; cada llamada queda anotada.
import 'dart:async';

import 'package:frecu/core/result/result.dart';
import 'package:frecu/features/share_audio/domain/entities/audio_share.dart';
import 'package:frecu/features/share_audio/domain/repositories/share_audio_repository.dart';

/// Repositorio falso: la prueba empuja quién comparte, el nivel y las
/// personas, y decide qué devuelve `start()`.
class FakeShareAudioRepository implements ShareAudioRepository {
  /// Crea el repositorio; [supported] es lo que contesta `isSupported()`.
  FakeShareAudioRepository({this.supported = true});

  /// Lo que contesta `isSupported()`.
  bool supported;

  /// Lo que devuelve `start()`; si es nulo, `start()` espera a [starting].
  Result<void>? startResult = const Result.success(null);

  /// `start()` en curso cuando [startResult] es nulo.
  Completer<Result<void>>? starting;

  /// Llamadas recibidas, como texto.
  final List<String> calls = [];

  final StreamController<AudioShare?> share =
      StreamController<AudioShare?>.broadcast();
  final StreamController<double> level = StreamController<double>.broadcast();
  final StreamController<int> listeners = StreamController<int>.broadcast();
  final StreamController<bool> limit = StreamController<bool>.broadcast();

  @override
  Future<bool> isSupported() async => supported;

  @override
  Stream<AudioShare?> watchShare() => share.stream;

  @override
  Stream<double> watchLevel() => level.stream;

  @override
  Stream<int> watchListeners() => listeners.stream;

  @override
  Stream<bool> watchLimitReached() => limit.stream;

  @override
  Future<Result<void>> start() {
    calls.add('start');
    final result = startResult;
    if (result != null) return Future.value(result);
    return (starting = Completer<Result<void>>()).future;
  }

  @override
  Future<void> stop() async => calls.add('stop');

  @override
  Future<void> setVolume(double volume) async => calls.add('setVolume $volume');

  @override
  Future<void> setMuted({required bool muted}) async =>
      calls.add('setMuted $muted');
}
