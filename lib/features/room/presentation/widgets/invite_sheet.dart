import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frecu/core/constants/cloud_config.dart';
import 'package:frecu/core/design/fr_theme.dart';
import 'package:frecu/core/design/icons/fr_icon.dart';
import 'package:frecu/core/design/icons/fr_icons.dart';
import 'package:frecu/core/design/widgets/fr_button.dart';
import 'package:frecu/core/design/widgets/fr_sheet.dart';
import 'package:frecu/core/screen/secure_screen.dart';
import 'package:frecu/core/screen/secure_screen_provider.dart';
import 'package:frecu/features/network/domain/entities/wifi_credentials.dart';
import 'package:frecu/features/nfc_invite/presentation/providers/nfc_invite_provider.dart';
import 'package:frecu/features/nfc_invite/presentation/widgets/nfc_write_sheet.dart';
import 'package:frecu/features/room/domain/entities/room.dart';
import 'package:frecu/features/room/domain/entities/room_invite.dart';
import 'package:frecu/features/room/domain/usecases/build_invite_qr.dart';
import 'package:frecu/features/room/presentation/pages/room_nfc_share.dart';
import 'package:frecu/features/room/presentation/providers/room_provider.dart';
import 'package:frecu/features/room/presentation/providers/share_provider.dart';
import 'package:frecu/features/room/presentation/widgets/invite_qr.dart';
import 'package:frecu/features/room/presentation/widgets/room_header.dart';
import 'package:frecu/features/room/presentation/widgets/room_sheets.dart';
import 'package:frecu/i18n/strings.g.dart';

export 'package:frecu/features/room/presentation/widgets/invite_qr.dart';

/// Hoja para invitar a la frecu (`SH.invite` del prototipo): el QR de la
/// invitación y, debajo, la nota, el código de acceso y la IP del anfitrión.
///
/// La invitación solo se expone mientras la hoja está abierta: en Android el
/// teléfono hace de etiqueta NFC ([RoomNfcShare]) solo entonces (y no con la
/// app en segundo plano), y la ventana lleva `FLAG_SECURE` para que el QR no
/// salga en capturas ni en recientes; en iPhone el QR se oculta mientras la
/// pantalla se graba o se duplica ([SecureScreen]).
class InviteSheet extends ConsumerStatefulWidget {
  /// Crea la hoja de [room].
  const InviteSheet({required this.room, super.key});

  /// Frecu a la que se invita.
  final Room room;

  /// Abre la hoja de [room] sobre [context].
  static Future<void> show(BuildContext context, Room room) =>
      showFrSheet<void>(context, builder: (_) => InviteSheet(room: room));

  @override
  ConsumerState<InviteSheet> createState() => _InviteSheetState();
}

class _InviteSheetState extends ConsumerState<InviteSheet> {
  final RoomNfcShare _nfc = RoomNfcShare();
  late final SecureScreen _screen;
  late final AppLifecycleListener _lifecycle;
  StreamSubscription<bool>? _capture;

  /// La pantalla se graba o se duplica (iPhone): el QR no se muestra.
  bool _captured = false;

  Room get room => widget.room;

  @override
  void initState() {
    super.initState();
    _screen = ref.read(secureScreenProvider);
    unawaited(_screen.setSecure(secure: true));
    _capture = _screen.watchCaptured().listen((captured) {
      if (mounted) setState(() => _captured = captured);
    });
    _nfc.start(ref);
    // Con la app en segundo plano el teléfono deja de hacer de etiqueta.
    _lifecycle = AppLifecycleListener(
      onHide: _nfc.stop,
      onShow: () => _nfc.start(ref),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    unawaited(_capture?.cancel());
    _nfc.stop();
    unawaited(_screen.setSecure(secure: false));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fr = context.fr;
    final copy = t.room.sheets.invite;
    final nfc = ref.watch(nfcSupportedProvider).value ?? false;
    final wifi = room.wifi;
    final uri = const BuildInviteQr().buildUri(
      RoomInvite(
        host: room.hostAddress,
        port: room.port,
        roomId: room.id,
        accessCode: room.accessCode,
        note: room.note,
        name: room.name,
        wifi: wifi,
        internetId: room.internetId,
        pin: room.tlsPin,
      ),
    );
    final (:link, :short) = _link(ref);
    final net = copy.internet;
    return SingleChildScrollView(
      child: FrSheet(
        children: [
          if (link != null)
            RoomSheetHeader(
              kicker: net.kicker,
              title: net.title,
              message: net.message,
            )
          else
            RoomSheetHeader(
              kicker: copy.kicker,
              title: copy.title,
              message: wifi == null ? copy.message : copy.messageWifi,
            ),
          Center(
            child: _captured ? const _HiddenInviteQr() : InviteQr(data: uri),
          ),
          _InviteFacts(room: room, internet: link != null),
          if (link != null)
            InviteShareLink(link: link, short: short)
          else ...[
            if (wifi != null) InviteNetwork(wifi: wifi),
            if (nfc) InviteNfc(invite: uri),
            Text(
              copy.footer(list: t.lobby.nearbyRooms),
              textAlign: TextAlign.center,
              style: fr.type.bodyS.copyWith(color: fr.colors.tx3),
            ),
          ],
        ],
      ),
    );
  }

  /// Enlace https de una frecu por internet, si hay punto de encuentro: el
  /// corto si ya tiene alias (puede llegar con la hoja abierta: el de la
  /// frecu activa); si no, el largo de siempre.
  ({Uri? link, bool short}) _link(WidgetRef ref) {
    final internetId = room.internetId;
    final cloud = ref.watch(cloudConfigProvider);
    if (internetId == null || !cloud.isEnabled) {
      return (link: null, short: false);
    }
    final live = ref.watch(roomProvider);
    final alias =
        (live?.internetId == internetId ? live?.alias : null) ?? room.alias;
    if (alias != null) {
      return (link: cloud.shortInviteLink(alias, room.accessCode), short: true);
    }
    final link = cloud.inviteLink(internetId, {
      'c': room.accessCode,
      if (room.note case final note?) 'n': note.semitone.toString(),
      if (room.name.trim().isNotEmpty) 'name': room.name.trim(),
    });
    return (link: link, short: false);
  }
}

/// Lugar del QR mientras la pantalla se graba o se duplica (iPhone): el
/// marco sin el código, con el motivo.
class _HiddenInviteQr extends StatelessWidget {
  const _HiddenInviteQr();

  @override
  Widget build(BuildContext context) {
    final fr = context.fr;
    final c = fr.colors;
    return Container(
      key: const Key('invite_qr_hidden'),
      width: InviteQr.size,
      height: InviteQr.size,
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: c.bg2,
        borderRadius: BorderRadius.circular(34),
        border: Border.all(color: c.line2),
      ),
      alignment: Alignment.center,
      child: Text(
        t.room.sheets.invite.qrHidden,
        textAlign: TextAlign.center,
        style: fr.type.bodyS.copyWith(color: c.tx2),
      ),
    );
  }
}

/// «Compartir enlace» (`.share-box` del prototipo): abre la hoja de
/// compartir del sistema solo con el enlace https de la frecu, que sirve
/// desde cualquier lugar y ya lleva el código, para que los chats armen la
/// tarjeta con su vista previa.
///
/// El enlace corto (`https://join.frecu.app/7KQ2X9#4827`) se lee bajo el
/// botón sin `https://` ni el código (`.share-link`). El largo no se
/// muestra: solo viaja al compartir.
class InviteShareLink extends ConsumerWidget {
  /// Crea el recuadro con el [link] de la frecu; [short] si es el enlace
  /// corto del alias.
  const InviteShareLink({required this.link, this.short = false, super.key});

  /// Enlace https de la invitación.
  final Uri link;

  /// Si [link] es el enlace corto del alias.
  final bool short;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fr = context.fr;
    final copy = t.room.sheets.invite.internet;
    return Column(
      key: const Key('invite_share'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        FrButton.drawn(
          key: const Key('invite_share_button'),
          label: copy.share,
          icon: FrIcons.share,
          expand: true,
          onPressed: () => unawaited(ref.read(shareLinkProvider)(link)),
        ),
        if (short)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 6,
            children: [
              FrIcon(FrIcons.link, size: 16, color: fr.colors.tx3),
              Flexible(
                child: Text(
                  CloudConfig.visibleLink(link.removeFragment()),
                  key: const Key('invite_short_link'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: fr.type.labelS.copyWith(
                    color: fr.colors.tx3,
                    letterSpacing: 0,
                  ),
                ),
              ),
            ],
          ),
      ],
    );
  }
}

/// «También por NFC» (`.nfc-box` del prototipo): en Android, acercar otro
/// teléfono lee la invitación (este hace de etiqueta mientras dura la
/// frecu); en los dos, «Grabar etiqueta» la graba en una etiqueta NFC.
class InviteNfc extends StatelessWidget {
  /// Crea el recuadro de [invite].
  const InviteNfc({required this.invite, super.key});

  /// Invitación (`frecu://join?…`).
  final String invite;

  @override
  Widget build(BuildContext context) {
    final fr = context.fr;
    final c = fr.colors;
    final copy = t.room.sheets.invite;
    final iphone = Theme.of(context).platform == TargetPlatform.iOS;
    return Container(
      key: const Key('invite_nfc'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.bg2,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: c.line1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: c.line2),
                ),
                child: Center(
                  child: FrIcon(FrIcons.nfc, size: 20, color: c.tx2),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      copy.nfcTitle,
                      style: fr.type.body.copyWith(
                        fontWeight: FontWeight.w600,
                        fontVariations: const [FontVariation.weight(600)],
                        color: c.tx1,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      iphone ? copy.nfcMessageTag : copy.nfcMessage,
                      style: fr.type.bodyS.copyWith(color: c.tx3),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Debajo del texto: a su lado lo aplastaba en un teléfono real.
          FrButton.drawn(
            key: const Key('invite_nfc_write'),
            label: copy.nfcWrite,
            icon: FrIcons.nfc,
            variant: FrButtonVariant.secondary,
            size: FrButtonSize.small,
            expand: true,
            onPressed: () => unawaited(NfcWriteSheet.show(context, invite)),
          ),
        ],
      ),
    );
  }
}

/// Ficha de la invitación (`.inv-meta`): nota, código y anfitrión.
class _InviteFacts extends StatelessWidget {
  const _InviteFacts({required this.room, required this.internet});

  final Room room;

  /// Frecu por internet: en vez de la IP, cómo se conectan.
  final bool internet;

  @override
  Widget build(BuildContext context) {
    final fr = context.fr;
    final c = fr.colors;
    final copy = t.room.sheets.invite;
    final note = room.note;
    final big = fr.type.digits.copyWith(
      fontSize: 26,
      height: 0.9,
      color: c.tx1,
    );
    return RoomFacts(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      gap: 6,
      facts: [
        RoomFact(
          flex: 8,
          label: copy.note,
          values: [
            if (note != null)
              RoomNoteName(note: note, size: 26)
            else
              Text(t.lobby.noNote, style: big),
          ],
        ),
        RoomFact(
          flex: 9,
          label: copy.code,
          values: [
            Text(room.accessCode, key: const Key('invite_code'), style: big),
          ],
        ),
        if (internet)
          RoomFact(
            flex: 13,
            label: copy.internet.connection,
            values: [
              Text(
                copy.internet.internet,
                key: const Key('invite_connection'),
                style: fr.type.data.copyWith(color: c.tx1),
              ),
            ],
          )
        else
          RoomFact(
            flex: 13,
            label: copy.host,
            values: [
              Text(
                room.hostAddress,
                key: const Key('invite_host'),
                style: fr.type.data.copyWith(color: c.tx1),
              ),
              Text(
                copy.port(port: room.port).toUpperCase(),
                style: fr.type.labelS.copyWith(color: c.tx3),
              ),
            ],
          ),
      ],
    );
  }
}

/// La red de la frecu bajo la ficha (`.nfc-box` del prototipo de la red de
/// Frecu): su nombre y su clave, por si alguien se une a mano.
class InviteNetwork extends StatelessWidget {
  /// Crea la fila de la red [wifi].
  const InviteNetwork({required this.wifi, super.key});

  /// Red de la frecu.
  final WifiCredentials wifi;

  @override
  Widget build(BuildContext context) {
    final fr = context.fr;
    final c = fr.colors;
    final copy = t.room.sheets.invite;
    final key = wifi.passphrase;
    final data = fr.type.data;
    return DecoratedBox(
      key: const Key('invite_network'),
      decoration: ShapeDecoration(
        color: c.bg1,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: c.line1),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: ShapeDecoration(
                color: c.bg2,
                shape: RoundedSuperellipseBorder(
                  borderRadius: BorderRadius.circular(13),
                  side: BorderSide(color: c.line1),
                ),
              ),
              child: Center(child: FrIcon(FrIcons.hotspot, color: c.signalFg)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 3,
                children: [
                  Text(
                    wifi.ssid,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: data.copyWith(color: c.tx1),
                  ),
                  if (key == null)
                    Text(
                      copy.wifiOpen,
                      style: fr.type.bodyS.copyWith(color: c.tx3),
                    )
                  else
                    Text.rich(
                      TextSpan(
                        text: copy.wifiKey(key: ''),
                        children: [
                          TextSpan(
                            text: key,
                            style: data.copyWith(color: c.tx2, fontSize: 12.5),
                          ),
                        ],
                      ),
                      style: fr.type.bodyS.copyWith(color: c.tx3),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Text(
              copy.byHand.toUpperCase(),
              style: fr.type.labelS.copyWith(color: c.tx3),
            ),
          ],
        ),
      ),
    );
  }
}

/// Celda de una [RoomFacts]: su etiqueta y sus valores.
@immutable
class RoomFact {
  /// Crea la celda; [flex] es su parte del ancho.
  const RoomFact({required this.label, required this.values, this.flex = 1});

  /// Etiqueta, en `labelS` y mayúsculas.
  final String label;

  /// Valores bajo la etiqueta; se achican si la celda queda angosta.
  final List<Widget> values;

  /// Parte del ancho de la ficha.
  final int flex;
}

/// Ficha en celdas `bg1` separadas por 1 px de `line1`, con radio 18
/// (`.inv-meta` y `.stats` del prototipo).
class RoomFacts extends StatelessWidget {
  /// Crea la ficha con [facts].
  const RoomFacts({
    required this.facts,
    this.padding = const EdgeInsets.all(14),
    this.gap = 8,
    super.key,
  });

  /// Celdas, de izquierda a derecha.
  final List<RoomFact> facts;

  /// Relleno de cada celda.
  final EdgeInsets padding;

  /// Separación entre la etiqueta y los valores.
  final double gap;

  @override
  Widget build(BuildContext context) {
    final c = context.fr.colors;
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: c.line1,
          border: Border.all(color: c.line1),
          borderRadius: BorderRadius.circular(18),
        ),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 1,
            children: [for (final fact in facts) _cell(context, fact)],
          ),
        ),
      ),
    );
  }

  Widget _cell(BuildContext context, RoomFact fact) {
    final fr = context.fr;
    return Expanded(
      flex: fact.flex,
      child: ColoredBox(
        color: fr.colors.bg1,
        child: Padding(
          padding: padding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: gap,
            children: [
              Text(
                fact.label.toUpperCase(),
                style: fr.type.labelS.copyWith(color: fr.colors.tx3),
              ),
              for (final value in fact.values)
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: value,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
