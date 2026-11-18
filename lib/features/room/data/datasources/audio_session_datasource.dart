import 'dart:async';
import 'dart:io';

import 'package:audio_session/audio_session.dart';
import 'package:flutter/services.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:frecu/core/logging/app_logger.dart';

/// Datasource para la configuración y control de la sesión de audio nativa.
class AudioSessionDataSource {
  /// Constructor con inyección opcional de sesión, setters de speaker, del
  /// dispositivo de comunicación de Android, cambios del gestor de audio de
  /// WebRTC, configuración de audio de WebRTC, puerto de salida de iOS,
  /// lectura de los dispositivos activos y plataforma.
  AudioSessionDataSource({
    this._session,
    this._speakerphoneSetter,
    this._speakerphoneWithBluetoothSetter,
    Future<bool> Function(String route, String? name)? communicationRouteSetter,
    this._webRtcDeviceChanges,
    Future<void> Function(AndroidAudioConfiguration config)?
    androidWebRtcConfigurer,
    Future<void> Function(AppleAudioConfiguration config)?
    appleWebRtcConfigurer,
    Future<void> Function(AVAudioSessionPortOverride port)? iosPortOverrider,
    Future<Object?> Function()? activeDevicesReader,
    bool? isAndroid,
    bool? isIos,
  }) : _communicationRouteSetter =
           communicationRouteSetter ?? _setCommunicationRoute,
       _androidWebRtcConfigurer =
           androidWebRtcConfigurer ?? Helper.setAndroidAudioConfiguration,
       _appleWebRtcConfigurer =
           appleWebRtcConfigurer ?? Helper.setAppleAudioConfiguration,
       _iosPortOverrider = iosPortOverrider ?? _overrideIosPort,
       _activeDevicesReader = activeDevicesReader ?? _readNativeDevices,
       _isAndroid = isAndroid ?? Platform.isAndroid,
       _isIos = isIos ?? Platform.isIOS;

  AudioSession? _session;
  final Future<void> Function(bool enabled)? _speakerphoneSetter;
  final Future<void> Function()? _speakerphoneWithBluetoothSetter;
  final Future<void> Function(AndroidAudioConfiguration config)
  _androidWebRtcConfigurer;
  final Future<void> Function(AppleAudioConfiguration config)
  _appleWebRtcConfigurer;
  final Future<void> Function(AVAudioSessionPortOverride port)
  _iosPortOverrider;
  final Future<bool> Function(String route, String? name)
  _communicationRouteSetter;
  final Stream<void>? _webRtcDeviceChanges;
  final Future<Object?> Function() _activeDevicesReader;
  final bool _isAndroid;
  final bool _isIos;

  /// Relecturas de la lista de dispositivos pedidas al activar la sesión.
  final StreamController<void> _refreshes = StreamController<void>.broadcast();

  static StreamController<void>? _deviceChanges;

  static const MethodChannel _routeChannel = MethodChannel('frecu/audio_route');

  /// Fija el dispositivo de comunicación de Android 12+ (`speaker`,
  /// `earpiece` o `bluetooth`) o lo suelta (`none`); `false` si no aplica.
  static Future<bool> _setCommunicationRoute(
    String route,
    String? name,
  ) async =>
      await _routeChannel.invokeMethod<bool>('setRoute', {
        'route': route,
        'name': name,
      }) ??
      false;

  static Future<Object?> _readNativeDevices() =>
      _routeChannel.invokeMethod<Object?>('devices');

  /// Micrófono (`micDev`) y salida (`outDev`) que se usan de verdad, para el
  /// registro de diagnóstico, de `devices` de `frecu/audio_route` (`tipo` o
  /// `tipo:nombre`; ver docs/audio.md). Sin los que no se saben; vacío si
  /// el canal falla o no existe.
  Future<Map<String, String>> readActiveDevices() async {
    try {
      final devices = await _activeDevicesReader();
      if (devices is! Map) return const {};
      return {
        for (final (key, field) in const [('in', 'micDev'), ('out', 'outDev')])
          if (devices[key] case final String value when value.isNotEmpty)
            field: value,
      };
    } on Object {
      return const {};
    }
  }

  /// Cada vez que el gestor de audio de WebRTC ve otros dispositivos o elige
  /// otra salida (en Android, audioswitch, que puede elegir por su cuenta
  /// cualquier Bluetooth).
  Stream<void> get webRtcDeviceChanges =>
      _webRtcDeviceChanges ?? _nativeDeviceChanges();

  static Stream<void> _nativeDeviceChanges() {
    final changes = _deviceChanges ??= StreamController<void>.broadcast(
      onListen: () =>
          navigator.mediaDevices.ondevicechange = (_) =>
              _deviceChanges?.add(null),
      onCancel: () => navigator.mediaDevices.ondevicechange = null,
    );
    return changes.stream;
  }

  /// Altavoz o, sin él, auricular (o audífonos de cable). En Android elige el
  /// dispositivo exacto: «sin altavoz» de flutter_webrtc prefiere cualquier
  /// Bluetooth, y un reloj se llevaría la voz.
  static Future<void> _setSpeakerphone(bool enabled) async {
    if (!Platform.isAndroid) return Helper.setSpeakerphoneOn(enabled);
    if (enabled) return Helper.selectAudioOutput(_speaker);
    final devices = await navigator.mediaDevices.enumerateDevices();
    final wired = devices.any(
      (device) => device.kind == 'audiooutput' && device.deviceId == _wired,
    );
    return Helper.selectAudioOutput(wired ? _wired : _earpiece);
  }

  /// Salidas de audioswitch (`AudioDeviceKind` de flutter_webrtc).
  static const String _speaker = 'speaker';
  static const String _earpiece = 'earpiece';
  static const String _wired = 'wired-headset';

  /// Stream reactivo del conjunto de dispositivos de audio detectados. En iOS,
  /// `audio_session` no relee la lista cuando cambia la categoría o se fuerza
  /// el altavoz (y así nunca aparecía el HFP): se vuelve a leer con cada aviso
  /// de flutter_webrtc y al activar la sesión.
  Stream<Set<AudioDevice>> get devicesStream async* {
    _session ??= await AudioSession.instance;
    final session = _session!;
    if (!_isIos) {
      yield* session.devicesStream;
      return;
    }
    yield* _withRefreshes(session.devicesStream);
  }

  Stream<Set<AudioDevice>> _withRefreshes(Stream<Set<AudioDevice>> source) {
    final subscriptions = <StreamSubscription<Object?>>[];
    late final StreamController<Set<AudioDevice>> controller;
    Future<void> refresh(void _) async {
      final devices = await _readDevices();
      if (devices != null && !controller.isClosed) controller.add(devices);
    }

    controller = StreamController<Set<AudioDevice>>(
      onListen: () => subscriptions.addAll([
        source.listen(controller.add, onError: controller.addError),
        webRtcDeviceChanges.listen(refresh, onError: (Object _) {}),
        _refreshes.stream.listen(refresh),
      ]),
      onCancel: () async {
        for (final subscription in subscriptions) {
          await subscription.cancel();
        }
        subscriptions.clear();
      },
    );
    return controller.stream;
  }

  /// La lista actual, o nula si no se pudo leer (no se emite una lista vacía
  /// que quitaría el Bluetooth).
  Future<Set<AudioDevice>?> _readDevices() async {
    try {
      _session ??= await AudioSession.instance;
      return await _session!.getDevices();
    } on Object catch (e) {
      AppLogger.w('Failed to refresh audio devices: $e');
      return null;
    }
  }

  /// Obtiene los dispositivos de audio disponibles actualmente.
  Future<Set<AudioDevice>> getDevices() async {
    try {
      _session ??= await AudioSession.instance;
      return await _session!.getDevices();
    } on Object catch (e) {
      AppLogger.w('Failed to get audio devices: $e');
      return <AudioDevice>{};
    }
  }

  /// Activa o desactiva la salida por altavoz del dispositivo.
  Future<void> setSpeakerphoneOn(bool enable) async {
    try {
      final setter = _speakerphoneSetter;
      if (setter != null) {
        await setter(enable);
      } else if (_isIos) {
        await _setIosRoute(speaker: enable, preferBluetooth: false);
      } else {
        await _setSpeakerphone(enable);
      }
      AppLogger.i('Speakerphone set to $enable');
    } on Object catch (e) {
      AppLogger.w('Failed to set speakerphone on: $e');
    }
    await _setCommunicationDevice(enable ? 'speaker' : 'earpiece');
  }

  /// Activa el altavoz prefiriendo dispositivos Bluetooth conectados si existen.
  Future<void> setSpeakerphoneOnButPreferBluetooth() async {
    try {
      final setter = _speakerphoneWithBluetoothSetter;
      if (setter != null) {
        await setter();
      } else if (_isIos) {
        await _setIosRoute(speaker: false, preferBluetooth: true);
      } else {
        await Helper.setSpeakerphoneOnButPreferBluetooth();
      }
      AppLogger.i('Speakerphone set with Bluetooth preference');
    } on Object catch (e) {
      AppLogger.w('Failed to set speakerphone with Bluetooth preference: $e');
    }
    if (!_isAndroid) return;
    final devices = await _readDevices() ?? const <AudioDevice>{};
    final media = devices
        .where((d) => d.type == AudioDeviceType.bluetoothA2dp)
        .map((d) => d.name.trim())
        .where((name) => name.isNotEmpty);
    await _setCommunicationDevice('bluetooth', media.firstOrNull);
  }

  /// En Android, después de audioswitch, fija el dispositivo de comunicación:
  /// en Android 12+ audioswitch pide el Bluetooth con `startBluetoothSco`, que
  /// no siempre lo activa, y la voz (y el audio compartido con ella) caía al
  /// auricular. Si falla o no aplica, queda lo que hizo audioswitch.
  Future<void> _setCommunicationDevice(String route, [String? name]) async {
    if (!_isAndroid) return;
    try {
      final applied = await _communicationRouteSetter(route, name);
      AppLogger.i('Communication device $route applied: $applied');
    } on Object catch (e) {
      AppLogger.w('Failed to set communication device $route: $e');
    }
  }

  /// Fuerza o suelta el altavoz en iOS (`AVAudioSession` solo existe allí).
  static Future<void> _overrideIosPort(AVAudioSessionPortOverride port) =>
      AVAudioSession().overrideOutputAudioPort(port);

  /// Opciones de la categoría de iOS para la voz: se mezcla con las demás
  /// apps (no las pausa) y lleva `defaultToSpeaker` solo con [speaker], como
  /// las que fija flutter_webrtc para cada ruta.
  static Set<AppleAudioCategoryOption> iosCategoryOptions({
    required bool speaker,
  }) => {
    AppleAudioCategoryOption.mixWithOthers,
    AppleAudioCategoryOption.allowBluetooth,
    AppleAudioCategoryOption.allowBluetoothA2DP,
    AppleAudioCategoryOption.allowAirPlay,
    if (speaker) AppleAudioCategoryOption.defaultToSpeaker,
  };

  /// La categoría de la voz para WebRTC en iOS (y para cuando WebRTC
  /// reconfigure la sesión), con [iosCategoryOptions].
  Future<void> _configureIosWebRtc({required bool speaker}) =>
      _appleWebRtcConfigurer(
        AppleAudioConfiguration(
          appleAudioCategory: AppleAudioCategory.playAndRecord,
          appleAudioCategoryOptions: iosCategoryOptions(speaker: speaker),
          appleAudioMode: AppleAudioMode.voiceChat,
        ),
      );

  /// Ruta de iOS como `Helper.setSpeakerphoneOn` y
  /// `setSpeakerphoneOnButPreferBluetooth` de flutter_webrtc, que reescriben
  /// las opciones sin `mixWithOthers` y pausarían a las demás apps.
  Future<void> _setIosRoute({
    required bool speaker,
    required bool preferBluetooth,
  }) async {
    await _configureIosWebRtc(speaker: speaker || preferBluetooth);
    await _iosPortOverrider(
      speaker
          ? AVAudioSessionPortOverride.speaker
          : AVAudioSessionPortOverride.none,
    );
  }

  /// Inicializa y configura la sesión de audio para comunicación de voz VoIP
  /// sin pausar a las demás apps: en Android ni flutter_webrtc ni la sesión
  /// piden foco al activarla (se pide con [duckOthers] mientras suena una
  /// voz); en iOS la categoría se mezcla con las demás apps.
  Future<void> activate() async {
    try {
      _session ??= await AudioSession.instance;
      if (_isAndroid) {
        await _androidWebRtcConfigurer(
          AndroidAudioConfiguration(manageAudioFocus: false),
        );
      }
      await _session!.configure(
        AudioSessionConfiguration(
          avAudioSessionCategory: AVAudioSessionCategory.playAndRecord,
          avAudioSessionCategoryOptions:
              AVAudioSessionCategoryOptions.defaultToSpeaker |
              AVAudioSessionCategoryOptions.allowBluetooth |
              AVAudioSessionCategoryOptions.mixWithOthers,
          avAudioSessionMode: AVAudioSessionMode.voiceChat,
          androidAudioAttributes: const AndroidAudioAttributes(
            contentType: AndroidAudioContentType.speech,
            usage: AndroidAudioUsage.voiceCommunication,
          ),
          androidAudioFocusGainType:
              AndroidAudioFocusGainType.gainTransientMayDuck,
        ),
      );
      if (!_isAndroid) {
        await _session!.setActive(true);
        if (_isIos) await _configureIosWebRtc(speaker: true);
      }
      AppLogger.i('Audio session activated successfully');
    } on Object catch (e, st) {
      AppLogger.w('Failed to activate audio session: $e\n$st');
    }
    // Con la categoría nueva (Bluetooth permitido) la lista cambia.
    _refreshes.add(null);
  }

  /// En Android pide el foco `gainTransientMayDuck` (el sistema baja a las
  /// demás apps) con [duck] y lo suelta sin él (vuelven a su volumen). En iOS
  /// no hace nada: la categoría se mezcla y cambiar `duckOthers` con la voz
  /// sonando obligaría a reconfigurar la sesión.
  Future<void> duckOthers(bool duck) async {
    if (!_isAndroid) return;
    try {
      _session ??= await AudioSession.instance;
      await _session!.setActive(duck);
    } on Object catch (e) {
      AppLogger.w('Failed to ${duck ? 'duck' : 'unduck'} other apps: $e');
    }
  }

  /// Desactiva la sesión de audio liberando el foco de audio del sistema y,
  /// en Android, suelta el dispositivo de comunicación fijado por
  /// `frecu/audio_route` (`none`): sin eso el Bluetooth SCO o el altavoz
  /// forzado seguían después de salir de la frecu.
  Future<void> deactivate() async {
    try {
      if (_session != null) {
        await _session!.setActive(false);
      }
    } on Object catch (e) {
      AppLogger.w('Failed to deactivate audio session: $e');
    }
    await _setCommunicationDevice('none');
  }
}
