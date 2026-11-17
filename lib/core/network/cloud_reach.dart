/// Alcance del punto de encuentro (el Worker): sin Wi-Fi ni datos, Android
/// puede conservar una IPv6 de IMS, así que tener direcciones de red no
/// basta para saber si el teléfono llega a la nube.
library;

import 'dart:async';
import 'dart:io';

import 'package:frecu/core/constants/cloud_config.dart';

/// Resolución de nombres (`InternetAddress.lookup` en la app).
typedef HostLookup = Future<List<InternetAddress>> Function(String host);

/// Comprueba si el teléfono alcanza el Worker de [config] resolviendo su
/// host por DNS con un tiempo límite corto.
class CloudReach {
  /// Crea la comprobación; [lookup] y [timeout] se inyectan en pruebas.
  CloudReach(
    this.config, {
    HostLookup? lookup,
    this.timeout = const Duration(seconds: 2),
  }) : _lookup = lookup ?? InternetAddress.lookup;

  /// Punto de encuentro a alcanzar.
  final CloudConfig config;

  final HostLookup _lookup;

  /// Espera máxima de la resolución.
  final Duration timeout;

  /// `true` si el host del Worker resuelve (o es una IP); `false` sin
  /// Worker configurado, si la resolución falla o si se agota el tiempo.
  Future<bool> reachable() async {
    if (!config.isEnabled) return false;
    final host = Uri.tryParse(config.baseUrl)?.host ?? '';
    if (host.isEmpty) return false;
    if (InternetAddress.tryParse(host) != null) return true;
    try {
      final addresses = await _lookup(host).timeout(timeout);
      return addresses.isNotEmpty;
    } on Object {
      return false;
    }
  }
}
