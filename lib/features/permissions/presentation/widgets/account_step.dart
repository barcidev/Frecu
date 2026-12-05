import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frecu/core/design/fr_theme.dart';
import 'package:frecu/core/design/icons/fr_icon.dart';
import 'package:frecu/core/design/icons/fr_icon_data.dart';
import 'package:frecu/core/design/icons/fr_icons.dart';
import 'package:frecu/core/design/widgets/fr_button.dart';
import 'package:frecu/core/design/widgets/fr_scaffold.dart';
import 'package:frecu/core/design/widgets/signal_signature.dart';
import 'package:frecu/core/error/failure.dart';
import 'package:frecu/features/account/domain/entities/auth_provider.dart';
import 'package:frecu/features/account/presentation/providers/account_provider.dart';
import 'package:frecu/features/account/presentation/widgets/account_sign_in.dart';
import 'package:frecu/features/account/presentation/widgets/sso_buttons.dart';
import 'package:frecu/features/permissions/presentation/widgets/onboarding_layout.dart';
import 'package:frecu/features/pro/presentation/pro_links.dart';
import 'package:frecu/i18n/strings.g.dart';

/// Paso opcional de la bienvenida (02 / 04): entrar con Google o Apple para
/// que Pro valga en todos los teléfonos y para abrir frecus por internet.
/// «Ahora no» sigue sin cuenta y no vuelve a preguntar
/// (`accountStep` de `docs/diseno/prototipo/cuenta.js`).
class AccountStep extends ConsumerStatefulWidget {
  /// Crea el paso; [onDone] avanza al nombre, con o sin cuenta.
  const AccountStep({required this.onBack, required this.onDone, super.key});

  /// Vuelve a la bienvenida.
  final VoidCallback onBack;

  /// Avanza al paso del nombre.
  final VoidCallback onDone;

  @override
  ConsumerState<AccountStep> createState() => _AccountStepState();
}

class _AccountStepState extends ConsumerState<AccountStep> {
  AccountFailureReason? _error;

  Future<void> _signIn(AuthProvider provider) async {
    setState(() => _error = null);
    final failure = await ref.read(accountProvider.notifier).signIn(provider);
    if (!mounted) return;
    if (failure == null) {
      widget.onDone();
      return;
    }
    final reason = accountReasonOf(failure);
    if (reason != AccountFailureReason.cancelled) {
      setState(() => _error = reason);
    }
  }

  @override
  Widget build(BuildContext context) {
    final fr = context.fr;
    final copy = t.account;
    final error = _error;
    final signingIn = ref.watch(accountProvider.select((s) => s.signingIn));
    return FrScaffold(
      body: SingleChildScrollView(
        padding: EdgeInsets.only(
          bottom: 300 + MediaQuery.paddingOf(context).bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            OnboardingTopLine(
              stage: OnboardingStage.account,
              onBack: widget.onBack,
            ),
            _DevicesHero(compact: error != null),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  OnboardingKicker(copy.kicker),
                  const SizedBox(height: 12),
                  Text(copy.stepTitle, style: onboardingTitleStyle(fr)),
                  const SizedBox(height: 10),
                  Text(copy.stepLead, style: onboardingMessageStyle(fr)),
                  const SizedBox(height: 18),
                  _Benefit(
                    icon: FrIcons.devices,
                    title: copy.proTitle,
                    body: copy.proBody,
                  ),
                  const SizedBox(height: 14),
                  _Benefit(
                    icon: FrIcons.globe,
                    title: copy.internetTitle,
                    body: copy.internetBody,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      dock: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (error != null) ...[
            AccountSignInError(reason: error),
            const SizedBox(height: 12),
          ],
          SsoButtons(
            providers: ref.watch(accountProvidersProvider),
            signingIn: signingIn,
            onSignIn: (provider) => unawaited(_signIn(provider)),
          ),
          const SizedBox(height: 8),
          FrButton.drawn(
            key: const Key('account_step_not_now'),
            label: copy.notNow,
            variant: FrButtonVariant.ghost,
            expand: true,
            onPressed: signingIn == null ? widget.onDone : null,
          ),
          const SizedBox(height: 4),
          _Legal(),
        ],
      ),
    );
  }
}

/// La misma firma en un iPhone y en un Android, unidas por una línea de
/// señal: tu Frecu en cualquier teléfono.
class _DevicesHero extends StatelessWidget {
  const _DevicesHero({required this.compact});

  /// Más bajo cuando hay un aviso en el dock.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final copy = t.account;
    return SizedBox(
      height: compact ? 120 : 200,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _Phone(label: copy.iphone, compact: compact),
          const _Link(),
          _Phone(label: copy.android, compact: compact),
        ],
      ),
    );
  }
}

class _Phone extends StatelessWidget {
  const _Phone({required this.label, required this.compact});

  final String label;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final fr = context.fr;
    final c = fr.colors;
    return Container(
      width: compact ? 72 : 96,
      height: compact ? 104 : 156,
      decoration: BoxDecoration(
        color: c.bg1,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: c.line2),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SignalSignature(
            name: 'frecu',
            size: compact ? 44 : 64,
            mode: SignatureMode.speak,
            level: 0.35,
          ),
          SizedBox(height: compact ? 8 : 14),
          Text(
            label.toUpperCase(),
            style: fr.type.labelS.copyWith(color: c.tx3),
          ),
        ],
      ),
    );
  }
}

class _Link extends StatelessWidget {
  const _Link();

  @override
  Widget build(BuildContext context) {
    final signal = context.fr.colors.signal;
    return SizedBox(
      width: 64,
      height: 2,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          for (var i = 0; i < 6; i++)
            Container(
              width: 6,
              height: 2,
              color: signal.withValues(alpha: 0.8),
            ),
        ],
      ),
    );
  }
}

class _Benefit extends StatelessWidget {
  const _Benefit({required this.icon, required this.title, required this.body});

  final FrIconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final fr = context.fr;
    final c = fr.colors;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: FrIcon(icon, size: 18, color: c.signalFg),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '$title\n',
                  style: TextStyle(color: c.tx1, fontWeight: FontWeight.w600),
                ),
                TextSpan(text: body),
              ],
            ),
            style: fr.type.body.copyWith(
              color: c.tx2,
              fontSize: 14,
              height: 1.4,
            ),
          ),
        ),
      ],
    );
  }
}

/// «Solo guardamos tu nombre, tu correo y tu Pro. Privacidad».
class _Legal extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final fr = context.fr;
    final c = fr.colors;
    final copy = t.account;
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: '${copy.legal} '),
          TextSpan(
            text: copy.privacy,
            style: TextStyle(
              color: c.tx2,
              decoration: TextDecoration.underline,
              decorationColor: c.tx2,
            ),
            recognizer: TapGestureRecognizer()
              ..onTap = () => unawaited(ProLinks.open(ProLinks.privacy)),
          ),
        ],
      ),
      textAlign: TextAlign.center,
      style: fr.type.bodyS.copyWith(color: c.tx3, fontSize: 11.5, height: 1.45),
    );
  }
}
