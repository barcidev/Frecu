import 'package:flutter/widgets.dart';
import 'package:frecu/core/design/fr_theme.dart';
import 'package:frecu/features/room/domain/entities/room_note.dart';
import 'package:frecu/features/room/presentation/widgets/room_header.dart';
import 'package:frecu/i18n/strings.g.dart';

/// Tarjeta de la nota de la frecu (`.room-h .chip` del prototipo): sus Hz
/// arriba y la nota en Doto con la alteración arriba y la octava abajo. Va en
/// la esquina inferior izquierda de la malla, fuera de la cabecera, para no
/// quitarle ancho al título.
class RoomNoteChip extends StatelessWidget {
  /// Crea la tarjeta de [note].
  const RoomNoteChip({required this.note, super.key});

  /// Nota de la frecu.
  final RoomNote note;

  @override
  Widget build(BuildContext context) {
    final fr = context.fr;
    final name = t.room.noteNames[note.pitchClass];
    final hz = '${note.hz.round()}';
    return Semantics(
      container: true,
      excludeSemantics: true,
      label: t.room.noteChip.label(note: '$name${note.octave}', hz: hz),
      child: Container(
        key: const Key('room_note_chip'),
        width: 64,
        height: 50,
        padding: const EdgeInsets.fromLTRB(8, 5, 8, 5),
        decoration: BoxDecoration(
          color: fr.colors.bg0,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: fr.colors.line2),
        ),
        // Filo de luz arriba (`inset 0 1px 0 var(--spec)`).
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [fr.colors.spec, fr.colors.spec.withValues(alpha: 0)],
            stops: const [0, 0.06],
          ),
        ),
        child: Stack(
          children: [
            Positioned(
              top: 1,
              left: 0,
              child: Text(
                t.room.noteChip.hz(value: hz).toUpperCase(),
                style: fr.type.labelS.copyWith(color: fr.colors.tx3),
              ),
            ),
            Align(
              alignment: Alignment.bottomLeft,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.bottomLeft,
                child: RoomNoteName(note: note),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
