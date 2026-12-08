import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frecu/core/design/icons/fr_icons.dart';
import 'package:frecu/core/design/widgets/fr_toast.dart';
import 'package:frecu/features/room/domain/entities/participant.dart';
import 'package:frecu/features/share_audio/presentation/providers/share_audio_provider.dart';
import 'package:frecu/features/share_audio/presentation/widgets/shared_audio_limit_sheet.dart';
import 'package:frecu/i18n/strings.g.dart';

/// Avisos del audio compartido en la frecu activa: quién empieza a compartir
/// y el fin del audio compartido gratis.
class RoomShareNotices {
  /// Crea los avisos; [nameOf] y [colorOf] dan el nombre y el color de la
  /// firma de cada persona por su id, [people] las personas de la frecu,
  /// [host] si la persona propia es la anfitriona y [closed] si ya se ve el
  /// cierre.
  RoomShareNotices({
    required this.nameOf,
    required this.colorOf,
    required this.people,
    required this.host,
    required this.closed,
  });

  /// Nombre de una persona de la frecu por su id.
  final String Function(String id) nameOf;

  /// Color de la firma de una persona de la frecu por su id.
  final Color Function(String id) colorOf;

  /// Personas de la frecu (último build).
  final List<Participant> Function() people;

  /// La persona propia es la anfitriona (último build).
  final bool Function() host;

  /// Ya se ve la pantalla de cierre.
  final bool Function() closed;

  /// Nombre de la última persona que compartió audio, para el aviso del
  /// límite (cuando llega, ya dejó de compartir).
  String _lastSharer = '';

  /// Distancia del aviso de compartir al borde de arriba.
  static const double _shareToastTop = 178;

  /// Escucha el audio compartido con [ref] (en el `build`); los avisos se
  /// muestran en [context].
  void listen(BuildContext context, WidgetRef ref) {
    _listenForShare(context, ref);
    _listenForShareLimit(context, ref);
  }

  /// «Nombre empezó a compartir audio» cuando empieza a compartir otra
  /// persona (`.sa-toast` del prototipo, sobre la malla).
  void _listenForShare(BuildContext context, WidgetRef ref) {
    ref.listen<String?>(
      sharedAudioProvider.select((share) => share.theirs?.sharerId),
      (previous, next) {
        if (next == null || next == previous || closed()) return;
        final name = _lastSharer = nameOf(next);
        final size = MediaQuery.sizeOf(context);
        final padding = MediaQuery.paddingOf(context);
        showFrToast(
          context,
          FrToast.signature(
            name: name,
            color: colorOf(next),
            message: t.shareAudio.started(name: name),
          ),
          // A 178 px de arriba, como el prototipo; nunca más abajo que un
          // toast normal.
          bottom: math.max(
            112,
            size.height - padding.vertical - _shareToastTop - 46,
          ),
        );
      },
    );
  }

  /// Se acabó el audio compartido gratis de la frecu: a quien compartía, la
  /// hoja del límite; a quien escuchaba, un aviso corto con el porqué.
  void _listenForShareLimit(BuildContext context, WidgetRef ref) {
    ref.listen<AsyncValue<SharedAudioLimitHit>>(sharedAudioLimitProvider, (
      _,
      next,
    ) {
      final hit = next.value;
      if (hit == null || closed()) return;
      final hostName =
          people().where((p) => p.isHost).firstOrNull?.displayName ?? '';
      if (hit.mine) {
        unawaited(
          SharedAudioLimitSheet.show(context, host: host(), hostName: hostName),
        );
        return;
      }
      final size = MediaQuery.sizeOf(context);
      final padding = MediaQuery.paddingOf(context);
      showFrToast(
        context,
        FrToast.drawn(
          icon: FrIcons.timer,
          message: t.shareAudio.limit.ended(name: _lastSharer),
        ),
        duration: const Duration(seconds: 4),
        bottom: math.max(
          112,
          size.height - padding.vertical - _shareToastTop - 46,
        ),
      );
    });
  }
}
