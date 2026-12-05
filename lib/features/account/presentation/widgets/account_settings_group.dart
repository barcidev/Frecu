import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frecu/core/design/fr_theme.dart';
import 'package:frecu/core/design/icons/fr_icon.dart';
import 'package:frecu/core/design/icons/fr_icons.dart';
import 'package:frecu/core/design/widgets/fr_button.dart';
import 'package:frecu/core/design/widgets/fr_sheet.dart';
import 'package:frecu/core/design/widgets/fr_toast.dart';
import 'package:frecu/features/account/presentation/providers/account_provider.dart';
import 'package:frecu/features/account/presentation/widgets/account_sign_in.dart';
import 'package:frecu/features/account/presentation/widgets/sso_buttons.dart';
import 'package:frecu/features/room/presentation/widgets/room_sheets.dart';
import 'package:frecu/features/settings/presentation/widgets/settings_group.dart';
import 'package:frecu/i18n/strings.g.dart';

/// Sección «Cuenta» de Ajustes: sin sesión, entrar; con sesión, quién eres,
/// cerrar sesión y borrar la cuenta (Apple exige que sea fácil de
/// encontrar). Sin cuentas en la compilación no se muestra.
class AccountSettingsSection extends ConsumerWidget {
  /// Crea la sección.
  const AccountSettingsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(accountProvidersProvider).isEmpty) {
      return const SizedBox.shrink();
    }
    final account = ref.watch(accountProvider.select((s) => s.account));
    final copy = t.account;
    final c = context.fr.colors;
    return Column(
      key: const Key('account_settings'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsSectionLabel(copy.section),
        SettingsGroup(
          children: account == null
              ? [
                  SettingsRow(
                    key: const Key('account_settings_sign_in'),
                    title: copy.signInRow,
                    subtitle: copy.signInRowBody,
                    trailing: FrIcon(FrIcons.user, size: 18, color: c.tx3),
                    onPressed: () => unawaited(
                      AccountSignInSheet.show(
                        context,
                        kicker: copy.section,
                        title: copy.stepTitle,
                        message: copy.signInRowBody,
                      ),
                    ),
                  ),
                ]
              : [
                  SettingsRow(
                    title: account.name ?? account.email ?? copy.section,
                    subtitle: account.name == null ? null : account.email,
                    trailing: BrandLogo(
                      provider: account.provider,
                      color: c.tx1,
                    ),
                  ),
                  SettingsRow(
                    key: const Key('account_settings_sign_out'),
                    title: copy.signOut,
                    subtitle: copy.signOutBody,
                    trailing: FrIcon(FrIcons.exit, size: 18, color: c.tx3),
                    onPressed: () => unawaited(_signOut(context, ref)),
                  ),
                  SettingsRow(
                    key: const Key('account_settings_delete'),
                    title: copy.delete,
                    subtitle: copy.deleteBody,
                    trailing: FrIcon(FrIcons.trash, size: 18, color: c.alert),
                    onPressed: () =>
                        unawaited(DeleteAccountSheet.show(context)),
                  ),
                ],
        ),
      ],
    );
  }

  Future<void> _signOut(BuildContext context, WidgetRef ref) async {
    await ref.read(accountProvider.notifier).signOut();
    if (!context.mounted) return;
    showFrToast(
      context,
      FrToast.drawn(icon: FrIcons.check, message: t.account.signedOut),
    );
  }
}

/// Hoja para confirmar «Borrar cuenta»: qué se borra, que no se puede
/// deshacer y que la suscripción se cancela en la tienda.
class DeleteAccountSheet extends ConsumerWidget {
  /// Crea la hoja.
  const DeleteAccountSheet({super.key});

  /// Abre la hoja.
  static Future<void> show(BuildContext context) =>
      showFrSheet<void>(context, builder: (_) => const DeleteAccountSheet());

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final copy = t.account;
    final navigator = Navigator.of(context);
    final deleting = ref.watch(accountProvider.select((s) => s.deleting));
    return SingleChildScrollView(
      child: FrSheet(
        children: [
          RoomSheetHeader(
            kicker: copy.deleteKicker,
            title: copy.deleteTitle,
            message: copy.deleteSheetBody(
              store: Platform.isIOS ? copy.storeApple : copy.storePlay,
            ),
          ),
          FrButton.drawn(
            key: const Key('account_delete_confirm'),
            label: copy.deleteConfirm,
            icon: FrIcons.trash,
            variant: FrButtonVariant.dangerSolid,
            expand: true,
            loading: deleting,
            onPressed: () async {
              final failure = await ref.read(accountProvider.notifier).delete();
              if (!context.mounted) return;
              showFrToast(
                context,
                FrToast.drawn(
                  icon: failure == null ? FrIcons.check : FrIcons.alert,
                  message: failure == null ? copy.deleted : copy.deleteFailed,
                ),
              );
              if (failure == null) unawaited(navigator.maybePop());
            },
          ),
          FrButton.drawn(
            label: copy.cancel,
            variant: FrButtonVariant.ghost,
            expand: true,
            onPressed: deleting ? null : () => unawaited(navigator.maybePop()),
          ),
        ],
      ),
    );
  }
}
