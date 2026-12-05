import 'dart:async';
import 'dart:io';

import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frecu/core/design/fr_theme.dart';
import 'package:frecu/core/design/icons/fr_icon_data.dart';
import 'package:frecu/core/design/icons/fr_icons.dart';
import 'package:frecu/core/design/widgets/fr_button.dart';
import 'package:frecu/core/design/widgets/fr_icon_button.dart';
import 'package:frecu/core/design/widgets/fr_scaffold.dart';
import 'package:frecu/core/design/widgets/fr_toast.dart';
import 'package:frecu/features/account/presentation/providers/account_provider.dart';
import 'package:frecu/features/account/presentation/widgets/pro_account_strip.dart';
import 'package:frecu/features/pro/domain/entities/pro_plan.dart';
import 'package:frecu/features/pro/presentation/pro_links.dart';
import 'package:frecu/features/pro/presentation/providers/pro_provider.dart';
import 'package:frecu/features/pro/presentation/widgets/pro_benefits.dart';
import 'package:frecu/features/pro/presentation/widgets/pro_plan_tile.dart';
import 'package:frecu/i18n/strings.g.dart';

/// Planes de Frecu Pro (`ProRoute` del prototipo): beneficios, plan anual o
/// mensual con el precio de la tienda, suscribirse y restaurar.
@RoutePage()
class ProPage extends ConsumerStatefulWidget {
  /// Crea la pantalla.
  const ProPage({super.key});

  @override
  ConsumerState<ProPage> createState() => _ProPageState();
}

class _ProPageState extends ConsumerState<ProPage> {
  ProPlan _plan = ProPlan.annual;

  @override
  void initState() {
    super.initState();
    unawaited(ref.read(proProvider.notifier).loadOffers());
  }

  Future<void> _subscribe() async {
    final outcome = await ref.read(proProvider.notifier).buy(_plan);
    if (!mounted || outcome == ProOutcome.done) return;
    _toast(FrIcons.alert, t.pro.failed);
  }

  Future<void> _restore() async {
    final outcome = await ref.read(proProvider.notifier).restore();
    if (!mounted) return;
    if (outcome == ProOutcome.failed) {
      _toast(FrIcons.alert, t.pro.unavailable);
    } else if (!ref.read(isProProvider)) {
      _toast(FrIcons.info, t.pro.notFound);
    }
  }

  void _toast(FrIconData icon, String message) =>
      showFrToast(context, FrToast.drawn(icon: icon, message: message));

  @override
  Widget build(BuildContext context) {
    // Al pasar a Pro (compra o restauración) agradece y vuelve.
    ref.listen<bool>(isProProvider, (previous, next) {
      if (next && !(previous ?? false)) {
        showFrToast(
          context,
          FrToast.drawn(icon: FrIcons.star, message: t.pro.thanks),
        );
        unawaited(context.router.maybePop());
      }
    });
    // La compra de esta tienda ya es de otra cuenta de Frecu: se avisa.
    ref.listen<String?>(accountProvider.select((s) => s.takenBy), (_, hint) {
      if (hint == null) return;
      ref.read(accountProvider.notifier).dismissTaken();
      unawaited(AccountTakenSheet.show(context, hint));
    });
    final fr = context.fr;
    final state = ref.watch(proProvider);
    final copy = t.pro;
    return FrScaffold(
      dock: _dock(busy: state.busy, ready: state.offerOf(_plan) != null),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
            child: Row(
              children: [
                FrIconButton.drawn(
                  icon: FrIcons.close,
                  semanticLabel: copy.close,
                  variant: FrIconButtonVariant.ghost,
                  onPressed: () => unawaited(context.router.maybePop()),
                ),
                const Spacer(),
                FrButton.drawn(
                  key: const Key('pro_restore'),
                  label: copy.restore,
                  variant: FrButtonVariant.ghost,
                  size: FrButtonSize.small,
                  onPressed: state.busy ? null : () => unawaited(_restore()),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 200),
              children: [
                Text.rich(
                  TextSpan(
                    children: [
                      const TextSpan(text: 'Frecu '),
                      TextSpan(
                        text: 'Pro',
                        style: TextStyle(color: fr.colors.signalFg),
                      ),
                    ],
                  ),
                  semanticsLabel: copy.title,
                  style: fr.type.display.copyWith(color: fr.colors.tx1),
                ),
                const SizedBox(height: 10),
                Text(
                  copy.lead,
                  style: fr.type.body.copyWith(color: fr.colors.tx2),
                ),
                const SizedBox(height: 18),
                const ProBenefits(),
                const SizedBox(height: 22),
                if (ref.watch(accountProvidersProvider).isNotEmpty) ...[
                  const ProAccountStrip(),
                  const SizedBox(height: 10),
                ],
                ..._plans(state),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Los dos planes, o lo que pasa con la tienda.
  List<Widget> _plans(ProState state) {
    final fr = context.fr;
    final copy = t.pro;
    final annual = state.offerOf(ProPlan.annual);
    final monthly = state.offerOf(ProPlan.monthly);
    if (annual == null && monthly == null) {
      return [
        Text(
          state.offersFailed ? copy.unavailable : copy.loading,
          key: const Key('pro_offers_status'),
          style: fr.type.bodyS.copyWith(color: fr.colors.tx3),
        ),
        if (state.offersFailed) ...[
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerLeft,
            child: FrButton.drawn(
              label: copy.retry,
              variant: FrButtonVariant.secondary,
              size: FrButtonSize.small,
              onPressed: () =>
                  unawaited(ref.read(proProvider.notifier).loadOffers()),
            ),
          ),
        ],
      ];
    }
    return [
      if (annual != null)
        ProPlanTile(
          key: const Key('pro_plan_annual'),
          title: copy.annual,
          subtitle: copy.annualSub(price: annual.price),
          price: annual.price,
          selected: _plan == ProPlan.annual,
          onPressed: () => setState(() => _plan = ProPlan.annual),
        ),
      if (annual != null && monthly != null) const SizedBox(height: 10),
      if (monthly != null)
        ProPlanTile(
          key: const Key('pro_plan_monthly'),
          title: copy.monthly,
          subtitle: copy.monthlySub,
          price: monthly.price,
          selected: _plan == ProPlan.monthly,
          onPressed: () => setState(() => _plan = ProPlan.monthly),
        ),
    ];
  }

  /// Suscribirse con el plan elegido y, debajo, la renovación y los enlaces
  /// que exigen las tiendas.
  Widget _dock({required bool busy, required bool ready}) {
    final fr = context.fr;
    final copy = t.pro;
    final small = fr.type.labelS.copyWith(color: fr.colors.tx3);
    final link = small.copyWith(
      color: fr.colors.tx2,
      decoration: TextDecoration.underline,
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FrButton.drawn(
          key: const Key('pro_subscribe'),
          label: _plan == ProPlan.annual
              ? copy.subscribeAnnual
              : copy.subscribeMonthly,
          icon: FrIcons.star,
          expand: true,
          loading: busy,
          onPressed: ready && !busy ? () => unawaited(_subscribe()) : null,
        ),
        const SizedBox(height: 10),
        Text(
          Platform.isIOS ? copy.legalIos : copy.legalAndroid,
          textAlign: TextAlign.center,
          style: small,
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            GestureDetector(
              onTap: () => unawaited(ProLinks.open(ProLinks.terms)),
              child: Text(copy.terms, style: link),
            ),
            Text('  ·  ', style: small),
            GestureDetector(
              onTap: () => unawaited(ProLinks.open(ProLinks.privacy)),
              child: Text(copy.privacy, style: link),
            ),
          ],
        ),
      ],
    );
  }
}
