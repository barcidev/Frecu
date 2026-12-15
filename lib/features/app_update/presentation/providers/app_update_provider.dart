import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:frecu/features/app_update/data/datasources/app_config_datasource.dart';
import 'package:frecu/features/app_update/data/datasources/play_store_updater.dart';
import 'package:frecu/features/app_update/presentation/app_update_coordinator.dart';
import 'package:frecu/features/room/presentation/providers/room_provider.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'app_update_provider.g.dart';

/// Actualización dentro de la app con Google Play: solo en Android; nula en
/// iOS, web y escritorio (y en las pruebas).
@Riverpod(keepAlive: true)
AppUpdateCoordinator? appUpdateCoordinator(Ref ref) {
  if (kIsWeb || !Platform.isAndroid) return null;
  final coordinator = AppUpdateCoordinator(
    store: const PlayStoreUpdater(),
    policy: AppConfigDataSource(config: ref.watch(cloudConfigProvider)),
    // Instalar reinicia la app: nunca con una frecu activa (sigue en
    // segundo plano con el servicio en primer plano).
    canInstall: () => ref.read(roomNotifierProvider) == null,
  );
  ref.onDispose(coordinator.dispose);
  return coordinator;
}
