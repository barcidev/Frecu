import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:frecu/app/router/app_router.gr.dart';
import 'package:frecu/core/design/icons/fr_icons.dart';
import 'package:frecu/core/design/widgets/fr_button.dart';
import 'package:frecu/core/design/widgets/fr_sheet.dart';
import 'package:frecu/features/room/presentation/widgets/room_sheets.dart';
import 'package:frecu/i18n/strings.g.dart';

/// Hoja «Se acabaron los 30 min gratis» para quien compartía
/// (`limitSheet` del prototipo). Al anfitrión le ofrece Pro una vez, con
/// «Ahora no»; a un invitado le explica que depende de quien abrió la frecu,
/// sin botón de compra.
class SharedAudioLimitSheet extends StatelessWidget {
  /// Crea la hoja; [host] si este teléfono abrió la frecu; [hostName] es el
  /// nombre de quien la abrió.
  const SharedAudioLimitSheet({
    required this.host,
    required this.hostName,
    super.key,
  });

  /// Este teléfono abrió la frecu.
  final bool host;

  /// Nombre de quien abrió la frecu.
  final String hostName;

  /// Abre la hoja sobre [context].
  static Future<void> show(
    BuildContext context, {
    required bool host,
    required String hostName,
  }) => showFrSheet<void>(
    context,
    builder: (_) => SharedAudioLimitSheet(host: host, hostName: hostName),
  );

  @override
  Widget build(BuildContext context) {
    final copy = t.shareAudio.limit;
    final navigator = Navigator.of(context);
    return SingleChildScrollView(
      child: FrSheet(
        children: [
          RoomSheetHeader(
            kicker: copy.kicker,
            title: copy.title,
            message: host ? copy.host : copy.guest(name: hostName),
          ),
          if (host) ...[
            FrButton.drawn(
              key: const Key('share_limit_see_pro'),
              label: copy.seePro,
              icon: FrIcons.star,
              expand: true,
              onPressed: () {
                unawaited(navigator.maybePop());
                unawaited(context.router.push(const ProRoute()));
              },
            ),
            FrButton.drawn(
              label: copy.notNow,
              variant: FrButtonVariant.ghost,
              expand: true,
              onPressed: () => unawaited(navigator.maybePop()),
            ),
          ] else
            FrButton.drawn(
              key: const Key('share_limit_ok'),
              label: copy.ok,
              variant: FrButtonVariant.secondary,
              expand: true,
              onPressed: () => unawaited(navigator.maybePop()),
            ),
        ],
      ),
    );
  }
}
