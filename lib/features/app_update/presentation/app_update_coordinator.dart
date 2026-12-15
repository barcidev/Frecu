import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:frecu/core/logging/app_logger.dart';
import 'package:frecu/features/app_update/domain/entities/store_update.dart';
import 'package:frecu/features/app_update/domain/entities/update_policy.dart';
import 'package:frecu/features/app_update/domain/repositories/store_updater.dart';
import 'package:frecu/features/app_update/domain/repositories/update_policy_source.dart';

/// Ofrece las versiones nuevas de la tienda dentro de la app (Android),
/// una vez por ejecución, según la [UpdatePolicy] remota:
///
/// - Forzada: la pantalla completa de la tienda; si la persona la cierra,
///   se vuelve a pedir al volver a la app. Si la tienda no la permite, cae
///   en la flexible.
/// - Flexible: la hoja inferior; la versión descargada se instala solo al
///   pasar la app a segundo plano sin una frecu activa, o en el siguiente
///   arranque. Nunca reinicia la app en medio de su uso.
///
/// Nunca hace dos peticiones a la vez y captura todos los errores (la
/// tienda solo responde con la app instalada desde Google Play).
class AppUpdateCoordinator {
  /// Crea el coordinador. [canInstall] dice si se puede reiniciar la app
  /// (sin una frecu activa) e [inBackground] si está en segundo plano.
  AppUpdateCoordinator({
    required this.store,
    required this.policy,
    bool Function()? canInstall,
    bool Function()? inBackground,
    this.listenToLifecycle = true,
  }) : _canInstall = canInstall ?? _always,
       _inBackground = inBackground ?? _bindingInBackground;

  /// La tienda.
  final StoreUpdater store;

  /// La configuración remota.
  final UpdatePolicySource policy;

  /// Si escucha el ciclo de vida de la app (las pruebas llaman a
  /// [onPause] y [onResume] a mano).
  final bool listenToLifecycle;

  final bool Function() _canInstall;
  final bool Function() _inBackground;

  AppLifecycleListener? _lifecycle;
  bool _checked = false;
  bool _busy = false;
  bool _disposed = false;

  /// Hay una versión flexible descargada que espera instalarse.
  bool _downloaded = false;

  /// La persona cerró la actualización forzada: se vuelve a pedir.
  bool _immediatePending = false;

  /// La app volvió a primer plano mientras había una petición en curso.
  bool _resumedWhileBusy = false;

  static bool _always() => true;

  static bool _bindingInBackground() =>
      WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed;

  /// Comprueba la tienda; solo la primera vez que se llama en la ejecución.
  Future<void> checkOnce() async {
    if (_checked || _disposed) return;
    _checked = true;
    if (listenToLifecycle) {
      _lifecycle = AppLifecycleListener(
        onPause: () => unawaited(onPause()),
        onResume: () => unawaited(onResume()),
      );
    }
    await _guard(_check);
  }

  /// La app pasó a segundo plano: instala la versión flexible descargada.
  Future<void> onPause() async {
    if (!_downloaded || _busy || _disposed) return;
    await _guard(_install);
  }

  /// La app volvió a primer plano: vuelve a pedir la forzada si se cerró.
  Future<void> onResume() async {
    if (_disposed) return;
    if (_busy) {
      // La inmediata puede responder «cerrada» después de este aviso.
      _resumedWhileBusy = true;
      return;
    }
    if (_immediatePending) await _guard(_askImmediateAgain);
  }

  /// Deja de escuchar el ciclo de vida.
  void dispose() {
    _disposed = true;
    _lifecycle?.dispose();
    _lifecycle = null;
  }

  Future<void> _check() async {
    final update = await store.check();
    if (update.downloaded) {
      // Descargada en una ejecución anterior: se instala al arrancar.
      _downloaded = true;
      await _install();
      return;
    }
    if (!update.available) return;
    final current = (await policy.fetch()).dataOrNull ?? const UpdatePolicy();
    if (!current.promptEnabled) return;
    await _offer(update, forced: current.forced);
  }

  Future<void> _offer(StoreUpdate update, {required bool forced}) async {
    if (forced && update.immediateAllowed) {
      await _immediate();
    } else if (update.flexibleAllowed) {
      await _flexible();
    }
  }

  Future<void> _immediate() async {
    _resumedWhileBusy = false;
    final outcome = await store.performImmediate();
    _immediatePending = outcome == StoreUpdateOutcome.denied;
    if (outcome == StoreUpdateOutcome.failed) {
      AppLogger.w('Immediate update failed');
    }
  }

  Future<void> _askImmediateAgain() async {
    final update = await store.check();
    if (!update.available) {
      _immediatePending = false;
      return;
    }
    if (!update.immediateAllowed) _immediatePending = false;
    await _offer(update, forced: true);
  }

  Future<void> _flexible() async {
    final outcome = await store.startFlexible();
    if (outcome != StoreUpdateOutcome.accepted) return;
    _downloaded = true;
    // Si la descarga terminó con la app en segundo plano, ya no habrá otra
    // pausa que la instale.
    if (_inBackground()) await _install();
  }

  Future<void> _install() async {
    if (!_canInstall()) return;
    _downloaded = false;
    await store.completeFlexible();
  }

  Future<void> _guard(Future<void> Function() action) async {
    if (_busy) return;
    _busy = true;
    try {
      await action();
    } on Object catch (e) {
      AppLogger.w('In-app update failed: $e');
    } finally {
      _busy = false;
    }
    final resumed = _resumedWhileBusy;
    _resumedWhileBusy = false;
    if (resumed && _immediatePending && !_disposed) {
      await _guard(_askImmediateAgain);
    }
  }
}
