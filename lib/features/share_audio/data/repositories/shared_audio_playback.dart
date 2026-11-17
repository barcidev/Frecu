import 'dart:async';

import 'package:frecu/core/logging/app_logger.dart';
import 'package:frecu/features/room/domain/entities/talk_mode.dart';
import 'package:frecu/features/room/domain/repositories/voice_repository.dart';
import 'package:frecu/features/share_audio/data/datasources/share_audio_capture_datasource.dart';
import 'package:frecu/features/share_audio/data/datasources/shared_audio_receiver_datasource.dart';
import 'package:frecu/features/share_audio/domain/entities/shared_audio_tone.dart';
import 'package:frecu/features/share_audio/domain/usecases/shared_audio_tone.dart';
import 'package:frecu/features/share_audio/domain/usecases/shared_audio_volume.dart';

/// Cada cuánto se sube el volumen durante la entrada suave.
const Duration sharedAudioFadeStep = Duration(milliseconds: 50);

/// Llama a lo nativo sin que un fallo corte el flujo: solo deja un aviso en
/// el registro.
Future<void> quietly(Future<void> Function() call) async {
  try {
    await call();
  } on Object catch (e, st) {
    AppLogger.w('Share audio channel call failed', e, st);
  }
}

/// Dónde suena el audio compartido en este teléfono.
enum PlaybackTarget {
  /// El enlace de recepción: el audio de otra persona.
  receiver,

  /// La escucha propia (monitor) de quien comparte: su captura.
  monitor,
}

/// Volumen y curva del audio compartido que suena en este teléfono, en una
/// sola salida a la vez ([PlaybackTarget]).
///
/// Entrada suave desde que empieza a sonar ([play]), bajada al
/// [sharedAudioDuck] mientras alguien habla (otra persona o la voz propia) y
/// la curva tipo Bose, que solo se reenvía cuando cambia su volumen. El audio
/// ajeno usa el volumen y el silencio elegidos; el propio,
/// [sharedAudioMonitorVolume] y sin silencio.
class SharedAudioPlayback {
  /// Crea la salida y escucha quién habla desde ya. `fadeOver` y `fadeStep`
  /// fijan la entrada suave.
  SharedAudioPlayback({
    required this._capture,
    required this._receiver,
    required VoiceRepository voice,
    required this._clock,
    this._fadeOver = sharedAudioFadeIn,
    this._fadeStep = sharedAudioFadeStep,
  }) {
    _subscriptions.addAll([
      voice.watchSpeakingPeers().listen((peers) {
        _speakingPeers = peers;
        _applyVolume();
      }),
      voice.watchIsTalking().listen((talking) {
        _talking = talking;
        _applyVolume();
      }),
      voice.watchTalkMode().listen((mode) {
        _talkMode = mode;
        _applyVolume();
      }),
      voice.watchVoiceDetected().listen((detected) {
        _voiceDetected = detected;
        _applyVolume();
      }),
    ]);
  }

  final ShareAudioCaptureDataSource _capture;
  final SharedAudioReceiverDataSource _receiver;
  final DateTime Function() _clock;
  final Duration _fadeOver;
  final Duration _fadeStep;
  final List<StreamSubscription<Object?>> _subscriptions = [];

  double _volume = 1;
  bool _muted = false;
  Set<String> _speakingPeers = const {};
  bool _talking = false;
  TalkMode _talkMode = TalkMode.pushToTalk;
  bool _voiceDetected = false;

  PlaybackTarget? _target;
  DateTime? _fadeStart;
  Timer? _fadeTimer;
  double? _applied;

  /// Volumen elegido con el que se envió la última curva a la salida actual.
  double? _toneVolume;

  /// Dónde suena ahora, o nulo.
  PlaybackTarget? get target => _target;

  /// Empieza a sonar en [target]: entrada suave desde 0 y su curva.
  void play(PlaybackTarget target) {
    _target = target;
    _toneVolume = null;
    _startFade();
    _applyTone();
  }

  /// Si suena en [target], deja de sonar: olvida la entrada suave y la curva
  /// enviada.
  void release(PlaybackTarget target) {
    if (_target != target) return;
    _target = null;
    _fadeTimer?.cancel();
    _fadeTimer = null;
    _fadeStart = null;
    _applied = null;
    _toneVolume = null;
  }

  /// Fija el volumen elegido (0..1) y, si cambió, reenvía la curva.
  void setVolume(double volume) {
    _volume = volume.clamp(0.0, 1.0);
    _applyVolume();
    _applyTone();
  }

  /// Silencia o activa el audio compartido.
  void setMuted({required bool muted}) {
    _muted = muted;
    _applyVolume();
  }

  bool get _someoneSpeaking =>
      _speakingPeers.isNotEmpty ||
      (_talking && _talkMode == TalkMode.pushToTalk) ||
      _voiceDetected;

  void _startFade() {
    _fadeStart = _clock();
    _applied = null;
    _applyVolume();
    _fadeTimer?.cancel();
    _fadeTimer = _fadeOver > Duration.zero
        ? Timer.periodic(_fadeStep, (_) => _applyVolume())
        : null;
  }

  /// Fija el volumen de la salida mientras suena.
  void _applyVolume() {
    final target = _target;
    final start = _fadeStart;
    if (target == null || start == null) return;
    final fade = fadeIn(_clock().difference(start), over: _fadeOver);
    if (fade >= 1) {
      _fadeTimer?.cancel();
      _fadeTimer = null;
    }
    final own = target == PlaybackTarget.monitor;
    final level =
        sharedAudioVolume(
          own ? sharedAudioMonitorVolume : _volume,
          muted: !own && _muted,
          someoneSpeaking: _someoneSpeaking,
        ) *
        fade;
    if (level == _applied) return;
    _applied = level;
    unawaited(
      quietly(
        () =>
            own ? _capture.setMonitorVolume(level) : _receiver.setVolume(level),
      ),
    );
  }

  /// Envía las curvas del altavoz y de audífonos para el volumen elegido
  /// mientras suena; solo cuando cambia ese volumen, no con el silencio, la
  /// bajada al hablar ni la entrada suave.
  void _applyTone() {
    final target = _target;
    if (target == null || _fadeStart == null) return;
    final own = target == PlaybackTarget.monitor;
    final v = own ? sharedAudioMonitorVolume : _volume;
    if (v == _toneVolume) return;
    _toneVolume = v;
    final builtIn = sharedAudioTone(v, output: SharedAudioOutput.builtIn);
    final headphones = sharedAudioTone(v, output: SharedAudioOutput.headphones);
    unawaited(
      quietly(
        () => own
            ? _capture.setMonitorTone(builtIn: builtIn, headphones: headphones)
            : _receiver.setTone(builtIn: builtIn, headphones: headphones),
      ),
    );
  }

  /// Deja de escuchar quién habla y de subir el volumen.
  Future<void> dispose() async {
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    _fadeTimer?.cancel();
  }
}
