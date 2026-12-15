import 'package:frecu/features/app_update/domain/entities/store_update.dart';
import 'package:frecu/features/app_update/domain/repositories/store_updater.dart';
import 'package:in_app_update/in_app_update.dart';

/// [StoreUpdater] de Google Play con `in_app_update`. Solo funciona con la
/// app instalada desde Play; si no, sus métodos lanzan.
class PlayStoreUpdater implements StoreUpdater {
  /// Crea el actualizador de Play.
  const PlayStoreUpdater();

  @override
  Future<StoreUpdate> check() async {
    final info = await InAppUpdate.checkForUpdate();
    return StoreUpdate(
      available: switch (info.updateAvailability) {
        UpdateAvailability.updateAvailable ||
        UpdateAvailability.developerTriggeredUpdateInProgress => true,
        UpdateAvailability.unknown ||
        UpdateAvailability.updateNotAvailable => false,
      },
      immediateAllowed: info.immediateUpdateAllowed,
      flexibleAllowed: info.flexibleUpdateAllowed,
      downloaded: info.installStatus == InstallStatus.downloaded,
    );
  }

  @override
  Future<StoreUpdateOutcome> performImmediate() async =>
      _outcome(await InAppUpdate.performImmediateUpdate());

  @override
  Future<StoreUpdateOutcome> startFlexible() async =>
      _outcome(await InAppUpdate.startFlexibleUpdate());

  @override
  Future<void> completeFlexible() => InAppUpdate.completeFlexibleUpdate();

  static StoreUpdateOutcome _outcome(AppUpdateResult result) =>
      switch (result) {
        AppUpdateResult.success => StoreUpdateOutcome.accepted,
        AppUpdateResult.userDeniedUpdate => StoreUpdateOutcome.denied,
        AppUpdateResult.inAppUpdateFailed => StoreUpdateOutcome.failed,
      };
}
