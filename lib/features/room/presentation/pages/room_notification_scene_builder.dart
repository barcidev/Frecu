import 'dart:ui' show Color;

import 'package:frecu/core/design/tokens/fr_colors.dart';
import 'package:frecu/features/room/data/datasources/foreground_service_datasource.dart';
import 'package:frecu/features/room/domain/entities/audio_route.dart';
import 'package:frecu/features/room/domain/entities/room_note.dart';
import 'package:frecu/features/room/domain/entities/talk_mode.dart';
import 'package:frecu/features/room/presentation/pages/room_notification_scene.dart';
import 'package:frecu/features/room/presentation/widgets/room_mesh_scene.dart';
import 'package:frecu/features/room/presentation/widgets/room_notification_art.dart';
import 'package:frecu/features/room/presentation/widgets/room_sheets.dart';
import 'package:frecu/features/room/presentation/widgets/room_talk.dart';
import 'package:frecu/i18n/strings.g.dart';

/// Arma la tarjeta de la frecu [roomName] como la isla de estado: el
/// subtítulo dice lo mismo que ella ([talk], [onAirFor], [retryIn], los
/// [silentFor] segundos sin respuesta del anfitrión y el [event] pasajero),
/// la carátula muestra la malla ([nodes]) con el brillo
/// del estado y los botones son el micrófono, la salida de audio ([route])
/// y salir. Un [sos] sin atender manda sobre todo. Con el audio compartido
/// ([share]) el subtítulo dice lo mismo que la isla y, si es el propio, va
/// «Detener» antes de salir.
RoomNotificationScene roomNotificationScene({
  required String roomName,
  required RoomTalk talk,
  required List<MeshNode?> nodes,
  required AudioRoute route,
  RoomNote? note,
  bool host = false,
  String? bluetoothName,
  Duration? onAirFor,
  int? retryIn,
  int? silentFor,
  RoomIslandEvent? event,
  RoomNotificationSos? sos,
  RoomIslandShare? share,
}) {
  const c = FrColors.dark;
  final (subtitle, glow, intensity) = _look(
    talk: talk,
    roomName: roomName,
    onAirFor: onAirFor,
    retryIn: retryIn,
    silentFor: silentFor,
    event: event,
    sos: sos,
    share: share,
  );

  final label = _noteLabel(note);
  return RoomNotificationScene(
    title: _title(roomName, sos),
    subtitle: subtitle,
    accent: glow,
    note: label,
    tapInvites: sos == null && talk.enabled && talk.alone,
    buttons: _buttons(
      talk: talk,
      route: route,
      host: host,
      bluetoothName: bluetoothName,
      sos: sos != null,
      sharing: share?.mine ?? false,
    ),
    art: RoomNotificationArt(
      nodes: [for (final node in nodes) _artNode(node, sosFrom: sos?.id)],
      glow: glow,
      background: c.bg1,
      intensity: intensity,
      note: label,
    ),
  );
}

/// Como la cabecera: Sol4 en español, G4 en inglés.
String? _noteLabel(RoomNote? note) =>
    note == null ? null : '${t.room.noteNames[note.pitchClass]}${note.octave}';

/// La frecu o, con un SOS, quién pide ayuda.
String _title(String roomName, RoomNotificationSos? sos) => sos != null
    ? t.messages.sos.title(name: sos.name)
    : roomName.isEmpty
    ? t.room.notification.title
    : roomName;

/// Subtítulo, brillo e intensidad de la tarjeta, como la isla.
(String, Color, double) _look({
  required RoomTalk talk,
  required String roomName,
  Duration? onAirFor,
  int? retryIn,
  int? silentFor,
  RoomIslandEvent? event,
  RoomNotificationSos? sos,
  RoomIslandShare? share,
}) {
  const c = FrColors.dark;
  final island = t.room.talk.island;
  final silence = talk.silence;
  return switch (talk) {
    _ when sos != null => (
      t.room.notification.sos(where: sos.where ?? roomName),
      c.alert,
      .65,
    ),
    // Como la isla: el anfitrión no responde, pero se sigue hablando.
    _ when silence != null => (silence.islandLabel(silentFor), c.warn, .4),
    _ when talk.link == TalkLink.reconnecting => (
      retryIn != null && retryIn > 0
          ? island.reconnectingIn(seconds: '$retryIn')
          : island.reconnecting,
      c.warn,
      .4,
    ),
    _ when talk.link == TalkLink.connecting => (island.connecting, c.tx3, .25),
    _ when event != null => (event.label, _eventColor(event), .45),
    // Como la isla: el audio compartido en lugar de «En línea».
    _ when share != null && RoomIslandShare.shownIn(talk.islandPhase) => (
      share.label,
      share.color ?? c.signal,
      .45,
    ),
    _ => _phaseLook(talk, onAirFor),
  };
}

/// Subtítulo, brillo e intensidad de la frecu conectada, según su fase.
(String, Color, double) _phaseLook(RoomTalk talk, Duration? onAirFor) {
  const c = FrColors.dark;
  final island = t.room.talk.island;
  final count = '${talk.count}';
  const max = '$meshSlotCount';
  final speaker = talk.speaker;
  return switch (talk.islandPhase) {
    IslandPhase.onAir => (
      island.onAir(time: formatOnAir(onAirFor ?? Duration.zero)),
      c.signal,
      .75,
    ),
    IslandPhase.receiving when speaker != null => (
      island.receiving(name: speaker.name),
      meshGlowColor(c, speaker),
      .55,
    ),
    IslandPhase.openMic => (
      island.openMic(count: count, max: max),
      c.signal,
      .5,
    ),
    IslandPhase.muted => (island.muted(count: count, max: max), c.tx3, .3),
    IslandPhase.waiting => (island.waiting, c.signal, .38),
    _ => (island.online(count: count, max: max), c.signal, .38),
  };
}

Color _eventColor(RoomIslandEvent event) {
  const c = FrColors.dark;
  return event.color ??
      switch (event.kind) {
        RoomIslandEventKind.weak || RoomIslandEventKind.behind => c.warn,
        RoomIslandEventKind.sosSent => c.alert,
        _ => c.signal,
      };
}

RoomArtNode? _artNode(MeshNode? node, {String? sosFrom}) {
  if (node == null) return null;
  final state = switch (node) {
    _ when node.id == sosFrom => RoomArtNodeState.alert,
    _ when node.link != MeshLink.ok || node.weak => RoomArtNodeState.weak,
    _ when node.muted => RoomArtNodeState.muted,
    _ when node.onAir => RoomArtNodeState.hot,
    _ => RoomArtNodeState.idle,
  };
  return RoomArtNode(meshGlowColor(FrColors.dark, node), state);
}

List<RoomNotificationButton> _buttons({
  required RoomTalk talk,
  required AudioRoute route,
  required bool host,
  required bool sos,
  required bool sharing,
  String? bluetoothName,
}) {
  final copy = t.room.notification;
  final leave = RoomNotificationButton(
    RoomNotificationAction.leave,
    RoomNotificationIcon.exit,
    host ? copy.close : copy.leave,
  );
  // «Detener» el audio compartido va antes de salir; con el SOS, al final.
  final stop = [
    if (sharing)
      RoomNotificationButton(
        RoomNotificationAction.stopShare,
        RoomNotificationIcon.stop,
        t.shareAudio.stop,
      ),
  ];
  if (sos) return [..._sosButtons, leave, ...stop];
  if (!talk.enabled) return [...stop, leave];
  return [
    _micButton(talk),
    RoomNotificationButton(RoomNotificationAction.route, switch (route) {
      AudioRoute.speaker => RoomNotificationIcon.speaker,
      AudioRoute.earpiece => RoomNotificationIcon.earpiece,
      AudioRoute.bluetooth => RoomNotificationIcon.headset,
    }, copy.route(route: audioRouteName(route, deviceName: bluetoothName))),
    ...stop,
    leave,
  ];
}

/// «Voy en camino» y quitar el aviso del SOS.
List<RoomNotificationButton> get _sosButtons => [
  RoomNotificationButton(
    RoomNotificationAction.sosGo,
    RoomNotificationIcon.check,
    t.room.notification.sosGo,
  ),
  RoomNotificationButton(
    RoomNotificationAction.sosAck,
    RoomNotificationIcon.close,
    t.room.notification.sosAck,
  ),
];

/// Micrófono: hablar y cortar, o silenciarse y activarlo.
RoomNotificationButton _micButton(RoomTalk talk) {
  final copy = t.room.notification;
  final (icon, label) = switch (talk.mode) {
    TalkMode.pushToTalk when talk.talking => (
      RoomNotificationIcon.stop,
      copy.cut,
    ),
    TalkMode.pushToTalk => (RoomNotificationIcon.mic, copy.talk),
    TalkMode.openMic when talk.talking => (RoomNotificationIcon.mic, copy.mute),
    TalkMode.openMic => (RoomNotificationIcon.micOff, copy.unmute),
  };
  return RoomNotificationButton(RoomNotificationAction.mic, icon, label);
}
