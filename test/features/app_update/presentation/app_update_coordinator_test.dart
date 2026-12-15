import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/core/error/failure.dart';
import 'package:frecu/core/result/result.dart';
import 'package:frecu/features/app_update/domain/entities/store_update.dart';
import 'package:frecu/features/app_update/domain/entities/update_policy.dart';
import 'package:frecu/features/app_update/domain/repositories/store_updater.dart';
import 'package:frecu/features/app_update/domain/repositories/update_policy_source.dart';
import 'package:frecu/features/app_update/presentation/app_update_coordinator.dart';

/// Tienda falsa: responde [update] y [outcome] y anota cada llamada.
class _Store implements StoreUpdater {
  StoreUpdate update = const StoreUpdate();
  StoreUpdateOutcome outcome = StoreUpdateOutcome.accepted;
  StateError? error;
  Completer<void>? hold;
  final List<String> calls = [];

  @override
  Future<StoreUpdate> check() async {
    calls.add('check');
    if (error case final e?) throw e;
    return update;
  }

  @override
  Future<StoreUpdateOutcome> performImmediate() async {
    calls.add('immediate');
    final answer = outcome;
    await hold?.future;
    return answer;
  }

  @override
  Future<StoreUpdateOutcome> startFlexible() async {
    calls.add('flexible');
    await hold?.future;
    return outcome;
  }

  @override
  Future<void> completeFlexible() async => calls.add('complete');
}

class _Policy implements UpdatePolicySource {
  Result<UpdatePolicy> result = const Result.success(UpdatePolicy());
  int fetches = 0;

  @override
  bool get isAvailable => true;

  @override
  Future<Result<UpdatePolicy>> fetch() async {
    fetches++;
    return result;
  }
}

const _available = StoreUpdate(
  available: true,
  immediateAllowed: true,
  flexibleAllowed: true,
);

void main() {
  late _Store store;
  late _Policy policy;
  late bool canInstall;
  late bool inBackground;

  AppUpdateCoordinator coordinator() => AppUpdateCoordinator(
    store: store,
    policy: policy,
    canInstall: () => canInstall,
    inBackground: () => inBackground,
    listenToLifecycle: false,
  );

  setUp(() {
    store = _Store();
    policy = _Policy();
    canInstall = true;
    inBackground = false;
  });

  test('sin versión nueva no pide la configuración ni ofrece nada', () async {
    await coordinator().checkOnce();
    expect(store.calls, ['check']);
    expect(policy.fetches, 0);
  });

  test('solo comprueba una vez por ejecución', () async {
    final updates = coordinator();
    await updates.checkOnce();
    await updates.checkOnce();
    expect(store.calls, ['check']);
  });

  test('con update_prompt_enabled en false no ofrece nada', () async {
    store.update = _available;
    policy.result = const Result.success(UpdatePolicy(promptEnabled: false));
    await coordinator().checkOnce();
    expect(store.calls, ['check']);
  });

  test('flexible: instala la descarga solo al pasar a segundo plano', () async {
    store.update = _available;
    final updates = coordinator();
    await updates.checkOnce();
    expect(store.calls, ['check', 'flexible']);
    await updates.onResume();
    expect(store.calls, ['check', 'flexible']);
    await updates.onPause();
    expect(store.calls, ['check', 'flexible', 'complete']);
    await updates.onPause();
    expect(store.calls.where((c) => c == 'complete'), hasLength(1));
  });

  test('flexible: nunca instala con una frecu activa', () async {
    store.update = _available;
    canInstall = false;
    final updates = coordinator();
    await updates.checkOnce();
    await updates.onPause();
    expect(store.calls, ['check', 'flexible']);
    canInstall = true;
    await updates.onPause();
    expect(store.calls.last, 'complete');
  });

  test('flexible: si la descarga termina en segundo plano, instala', () async {
    store.update = _available;
    inBackground = true;
    await coordinator().checkOnce();
    expect(store.calls, ['check', 'flexible', 'complete']);
  });

  test('flexible cerrada: no instala nada', () async {
    store
      ..update = _available
      ..outcome = StoreUpdateOutcome.denied;
    final updates = coordinator();
    await updates.checkOnce();
    await updates.onPause();
    expect(store.calls, ['check', 'flexible']);
  });

  test('descargada en una ejecución anterior: instala al arrancar', () async {
    store.update = const StoreUpdate(available: true, downloaded: true);
    await coordinator().checkOnce();
    expect(store.calls, ['check', 'complete']);
    expect(policy.fetches, 0);
  });

  test(
    'forzada: pide la inmediata y la repite al volver si se cerró',
    () async {
      store
        ..update = _available
        ..outcome = StoreUpdateOutcome.denied;
      policy.result = const Result.success(UpdatePolicy(forced: true));
      final updates = coordinator();
      await updates.checkOnce();
      expect(store.calls, ['check', 'immediate']);
      await updates.onResume();
      expect(store.calls, ['check', 'immediate', 'check', 'immediate']);
      store.outcome = StoreUpdateOutcome.accepted;
      await updates.onResume();
      await updates.onResume();
      expect(store.calls.where((c) => c == 'immediate'), hasLength(3));
    },
  );

  test('forzada sin inmediata permitida: cae en la flexible', () async {
    store.update = const StoreUpdate(available: true, flexibleAllowed: true);
    policy.result = const Result.success(UpdatePolicy(forced: true));
    await coordinator().checkOnce();
    expect(store.calls, ['check', 'flexible']);
  });

  test('si la app vuelve mientras la inmediata responde, la repite', () async {
    store
      ..update = _available
      ..outcome = StoreUpdateOutcome.denied
      ..hold = Completer<void>();
    policy.result = const Result.success(UpdatePolicy(forced: true));
    final updates = coordinator();
    final first = updates.checkOnce();
    await pumpEventQueue();
    await updates.onResume();
    expect(store.calls, ['check', 'immediate']);
    final hold = store.hold!;
    store
      ..hold = null
      ..outcome = StoreUpdateOutcome.accepted;
    hold.complete();
    await first;
    expect(store.calls, ['check', 'immediate', 'check', 'immediate']);
  });

  test('sin configuración remota usa la flexible por defecto', () async {
    store.update = _available;
    policy.result = const Result.failure(Failure.network());
    await coordinator().checkOnce();
    expect(store.calls, ['check', 'flexible']);
  });

  test('captura los errores de la tienda', () async {
    store.error = StateError('no instalada desde Play');
    final updates = coordinator();
    await expectLater(updates.checkOnce(), completes);
    await expectLater(updates.onPause(), completes);
  });
}
