import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frecu/core/design/fr_theme.dart';
import 'package:frecu/core/design/icons/fr_icon.dart';
import 'package:frecu/core/design/icons/fr_icon_data.dart';
import 'package:frecu/core/design/icons/fr_icons.dart';
import 'package:frecu/core/design/widgets/fr_banner.dart';
import 'package:frecu/core/design/widgets/fr_button.dart';
import 'package:frecu/core/design/widgets/fr_sheet.dart';
import 'package:frecu/features/room/presentation/widgets/room_sheets.dart';
import 'package:frecu/features/share_audio/presentation/providers/share_audio_provider.dart';
import 'package:frecu/i18n/strings.g.dart';

/// Nombre de una persona de la frecu por su id.
typedef SharerNameOf = String Function(String peerId);

/// Hoja «Compartir audio» (`shareSheet` de `compartir-audio.js`): qué se
/// oye y qué no, y el botón que pide el permiso de Android.
///
/// Si otra persona ya comparte, dice quién y no deja compartir; si este
/// teléfono ya comparte, ofrece «Detener». Al empezar se cierra; si se
/// cancela el permiso queda igual, y si falla lo dice.
class ShareAudioSheet extends ConsumerStatefulWidget {
  /// Crea la hoja; [nameOf] da el nombre de quien comparte.
  const ShareAudioSheet({required this.nameOf, super.key});

  /// Nombre de quien comparte, por su id.
  final SharerNameOf nameOf;

  /// Abre la hoja sobre [context].
  static Future<void> show(
    BuildContext context, {
    required SharerNameOf nameOf,
  }) => showFrSheet<void>(
    context,
    builder: (_) => ShareAudioSheet(nameOf: nameOf),
  );

  @override
  ConsumerState<ShareAudioSheet> createState() => _ShareAudioSheetState();
}

class _ShareAudioSheetState extends ConsumerState<ShareAudioSheet> {
  /// El último intento de compartir falló.
  bool _failed = false;

  Future<void> _start() async {
    setState(() => _failed = false);
    final navigator = Navigator.of(context);
    final outcome = await ref.read(sharedAudioProvider.notifier).start();
    if (!mounted) return;
    switch (outcome) {
      case ShareAudioOutcome.started:
        await navigator.maybePop();
      case ShareAudioOutcome.cancelled:
      case ShareAudioOutcome.busy:
        break;
      case ShareAudioOutcome.failed:
        setState(() => _failed = true);
    }
  }

  Future<void> _stop() async {
    final navigator = Navigator.of(context);
    await ref.read(sharedAudioProvider.notifier).stop();
    if (mounted) await navigator.maybePop();
  }

  @override
  Widget build(BuildContext context) {
    // Solo lo que pinta: el nivel, las personas y el volumen no la tocan.
    final view = ref.watch(
      sharedAudioProvider.select(
        (s) => (mine: s.mine, sharer: s.theirs?.sharerId, starting: s.starting),
      ),
    );
    final copy = t.shareAudio.sheet;
    final sharer = view.sharer;
    return SingleChildScrollView(
      child: FrSheet(
        children: [
          RoomSheetHeader(
            kicker: copy.kicker,
            title: copy.title,
            message: copy.message,
          ),
          const _ShareAudioList(),
          if (_failed && sharer == null)
            FrBanner.drawn(
              key: const Key('share_audio_failed'),
              icon: FrIcons.cast,
              tone: FrBannerTone.alert,
              title: t.shareAudio.failed,
            ),
          if (sharer != null)
            FrBanner.drawn(
              key: const Key('share_audio_busy'),
              icon: FrIcons.music,
              tone: FrBannerTone.info,
              title: copy.busyTitle(name: widget.nameOf(sharer)),
              message: copy.busyMessage,
            ),
          _action(
            mine: view.mine,
            busy: sharer != null,
            starting: view.starting,
          ),
        ],
      ),
    );
  }

  /// Botón de compartir (o detener, si este teléfono comparte: [mine]) y, si
  /// no comparte otra persona ([busy]), el aviso del permiso debajo.
  Widget _action({
    required bool mine,
    required bool busy,
    required bool starting,
  }) {
    if (mine) {
      return FrButton.drawn(
        key: const Key('share_audio_start'),
        label: t.shareAudio.stop,
        icon: FrIcons.stop,
        variant: FrButtonVariant.secondary,
        expand: true,
        onPressed: _stop,
      );
    }
    final button = FrButton.drawn(
      key: const Key('share_audio_start'),
      label: t.shareAudio.sheet.start,
      icon: FrIcons.cast,
      expand: true,
      loading: starting,
      onPressed: busy ? null : _start,
    );
    if (busy) return button;
    final fr = context.fr;
    return Column(
      spacing: 12,
      children: [
        button,
        Text(
          t.shareAudio.sheet.permission,
          textAlign: TextAlign.center,
          style: fr.type.labelS.copyWith(color: fr.colors.tx3),
        ),
      ],
    );
  }
}

/// Lo que se comparte (marca en la señal) y lo que no (cruz en `tx3`).
class _ShareAudioList extends StatelessWidget {
  const _ShareAudioList();

  @override
  Widget build(BuildContext context) {
    final copy = t.shareAudio.sheet;
    final c = context.fr.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 2, 2, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          _ShareAudioItem(icon: FrIcons.check, color: c.signalFg, copy.shared),
          _ShareAudioItem(icon: FrIcons.close, color: c.tx3, copy.blocked),
          _ShareAudioItem(icon: FrIcons.close, color: c.tx3, copy.notShared),
        ],
      ),
    );
  }
}

/// Una línea de la lista (`.sa-li`): ícono de 16 px y texto en `tx2`.
class _ShareAudioItem extends StatelessWidget {
  const _ShareAudioItem(this.text, {required this.icon, required this.color});

  final String text;
  final FrIconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final fr = context.fr;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 10,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: FrIcon(icon, size: 16, color: color),
        ),
        Expanded(
          child: Text(
            text,
            style: fr.type.body.copyWith(
              fontSize: 14,
              height: 1.4,
              color: fr.colors.tx2,
            ),
          ),
        ),
      ],
    );
  }
}
