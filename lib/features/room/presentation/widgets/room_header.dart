import 'package:flutter/material.dart';
import 'package:frecu/core/design/fr_theme.dart';
import 'package:frecu/core/design/icons/fr_icons.dart';
import 'package:frecu/core/design/widgets/fr_icon_button.dart';
import 'package:frecu/features/room/domain/entities/participant.dart';
import 'package:frecu/features/room/domain/entities/room.dart';
import 'package:frecu/features/room/domain/entities/room_note.dart';
import 'package:frecu/i18n/strings.g.dart';

/// Cómo se ve el botón «Compartir audio» de la cabecera.
enum HeaderShareAudio {
  /// Nadie comparte.
  idle,

  /// Este teléfono comparte: encendido con la señal.
  mine,

  /// Comparte otra persona: apagado, pero sigue abriendo la hoja.
  theirs,
}

/// Cabecera de la frecu activa (`.room-h` del prototipo): el nombre de la
/// frecu con su anfitrión y los botones de compartir audio (si el teléfono
/// puede), mensajes, invitar y salir. La nota no va aquí, para no quitarle
/// ancho al título: la muestra `RoomNoteChip` en la esquina inferior
/// izquierda de la malla.
class RoomHeader extends StatelessWidget {
  /// Crea la cabecera de [room].
  const RoomHeader({
    required this.room,
    required this.participants,
    required this.localParticipantId,
    required this.onInvite,
    required this.onLeave,
    this.onMessages,
    this.onShareAudio,
    this.shareAudio = HeaderShareAudio.idle,
    super.key,
  });

  /// Frecu activa; nula mientras no hay una.
  final Room? room;

  /// Participantes, para saber quién es el anfitrión.
  final List<Participant> participants;

  /// Id de la persona de este teléfono.
  final String? localParticipantId;

  /// Abre la invitación QR; nulo si no hay frecu.
  final VoidCallback? onInvite;

  /// Sale de la frecu.
  final VoidCallback onLeave;

  /// Abre los mensajes rápidos; nulo sin frecu.
  final VoidCallback? onMessages;

  /// Abre la hoja «Compartir audio»; nulo si el teléfono no puede compartir
  /// (iPhone, Android 9 o menos), y entonces no hay cuarto botón.
  final VoidCallback? onShareAudio;

  /// Cómo se ve el botón «Compartir audio».
  final HeaderShareAudio shareAudio;

  @override
  Widget build(BuildContext context) {
    // Sin nombre (anfitrión de una versión anterior), el título genérico.
    final name = room?.name ?? '';
    return SizedBox(
      height: 72,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
        child: Row(
          children: [
            Expanded(
              child: _RoomTitle(
                name: name.isEmpty ? t.room.title : name,
                hostLine: _hostLine(),
              ),
            ),
            const SizedBox(width: 8),
            _buttons(),
          ],
        ),
      ),
    );
  }

  String _hostLine() {
    final me = participants.where((p) => p.id == localParticipantId);
    if (me.isNotEmpty && me.first.isHost) {
      // Quien recibió la frecu de otro anfitrión la lleva.
      return (room?.inherited ?? false)
          ? t.room.header.carrying
          : t.room.header.youAreHost;
    }
    final host = participants.where((p) => p.isHost);
    if (host.isEmpty) return '';
    return t.room.header.hostedBy(name: host.first.displayName);
  }

  Widget _buttons() {
    final onShareAudio = this.onShareAudio;
    // Con el cuarto botón, los cuatro son de 40 px y van más juntos.
    final compact = onShareAudio != null;
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: compact ? 4 : 6,
      children: [
        if (onShareAudio != null)
          FrIconButton.drawn(
            key: const Key('share_audio_button'),
            icon: FrIcons.cast,
            semanticLabel: t.shareAudio.button,
            selected: shareAudio == HeaderShareAudio.mine,
            variant: shareAudio == HeaderShareAudio.theirs
                ? FrIconButtonVariant.muted
                : FrIconButtonVariant.filled,
            compact: true,
            onPressed: onShareAudio,
          ),
        FrIconButton.drawn(
          key: const Key('messages_button'),
          icon: FrIcons.msg,
          semanticLabel: t.messages.button,
          compact: compact,
          onPressed: onMessages,
        ),
        FrIconButton.drawn(
          key: const Key('invite_button'),
          icon: FrIcons.qr,
          semanticLabel: t.room.header.invite,
          compact: compact,
          onPressed: onInvite,
        ),
        FrIconButton.drawn(
          key: const Key('leave_button'),
          icon: FrIcons.exit,
          semanticLabel: t.room.leave,
          variant: FrIconButtonVariant.danger,
          compact: compact,
          onPressed: onLeave,
        ),
      ],
    );
  }
}

/// Nombre de la frecu y, debajo, quién es el anfitrión.
class _RoomTitle extends StatelessWidget {
  const _RoomTitle({required this.name, required this.hostLine});

  final String name;
  final String hostLine;

  @override
  Widget build(BuildContext context) {
    final fr = context.fr;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: fr.type.title.copyWith(
            fontSize: 16.5,
            height: 1.15,
            fontWeight: const FontWeight(660),
            fontVariations: const [
              FontVariation.weight(660),
              FontVariation.width(104),
            ],
            color: fr.colors.tx1,
          ),
        ),
        if (hostLine.isNotEmpty) ...[
          const SizedBox(height: 5),
          Text(
            hostLine.toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: fr.type.labelS.copyWith(color: fr.colors.tx3),
          ),
        ],
      ],
    );
  }
}

/// Nombre de una nota con la alteración en superíndice y la octava en
/// subíndice (`.note` del prototipo), en Doto de [size] px.
class RoomNoteName extends StatelessWidget {
  /// Crea el nombre de [note].
  const RoomNoteName({required this.note, this.size = 22, super.key});

  static final RegExp _accidental = RegExp('[♯♭]');

  /// Nota que se nombra.
  final RoomNote note;

  /// Alto de letra del nombre.
  final double size;

  @override
  Widget build(BuildContext context) {
    final fr = context.fr;
    final name = t.room.noteNames[note.pitchClass];
    final octave = note.octave;
    final accidental = _accidental.firstMatch(name)?.group(0);
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          name.replaceAll(_accidental, ''),
          style: fr.type.digits.copyWith(
            fontSize: size,
            height: 0.9,
            letterSpacing: size * 0.02,
            color: fr.colors.tx1,
          ),
        ),
        if (accidental != null)
          Padding(
            padding: EdgeInsets.only(left: 1, bottom: size * 10 / 22),
            child: Text(
              accidental,
              style: fr.type.label.copyWith(
                fontWeight: FontWeight.w600,
                fontVariations: const [FontVariation.weight(600)],
                letterSpacing: 0,
                height: 1,
                color: fr.colors.tx1,
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 1),
          child: Text(
            '$octave',
            // `.note sub`: 9,5 px, y 8 px en las notas pequeñas.
            style: fr.type.labelS.copyWith(
              fontSize: size > 22 ? 9.5 : 8,
              height: 1,
              color: fr.colors.tx3,
            ),
          ),
        ),
      ],
    );
  }
}
