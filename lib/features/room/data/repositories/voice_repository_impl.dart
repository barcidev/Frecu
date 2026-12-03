import 'dart:async';
import 'dart:io';

import 'package:audio_session/audio_session.dart';
import 'package:frecu/core/error/failure.dart';
import 'package:frecu/core/logging/app_logger.dart';
import 'package:frecu/core/result/result.dart';
import 'package:frecu/features/room/data/datasources/audio_session_datasource.dart';
import 'package:frecu/features/room/data/datasources/peer_connection_datasource.dart';
import 'package:frecu/features/room/data/datasources/signaling_client_datasource.dart';
import 'package:frecu/features/room/data/models/signaling_message.dart';
import 'package:frecu/features/room/data/repositories/current_then.dart';
import 'package:frecu/features/room/data/repositories/link_quality_monitor.dart';
import 'package:frecu/features/room/data/repositories/other_audio_ducker.dart';
import 'package:frecu/features/room/data/repositories/voice_activity_detector.dart';
import 'package:frecu/features/room/data/repositories/voice_handover.dart';
import 'package:frecu/features/room/data/repositories/voice_level_sampler.dart';
import 'package:frecu/features/room/domain/entities/audio_route.dart';
import 'package:frecu/features/room/domain/entities/ice_server.dart';
import 'package:frecu/features/room/domain/entities/link_quality.dart';
import 'package:frecu/features/room/domain/entities/participant.dart';
import 'package:frecu/features/room/domain/entities/talk_mode.dart';
import 'package:frecu/features/room/domain/repositories/room_diagnostics.dart';
import 'package:frecu/features/room/domain/repositories/voice_repository.dart';
import 'package:permission_handler/permission_handler.dart';

/// Implementación concreta de [VoiceRepository].
///
/// La voz se une a la malla con [joinMesh] (lo llama quien crea o se une a
/// la frecu, y también el `welcome` que llegue mientras este repositorio
/// existe, p. ej. al reconectar) y sale con [leaveMesh]. Sin anfitrión
/// (señalización caída) deja de transmitir y, al volver, retoma el
/// micrófono abierto si estaba abierto; en una frecu con traspaso, en
/// cambio, la voz entre los demás sigue y solo se cierra el enlace con el
/// anfitrión que se fue ([VoiceHandover]).
class VoiceRepositoryImpl
    implements VoiceRepository, LinkDiagnostics, AudioDeviceDiagnostics {
  /// Constructor con inyección de datasources y requester de permisos;
  /// [isAndroid] y `duckRelease` (espera antes de devolver el volumen a las
  /// demás apps) se inyectan en pruebas.
  VoiceRepositoryImpl({
    required AudioSessionDataSource audioSessionDataSource,
    required PeerConnectionDataSource peerConnectionDataSource,
    required SignalingClientDataSource signalingClientDataSource,
    Future<bool> Function()? permissionRequester,
    Future<bool> Function()? settingsOpener,
    bool? isAndroid,
    this._duckRelease = otherAudioReleaseDelay,
  }) : _audioSession = audioSessionDataSource,
       _peerConnection = peerConnectionDataSource,
       _signalingClient = signalingClientDataSource,
       _permissionRequester =
           permissionRequester ?? _defaultPermissionRequester,
       _settingsOpener = settingsOpener ?? openAppSettings,
       _isAndroid = isAndroid ?? Platform.isAndroid {
    _signalingSubscription = _signalingClient.messages.listen(
      _handleSignalingMessage,
      onError: _logStreamError,
    );
    _connectionSubscription = _signalingClient.connectionState.listen(
      _handleConnectionChange,
      onError: _logStreamError,
    );
    _devicesSubscription = _audioSession.devicesStream.listen(
      _handleAudioDevicesChanged,
      onError: _logStreamError,
    );
    // En Android, audioswitch elige salida por su cuenta (un Bluetooth antes
    // que el altavoz) y descarta la que se pide antes de ver los
    // dispositivos: cada vez que cambia, vuelve la ruta elegida.
    if (_isAndroid) {
      _webRtcDevicesSubscription = _audioSession.webRtcDeviceChanges.listen(
        (_) => _reapplyRouteSoon(),
        onError: _logStreamError,
      );
    }
  }

  final AudioSessionDataSource _audioSession;
  final PeerConnectionDataSource _peerConnection;

  @override
  Future<LinkDiagnosticsSnapshot> get linkDiagnostics =>
      _peerConnection.readLinkDiagnostics();

  @override
  Future<Map<String, Object?>> get audioDeviceFields =>
      _audioSession.readActiveDevices();
  final SignalingClientDataSource _signalingClient;
  final Future<bool> Function() _permissionRequester;
  final Future<bool> Function() _settingsOpener;
  final bool _isAndroid;
  final Duration _duckRelease;

  /// Baja a las demás apps solo mientras habla alguien de la frecu.
  late final OtherAudioDucker _otherAudio = OtherAudioDucker(
    _audioSession.duckOthers,
    release: _duckRelease,
  );
  late final VoiceLevelSampler _levels = VoiceLevelSampler(
    _peerConnection.readVoiceLevels,
  );
  late final LinkQualityMonitor _linkQuality = LinkQualityMonitor(
    _peerConnection.readLinkStats,
  );

  /// Voz propia en micrófono abierto, por el nivel local.
  late final VoiceActivityDetector _voice = VoiceActivityDetector(
    onChanged: _handleVoiceActivity,
  );
  StreamSubscription<double>? _localLevelSubscription;

  StreamSubscription<SignalingMessage>? _signalingSubscription;
  StreamSubscription<bool>? _connectionSubscription;
  StreamSubscription<Set<AudioDevice>>? _devicesSubscription;
  StreamSubscription<void>? _webRtcDevicesSubscription;
  Timer? _reapplyRoute;
  int _routeTicket = 0;
  Future<void> _routeQueue = Future.value();

  final StreamController<bool> _isTalkingController =
      StreamController<bool>.broadcast();
  final StreamController<bool> _voiceDetectedController =
      StreamController<bool>.broadcast();
  final StreamController<Set<String>> _speakingPeersController =
      StreamController<Set<String>>.broadcast();
  final StreamController<Set<String>> _mutedPeersController =
      StreamController<Set<String>>.broadcast();
  final StreamController<TalkMode> _talkModeController =
      StreamController<TalkMode>.broadcast();
  final StreamController<AudioRoute> _audioRouteController =
      StreamController<AudioRoute>.broadcast();
  final StreamController<Set<AudioRoute>> _availableRoutesController =
      StreamController<Set<AudioRoute>>.broadcast();
  final StreamController<String?> _bluetoothNameController =
      StreamController<String?>.broadcast();

  Set<String> _speakingPeers = const {};
  Set<String> _mutedPeers = const {};
  TalkMode _talkMode = TalkMode.pushToTalk;
  AudioRoute _activeAudioRoute = AudioRoute.speaker;
  Set<AudioRoute> _availableAudioRoutes = const {
    AudioRoute.speaker,
    AudioRoute.earpiece,
  };
  String? _bluetoothName;
  bool _isTalking = false;

  /// La frecu ya decidió el micrófono y no hay pista: no se puede transmitir.
  bool _microphoneMissing = false;

  /// Último valor emitido por [watchVoiceDetected].
  bool _voiceDetected = false;

  /// Id con el que la voz está en la malla; nulo fuera de una frecu.
  String? _meshPeerId;

  /// Servidores STUN y TURN de la frecu activa; vacío en la red local.
  List<IceServer> _iceServers = const [];

  /// Permiso, sesión de audio y micrófono de la frecu, una sola vez.
  Future<Result<void>>? _audio;

  /// La voz está en una frecu (o entrando): solo entonces se toca la salida
  /// de audio del sistema.
  bool get _inRoom => _meshPeerId != null || _audio != null;

  /// Sube al salir de la frecu: lo que estaba en curso se descarta.
  int _epoch = 0;

  /// El micrófono abierto se cortó al perder al anfitrión.
  bool _resumeOpenMic = false;

  /// Se perdió el socket con el anfitrión: el próximo `welcome` con el
  /// mismo id es una vuelta y rehace los enlaces caídos.
  bool _dropped = false;

  /// Si la frecu admite traspaso y quién la lleva.
  final VoiceHandover _handover = VoiceHandover();

  bool _devicesKnown = false;
  bool _hadBluetooth = false;
  bool _hadWired = false;

  static Future<bool> _defaultPermissionRequester() async {
    final status = await Permission.microphone.request();
    return status.isGranted;
  }

  static void _logStreamError(Object error) =>
      AppLogger.w('Voice stream error: $error');

  @override
  Future<Result<void>> initializeAudio() => _audio ??= _prepareAudio();

  Future<Result<void>> _prepareAudio() async {
    final epoch = _epoch;
    var capturing = false;
    try {
      final granted = await _permissionRequester();
      if (epoch != _epoch) return const Result.failure(Failure.audio());

      await _audioSession.activate();
      // La ruta elegida (o la de los audífonos ya conectados) manda sobre la
      // que deja la sesión recién configurada.
      await setAudioRoute(_activeAudioRoute);
      if (epoch != _epoch) return const Result.failure(Failure.audio());

      // Se intenta capturar aunque el permiso diga que no: si el plugin de
      // permisos no puede preguntar, `getUserMedia` pregunta por su cuenta.
      capturing = true;
      await _peerConnection.prepareMedia(capture: true);
      if (epoch != _epoch) return const Result.failure(Failure.audio());
      _microphoneMissing = !_peerConnection.hasMicrophone;
      if (!_microphoneMissing) return const Result.success(null);
      return granted
          ? const Result.failure(Failure.audio())
          : const Result.failure(
              Failure.permissionDenied(permission: 'microphone'),
            );
    } on Object catch (e, st) {
      AppLogger.e('Failed to initialize audio', e, st);
      if (epoch == _epoch) _microphoneMissing = true;
      return const Result.failure(Failure.audio());
    } finally {
      // Sin micrófono la malla igual se arma para escuchar.
      if (!capturing && epoch == _epoch) {
        unawaited(_peerConnection.prepareMedia(capture: false));
      }
    }
  }

  @override
  Future<void> joinMesh({
    required String localPeerId,
    required List<String> peerIds,
    List<IceServer> iceServers = const [],
  }) async {
    final upgradedIce = _iceServers.isEmpty && iceServers.isNotEmpty;
    if (iceServers.isNotEmpty || _meshPeerId == null) {
      _iceServers = iceServers;
    }
    // Los enlaces nuevos (también los de quien llega después) los usan.
    _peerConnection.iceServers = _iceMaps(_iceServers);
    if (localPeerId.isEmpty) return;
    if (localPeerId == _meshPeerId) {
      if (upgradedIce) await _upgradeIceLinks(localPeerId, peerIds);
      return;
    }
    _meshPeerId = localPeerId;
    _setSpeakingPeers(const {});
    _setMutedPeers(const {});
    // Desde aquí se atienden las offers dirigidas a este id.
    _peerConnection.attach(localPeerId);

    await initializeAudio();
    if (_meshPeerId != localPeerId) return;

    await Future.wait([
      for (final peerId in peerIds)
        if (peerId != localPeerId) _peerConnection.connectToPeer(peerId),
    ]);
    if (_meshPeerId != localPeerId) return;
    await _resume();
  }

  /// Al entrar o volver a la frecu: retoma el micrófono abierto que se cortó
  /// sin anfitrión y, si no, anuncia el estado propio (en PTT, solo si
  /// transmite).
  Future<void> _resume() async {
    final resume = _resumeOpenMic;
    _resumeOpenMic = false;
    if (_talkMode == TalkMode.openMic && resume) {
      await startTalking();
    } else if (_talkMode == TalkMode.openMic || _isTalking) {
      _announce();
    }
  }

  @override
  void useIceServers(List<IceServer> iceServers) {
    if (_meshPeerId == null || iceServers.isEmpty) return;
    // Sin `setConfiguration`: solo los enlaces que se creen desde ahora.
    _iceServers = iceServers;
    _peerConnection.iceServers = _iceMaps(iceServers);
  }

  /// [servers] como los pide `RTCPeerConnection`.
  static List<Map<String, dynamic>> _iceMaps(List<IceServer> servers) => [
    for (final server in servers)
      {
        'urls': server.urls,
        if (server.username != null) 'username': server.username,
        if (server.credential != null) 'credential': server.credential,
      },
  ];

  @override
  Future<void> leaveMesh() async {
    _epoch++;
    // Ni la reaplicación pendiente ni lo que espera en la cola vuelven a fijar
    // la ruta después de soltar la sesión.
    _reapplyRoute?.cancel();
    _routeTicket++;
    _meshPeerId = null;
    _iceServers = const [];
    _peerConnection.iceServers = const [];
    _audio = null;
    _resumeOpenMic = false;
    _dropped = false;
    _microphoneMissing = false;
    _handover.reset();
    if (_isTalking) {
      _isTalking = false;
      _emit(_isTalkingController, false);
    }
    _syncVoiceActivity();
    _setSpeakingPeers(const {});
    _setMutedPeers(const {});
    await _otherAudio.release();
    await _peerConnection.reset();
    // Si ya empezó otra frecu, su sesión de audio no se toca.
    if (_meshPeerId == null && _audio == null) {
      await _audioSession.deactivate();
    }
  }

  /// Habla propia que ve la frecu: en PTT mientras se transmite; en
  /// micrófono abierto, mientras se oye la voz.
  bool get _speaking =>
      _isTalking && (_talkMode == TalkMode.pushToTalk || _voice.isActive);

  /// Avisa a la frecu del estado propio (al entrar alguien, o al volver).
  void _announce() {
    _peerConnection.announceTalkState(
      speaking: _speaking,
      muted: _talkMode == TalkMode.openMic && !_isTalking,
    );
  }

  /// Escucha el nivel propio solo en micrófono abierto con el micrófono
  /// abierto; si no, la voz vuelve al silencio.
  void _syncVoiceActivity() {
    if (_isTalking && _talkMode == TalkMode.openMic) {
      _localLevelSubscription ??= _levels.watchLocal().listen(
        _voice.add,
        onError: _logStreamError,
      );
    } else {
      unawaited(_localLevelSubscription?.cancel());
      _localLevelSubscription = null;
      _voice.reset();
    }
    _emitVoiceDetected();
  }

  void _emitVoiceDetected() {
    final detected =
        _isTalking && _talkMode == TalkMode.openMic && _voice.isActive;
    if (detected == _voiceDetected) return;
    _voiceDetected = detected;
    _emit(_voiceDetectedController, detected);
  }

  /// En micrófono abierto, la voz que empieza o termina se anuncia.
  void _handleVoiceActivity(bool active) {
    _emitVoiceDetected();
    if (_meshPeerId != null && _isTalking && _talkMode == TalkMode.openMic) {
      _peerConnection.announceTalkState(speaking: active);
    }
  }

  @override
  Future<Result<void>> startTalking() async {
    // Sin pista, abrir el micrófono no haría nada: nadie oiría la voz.
    if (_microphoneMissing) {
      return const Result.failure(Failure.audio());
    }
    try {
      if (_talkMode == TalkMode.openMic) {
        // Abierto no es hablar: se anuncia la voz cuando se oiga.
        _peerConnection.setMicrophoneEnabled(enabled: true, announce: false);
        _isTalking = true;
        _announce();
      } else {
        _peerConnection.setMicrophoneEnabled(enabled: true);
        _isTalking = true;
      }
      _emit(_isTalkingController, true);
      _syncVoiceActivity();
      return const Result.success(null);
    } on Object catch (e, st) {
      AppLogger.e('Error starting voice transmission', e, st);
      _isTalking = false;
      return Result.failure(Failure.audio(message: e.toString()));
    }
  }

  @override
  Future<Result<void>> stopTalking() async {
    try {
      _isTalking = false;
      _peerConnection.setMicrophoneEnabled(
        enabled: false,
        muted: _talkMode == TalkMode.openMic,
      );
      _emit(_isTalkingController, false);
      _syncVoiceActivity();
      return const Result.success(null);
    } on Object catch (e, st) {
      AppLogger.e('Error stopping voice transmission', e, st);
      return Result.failure(Failure.audio(message: e.toString()));
    }
  }

  @override
  Future<Result<void>> setTalkMode(TalkMode mode) async {
    try {
      if (mode == _talkMode) return const Result.success(null);
      _talkMode = mode;
      _emit(_talkModeController, mode);
      switch (mode) {
        case TalkMode.pushToTalk:
          if (_isTalking) {
            await stopTalking();
          } else {
            // Ya no está silenciado: está en PTT.
            _announce();
          }
        case TalkMode.openMic:
          // Abierto empieza en silencio hasta que se abre el micrófono, y
          // abierto, sin hablar hasta que se oye la voz.
          _syncVoiceActivity();
          _announce();
      }
      return const Result.success(null);
    } on Object catch (e, st) {
      AppLogger.e('Error changing talk mode', e, st);
      return Result.failure(Failure.audio(message: e.toString()));
    }
  }

  /// Sin frecu solo se recuerda la ruta: la aplica `_prepareAudio` al entrar.
  @override
  Future<Result<void>> setAudioRoute(AudioRoute route) {
    _reapplyRoute?.cancel();
    _activeAudioRoute = route;
    _emit(_audioRouteController, route);
    return _enqueueAudioRoute(route);
  }

  Future<Result<void>> _enqueueAudioRoute(AudioRoute route) {
    if (!_inRoom) return Future.value(const Result.success(null));
    final ticket = ++_routeTicket;
    final completer = Completer<Result<void>>();
    _routeQueue = _routeQueue.whenComplete(() async {
      if (ticket != _routeTicket) {
        completer.complete(const Result.success(null));
        return;
      }
      try {
        switch (route) {
          case AudioRoute.speaker:
            await _audioSession.setSpeakerphoneOn(true);
          case AudioRoute.earpiece:
            await _audioSession.setSpeakerphoneOn(false);
          case AudioRoute.bluetooth:
            await _audioSession.setSpeakerphoneOnButPreferBluetooth();
        }
        completer.complete(const Result.success(null));
      } on Object catch (e, st) {
        AppLogger.e('Error changing audio route', e, st);
        completer.complete(
          Result.failure(Failure.audio(message: e.toString())),
        );
      }
    });
    return completer.future;
  }

  /// Vuelve a aplicar la ruta elegida cuando audioswitch se calma; elegir la
  /// misma salida no genera otro cambio, así que no se repite.
  void _reapplyRouteSoon() {
    _reapplyRoute?.cancel();
    if (!_inRoom) return;
    _reapplyRoute = Timer(const Duration(milliseconds: 250), () {
      unawaited(_enqueueAudioRoute(_activeAudioRoute));
    });
  }

  @override
  Future<Result<void>> setSpeakerOn(bool enabled) {
    return setAudioRoute(enabled ? AudioRoute.speaker : AudioRoute.earpiece);
  }

  @override
  Stream<bool> watchIsTalking() =>
      currentThen(() => _isTalking, _isTalkingController.stream);

  @override
  Stream<bool> watchVoiceDetected() =>
      currentThen(() => _voiceDetected, _voiceDetectedController.stream);

  @override
  Stream<Set<String>> watchSpeakingPeers() =>
      currentThen(() => _speakingPeers, _speakingPeersController.stream);

  @override
  Stream<Set<String>> watchMutedPeers() =>
      currentThen(() => _mutedPeers, _mutedPeersController.stream);

  @override
  void setInBackground(bool inBackground) {
    _levels.setInBackground(inBackground);
    _linkQuality.setInBackground(inBackground);
    _voice.hold = inBackground ? backgroundVoiceHold : openMicVoiceHold;
  }

  @override
  Stream<double> watchLocalLevel() => _levels.watchLocal();

  @override
  Stream<Map<String, double>> watchPeerLevels() => _levels.watchPeers();

  @override
  Stream<Map<String, PeerConnectionState>> watchPeerLinks() =>
      currentThen(() => _peerConnection.links, _peerConnection.linkChanges);

  @override
  Stream<Map<String, LinkQuality>> watchPeerQuality() => _linkQuality.watch();

  @override
  Stream<TalkMode> watchTalkMode() =>
      currentThen(() => _talkMode, _talkModeController.stream);

  @override
  Stream<AudioRoute> watchAudioRoute() =>
      currentThen(() => _activeAudioRoute, _audioRouteController.stream);

  @override
  Stream<Set<AudioRoute>> watchAvailableAudioRoutes() => currentThen(
    () => _availableAudioRoutes,
    _availableRoutesController.stream,
  );

  @override
  Stream<String?> watchBluetoothName() =>
      currentThen(() => _bluetoothName, _bluetoothNameController.stream);

  static bool _isBluetooth(AudioDeviceType type) =>
      type == AudioDeviceType.bluetoothSco ||
      type == AudioDeviceType.bluetoothA2dp ||
      type == AudioDeviceType.bluetoothLe;

  /// Bluetooth que reproduce medios (A2DP o LE Audio): audífonos,
  /// intercomunicadores, el carro.
  static bool _playsMedia(AudioDeviceType type) =>
      type == AudioDeviceType.bluetoothA2dp ||
      type == AudioDeviceType.bluetoothLe;

  /// Bluetooth al que la salida puede ir sola. En Android, un dispositivo
  /// solo de llamadas (sin A2DP ni LE Audio, como un reloj) se puede elegir
  /// pero no se lleva la voz; en iOS los audífonos se ven como HFP, así que
  /// cuenta cualquiera.
  bool _takesOutput(AudioDevice device, Iterable<AudioDevice> bluetooth) =>
      !_isAndroid ||
      bluetooth.any((d) => d.name == device.name && _playsMedia(d.type));

  static bool _isWired(AudioDeviceType type) =>
      type == AudioDeviceType.wiredHeadset ||
      type == AudioDeviceType.wiredHeadphones ||
      type == AudioDeviceType.usbAudio;

  /// Al conectar audífonos (Bluetooth o de cable) la salida cambia a ellos;
  /// al desconectar los que se usaban, vuelve al altavoz. Un Bluetooth solo
  /// de llamadas en Android (un reloj) queda para elegirlo a mano.
  void _handleAudioDevicesChanged(Set<AudioDevice> devices) {
    final bluetooth = devices.where((d) => _isBluetooth(d.type)).toList()
      ..sort((a, b) => (b.isOutput ? 1 : 0) - (a.isOutput ? 1 : 0));
    final listening = bluetooth
        .where((d) => _takesOutput(d, bluetooth))
        .toList();
    final hasBluetooth = bluetooth.isNotEmpty;
    final takesOutput = listening.isNotEmpty;
    final hasWired = devices.any((d) => _isWired(d.type));

    final named = takesOutput ? listening : bluetooth;
    final name = hasBluetooth ? named.first.name.trim() : '';
    final bluetoothName = name.isEmpty ? null : name;
    if (bluetoothName != _bluetoothName) {
      _bluetoothName = bluetoothName;
      _emit(_bluetoothNameController, bluetoothName);
    }

    _availableAudioRoutes = {
      AudioRoute.speaker,
      AudioRoute.earpiece,
      if (hasBluetooth) AudioRoute.bluetooth,
    };
    _emit(_availableRoutesController, _availableAudioRoutes);

    final first = !_devicesKnown;
    final bluetoothArrived = takesOutput && (first || !_hadBluetooth);
    final wiredArrived = hasWired && (first || !_hadWired);
    final wiredLeft = !hasWired && _hadWired;
    _devicesKnown = true;
    _hadBluetooth = takesOutput;
    _hadWired = hasWired;

    final AudioRoute? next;
    if (bluetoothArrived) {
      next = AudioRoute.bluetooth;
    } else if (wiredArrived && !takesOutput) {
      next = AudioRoute.earpiece;
    } else if (!hasBluetooth && _activeAudioRoute == AudioRoute.bluetooth) {
      // Se fue el Bluetooth (o ya no estaba): nunca queda una ruta muda.
      next = hasWired ? AudioRoute.earpiece : AudioRoute.speaker;
    } else if (wiredLeft && _activeAudioRoute == AudioRoute.earpiece) {
      next = AudioRoute.speaker;
    } else {
      next = null;
    }
    if (next != null && next != _activeAudioRoute) {
      unawaited(setAudioRoute(next));
    }
  }

  void _handleConnectionChange(bool connected) {
    if (connected || _meshPeerId == null) return;
    _dropped = true;
    if (_handover.keepsVoice) {
      // Con traspaso la malla entre invitados no depende del anfitrión: la
      // voz sigue y solo él deja de verse hablando.
      final host = _handover.hostId;
      if (host != null) _setSpeakingPeers({..._speakingPeers}..remove(host));
      return;
    }
    // Sin anfitrión no se transmite; al volver se retoma según el modo.
    _resumeOpenMic =
        _resumeOpenMic || (_talkMode == TalkMode.openMic && _isTalking);
    if (_isTalking) {
      _isTalking = false;
      _peerConnection.setMicrophoneEnabled(enabled: false, announce: false);
      _emit(_isTalkingController, false);
    }
    _syncVoiceActivity();
    _setSpeakingPeers(const {});
  }

  void _handleSignalingMessage(SignalingMessage msg) => switch (msg) {
    SignalingWelcomeMessage(:final peerId, :final participants) =>
      _handleWelcome(peerId, participants),
    SignalingTalkStateMessage(:final peerId, :final isSpeaking, :final muted) =>
      _handleTalkState(peerId, isSpeaking, muted: muted ?? false),
    SignalingPeerJoinedMessage() => _greetNewcomer(),
    SignalingPeerLeftMessage(:final peerId) => _forgetPeer(peerId),
    SignalingRoomStateMessage(:final state) => _dropHost(
      _handover.onRoomState(state, localId: _meshPeerId),
    ),
    SignalingRoomClosedMessage() => unawaited(leaveMesh()),
    // El resto de la señalización no toca la voz. Cada mensaje va nombrado
    // para que el compilador avise si llega uno nuevo.
    SignalingJoinMessage() => null,
    SignalingRejectedMessage() => null,
    SignalingOfferMessage() => null,
    SignalingAnswerMessage() => null,
    SignalingIceMessage() => null,
    SignalingQuickMessage() => null,
    SignalingPositionMessage() => null,
    SignalingPingMessage() => null,
    SignalingPongMessage() => null,
    SignalingHostHandoverMessage() => null,
    SignalingHostProbeMessage() => null,
    SignalingHostChangedMessage() => null,
    SignalingLeaveMessage() => null,
    SignalingShareAudioMessage() => null,
    SignalingShareOfferMessage() => null,
    SignalingShareAnswerMessage() => null,
    SignalingShareIceMessage() => null,
  };

  /// Quien llega no sabe si alguien ya habla o está silenciado.
  void _greetNewcomer() {
    if (_meshPeerId != null && (_isTalking || _talkMode == TalkMode.openMic)) {
      _announce();
    }
  }

  /// Quien se fue deja de hablar y de estar silenciado.
  void _forgetPeer(String peerId) {
    _setSpeakingPeers({..._speakingPeers}..remove(peerId));
    _setMutedPeers({..._mutedPeers}..remove(peerId));
  }

  /// `welcome` al entrar o volver a la frecu como [peerId].
  void _handleWelcome(String peerId, List<Participant> participants) {
    final previous = _meshPeerId;
    _dropHost(_handover.onWelcome(participants, localId: previous));
    // De vuelta a su mismo lugar (traspaso o lugar guardado): la malla
    // sigue y solo se rehacen los enlaces caídos.
    if (peerId == previous) {
      if (_dropped) _relink(peerId, participants);
      _dropped = false;
      unawaited(_resume());
      return;
    }
    _dropped = false;
    // Al abrir o unirse a la frecu, la primera entrada la hace `joinMesh`
    // (después de pedir STUN y TURN si es por internet).
    if (previous == null && _audio == null) return;
    // Al reconectar, el id viejo propio puede seguir en la lista un rato:
    // no se le ofrece.
    unawaited(
      joinMesh(
        localPeerId: peerId,
        peerIds: [
          for (final participant in participants)
            if (participant.id != peerId && participant.id != previous)
              participant.id,
        ],
        iceServers: _iceServers,
      ),
    );
  }

  /// Si la malla de [localPeerId] ya se había abierto sin servidores ICE y
  /// llegan después, rehace sus enlaces con los `iceServers` nuevos.
  Future<void> _upgradeIceLinks(
    String localPeerId,
    List<String> peerIds,
  ) async {
    final targets = {..._peerConnection.peerConnections.keys, ...peerIds}
      ..remove(localPeerId);
    for (final peerId in targets) {
      _peerConnection.closePeer(peerId);
    }
    await Future.wait([
      for (final peerId in targets) _peerConnection.connectToPeer(peerId),
    ]);
  }

  /// Al volver como [peerId] a su mismo lugar, vuelve a ofrecer a quien de
  /// [participants] no tiene enlace o lo tiene caído (reconectando o
  /// desconectado); los enlaces vivos siguen sin renegociar.
  void _relink(String peerId, List<Participant> participants) {
    final links = _peerConnection.links;
    for (final participant in participants) {
      final id = participant.id;
      if (id == peerId) continue;
      final link = links[id];
      if (link == PeerConnectionState.connected ||
          link == PeerConnectionState.connecting) {
        continue;
      }
      _peerConnection.closePeer(id);
      unawaited(_peerConnection.connectToPeer(id));
    }
  }

  /// Cambió quien lleva la frecu: se cierra solo el enlace con [host], el
  /// anfitrión que se fue; los demás siguen sin renegociar.
  void _dropHost(String? host) {
    if (host == null) return;
    _peerConnection.closePeer(host);
    _setSpeakingPeers({..._speakingPeers}..remove(host));
    _setMutedPeers({..._mutedPeers}..remove(host));
  }

  void _handleTalkState(String peerId, bool isSpeaking, {required bool muted}) {
    if (peerId == _meshPeerId) return;
    final speaking = {..._speakingPeers};
    if (isSpeaking) {
      speaking.add(peerId);
    } else {
      speaking.remove(peerId);
    }
    _setSpeakingPeers(speaking);
    final mutedPeers = {..._mutedPeers};
    if (muted) {
      mutedPeers.add(peerId);
    } else {
      mutedPeers.remove(peerId);
    }
    _setMutedPeers(mutedPeers);
  }

  void _setSpeakingPeers(Set<String> peers) {
    if (_sameSet(peers, _speakingPeers)) return;
    _speakingPeers = Set.unmodifiable(peers);
    _emit(_speakingPeersController, _speakingPeers);
    _otherAudio.update(_speakingPeers.isNotEmpty);
  }

  void _setMutedPeers(Set<String> peers) {
    if (_sameSet(peers, _mutedPeers)) return;
    _mutedPeers = Set.unmodifiable(peers);
    _emit(_mutedPeersController, _mutedPeers);
  }

  static bool _sameSet(Set<String> a, Set<String> b) =>
      a.length == b.length && a.containsAll(b);

  static void _emit<T>(StreamController<T> controller, T value) {
    if (!controller.isClosed) controller.add(value);
  }

  @override
  Future<bool> openMicrophoneSettings() async {
    try {
      return await _settingsOpener();
    } on Object catch (e, st) {
      AppLogger.w('Could not open the app settings', e, st);
      return false;
    }
  }

  @override
  Future<void> dispose() async {
    await _signalingSubscription?.cancel();
    _signalingSubscription = null;
    await _connectionSubscription?.cancel();
    _connectionSubscription = null;
    await _devicesSubscription?.cancel();
    _devicesSubscription = null;
    _reapplyRoute?.cancel();
    await _webRtcDevicesSubscription?.cancel();
    _webRtcDevicesSubscription = null;
    _voice.reset();
    unawaited(_localLevelSubscription?.cancel());
    _localLevelSubscription = null;
    await _levels.dispose();
    await _otherAudio.release();
    await _linkQuality.dispose();
    await _peerConnection.dispose();
    await _audioSession.deactivate();
    await _isTalkingController.close();
    await _voiceDetectedController.close();
    await _speakingPeersController.close();
    await _mutedPeersController.close();
    await _talkModeController.close();
    await _audioRouteController.close();
    await _availableRoutesController.close();
    await _bluetoothNameController.close();
  }
}
