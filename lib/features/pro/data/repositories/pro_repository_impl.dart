import 'dart:async';

import 'package:frecu/core/error/failure.dart';
import 'package:frecu/core/logging/app_logger.dart';
import 'package:frecu/core/result/result.dart';
import 'package:frecu/features/pro/data/datasources/pro_cache_datasource.dart';
import 'package:frecu/features/pro/domain/entities/pro_entitlement.dart';
import 'package:frecu/features/pro/domain/entities/pro_offer.dart';
import 'package:frecu/features/pro/domain/entities/pro_plan.dart';
import 'package:frecu/features/pro/domain/entities/store_purchase.dart';
import 'package:frecu/features/pro/domain/repositories/pro_repository.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

/// Frecu Pro con `in_app_purchase`: Google Play Billing en Android y
/// StoreKit en iOS, sin servidor propio.
///
/// Cómo sabe hasta cuándo vale, sin servidor:
/// - **Android:** Google Play solo devuelve las suscripciones activas. Al
///   abrir la app se restauran en silencio; cada una confirmada vale
///   [ProEntitlement.confirmedWindow] y, si Play responde sin ninguna, se
///   borra el derecho guardado.
/// - **iOS:** StoreKit entrega solo cada renovación al abrir la app. Cada
///   compra o renovación vale su periodo más [ProEntitlement.grace] desde su
///   fecha. Al entrar con cuenta, [syncPurchases] lee las vigentes con
///   StoreKit 2 (`Transaction.currentEntitlements`, sin pedir la cuenta).
class ProRepositoryImpl implements ProRepository {
  /// Crea el repositorio y empieza a escuchar la tienda.
  ProRepositoryImpl({
    required this._store,
    required this._cache,
    required this._android,
    DateTime Function()? clock,
    this._restoreSettle = const Duration(seconds: 3),
  }) : _clock = clock ?? DateTime.now {
    unawaited(_start());
  }

  final InAppPurchase _store;
  final ProCacheDataSource _cache;
  final bool _android;
  final DateTime Function() _clock;
  final Duration _restoreSettle;

  final StreamController<ProEntitlement?> _controller =
      StreamController<ProEntitlement?>.broadcast();
  final StreamController<StorePurchase> _purchaseEvents =
      StreamController<StorePurchase>.broadcast();
  StreamSubscription<List<PurchaseDetails>>? _purchases;
  ProEntitlement? _entitlement;
  bool _loaded = false;

  /// Compras restauradas desde el último [restore], para saber en Android
  /// si Play ya no tiene ninguna activa.
  int _restored = 0;

  Future<void> _start() async {
    try {
      _entitlement = await _cache.read();
    } on Object catch (e, st) {
      AppLogger.w('Could not read the saved Pro entitlement', e, st);
    }
    _loaded = true;
    _emit();
    try {
      _purchases = _store.purchaseStream.listen(
        (purchases) => unawaited(_onPurchases(purchases)),
        onError: (Object e, StackTrace st) =>
            AppLogger.w('Store purchase stream failed', e, st),
      );
      if (_android && await _store.isAvailable()) await _refreshAndroid();
    } on Object catch (e, st) {
      AppLogger.w('Store unavailable', e, st);
    }
  }

  /// Restaura en silencio y, si Play no devuelve ninguna suscripción activa,
  /// borra el derecho guardado.
  Future<void> _refreshAndroid() async {
    _restored = 0;
    await _store.restorePurchases();
    await Future<void>.delayed(_restoreSettle);
    if (_restored == 0 && _entitlement != null) await _set(null);
  }

  @override
  Stream<ProEntitlement?> watchEntitlement() async* {
    if (_loaded) yield _entitlement;
    yield* _controller.stream;
  }

  @override
  Future<Result<List<ProOffer>>> offers() async {
    try {
      if (!await _store.isAvailable()) {
        return const Result.failure(Failure.network(message: 'store'));
      }
      final response = await _store.queryProductDetails({
        for (final plan in ProPlan.values) plan.productId,
      });
      final offers = <ProOffer>[];
      for (final plan in ProPlan.values) {
        final details = response.productDetails
            .where((d) => d.id == plan.productId)
            .firstOrNull;
        if (details != null) {
          offers.add(ProOffer(plan: plan, price: details.price));
        }
      }
      if (offers.isEmpty) {
        return const Result.failure(Failure.network(message: 'no products'));
      }
      return Result.success(offers);
    } on Object catch (e) {
      return Result.failure(Failure.network(message: '$e'));
    }
  }

  @override
  Future<Result<void>> buy(ProPlan plan, {String? accountToken}) async {
    try {
      final response = await _store.queryProductDetails({plan.productId});
      final details = response.productDetails.firstOrNull;
      if (details == null) {
        return const Result.failure(Failure.network(message: 'no product'));
      }
      // `applicationUserName` llega a la tienda como `appAccountToken`
      // (StoreKit 2, debe ser un UUID) u `obfuscatedAccountId` (Play).
      final opened = await _store.buyNonConsumable(
        purchaseParam: PurchaseParam(
          productDetails: details,
          applicationUserName: accountToken,
        ),
      );
      return opened
          ? const Result.success(null)
          : const Result.failure(Failure.unexpected(message: 'not opened'));
    } on Object catch (e) {
      return Result.failure(Failure.unexpected(message: '$e', error: e));
    }
  }

  @override
  Future<Result<void>> restore() async {
    try {
      if (!await _store.isAvailable()) {
        return const Result.failure(Failure.network(message: 'store'));
      }
      if (_android) {
        await _refreshAndroid();
      } else {
        await _store.restorePurchases();
      }
      return const Result.success(null);
    } on Object catch (e) {
      return Result.failure(Failure.network(message: '$e'));
    }
  }

  @override
  Future<void> syncPurchases() async {
    // En Android Play ya se restaura en silencio al abrir y la prueba queda
    // guardada ([lastPurchase]). En iOS, `in_app_purchase_storekit` usa
    // StoreKit 2 por defecto: restaurar lee `Transaction.currentEntitlements`
    // sin pedir la cuenta de Apple (con StoreKit 1 sí la pediría).
    if (_android) return;
    try {
      if (await _store.isAvailable()) await _store.restorePurchases();
    } on Object catch (e, st) {
      AppLogger.w('Could not sync the store purchases', e, st);
    }
  }

  Future<void> _onPurchases(List<PurchaseDetails> purchases) async {
    var best = _entitlement;
    for (final purchase in purchases) {
      final plan = ProPlan.fromProductId(purchase.productID);
      final owned =
          purchase.status == PurchaseStatus.purchased ||
          purchase.status == PurchaseStatus.restored;
      if (plan != null && owned) {
        _restored++;
        final granted = _android
            ? ProEntitlement.confirmed(plan, _clock())
            : ProEntitlement.paid(plan, _paidAt(purchase));
        best = granted.longest(best);
        await _remember(purchase);
      }
      if (purchase.pendingCompletePurchase) {
        try {
          await _store.completePurchase(purchase);
        } on Object catch (e, st) {
          AppLogger.w('Could not complete a purchase', e, st);
        }
      }
    }
    if (best != _entitlement) await _set(best);
  }

  /// Guarda la prueba de [purchase] y la avisa, para vincularla a la cuenta.
  Future<void> _remember(PurchaseDetails purchase) async {
    final StorePurchase proof;
    if (_android) {
      final token = purchase.verificationData.serverVerificationData;
      if (token.isEmpty) return;
      proof = StorePurchase.play(
        productId: purchase.productID,
        purchaseToken: token,
      );
    } else {
      final id = purchase.purchaseID;
      if (id == null || id.isEmpty) return;
      proof = StorePurchase.appStore(
        productId: purchase.productID,
        transactionId: id,
      );
    }
    try {
      await _cache.writePurchase(proof);
    } on Object catch (e, st) {
      AppLogger.w('Could not save the purchase proof', e, st);
    }
    if (!_purchaseEvents.isClosed) _purchaseEvents.add(proof);
  }

  @override
  Stream<StorePurchase> watchPurchases() => _purchaseEvents.stream;

  @override
  Future<StorePurchase?> lastPurchase() async {
    try {
      return await _cache.readPurchase();
    } on Object catch (e, st) {
      AppLogger.w('Could not read the purchase proof', e, st);
      return null;
    }
  }

  /// Fecha de la compra o renovación (milisegundos en texto); sin ella,
  /// ahora.
  DateTime _paidAt(PurchaseDetails purchase) {
    final millis = int.tryParse(purchase.transactionDate ?? '');
    return millis == null
        ? _clock()
        : DateTime.fromMillisecondsSinceEpoch(millis);
  }

  Future<void> _set(ProEntitlement? entitlement) async {
    _entitlement = entitlement;
    _emit();
    try {
      await _cache.write(entitlement);
    } on Object catch (e, st) {
      AppLogger.w('Could not save the Pro entitlement', e, st);
    }
  }

  void _emit() {
    if (!_controller.isClosed) _controller.add(_entitlement);
  }

  /// Deja de escuchar la tienda.
  Future<void> dispose() async {
    await _purchases?.cancel();
    await _controller.close();
    await _purchaseEvents.close();
  }
}

/// Sin tienda (pruebas o escritorio): nunca es Pro ni hay planes.
class UnavailableProRepository implements ProRepository {
  /// Crea el repositorio vacío.
  const UnavailableProRepository();

  @override
  Stream<ProEntitlement?> watchEntitlement() => Stream.value(null);

  @override
  Future<Result<List<ProOffer>>> offers() async =>
      const Result.failure(Failure.network(message: 'store'));

  @override
  Future<Result<void>> buy(ProPlan plan, {String? accountToken}) async =>
      const Result.failure(Failure.network(message: 'store'));

  @override
  Future<void> syncPurchases() async {}

  @override
  Future<Result<void>> restore() async =>
      const Result.failure(Failure.network(message: 'store'));

  @override
  Stream<StorePurchase> watchPurchases() => const Stream.empty();

  @override
  Future<StorePurchase?> lastPurchase() async => null;
}
