import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frecu/core/design/fr_theme.dart';
import 'package:frecu/core/design/icons/fr_icon.dart';
import 'package:frecu/core/design/icons/fr_icons.dart';
import 'package:frecu/core/design/widgets/fr_button.dart';
import 'package:frecu/core/design/widgets/fr_sheet.dart';
import 'package:frecu/features/account/domain/entities/account.dart';
import 'package:frecu/features/account/presentation/providers/account_provider.dart';
import 'package:frecu/features/account/presentation/widgets/account_sign_in.dart';
import 'package:frecu/features/account/presentation/widgets/sso_buttons.dart';
import 'package:frecu/features/room/presentation/widgets/room_sheets.dart';
import 'package:frecu/i18n/strings.g.dart';

/// Abre la hoja para entrar desde Pro («Que tu Pro te siga»).
Future<bool> showProSignInSheet(BuildContext context) {
  final copy = t.account;
  return AccountSignInSheet.show(
    context,
    kicker: copy.signInSheetKicker,
    title: copy.proChipTitle,
    message: copy.proSheetBody(
      store: Platform.isIOS ? copy.storeApple : copy.storePlay,
    ),
  );
}

/// Fila de la cuenta en la pantalla Pro, sobre los planes: sin sesión invita
/// a entrar para que Pro valga en iPhone y Android; con sesión dice en qué
/// cuenta quedará la compra y deja cambiarla. Sin cuentas no se muestra.
class ProAccountStrip extends ConsumerWidget {
  /// Crea la fila.
  const ProAccountStrip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(accountProvidersProvider).isEmpty) {
      return const SizedBox.shrink();
    }
    final account = ref.watch(accountProvider.select((s) => s.account));
    final copy = t.account;
    if (account == null) {
      return _Strip(
        key: const Key('pro_account_sign_in'),
        leading: FrIcon(
          FrIcons.devices,
          size: 18,
          color: context.fr.colors.signalFg,
        ),
        title: copy.proChipTitle,
        subtitle: copy.proChipBody,
        action: FrButton.drawn(
          key: const Key('pro_account_enter'),
          label: copy.signIn,
          variant: FrButtonVariant.secondary,
          size: FrButtonSize.small,
          onPressed: () => unawaited(showProSignInSheet(context)),
        ),
      );
    }
    return _Strip(
      key: const Key('pro_account_signed_in'),
      leading: BrandLogo(
        provider: account.provider,
        color: context.fr.colors.tx1,
      ),
      title: _who(account),
      subtitle: copy.proHere,
      action: FrButton.drawn(
        key: const Key('pro_account_change'),
        label: copy.change,
        variant: FrButtonVariant.ghost,
        size: FrButtonSize.small,
        // La sesión actual sigue hasta entrar con la otra: si la persona
        // cierra la hoja, no queda sin cuenta.
        onPressed: () => unawaited(showProSignInSheet(context)),
      ),
    );
  }

  static String _who(Account account) =>
      account.email ?? account.name ?? t.account.section;
}

class _Strip extends StatelessWidget {
  const _Strip({
    required this.leading,
    required this.title,
    required this.subtitle,
    required this.action,
    super.key,
  });

  final Widget leading;
  final String title;
  final String subtitle;
  final Widget action;

  @override
  Widget build(BuildContext context) {
    final fr = context.fr;
    final c = fr.colors;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
      decoration: BoxDecoration(
        color: c.bg1,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: c.line2),
      ),
      child: Row(
        children: [
          leading,
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: fr.type.body.copyWith(
                    color: c.tx1,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: fr.type.bodyS.copyWith(color: c.tx3, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          action,
        ],
      ),
    );
  }
}

/// Hoja «Este Pro es de otra cuenta»: la compra de esta tienda ya está en
/// otra cuenta de Frecu y no se mueve en silencio.
class AccountTakenSheet extends ConsumerWidget {
  /// Crea la hoja con el correo enmascarado [hint] de la otra cuenta.
  const AccountTakenSheet({required this.hint, super.key});

  /// Correo enmascarado de la otra cuenta (vacío si el servidor no lo dio).
  final String hint;

  /// Abre la hoja y, si la persona eligió entrar con otra cuenta (ya sin
  /// sesión), abre la hoja para entrar.
  static Future<void> show(BuildContext context, String hint) async {
    final other = await showFrSheet<bool>(
      context,
      builder: (_) => AccountTakenSheet(hint: hint),
    );
    if ((other ?? false) && context.mounted) {
      await showProSignInSheet(context);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final copy = t.account;
    final navigator = Navigator.of(context);
    return SingleChildScrollView(
      child: FrSheet(
        children: [
          RoomSheetHeader(
            kicker: copy.takenKicker,
            title: copy.takenTitle,
            message: hint.isEmpty
                ? copy.takenBodyNoHint
                : copy.takenBody(hint: hint),
          ),
          FrButton.drawn(
            key: const Key('account_taken_other'),
            label: copy.otherAccount,
            icon: FrIcons.user,
            variant: FrButtonVariant.secondary,
            expand: true,
            onPressed: () async {
              await ref.read(accountProvider.notifier).signOut();
              await navigator.maybePop(true);
            },
          ),
          FrButton.drawn(
            label: copy.understood,
            variant: FrButtonVariant.ghost,
            expand: true,
            onPressed: () => unawaited(navigator.maybePop()),
          ),
        ],
      ),
    );
  }
}
