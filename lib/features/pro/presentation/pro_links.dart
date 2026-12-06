import 'dart:io';

import 'package:frecu/core/logging/app_logger.dart';
import 'package:frecu/features/pro/domain/entities/pro_plan.dart';
import 'package:url_launcher/url_launcher.dart';

/// Enlaces que exigen las tiendas junto a una suscripción.
abstract final class ProLinks {
  /// Política de privacidad publicada.
  static final Uri privacy = Uri.parse('https://frecu.app/privacidad');

  /// Términos de uso: en iOS, el EULA estándar de Apple (el de la ficha del
  /// App Store); en Android, los de Frecu.
  static final Uri terms = Platform.isIOS
      ? Uri.parse(
          'https://www.apple.com/legal/internet-services/itunes/dev/stdeula/',
        )
      : Uri.parse('https://frecu.app/terminos');

  /// Dónde se cancela o cambia la suscripción a [plan] en la tienda.
  static Uri manage(ProPlan? plan) => Platform.isIOS
      ? Uri.parse('https://apps.apple.com/account/subscriptions')
      : Uri.https('play.google.com', '/store/account/subscriptions', {
          'package': 'app.frecu.movil',
          'sku': ?plan?.productId,
        });

  /// Abre [uri] fuera de la app; si no se puede, lo registra.
  static Future<void> open(Uri uri) async {
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } on Object catch (e, st) {
      AppLogger.w('Could not open $uri', e, st);
    }
  }
}
