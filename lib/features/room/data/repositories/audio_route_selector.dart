import 'dart:async';

import 'package:audio_session/audio_session.dart';
import 'package:frecu/core/error/failure.dart';
import 'package:frecu/core/logging/app_logger.dart';
import 'package:frecu/core/result/result.dart';
import 'package:frecu/features/room/data/datasources/audio_session_datasource.dart';
import 'package:frecu/features/room/data/repositories/current_then.dart';
import 'package:frecu/features/room/domain/entities/audio_route.dart';

/// Elige y aplica la salida de audio de la frecu: la ruta pedida, las rutas
/// disponibles y el nombre del Bluetooth según los dispositivos conectados.
///
/// Las rutas se aplican en cola (la última pedida gana) y solo dentro de una
/// frecu (`inRoom`); fuera de ella solo se recuerda la elegida.
class AudioRouteSelector {
  /// Crea el selector sobre la sesión de audio; `isAndroid` cambia qué
  /// Bluetooth se lleva la salida solo e `inRoom` dice si se puede tocar la
  /// salida del sistema.
  AudioRouteSelector(
    this._audioSession, {
    required this._isAndroid,
    required this._inRoom,
  });

  final AudioSessionDataSource _audioSession;
  final bool _isAndroid;
  final bool Function() _inRoom;

  Timer? _reapplyRoute;
  int _routeTicket = 0;
  Future<void> _routeQueue = Future.value();

  final StreamController<AudioRoute> _audioRouteController =
      StreamController<AudioRoute>.broadcast();
  final StreamController<Set<AudioRoute>> _availableRoutesController =
      StreamController<Set<AudioRoute>>.broadcast();
  final StreamController<String?> _bluetoothNameController =
      StreamController<String?>.broadcast();

  AudioRoute _activeAudioRoute = AudioRoute.speaker;
  Set<AudioRoute> _availableAudioRoutes = const {
    AudioRoute.speaker,
    AudioRoute.earpiece,
  };
  String? _bluetoothName;

  bool _devicesKnown = false;
  bool _hadBluetooth = false;
  bool _hadWired = false;

  /// Ruta elegida.
  AudioRoute get activeRoute => _activeAudioRoute;

  /// Elige [route] y la aplica si hay frecu.
  Future<Result<void>> setAudioRoute(AudioRoute route) {
    _reapplyRoute?.cancel();
    _activeAudioRoute = route;
    _emit(_audioRouteController, route);
    return _enqueueAudioRoute(route);
  }

  Future<Result<void>> _enqueueAudioRoute(AudioRoute route) {
    if (!_inRoom()) return Future.value(const Result.success(null));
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
  void reapplyRouteSoon() {
    _reapplyRoute?.cancel();
    if (!_inRoom()) return;
    _reapplyRoute = Timer(const Duration(milliseconds: 250), () {
      unawaited(_enqueueAudioRoute(_activeAudioRoute));
    });
  }

  /// Cancela la reaplicación pendiente.
  void cancelReapply() => _reapplyRoute?.cancel();

  /// Al salir de la frecu: ni la reaplicación pendiente ni lo que espera en
  /// la cola vuelven a fijar la ruta.
  void discardPending() {
    _reapplyRoute?.cancel();
    _routeTicket++;
  }

  /// Ruta elegida, primero la actual y luego cada cambio.
  Stream<AudioRoute> watchAudioRoute() =>
      currentThen(() => _activeAudioRoute, _audioRouteController.stream);

  /// Rutas disponibles, primero las actuales y luego cada cambio.
  Stream<Set<AudioRoute>> watchAvailableAudioRoutes() => currentThen(
    () => _availableAudioRoutes,
    _availableRoutesController.stream,
  );

  /// Nombre del Bluetooth conectado, primero el actual y luego cada cambio.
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
  void handleAudioDevicesChanged(Set<AudioDevice> devices) {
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

  static void _emit<T>(StreamController<T> controller, T value) {
    if (!controller.isClosed) controller.add(value);
  }

  /// Cierra los flujos de la ruta, las disponibles y el Bluetooth.
  Future<void> close() async {
    await _audioRouteController.close();
    await _availableRoutesController.close();
    await _bluetoothNameController.close();
  }
}
