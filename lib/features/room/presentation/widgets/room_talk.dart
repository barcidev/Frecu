import 'package:flutter/widgets.dart';
import 'package:frecu/features/room/domain/entities/room_status.dart';
import 'package:frecu/features/room/domain/entities/talk_mode.dart';
import 'package:frecu/features/room/presentation/widgets/host_silence.dart';
import 'package:frecu/features/room/presentation/widgets/room_mesh_scene.dart';
import 'package:frecu/features/room/presentation/widgets/room_status_island.dart';
import 'package:frecu/i18n/strings.g.dart';

export 'package:frecu/features/room/presentation/widgets/room_status_island.dart';

/// Enlace de la frecu para hablar.
enum TalkLink {
  /// Conectada: se puede hablar.
  ready,

  /// Conectando con el anfitrión.
  connecting,

  /// Reconectando tras perder la señal.
  reconnecting,
}

/// Lo que muestra el núcleo PTT.
enum PttPhase {
  /// En reposo: mantén para hablar.
  idle,

  /// El anfitrión está solo en su frecu.
  alone,

  /// Otra persona habla.
  receiving,

  /// Transmitiendo con el dedo en el núcleo.
  onAir,

  /// Micrófono abierto transmitiendo.
  open,

  /// Micrófono abierto en silencio.
  muted,

  /// En espera: la frecu conecta.
  connecting,

  /// En espera: la frecu reconecta.
  reconnecting;

  /// Responde a la presión (mantener para hablar).
  bool get isPush =>
      this == idle || this == alone || this == receiving || this == onAir;

  /// Responde a un toque (micrófono abierto).
  bool get isToggle => this == open || this == muted;

  /// En espera: no responde.
  bool get isWaiting => this == connecting || this == reconnecting;
}

/// Lo que dice la isla de estado.
enum IslandPhase {
  /// En línea con n/6.
  online,

  /// Anfitrión solo: al aire, esperando al grupo.
  waiting,

  /// Otra persona habla.
  receiving,

  /// Al aire en PTT, con su tiempo.
  onAir,

  /// Micrófono abierto transmitiendo.
  openMic,

  /// Micrófono abierto en silencio.
  muted,

  /// Conectando.
  connecting,

  /// Reconectando.
  reconnecting,

  /// El anfitrión de una frecu con traspaso no responde.
  hostSilent,
}

/// Estado de habla de la frecu activa: de él salen el núcleo PTT y la isla.
@immutable
class RoomTalk {
  /// Crea el estado con sus partes ya calculadas.
  const RoomTalk({
    required this.link,
    required this.mode,
    required this.talking,
    this.speaker,
    this.count = 0,
    this.alone = false,
    this.silence,
  });

  /// Arma el estado con el [status] de la frecu, el [mode] de habla, si la
  /// persona propia [talking] transmite y los [nodes] de la malla; con
  /// [silence], el anfitrión no responde.
  factory RoomTalk.from({
    required RoomStatus? status,
    required TalkMode mode,
    required bool talking,
    required List<MeshNode?> nodes,
    HostSilence? silence,
  }) {
    final present = nodes.nonNulls.toList();
    final link =
        status?.maybeWhen(
          reconnecting: (_, _) => TalkLink.reconnecting,
          connecting: () => TalkLink.connecting,
          orElse: () => null,
        ) ??
        TalkLink.ready;
    return RoomTalk(
      link: link,
      mode: mode,
      talking: talking,
      speaker: present.where((node) => !node.isMe && node.onAir).firstOrNull,
      count: present.length,
      alone: present.length == 1 && present.first.isMe && present.first.isHost,
      silence: silence,
    );
  }

  /// Enlace de la frecu.
  final TalkLink link;

  /// Modo de habla.
  final TalkMode mode;

  /// La persona propia transmite.
  final bool talking;

  /// Primera persona que habla, si alguien habla.
  final MeshNode? speaker;

  /// Personas en la malla.
  final int count;

  /// El anfitrión está solo en su frecu.
  final bool alone;

  /// Espera si el anfitrión de una frecu con traspaso no responde.
  final HostSilence? silence;

  /// Se puede hablar y cambiar de modo.
  bool get enabled => link == TalkLink.ready;

  /// Fase del núcleo; [pressed] si hay un dedo apoyado en él.
  PttPhase pttPhase({bool pressed = false}) {
    if (link == TalkLink.reconnecting) return PttPhase.reconnecting;
    if (link == TalkLink.connecting) return PttPhase.connecting;
    if (mode == TalkMode.openMic) {
      return talking ? PttPhase.open : PttPhase.muted;
    }
    if (talking || pressed) return PttPhase.onAir;
    if (speaker != null) return PttPhase.receiving;
    return alone ? PttPhase.alone : PttPhase.idle;
  }

  /// Fase de la isla.
  IslandPhase get islandPhase {
    if (silence != null) return IslandPhase.hostSilent;
    if (link == TalkLink.reconnecting) return IslandPhase.reconnecting;
    if (link == TalkLink.connecting) return IslandPhase.connecting;
    final openMic = mode == TalkMode.openMic;
    if (talking && !openMic) return IslandPhase.onAir;
    if (speaker != null) return IslandPhase.receiving;
    if (openMic) return talking ? IslandPhase.openMic : IslandPhase.muted;
    return alone ? IslandPhase.waiting : IslandPhase.online;
  }
}

/// Tiempo al aire como «mm:ss».
String formatOnAir(Duration elapsed) {
  final minutes = elapsed.inMinutes.toString().padLeft(2, '0');
  final seconds = (elapsed.inSeconds % 60).toString().padLeft(2, '0');
  return '$minutes:$seconds';
}

/// Audio compartido que dicen la isla y la notificación: el propio con su
/// tiempo o el de otra persona.
@immutable
class RoomIslandShare {
  /// Este teléfono comparte desde hace [time] («mm:ss»).
  const RoomIslandShare.mine({required String this.time})
    : name = null,
      color = null;

  /// [name] comparte; su firma va en [color].
  const RoomIslandShare.theirs({
    required String this.name,
    required Color this.color,
  }) : time = null;

  /// Tiempo del audio propio, o nulo.
  final String? time;

  /// Quién comparte, o nulo si es este teléfono.
  final String? name;

  /// Color de la firma de quien comparte.
  final Color? color;

  /// Este teléfono comparte.
  bool get mine => name == null;

  /// «Compartes audio · 01:12» o «Ana comparte audio».
  String get label => mine
      ? t.shareAudio.island.mine(time: time ?? '')
      : t.shareAudio.island.theirs(name: name ?? '');

  /// La fase de la isla [phase] da paso al audio compartido: en línea,
  /// esperando o con el micrófono abierto. Al aire, alguien habla,
  /// conectar y reconectar siguen mandando.
  static bool shownIn(IslandPhase phase) => switch (phase) {
    IslandPhase.online ||
    IslandPhase.waiting ||
    IslandPhase.openMic ||
    IslandPhase.muted => true,
    _ => false,
  };

  @override
  bool operator ==(Object other) =>
      other is RoomIslandShare &&
      other.time == time &&
      other.name == name &&
      other.color == color;

  @override
  int get hashCode => Object.hash(time, name, color);
}

/// Tipo de [RoomIslandEvent].
enum RoomIslandEventKind {
  /// Alguien se unió.
  joined,

  /// Alguien salió.
  left,

  /// Cambió la salida de audio.
  route,

  /// Volvió la conexión.
  recovered,

  /// El enlace con alguien llega débil.
  weak,

  /// Llegó un mensaje rápido.
  message,

  /// Se envió un mensaje rápido.
  sent,

  /// Se envió un SOS.
  sosSent,

  /// Alguien se quedó atrás.
  behind,
}
