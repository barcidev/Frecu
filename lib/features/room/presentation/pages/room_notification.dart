import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:frecu/core/design/tokens/fr_colors.dart';
import 'package:frecu/core/logging/app_logger.dart';
import 'package:frecu/features/location/presentation/location_labels.dart';
import 'package:frecu/features/location/presentation/providers/location_provider.dart';
import 'package:frecu/features/messages/presentation/providers/messages_provider.dart';
import 'package:frecu/features/room/data/datasources/foreground_service_datasource.dart';
import 'package:frecu/features/room/domain/entities/participant.dart';
import 'package:frecu/features/room/domain/entities/room_status.dart';
import 'package:frecu/features/room/presentation/pages/room_notification_scene.dart';
import 'package:frecu/features/room/presentation/pages/room_notification_scene_builder.dart';
import 'package:frecu/features/room/presentation/pages/room_state.dart';
import 'package:frecu/features/room/presentation/providers/host_silence_provider.dart';
import 'package:frecu/features/room/presentation/providers/reconnect_countdown_provider.dart';
import 'package:frecu/features/room/presentation/providers/room_provider.dart';
import 'package:frecu/features/room/presentation/providers/voice_provider.dart';
import 'package:frecu/features/room/presentation/widgets/room_mesh_scene.dart';
import 'package:frecu/features/room/presentation/widgets/room_notification_art.dart';
import 'package:frecu/features/room/presentation/widgets/room_talk.dart';
import 'package:frecu/features/share_audio/domain/entities/audio_share.dart';
import 'package:frecu/features/share_audio/presentation/providers/share_audio_provider.dart';
import 'package:frecu/features/share_audio/presentation/widgets/shared_audio_clock.dart';
import 'package:frecu/i18n/strings.g.dart';

export 'package:frecu/features/room/presentation/pages/room_notification_scene.dart';
export 'package:frecu/features/room/presentation/pages/room_notification_scene_builder.dart';

/// Dibuja la carátula de la tarjeta de la frecu; las pruebas lo reemplazan.
final roomArtPainterProvider =
    Provider<Future<Uint8List?> Function(RoomNotificationArt art)>(
      (ref) => paintRoomNotificationArt,
    );

/// Tarjeta de reproductor de la frecu activa (Android): la arma con el
/// estado de la frecu y la manda al servicio en primer plano, y atiende sus
/// botones.
///
/// Escucha los providers, no la pantalla: con la pantalla apagada Flutter no
/// dibuja, pero los providers siguen cambiando. Manda como mucho un cambio
/// cada [minGap] y dibuja cada carátula una sola vez.
class RoomNotification {
  /// Crea la tarjeta.
  RoomNotification({this.minGap = const Duration(seconds: 1)});

  /// Espera mínima entre dos cambios de la tarjeta.
  final Duration minGap;

  Future<Uint8List?> Function(RoomNotificationArt art) _paint =
      paintRoomNotificationArt;

  WidgetRef? _ref;
  ForegroundServiceDataSource? _service;
  VoidCallback? _onInvite;
  final List<ProviderSubscription<Object?>> _subscriptions = [];
  StreamSubscription<RoomNotificationAction>? _actions;

  Map<String, int> _slots = const {};
  RoomIslandEvent? _event;
  RoomTalk? _talk;
  RoomNotificationScene? _scene;
  RoomNotificationScene? _sent;

  /// Reloj del audio compartido propio: refresca el «mm:ss» cada segundo.
  Timer? _shareClock;

  /// Envío pendiente y espera tras el último envío.
  Timer? _timer;
  Timer? _cooldown;
  bool _running = false;
  final Map<RoomNotificationArt, Uint8List?> _arts = {};

  /// Empieza a seguir la frecu con [ref] (en el `initState`); [onInvite]
  /// abre el QR cuando el anfitrión solo toca la tarjeta.
  void start(WidgetRef ref, {required VoidCallback onInvite}) {
    final service = ref.read(foregroundServiceDataSourceProvider);
    if (!service.isAvailable) return;
    _ref = ref;
    _service = service;
    _paint = ref.read(roomArtPainterProvider);
    _onInvite = onInvite;
    _running = true;
    _actions = service.actions.listen(_onAction);
    void follow<T>(ProviderListenable<T> provider) =>
        _subscriptions.add(ref.listenManual<T>(provider, (_, _) => _refresh()));
    follow<Object?>(roomNotifierProvider);
    follow<Object?>(roomParticipantsProvider);
    follow<Object?>(roomStatusProvider);
    follow<Object?>(voiceNotifierProvider);
    follow<Object?>(onAirClockProvider);
    follow<Object?>(reconnectCountdownProvider);
    follow<Object?>(hostSilenceProvider);
    follow<Object?>(hostSilenceClockProvider);
    follow<Object?>(sosAlertsProvider);
    follow<Object?>(locationSharingProvider);
    follow<Object?>(sharedAudioProvider);
    _refresh();
  }

  /// Evento pasajero de la isla, que la tarjeta también dice; nulo cuando
  /// se acaba.
  void showEvent(RoomIslandEvent? value) {
    if (value == _event) return;
    _event = value;
    _refresh();
  }

  /// Deja de seguir la frecu (en el `dispose`).
  void stop() {
    _running = false;
    _timer?.cancel();
    _timer = null;
    _cooldown?.cancel();
    _cooldown = null;
    _shareClock?.cancel();
    _shareClock = null;
    for (final subscription in _subscriptions) {
      subscription.close();
    }
    _subscriptions.clear();
    unawaited(_actions?.cancel());
    _actions = null;
    _ref = null;
  }

  void _onAction(RoomNotificationAction action) {
    final ref = _ref;
    if (ref == null) return;
    switch (action) {
      case RoomNotificationAction.mic:
        // También el play/pausa de los audífonos: solo con la frecu lista.
        if (!(_talk?.enabled ?? false)) return;
        unawaited(ref.read(voiceNotifierProvider.notifier).toggleMicrophone());
      case RoomNotificationAction.route:
        unawaited(ref.read(voiceNotifierProvider.notifier).cycleAudioRoute());
      case RoomNotificationAction.sosGo || RoomNotificationAction.sosAck:
        _dismissSos(ref, onMyWay: action == RoomNotificationAction.sosGo);
      case RoomNotificationAction.invite:
        _onInvite?.call();
      case RoomNotificationAction.leave || RoomNotificationAction.stopShare:
        // Salir lo atiende la pantalla, que sabe salir y cerrar; «Detener»,
        // el servicio nativo (evento `stopped` del audio compartido).
        break;
    }
  }

  /// Responde al primer SOS sin atender, si lo hay.
  void _dismissSos(WidgetRef ref, {required bool onMyWay}) {
    final alerts = ref.read(sosAlertsProvider);
    if (alerts.isEmpty) return;
    unawaited(
      ref
          .read(sosAlertsProvider.notifier)
          .dismiss(alerts.first.senderId, onMyWay: onMyWay),
    );
  }

  void _refresh() {
    final ref = _ref;
    if (!_running || ref == null) return;
    final room = ref.read(roomNotifierProvider);
    if (room == null) return;
    final voice = ref.read(voiceNotifierProvider);
    final localId = ref.read(roomRepositoryProvider).localParticipantId;
    // Como la pantalla: si el anfitrión no responde, la frecu sigue.
    final silence = ref.read(hostSilenceProvider);
    final (participants, status) = shownRoom(
      ref.read(roomParticipantsProvider).value ?? const [],
      ref.read(roomStatusProvider).value,
      localId,
      voice,
      silence,
    );
    final nodes = _nodesOf(participants, localId, voice, status);
    final talk = RoomTalk.from(
      status: status,
      mode: voice.talkMode,
      talking: voice.isTalking,
      nodes: nodes,
      silence: silence,
    );
    _talk = talk;
    _scene = roomNotificationScene(
      roomName: room.name,
      note: room.note,
      talk: talk,
      nodes: nodes,
      route: voice.audioRoute,
      bluetoothName: voice.bluetoothName,
      host: participants.any((p) => p.id == localId && p.isHost),
      onAirFor: ref.read(onAirClockProvider),
      retryIn: ref.read(reconnectCountdownProvider),
      silentFor: ref.read(hostSilenceClockProvider),
      event: _event,
      sos: _sos(ref, participants.map((p) => (p.id, p.displayName))),
      share: _share(ref.read(sharedAudioProvider).share, participants),
    );
    _schedule();
  }

  /// Nodos de la malla con los lugares al día.
  List<MeshNode?> _nodesOf(
    List<Participant> participants,
    String? localId,
    VoiceState voice,
    RoomStatus? status,
  ) {
    _slots = assignMeshSlots(
      previous: _slots,
      participants: participants,
      localId: localId,
    );
    return buildMeshNodes(
      participants: participants,
      slots: _slots,
      localId: localId,
      speakingPeers: voice.speakingPeers,
      localTalking: voice.selfSpeaking,
      status: status,
    );
  }

  /// El audio compartido como lo dice la isla; mientras es el propio, el
  /// reloj refresca la tarjeta cada segundo.
  RoomIslandShare? _share(AudioShare? share, List<Participant> people) {
    final mine = share?.mine ?? false;
    if (!mine) {
      _shareClock?.cancel();
      _shareClock = null;
    } else {
      _shareClock ??= Timer.periodic(
        const Duration(seconds: 1),
        (_) => _refresh(),
      );
    }
    if (share == null) return null;
    if (mine) {
      return RoomIslandShare.mine(
        time: SharedAudioClock.format(
          DateTime.now().difference(share.startedAt),
        ),
      );
    }
    final id = share.sharerId;
    final name = people.where((p) => p.id == id).firstOrNull?.displayName ?? '';
    return RoomIslandShare.theirs(
      name: name,
      color: meshNodeColor(
        FrColors.dark,
        MeshNode(id: id, name: name, slot: _slots[id] ?? 0),
      ),
    );
  }

  RoomNotificationSos? _sos(WidgetRef ref, Iterable<(String, String)> people) {
    final alerts = ref.read(sosAlertsProvider);
    if (alerts.isEmpty) return null;
    final id = alerts.first.senderId;
    final towards = ref.read(locationSharingProvider).towards(id);
    return RoomNotificationSos(
      id: id,
      name: people.where((p) => p.$1 == id).map((p) => p.$2).firstOrNull ?? '',
      where: towards == null
          ? null
          : t.room.notification.towards(
              distance: distanceLabel(towards.meters),
              direction: compassLongLabel(towards.bearing),
            ),
    );
  }

  void _schedule() {
    if (_timer != null || _cooldown != null || _scene == _sent) return;
    _timer = Timer(Duration.zero, () => unawaited(_flush()));
  }

  Future<void> _flush() async {
    _timer = null;
    final scene = _scene;
    final service = _service;
    if (!_running || scene == null || service == null || scene == _sent) {
      return;
    }
    _sent = scene;
    // Lo que cambie mientras tanto sale al terminar la espera.
    _cooldown = Timer(minGap, () {
      _cooldown = null;
      _schedule();
    });
    final png = await _artFor(scene.art);
    if (!_running) return;
    await service.show(scene.content(png));
  }

  Future<Uint8List?> _artFor(RoomNotificationArt art) async {
    if (_arts.containsKey(art)) return _arts[art];
    Uint8List? png;
    try {
      png = await _paint(art);
    } on Object catch (e, st) {
      AppLogger.w('Could not paint the room artwork: $e', e, st);
    }
    // Pocas carátulas distintas: quien habla, el estado y poco más. La misma
    // carátula sale como el mismo PNG, y así el servicio no la reenvía.
    if (_arts.length >= 12) _arts.remove(_arts.keys.first);
    _arts[art] = png;
    return png;
  }
}
