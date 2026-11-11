import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Color;
import 'package:frecu/features/room/data/datasources/foreground_service_datasource.dart';
import 'package:frecu/features/room/presentation/widgets/room_notification_art.dart';

/// SOS sin atender que muestra la tarjeta: de quién ([id], [name]) y, si
/// las dos ubicaciones se comparten, hacia dónde ([where]).
@immutable
class RoomNotificationSos {
  /// Crea el SOS.
  const RoomNotificationSos({required this.id, required this.name, this.where});

  /// Id en la frecu de quien pide ayuda.
  final String id;

  /// Su nombre.
  final String name;

  /// «120 m hacia el noreste», si se sabe.
  final String? where;
}

/// Lo que va a mostrar la tarjeta de la frecu: el contenido sin la
/// carátula, que se dibuja aparte ([art]).
@immutable
class RoomNotificationScene {
  /// Crea la escena.
  const RoomNotificationScene({
    required this.title,
    required this.subtitle,
    required this.accent,
    required this.buttons,
    required this.art,
    this.note,
    this.tapInvites = false,
  });

  /// Título: la frecu o quién pide ayuda.
  final String title;

  /// Subtítulo: lo que dice la isla.
  final String subtitle;

  /// Color del estado.
  final Color accent;

  /// Botones, el del micrófono primero.
  final List<RoomNotificationButton> buttons;

  /// Carátula que dibujar.
  final RoomNotificationArt art;

  /// Nota de la frecu («Sol4»).
  final String? note;

  /// Tocar la tarjeta abre el QR.
  final bool tapInvites;

  /// El contenido para el servicio, con la carátula [png] ya dibujada.
  RoomNotificationContent content(Uint8List? png) => RoomNotificationContent(
    title: title,
    subtitle: subtitle,
    note: note,
    accent: accent.toARGB32(),
    art: png,
    buttons: buttons,
    tapInvites: tapInvites,
  );

  @override
  bool operator ==(Object other) =>
      other is RoomNotificationScene &&
      other.title == title &&
      other.subtitle == subtitle &&
      other.accent == accent &&
      listEquals(other.buttons, buttons) &&
      other.art == art &&
      other.note == note &&
      other.tapInvites == tapInvites;

  @override
  int get hashCode => Object.hash(
    title,
    subtitle,
    accent,
    Object.hashAll(buttons),
    art,
    note,
    tapInvites,
  );
}
