import 'dart:async';
import 'dart:io';

import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frecu/app/router/app_router.gr.dart';
import 'package:frecu/core/design/fr_theme.dart';
import 'package:frecu/core/design/icons/fr_icon.dart';
import 'package:frecu/core/design/icons/fr_icons.dart';
import 'package:frecu/core/design/widgets/fr_button.dart';
import 'package:frecu/core/design/widgets/fr_toast.dart';
import 'package:frecu/features/account/domain/entities/account.dart';
import 'package:frecu/features/account/presentation/providers/account_provider.dart';
import 'package:frecu/features/pro/domain/entities/pro_plan.dart';
import 'package:frecu/features/pro/presentation/pro_links.dart';
import 'package:frecu/features/pro/presentation/providers/pro_provider.dart';
import 'package:frecu/i18n/strings.g.dart';

/// Tarjeta de Frecu Pro arriba de Ajustes (`.pro-card` del prototipo): sin
/// Pro lleva a los planes y deja restaurar; con Pro dice el plan, hasta
/// cuándo vale y dónde gestionarlo.
class ProCard extends ConsumerWidget {
  /// Crea la tarjeta.
  const ProCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fr = context.fr;
    final c = fr.colors;
    final pro = ref.watch(isProProvider);
    final state = ref.watch(proProvider);
    final copy = t.pro;
    final now = ref.watch(proClockProvider)();
    final local = state.entitlement;
    final account = ref.watch(accountProvider.select((s) => s.account));
    // Pro de la cuenta cuando este teléfono no lo tiene por su tienda.
    final fromAccount = pro && !(local?.activeAt(now) ?? false)
        ? account?.pro
        : null;
    final plan = fromAccount?.plan ?? local?.plan;
    final validUntil = fromAccount?.expiresAt ?? local?.validUntil;
    final otherStore = fromAccount != null && !_isThisStore(fromAccount.store);
    final monthly = state.offerOf(ProPlan.monthly);
    final body = fr.type.bodyS.copyWith(color: c.tx2);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
      child: DecoratedBox(
        key: const Key('pro_card'),
        decoration: BoxDecoration(
          color: Color.alphaBlend(c.signal.withValues(alpha: .08), c.bg1),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: c.signal.withValues(alpha: .35)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  if (pro)
                    const ProMark()
                  else
                    FrIcon(FrIcons.star, size: 18, color: c.signalFg),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      pro && plan != null
                          ? copy.activeTitle(plan: _planName(plan))
                          : copy.title,
                      style: fr.type.title.copyWith(color: c.tx1),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                pro && validUntil != null
                    ? [
                        copy.activeBody(
                          date: MaterialLocalizations.of(context)
                              .formatMediumDate(validUntil),
                        ),
                        if (otherStore)
                          _otherStore(fromAccount.store)
                        else if (account != null)
                          t.account.proOnAccount,
                      ].join(' ')
                    : [
                        copy.cardBody,
                        if (monthly != null)
                          copy.cardFrom(price: monthly.price),
                      ].join(' '),
                style: body,
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: pro
                    ? [
                        if (!otherStore)
                          FrButton.drawn(
                            key: const Key('pro_manage'),
                            label: copy.manage,
                            variant: FrButtonVariant.secondary,
                            size: FrButtonSize.small,
                            onPressed: () =>
                                unawaited(ProLinks.open(ProLinks.manage(plan))),
                          ),
                      ]
                    : [
                        FrButton.drawn(
                          key: const Key('pro_see_plans'),
                          label: copy.seePlans,
                          size: FrButtonSize.small,
                          onPressed: () =>
                              unawaited(context.router.push(const ProRoute())),
                        ),
                        FrButton.drawn(
                          key: const Key('pro_restore_card'),
                          label: copy.restorePurchases,
                          variant: FrButtonVariant.ghost,
                          size: FrButtonSize.small,
                          loading: state.busy,
                          onPressed: () => unawaited(_restore(context, ref)),
                        ),
                      ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  static bool _isThisStore(ProStore store) =>
      store == (Platform.isIOS ? ProStore.appStore : ProStore.play);

  static String _otherStore(ProStore store) => switch (store) {
    ProStore.appStore => t.account.proFromOtherStore(
      store: t.account.storeNameApple,
      where: t.account.whereApple,
    ),
    ProStore.play => t.account.proFromOtherStore(
      store: t.account.storeNamePlay,
      where: t.account.wherePlay,
    ),
  };

  static String _planName(ProPlan plan) => switch (plan) {
    ProPlan.monthly => t.pro.monthly,
    ProPlan.annual => t.pro.annual,
  };

  Future<void> _restore(BuildContext context, WidgetRef ref) async {
    final outcome = await ref.read(proProvider.notifier).restore();
    if (!context.mounted) return;
    final pro = ref.read(isProProvider);
    showFrToast(
      context,
      FrToast.drawn(
        icon: pro ? FrIcons.star : FrIcons.info,
        message: outcome == ProOutcome.failed
            ? t.pro.unavailable
            : pro
            ? t.pro.restored
            : t.pro.notFound,
      ),
    );
  }
}

/// Marca «PRO» en relleno de señal (`.pro-mark` del prototipo).
class ProMark extends StatelessWidget {
  /// Crea la marca.
  const ProMark({super.key});

  @override
  Widget build(BuildContext context) {
    final fr = context.fr;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: fr.colors.signal,
        borderRadius: BorderRadius.circular(7),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
        child: Text(
          t.pro.mark,
          style: fr.type.labelS.copyWith(
            color: fr.colors.signalInk,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
