import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:frecu/core/logging/diagnostic_log.dart';
import 'package:frecu/features/room/data/datasources/microphone_constraints.dart';
import 'package:frecu/features/room/domain/entities/room.dart';
import 'package:frecu/features/room/domain/entities/room_status.dart';
import 'package:frecu/features/room/domain/entities/talk_mode.dart';
import 'package:frecu/features/room/domain/repositories/room_diagnostics.dart';
import 'package:frecu/features/room/domain/repositories/voice_repository.dart';
import 'package:frecu/features/room/presentation/pages/room_wind_filter.dart';
import 'package:frecu/features/room/presentation/providers/room_provider.dart';
import 'package:frecu/features/room/presentation/providers/voice_provider.dart';
import 'package:frecu/features/share_audio/presentation/providers/share_audio_repository_provider.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

/// Cada cuánto se lee el estado de la frecu.
const diagnosticTick = Duration(seconds: 2);

/// Lecturas entre muestras escritas sin transmitir (10 s).
const diagnosticIdleTicks = 5;

/// Espera tras un cambio de ruta antes de leer los dispositivos: la ruta se
/// fija en el hilo principal detrás de audioswitch.
const diagnosticDevicesDelay = Duration(seconds: 1);

/// Lecturas que cubre el piso de ruido (unos 30 s).
const diagnosticFloorWindow = 15;

/// Tipo de red según los nombres de las interfaces con dirección: `wifi`,
/// `ap` (la zona Wi-Fi propia), `cel` o `none`, unidos con `+`.
String networkKindOf(Iterable<String> names) {
  final kinds = <String>{};
  for (final name in names) {
    if (RegExp('^(swlan|ap|softap)').hasMatch(name)) {
      kinds.add('ap');
    } else if (RegExp('^(wlan|en0|wifi)').hasMatch(name)) {
      kinds.add('wifi');
    } else if (RegExp('^(rmnet|v4-rmnet|ccmni|pdp_ip|seth|clat)')
        .hasMatch(name)) {
      kinds.add('cel');
    }
  }
  return kinds.isEmpty ? 'none' : (kinds.toList()..sort()).join('+');
}

/// Nombre corto de un [RoomStatus] para el registro (sin el motivo de
/// cierre, que puede llevar texto).
String roomStatusName(RoomStatus status) => status.when(
  idle: () => 'idle',
  connecting: () => 'connecting',
  connected: () => 'connected',
  reconnecting: (_, attempt) => 'reconnecting#$attempt',
  closed: (_) => 'closed',
);

/// Línea de muestra: los campos de la frecu y, tras `|`, los de cada enlace
/// con los 4 primeros caracteres de su id.
String formatSampleLine(
  Map<String, Object?> base,
  Map<String, Map<String, Object?>> links,
) {
  final parts = [
    'sample ${formatDiagnosticFields(base)}',
    for (final MapEntry(:key, :value) in links.entries)
      [
        key.substring(0, math.min(4, key.length)),
        formatDiagnosticFields(value),
      ].join(' '),
  ];
  return parts.join(' | ');
}

/// Escribe en el registro de diagnóstico el estado de la frecu: una muestra
/// cada [diagnosticTick] mientras transmite y cada [diagnosticIdleTicks]
/// lecturas el resto, y un evento por cada cambio. Lo crea el gestor de la
/// frecu solo si el registro está activo ([diagnosticLogActive]).
class DiagnosticSampler {
  /// Crea el muestreador con el `ref` del gestor de la frecu e instala el
  /// registro.
  DiagnosticSampler(this._ref) {
    unawaited(installDiagnosticLog());
    try {
      _lifecycle = AppLifecycleListener(onStateChange: _onLifecycle);
    } on Object {
      // Sin `WidgetsBinding`: sin eventos del ciclo de vida.
    }
  }

  final Ref _ref;
  AppLifecycleListener? _lifecycle;
  final List<StreamSubscription<Object?>> _subs = [];
  StreamSubscription<Object?>? _shareSub;
  Timer? _timer;
  Timer? _devicesTimer;
  Map<String, Object?> _devices = const {};
  Map<String, Object?> _wind = const {};
  Room? _room;
  bool _reading = false;
  int _ticks = 0;
  String? _status;
  int _participants = 0;
  bool _talking = false;
  bool _voice = false;
  int _speaking = 0;
  String? _route;
  TalkMode? _mode;
  String? _net;
  double? _micDb;
  final List<double> _micWindow = [];

  /// La frecu activa cambió a [room].
  void onRoom(Room? room) {
    final previous = _room;
    _room = room;
    if (room == null) {
      if (previous != null) _stop();
      return;
    }
    if (previous == null) {
      _start(room);
    } else if (previous.hosting != room.hosting) {
      DiagnosticLog.event('role', {'role': _role(room)});
    }
  }

  void _start(Room room) {
    DiagnosticLog.event('room_start', {
      'mode': room.internetId == null ? 'local' : 'internet',
      'role': _role(room),
      'os': Platform.operatingSystem,
    });
    DiagnosticLog.event('mic_constraints', _constraints());
    final rooms = _ref.read(roomRepositoryProvider);
    _listen(rooms.watchStatus(), (RoomStatus s) {
      _status = roomStatusName(s);
      DiagnosticLog.event('status', {'st': _status});
    });
    _listen(rooms.watchParticipants(), (List<Object?> p) {
      if (p.length != _participants) {
        DiagnosticLog.event('participants', {'n': p.length});
      }
      _participants = p.length;
    });
    _listenVoice();
    _ticks = 0;
    _timer = Timer.periodic(diagnosticTick, (_) => unawaited(_tick()));
    unawaited(_tick());
  }

  void _listenVoice() {
    final voice = _voiceRepository();
    if (voice == null) return;
    _listen(voice.watchIsTalking(), (bool on) {
      _talking = on;
      DiagnosticLog.event('ptt', {'on': on, 'micDb': _micDb});
    });
    _listen(voice.watchVoiceDetected(), (bool on) {
      _voice = on;
      DiagnosticLog.event('vad', {'open': on, 'micDb': _micDb});
    });
    _listen(voice.watchTalkMode(), (TalkMode mode) {
      _mode = mode;
      DiagnosticLog.event('talk_mode', {'mode': mode.name});
    });
    _listen(voice.watchAudioRoute(), (Object route) {
      _route = route.toString().split('.').last;
      DiagnosticLog.event('audio_route', {'route': _route});
      _devicesTimer?.cancel();
      _devicesTimer = Timer(
        diagnosticDevicesDelay,
        () => unawaited(_readDevices()),
      );
    });
    _listen(voice.watchSpeakingPeers(), (Set<String> peers) {
      _speaking = peers.length;
    });
  }

  void _listen<T>(Stream<T> stream, void Function(T) onData) {
    _subs.add(
      stream.listen(
        onData,
        onError: (Object e) =>
            DiagnosticLog.event('stream_error', {'type': e.runtimeType}),
      ),
    );
  }

  VoiceRepository? _voiceRepository() {
    try {
      return _ref.read(voiceRepositoryProvider);
    } on Object {
      return null;
    }
  }

  void _followShare() {
    if (_shareSub != null || !_ref.read(shareAudioRepositoryProvider.exists)) {
      return;
    }
    _shareSub = _ref
        .read(shareAudioRepositoryProvider)
        .watchShare()
        .listen(
          (share) => DiagnosticLog.event('share_audio', {
            'on': share != null,
            'mine': share?.mine,
          }),
        );
  }

  void _stop() {
    DiagnosticLog.event('room_end');
    _timer?.cancel();
    _timer = null;
    _devicesTimer?.cancel();
    _devicesTimer = null;
    _devices = const {};
    _wind = const {};
    for (final sub in _subs) {
      unawaited(sub.cancel());
    }
    _subs.clear();
    unawaited(_shareSub?.cancel());
    _shareSub = null;
    _micWindow.clear();
    unawaited(DiagnosticLog.flush());
  }

  Future<void> _tick() async {
    if (_reading || _room == null) return;
    _reading = true;
    try {
      _followShare();
      await _readNetwork();
      await _readDevices();
      await _readWind();
      final links = await _readLinks();
      final transmitting = _talking || _mode == TalkMode.openMic;
      if (transmitting || _ticks % diagnosticIdleTicks == 0) {
        DiagnosticLog.write('S', formatSampleLine(_baseFields(), links));
      }
      _ticks++;
    } on Object catch (e) {
      DiagnosticLog.event('sample_error', {'type': e.runtimeType});
    } finally {
      _reading = false;
    }
  }

  Future<void> _readNetwork() async {
    final interfaces = await NetworkInterface.list();
    final net = networkKindOf(interfaces.map((i) => i.name));
    if (net != _net) DiagnosticLog.event('network', {'from': _net, 'to': net});
    _net = net;
  }

  /// Micrófono y salida reales (`micDev`, `outDev`); `audio_devices` si
  /// cambiaron.
  Future<void> _readDevices() async {
    if (_room == null) return;
    if (_voiceRepository() case final AudioDeviceDiagnostics source) {
      try {
        final devices = await source.audioDeviceFields;
        if (_room == null) return;
        if (!_sameDevices(devices, _devices)) {
          DiagnosticLog.event('audio_devices', devices);
        }
        _devices = devices;
      } on Object catch (e) {
        DiagnosticLog.event('devices_error', {'type': e.runtimeType});
      }
    }
  }

  /// Viento desde la lectura anterior (`wind`, `windAttDb` y los rasgos),
  /// del supresor nativo; nada con el filtro apagado. También los eventos
  /// `wind_capture` de la captura de depuración.
  Future<void> _readWind() async {
    final filter = _ref.read(windFilterProvider);
    final wind = await filter.stats();
    if (_room != null) _wind = wind;
    for (var e = await filter.captureEvent(); e != null;) {
      DiagnosticLog.event('wind_capture', e);
      e = await filter.captureEvent();
    }
  }

  static bool _sameDevices(Map<String, Object?> a, Map<String, Object?> b) =>
      a.length == b.length && a.entries.every((e) => b[e.key] == e.value);

  Future<Map<String, Map<String, Object?>>> _readLinks() async {
    final voice = _voiceRepository();
    if (voice case final LinkDiagnostics source) {
      return _useSnapshot(await source.linkDiagnostics);
    }
    return const {};
  }

  Map<String, Map<String, Object?>> _useSnapshot(
    LinkDiagnosticsSnapshot snapshot,
  ) {
    _micDb = snapshot.micRmsDb;
    final db = _micDb;
    if (db != null && !_voice && !_talking) {
      _micWindow.add(db);
      if (_micWindow.length > diagnosticFloorWindow) _micWindow.removeAt(0);
    }
    return snapshot.links;
  }

  Map<String, Object?> _baseFields() {
    final room = _room;
    final rooms = _ref.read(roomRepositoryProvider);
    return {
      'st': _status,
      'mode': room?.internetId == null ? 'local' : 'internet',
      'role': room == null ? null : _role(room),
      'n': _participants,
      'tm': _mode?.name,
      'ptt': _talking,
      'vad': _voice,
      'spk': _speaking,
      'micDb': _micDb,
      'floorDb': _micWindow.isEmpty ? null : _micWindow.reduce(math.min),
      'route': _route,
      ..._devices,
      ..._wind,
      'life': WidgetsBinding.instance.lifecycleState?.name,
      'net': _net,
      if (rooms is RoomDiagnostics)
        ...(rooms as RoomDiagnostics).diagnosticFields,
    };
  }

  static String _role(Room room) => room.hosting ? 'host' : 'guest';

  static Map<String, Object?> _constraints() {
    final audio = microphoneConstraints(android: Platform.isAndroid)['audio'];
    final flat = <String, Object?>{};
    void take(Object? value) {
      if (value is Map) {
        for (final MapEntry(:key, :value) in value.entries) {
          if (value is List) {
            value.forEach(take);
          } else {
            flat['$key'] = value;
          }
        }
      }
    }

    take(audio);
    return flat;
  }

  void _onLifecycle(AppLifecycleState state) {
    DiagnosticLog.event('lifecycle', {'life': state.name});
    if (state != AppLifecycleState.resumed) unawaited(DiagnosticLog.flush());
  }

  /// Deja de muestrear y vacía el registro.
  void dispose() {
    if (_room != null) _stop();
    _lifecycle?.dispose();
  }
}
