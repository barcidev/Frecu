import 'package:flutter/widgets.dart';
import 'package:frecu/core/design/icons/fr_icon.dart';
import 'package:frecu/core/design/icons/fr_icon_data.dart';
import 'package:frecu/core/design/icons/fr_icons.dart';
import 'package:frecu/core/design/tokens/fr_colors.dart';
import 'package:frecu/core/design/widgets/signal_signature.dart';
import 'package:frecu/core/design/widgets/status_island.dart';
import 'package:frecu/features/room/presentation/widgets/room_mesh_scene.dart';
import 'package:frecu/features/room/presentation/widgets/room_talk.dart';
import 'package:frecu/i18n/strings.g.dart';

/// Evento pasajero de la isla (`App.event` del prototipo): alguien se unió
/// o salió, la salida de audio cambió o volvió la conexión. Dura
/// [duration] y manda sobre todo menos la reconexión.
@immutable
class RoomIslandEvent {
  /// [name] se unió; su firma va en [color], el de su lugar.
  const RoomIslandEvent.joined({required this.name, required Color this.color})
    : kind = RoomIslandEventKind.joined,
      icon = null,
      text = null;

  /// [name] salió.
  const RoomIslandEvent.left({required this.name})
    : kind = RoomIslandEventKind.left,
      color = null,
      icon = null,
      text = null;

  /// El audio sale ahora por [name], con el ícono de su ruta.
  const RoomIslandEvent.route({
    required this.name,
    required FrIconData this.icon,
  }) : kind = RoomIslandEventKind.route,
       color = null,
       text = null;

  /// El enlace de voz con [name] llega débil.
  const RoomIslandEvent.weak({required this.name})
    : kind = RoomIslandEventKind.weak,
      color = null,
      icon = null,
      text = null;

  /// [name] mandó el mensaje rápido [text]; su firma va en [color].
  const RoomIslandEvent.message({
    required this.name,
    required Color this.color,
    required String this.text,
  }) : kind = RoomIslandEventKind.message,
       icon = null;

  /// Se envió el mensaje rápido [text].
  const RoomIslandEvent.sent({required String this.text})
    : kind = RoomIslandEventKind.sent,
      name = '',
      color = null,
      icon = null;

  /// [name] se quedó atrás del grupo.
  const RoomIslandEvent.behind({required this.name})
    : kind = RoomIslandEventKind.behind,
      color = null,
      icon = null,
      text = null;

  /// Se envió un SOS al grupo.
  const RoomIslandEvent.sosSent()
    : kind = RoomIslandEventKind.sosSent,
      name = '',
      color = null,
      icon = null,
      text = null;

  /// Volvió la conexión con el anfitrión.
  const RoomIslandEvent.recovered()
    : kind = RoomIslandEventKind.recovered,
      name = '',
      color = null,
      icon = null,
      text = null;

  /// Lo que dura el evento en la isla (2,6 s, como el prototipo).
  static const Duration duration = Duration(milliseconds: 2600);

  /// Qué pasó.
  final RoomIslandEventKind kind;

  /// Persona o ruta del evento.
  final String name;

  /// Color de la firma de quien se unió.
  final Color? color;

  /// Ícono de la ruta de audio.
  final FrIconData? icon;

  /// Texto del mensaje rápido.
  final String? text;

  /// Texto de la isla.
  String get label {
    final texts = t.room.talk.island;
    return switch (kind) {
      RoomIslandEventKind.joined => texts.joined(name: name),
      RoomIslandEventKind.left => texts.left(name: name),
      RoomIslandEventKind.route => texts.route(route: name),
      RoomIslandEventKind.recovered => texts.recovered,
      RoomIslandEventKind.weak => texts.weak(name: name),
      RoomIslandEventKind.message => t.messages.received(
        name: name,
        text: text ?? '',
      ),
      RoomIslandEventKind.sent => t.messages.sent(text: text ?? ''),
      RoomIslandEventKind.sosSent => t.messages.sosSent,
      RoomIslandEventKind.behind => t.location.behind(name: name),
    };
  }

  @override
  bool operator ==(Object other) =>
      other is RoomIslandEvent &&
      other.kind == kind &&
      other.name == name &&
      other.color == color &&
      other.icon == icon &&
      other.text == text;

  @override
  int get hashCode => Object.hash(kind, name, color, icon, text);
}

/// Isla de estado de la frecu activa (`isleFor` del prototipo): una
/// [StatusIsland] centrada en una franja de 44 px.
///
/// Como `isleSync` del prototipo, la reconexión (con la cuenta atrás
/// [retryIn]) o la espera del anfitrión que no responde (con sus segundos
/// [silentFor]) manda sobre el [event] pasajero, y este sobre el resto.
class RoomStatusIsland extends StatelessWidget {
  /// Crea la isla de [talk].
  const RoomStatusIsland({
    required this.talk,
    this.onAirFor,
    this.event,
    this.retryIn,
    this.silentFor,
    this.share,
    super.key,
  });

  /// Estado de habla de la frecu.
  final RoomTalk talk;

  /// Tiempo al aire, si se transmite en PTT.
  final Duration? onAirFor;

  /// Evento pasajero que mostrar, si hay uno.
  final RoomIslandEvent? event;

  /// Segundos para el próximo intento de reconexión.
  final int? retryIn;

  /// Segundos que lleva sin responder el anfitrión.
  final int? silentFor;

  /// Audio compartido, que reemplaza a «En línea» y al micrófono abierto.
  final RoomIslandShare? share;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Align(alignment: Alignment.topCenter, child: _island()),
      ),
    );
  }

  Widget _island() {
    final texts = t.room.talk.island;
    final count = '${talk.count}';
    const max = '$meshSlotCount';
    final speaker = talk.speaker;
    final phase = talk.islandPhase;
    final silence = talk.silence;
    if (silence != null) {
      return StatusIsland.reconnecting(label: silence.islandLabel(silentFor));
    }
    if (phase == IslandPhase.reconnecting) {
      final seconds = retryIn;
      return StatusIsland.reconnecting(
        label: seconds != null && seconds > 0
            ? texts.reconnectingIn(seconds: '$seconds')
            : texts.reconnecting,
      );
    }
    final event = this.event;
    if (event != null) return _eventIsland(event);
    final share = this.share;
    if (share != null && RoomIslandShare.shownIn(phase)) {
      return _shareIsland(share);
    }
    return switch (phase) {
      IslandPhase.connecting => StatusIsland.connecting(
        label: texts.connecting,
      ),
      IslandPhase.onAir => StatusIsland.onAir(
        label: texts.onAir(time: formatOnAir(onAirFor ?? Duration.zero)),
      ),
      IslandPhase.receiving when speaker != null => StatusIsland.receiving(
        name: speaker.name,
        color: meshNodeColor(FrColors.dark, speaker),
        label: texts.receiving(name: speaker.name),
      ),
      IslandPhase.openMic => StatusIsland.online(
        label: texts.openMic(count: count, max: max),
      ),
      IslandPhase.muted => StatusIsland.online(
        label: texts.muted(count: count, max: max),
      ),
      IslandPhase.waiting => StatusIsland.online(label: texts.waiting),
      _ => StatusIsland.online(
        label: texts.online(count: count, max: max),
      ),
    };
  }

  /// La isla del audio compartido: la nota y el tiempo propio, o la firma
  /// de quien comparte en su color.
  static Widget _shareIsland(RoomIslandShare share) {
    final name = share.name;
    final color = share.color;
    if (name == null || color == null) {
      return StatusIsland.sharing(label: share.label);
    }
    return StatusIsland.receiving(name: name, color: color, label: share.label);
  }

  /// La isla del evento pasajero [event].
  static Widget _eventIsland(RoomIslandEvent event) {
    // La señal débil es un aviso: va en ámbar, como reconectando.
    if (event.kind == RoomIslandEventKind.weak ||
        event.kind == RoomIslandEventKind.behind) {
      return StatusIsland(
        label: event.label,
        tone: StatusIslandTone.warn,
        leading: _eventLead(event),
      );
    }
    // El SOS enviado va en rojo, con el punto que parpadea.
    if (event.kind == RoomIslandEventKind.sosSent) {
      return StatusIsland(label: event.label, tone: StatusIslandTone.alert);
    }
    return StatusIsland.event(label: event.label, leading: _eventLead(event));
  }

  /// Lo que va antes del texto del evento; la isla es siempre de noche.
  static Widget? _eventLead(RoomIslandEvent event) {
    const c = FrColors.dark;
    return switch (event.kind) {
      RoomIslandEventKind.joined || RoomIslandEventKind.message =>
        SignalSignature(name: event.name, size: 24, color: event.color),
      RoomIslandEventKind.left => Padding(
        padding: const EdgeInsets.only(left: 4),
        child: FrIcon(FrIcons.exit, size: 16, color: c.tx3),
      ),
      RoomIslandEventKind.route => Padding(
        padding: const EdgeInsets.only(left: 4),
        child: FrIcon(event.icon ?? FrIcons.speaker, size: 16, color: c.signal),
      ),
      RoomIslandEventKind.recovered => Padding(
        padding: const EdgeInsets.only(left: 4),
        child: FrIcon(FrIcons.check, size: 16, color: c.signal),
      ),
      RoomIslandEventKind.weak => Padding(
        padding: const EdgeInsets.only(left: 4),
        child: FrIcon(FrIcons.signal, size: 16, color: c.warn),
      ),
      RoomIslandEventKind.sent => Padding(
        padding: const EdgeInsets.only(left: 4),
        child: FrIcon(FrIcons.check, size: 16, color: c.signal),
      ),
      RoomIslandEventKind.sosSent => null,
      RoomIslandEventKind.behind => Padding(
        padding: const EdgeInsets.only(left: 4),
        child: FrIcon(FrIcons.pin, size: 16, color: c.warn),
      ),
    };
  }
}
