import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frecu/core/result/result.dart';
import 'package:frecu/features/account/presentation/providers/account_provider.dart';
import 'package:frecu/features/pro/data/datasources/pro_cache_datasource.dart';
import 'package:frecu/features/pro/data/repositories/pro_repository_impl.dart';
import 'package:frecu/features/pro/domain/entities/pro_entitlement.dart';
import 'package:frecu/features/pro/domain/entities/pro_offer.dart';
import 'package:frecu/features/pro/domain/entities/pro_plan.dart';
import 'package:frecu/features/pro/domain/repositories/pro_repository.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:shared_preferences/shared_preferences.dart';

part 'pro_provider.freezed.dart';
part 'pro_provider.g.dart';

/// Reloj de Pro; las pruebas lo reemplazan.
@Riverpod(keepAlive: true)
DateTime Function() proClock(Ref ref) => DateTime.now;

/// Repositorio de Frecu Pro: la tienda en Android e iOS; fuera de ellos (y
/// en las pruebas) no hay tienda.
@Riverpod(keepAlive: true)
ProRepository proRepository(Ref ref) {
  if (!Platform.isAndroid && !Platform.isIOS) {
    return const UnavailableProRepository();
  }
  final repository = ProRepositoryImpl(
    store: InAppPurchase.instance,
    cache: ProCacheDataSource(SharedPreferencesAsync()),
    android: Platform.isAndroid,
    clock: ref.watch(proClockProvider),
  );
  ref.onDispose(repository.dispose);
  return repository;
}

/// Frecu Pro visto desde la app: el derecho, los planes a la venta y si hay
/// una compra o restauración en curso.
@Freezed(makeCollectionsUnmodifiable: false)
abstract class ProState with _$ProState {
  /// Crea el estado; por defecto sin Pro ni planes.
  const factory ProState({
    /// El derecho que conoce el teléfono, vigente o no.
    ProEntitlement? entitlement,

    /// Planes a la venta; vacío hasta que responda la tienda.
    @Default(<ProOffer>[]) List<ProOffer> offers,

    /// La tienda no respondió con los planes.
    @Default(false) bool offersFailed,

    /// Hay una compra o restauración en curso.
    @Default(false) bool busy,
  }) = _ProState;

  const ProState._();

  /// La oferta de [plan], o nula.
  ProOffer? offerOf(ProPlan plan) =>
      offers.where((offer) => offer.plan == plan).firstOrNull;
}

/// Resultado de tocar comprar o restaurar.
enum ProOutcome {
  /// La tienda abrió su hoja o respondió.
  done,

  /// No se pudo hablar con la tienda.
  failed,
}

/// Frecu Pro: sigue el derecho de la tienda y compra o restaura.
@Riverpod(keepAlive: true)
class ProNotifier extends _$ProNotifier {
  @override
  ProState build() {
    final subscription = ref
        .watch(proRepositoryProvider)
        .watchEntitlement()
        .listen(
          (entitlement) => _update((s) => s.copyWith(entitlement: entitlement)),
        );
    ref.onDispose(() => unawaited(subscription.cancel()));
    return const ProState();
  }

  void _update(ProState Function(ProState) change) {
    if (ref.mounted) state = change(state);
  }

  /// Pide a la tienda los planes con su precio.
  Future<void> loadOffers() async {
    final result = await ref.read(proRepositoryProvider).offers();
    switch (result) {
      case Success(:final data):
        _update((s) => s.copyWith(offers: data, offersFailed: false));
      case FailureResult():
        _update((s) => s.copyWith(offersFailed: true));
    }
  }

  /// Abre la compra de [plan] en la tienda; con sesión, ligada a la cuenta.
  Future<ProOutcome> buy(ProPlan plan) => _busy(
    () => ref
        .read(proRepositoryProvider)
        .buy(plan, accountToken: ref.read(accountProvider).account?.storeToken),
  );

  /// Restaura las compras de la cuenta de la tienda.
  Future<ProOutcome> restore() =>
      _busy(() => ref.read(proRepositoryProvider).restore());

  Future<ProOutcome> _busy(Future<Result<void>> Function() action) async {
    if (state.busy) return ProOutcome.failed;
    _update((s) => s.copyWith(busy: true));
    final result = await action();
    _update((s) => s.copyWith(busy: false));
    return result is Success ? ProOutcome.done : ProOutcome.failed;
  }
}

/// Si este teléfono tiene Frecu Pro vigente ahora: por su tienda o por la
/// cuenta de Frecu con sesión (Pro comprado en otro teléfono).
@Riverpod(keepAlive: true)
bool isPro(Ref ref) {
  final now = ref.watch(proClockProvider)();
  final entitlement = ref.watch(proProvider).entitlement;
  if (entitlement?.activeAt(now) ?? false) return true;
  final account = ref.watch(accountProvider.select((s) => s.account));
  return account?.hasProAt(now) ?? false;
}
