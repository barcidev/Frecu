import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frecu/core/design/icons/fr_icons.dart';
import 'package:frecu/core/design/widgets/fr_banner.dart';
import 'package:frecu/core/design/widgets/fr_button.dart';
import 'package:frecu/core/design/widgets/fr_sheet.dart';
import 'package:frecu/core/error/failure.dart';
import 'package:frecu/features/account/domain/entities/auth_provider.dart';
import 'package:frecu/features/account/presentation/providers/account_provider.dart';
import 'package:frecu/features/account/presentation/widgets/sso_buttons.dart';
import 'package:frecu/features/room/presentation/widgets/room_sheets.dart';
import 'package:frecu/i18n/strings.g.dart';

/// Motivo de [failure] si es de la cuenta; si no, `failed`.
AccountFailureReason accountReasonOf(Failure failure) => failure.maybeWhen(
  account: (reason, _) => reason,
  orElse: () => AccountFailureReason.failed,
);

/// Aviso de por qué no se pudo entrar (sin internet o cualquier otro fallo),
/// como en el prototipo (`accountStep({ state })`).
class AccountSignInError extends StatelessWidget {
  /// Crea el aviso del motivo [reason].
  const AccountSignInError({required this.reason, super.key});

  /// Por qué no se pudo entrar.
  final AccountFailureReason reason;

  @override
  Widget build(BuildContext context) {
    final copy = t.account;
    final offline = reason == AccountFailureReason.network;
    final unavailable = reason == AccountFailureReason.unavailable;
    return FrBanner.drawn(
      key: const Key('account_sign_in_error'),
      icon: offline ? FrIcons.globeOff : FrIcons.alert,
      tone: offline || unavailable ? FrBannerTone.warn : FrBannerTone.alert,
      title: offline
          ? copy.noInternetTitle
          : unavailable
          ? copy.unavailableTitle
          : copy.failedTitle,
      message: offline
          ? copy.noInternetBody
          : unavailable
          ? copy.unavailableBody
          : copy.failedBody,
    );
  }
}

/// Hoja para entrar con Google o Apple desde un flujo (Pro, abrir por
/// internet): explica para qué, los dos botones y «Ahora no». Se cierra
/// sola con `true` al entrar.
class AccountSignInSheet extends ConsumerStatefulWidget {
  /// Crea la hoja.
  const AccountSignInSheet({
    required this.kicker,
    required this.title,
    required this.message,
    super.key,
  });

  /// Línea superior.
  final String kicker;

  /// Título.
  final String title;

  /// Para qué sirve entrar aquí.
  final String message;

  /// Abre la hoja; responde si se entró.
  static Future<bool> show(
    BuildContext context, {
    required String kicker,
    required String title,
    required String message,
  }) async =>
      await showFrSheet<bool>(
        context,
        builder: (_) =>
            AccountSignInSheet(kicker: kicker, title: title, message: message),
      ) ??
      false;

  @override
  ConsumerState<AccountSignInSheet> createState() => _AccountSignInSheetState();
}

class _AccountSignInSheetState extends ConsumerState<AccountSignInSheet> {
  AccountFailureReason? _error;

  Future<void> _signIn(AuthProvider provider) async {
    setState(() => _error = null);
    final failure = await ref.read(accountProvider.notifier).signIn(provider);
    if (!mounted) return;
    if (failure == null) {
      unawaited(Navigator.of(context).maybePop(true));
      return;
    }
    final reason = accountReasonOf(failure);
    if (reason != AccountFailureReason.cancelled) {
      setState(() => _error = reason);
    }
  }

  @override
  Widget build(BuildContext context) {
    final navigator = Navigator.of(context);
    final error = _error;
    return SingleChildScrollView(
      child: FrSheet(
        children: [
          RoomSheetHeader(
            kicker: widget.kicker,
            title: widget.title,
            message: widget.message,
          ),
          if (error != null) AccountSignInError(reason: error),
          SsoButtons(
            providers: ref.watch(accountProvidersProvider),
            signingIn: ref.watch(accountProvider.select((s) => s.signingIn)),
            onSignIn: (provider) => unawaited(_signIn(provider)),
          ),
          FrButton.drawn(
            key: const Key('account_sheet_not_now'),
            label: t.account.notNow,
            variant: FrButtonVariant.ghost,
            expand: true,
            onPressed: () => unawaited(navigator.maybePop(false)),
          ),
        ],
      ),
    );
  }
}
