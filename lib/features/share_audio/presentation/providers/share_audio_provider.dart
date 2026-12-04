import 'dart:async';
import 'dart:io' show Platform;

import 'package:frecu/core/error/failure.dart';
import 'package:frecu/core/logging/app_logger.dart';
import 'package:frecu/features/share_audio/domain/entities/audio_share.dart';
import 'package:frecu/features/share_audio/presentation/providers/share_audio_repository_provider.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'share_audio_provider.freezed.dart';
part 'share_audio_provider.g.dart';

/// El audio compartido existe en este sistema (Android o iOS): solo entonces
/// se crea el repositorio y su canal `frecu/share_audio`. Compartir, además,
/// exige Android 10 o más ([SharedAudioState.supported]).
@Riverpod(keepAlive: true)
bool shareAudioAvailable(Ref ref) => Platform.isAndroid || Platform.isIOS;

/// Se acabó el audio compartido gratis de la frecu: `mine` si compartía
/// este teléfono. `seq` cuenta los avisos, para que dos seguidos iguales
/// también se oigan.
typedef SharedAudioLimitHit = ({int seq, bool mine});

/// Avisos de fin del audio compartido gratis de la frecu.
@Riverpod(keepAlive: true)
Stream<SharedAudioLimitHit> sharedAudioLimit(Ref ref) {
  if (!ref.watch(shareAudioAvailableProvider)) return const Stream.empty();
  var seq = 0;
  return ref
      .watch(shareAudioRepositoryProvider)
      .watchLimitReached()
      .map((mine) => (seq: ++seq, mine: mine));
}

/// Audio compartido en la frecu, visto desde este teléfono.
@freezed
abstract class SharedAudioState with _$SharedAudioState {
  /// Crea el estado; por defecto nadie comparte y no se puede compartir.
  const factory SharedAudioState({
    /// Este teléfono puede compartir su audio (Android 10 o más).
    @Default(false) bool supported,

    /// Quién comparte, o nulo.
    AudioShare? share,

    /// Nivel de la captura propia (0..1) mientras se comparte.
    @Default(0) double level,

    /// Personas que oyen el audio propio.
    @Default(0) int listeners,

    /// Volumen (0..1) elegido para el audio de otra persona.
    @Default(1) double volume,

    /// El audio de otra persona está silenciado en este teléfono.
    @Default(false) bool muted,

    /// Se está pidiendo el permiso para compartir.
    @Default(false) bool starting,
  }) = _SharedAudioState;

  const SharedAudioState._();

  /// Este teléfono comparte.
  bool get mine => share?.mine ?? false;

  /// Lo que comparte otra persona, o nulo.
  AudioShare? get theirs => (share?.mine ?? true) ? null : share;

  /// Volumen que marca el deslizador: 0 si está silenciado.
  double get shownVolume => muted ? 0 : volume;
}

/// Resultado de tocar «Compartir audio».
enum ShareAudioOutcome {
  /// Ya se comparte.
  started,

  /// Se canceló el permiso de Android: no se comparte nada.
  cancelled,

  /// Otra persona ya comparte.
  busy,

  /// No se pudo compartir.
  failed,
}

/// Audio compartido de la frecu activa: quién comparte, el nivel y las
/// personas que lo oyen, y el volumen propio del audio ajeno.
///
/// Vive mientras la app; la pantalla de la frecu lo lee al entrar para que el
/// repositorio no se pierda el `share_audio` ni la oferta de quien ya
/// comparte. Fuera de Android e iOS no crea el repositorio.
@Riverpod(keepAlive: true)
class SharedAudio extends _$SharedAudio {
  @override
  SharedAudioState build() {
    final available = ref.watch(shareAudioAvailableProvider);
    if (!available) return const SharedAudioState();
    final repository = ref.watch(shareAudioRepositoryProvider);
    final subscriptions = <StreamSubscription<Object?>>[
      repository.watchShare().listen(
        (share) => _update((s) => s.copyWith(share: share)),
      ),
      repository.watchLevel().listen(
        (level) => _update((s) => s.copyWith(level: level)),
      ),
      repository.watchListeners().listen(
        (count) => _update((s) => s.copyWith(listeners: count)),
      ),
    ];
    ref.onDispose(() {
      for (final subscription in subscriptions) {
        unawaited(subscription.cancel());
      }
    });
    unawaited(_askSupported());
    return const SharedAudioState();
  }

  void _update(SharedAudioState Function(SharedAudioState) change) {
    if (ref.mounted) state = change(state);
  }

  Future<void> _askSupported() async {
    var supported = false;
    try {
      supported = await ref.read(shareAudioRepositoryProvider).isSupported();
    } on Object catch (e) {
      AppLogger.d('Share audio support: $e');
    }
    _update((s) => s.copyWith(supported: supported));
  }

  /// Pide el permiso y empieza a compartir.
  Future<ShareAudioOutcome> start() async {
    _update((s) => s.copyWith(starting: true));
    final result = await ref.read(shareAudioRepositoryProvider).start();
    _update((s) => s.copyWith(starting: false));
    final failure = result.failureOrNull;
    if (failure == null) return ShareAudioOutcome.started;
    return failure.maybeWhen(
      permissionDenied: (_) => ShareAudioOutcome.cancelled,
      audio: (String? message) =>
          message == 'busy' ? ShareAudioOutcome.busy : ShareAudioOutcome.failed,
      orElse: () => ShareAudioOutcome.failed,
    );
  }

  /// Deja de compartir.
  Future<void> stop() => ref.read(shareAudioRepositoryProvider).stop();

  /// Fija el volumen del audio ajeno en este teléfono; si estaba silenciado,
  /// lo activa.
  Future<void> setVolume(double volume) async {
    final repository = ref.read(shareAudioRepositoryProvider);
    final value = volume.clamp(0.0, 1.0);
    final wasMuted = state.muted;
    _update((s) => s.copyWith(volume: value, muted: false));
    if (wasMuted) await repository.setMuted(muted: false);
    await repository.setVolume(value);
  }

  /// Silencia o activa el audio ajeno en este teléfono.
  Future<void> toggleMuted() async {
    final muted = !state.muted;
    _update((s) => s.copyWith(muted: muted));
    await ref.read(shareAudioRepositoryProvider).setMuted(muted: muted);
  }
}
