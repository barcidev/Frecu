/// Red local de Frecu: qué interfaz y qué IPv4 cuentan como la red del
/// grupo (Wi-Fi o punto de acceso) y cómo se escribe una IPv4.
///
/// Las funciones son puras: reciben los nombres y las direcciones de las
/// interfaces ([LanInterface]) y no consultan el sistema. Las capas `data`
/// pasan sus `NetworkInterface` con [LanInterface.fromIo].
library;

import 'dart:io';

import 'package:flutter/foundation.dart';

/// Tipo de interfaz que cuenta como red local.
enum LanKind {
  /// Cliente Wi-Fi (o Ethernet): `wlan0`, `en0`, `eth0`…
  wifi,

  /// Punto de acceso de este teléfono: `ap0`, `swlan0`, `softap0` en
  /// Android; `bridge100` en iPhone.
  hotspot,
}

/// Una interfaz de red con sus direcciones IPv4 en texto.
@immutable
class LanInterface {
  /// Crea la interfaz [name] con sus [addresses] IPv4.
  const LanInterface({required this.name, required this.addresses});

  /// Las direcciones IPv4 de [interface] (`dart:io`).
  factory LanInterface.fromIo(NetworkInterface interface) => LanInterface(
    name: interface.name,
    addresses: [
      for (final address in interface.addresses)
        if (address.type == InternetAddressType.IPv4) address.address,
    ],
  );

  /// Nombre del sistema (`wlan0`, `en0`, `pdp_ip0`…).
  final String name;

  /// Direcciones IPv4, como `192.168.43.27`.
  final List<String> addresses;
}

/// IPv4 de la red local elegida y la interfaz en la que está.
@immutable
class LanAddress {
  /// Crea la dirección [address] de [interfaceName].
  const LanAddress({
    required this.address,
    required this.interfaceName,
    required this.kind,
  });

  /// IPv4, como `192.168.43.27`.
  final String address;

  /// Interfaz en la que está.
  final String interfaceName;

  /// Wi-Fi o punto de acceso.
  final LanKind kind;

  @override
  bool operator ==(Object other) =>
      other is LanAddress &&
      other.address == address &&
      other.interfaceName == interfaceName &&
      other.kind == kind;

  @override
  int get hashCode => Object.hash(address, interfaceName, kind);

  @override
  String toString() => 'LanAddress($address, $interfaceName, ${kind.name})';
}

/// Datos móviles, VPN, túneles y enlaces del sistema: nunca son la red del
/// grupo aunque tengan IPv4.
final RegExp _excluded = RegExp(
  '^(lo|pdp_ip|rmnet|rev_rmnet|ccmni|clat|v4-|seth|wwan|radio|utun|ipsec|'
  'tun|tap|ppp|awdl|llw|p2p|dummy|ifb|sit|ip6)',
  caseSensitive: false,
);

/// Punto de acceso de este teléfono, también el de doble banda que Android
/// arma como puente (`ap_br_wlan2`).
final RegExp _hotspot = RegExp(
  r'^((ap|softap|swlan|bridge)\d+|ap_br_(wlan|softap|swlan)\d+)$',
  caseSensitive: false,
);

/// Cliente Wi-Fi (y Ethernet, que también es red local).
final RegExp _wifi = RegExp(
  r'^(wlan|en|eth|mlan|wifi)\d+$',
  caseSensitive: false,
);

/// Interfaces Wi-Fi de Android que también pueden llevar la zona Wi-Fi manual.
final RegExp _wlan = RegExp(r'^wlan\d+$', caseSensitive: false);

/// Tipo de la interfaz [name], o nulo si no cuenta como red local.
///
/// Si [address] está en una interfaz `wlanN` con prefijo típico de zona Wi-Fi
/// de Android (`192.168.43.` o `192.168.49.`), se clasifica como
/// [LanKind.hotspot].
LanKind? lanKindOf(String name, {String? address}) {
  if (_excluded.hasMatch(name)) return null;
  if (_hotspot.hasMatch(name)) return LanKind.hotspot;
  if (!_wifi.hasMatch(name)) return null;
  if (address == null) return LanKind.wifi;
  final octets = _unicastOctets(address.trim());
  if (octets != null && _isAndroidHotspot(name, octets)) {
    return LanKind.hotspot;
  }
  return LanKind.wifi;
}

/// Elige la IPv4 de la red local entre las [interfaces] del teléfono, o nulo
/// si solo hay datos móviles, VPN o ninguna red.
///
/// Solo cuentan las interfaces Wi-Fi y de punto de acceso ([lanKindOf]).
/// Prefiere los rangos privados (10/8, 172.16/12, 192.168/16) sobre los
/// demás y deja las autoasignadas (169.254/16) para el final; a igual rango,
/// el punto de acceso (es la red a la que se unen los demás) y luego el
/// orden del sistema.
///
/// Con [prefer] (la interfaz de la red de la frecu que creó este teléfono),
/// esa interfaz gana si tiene una IPv4 válida: con la red de Frecu al aire
/// el teléfono puede seguir en otra Wi-Fi, que no es la del grupo.
LanAddress? selectLanAddress(
  Iterable<LanInterface> interfaces, {
  String? prefer,
}) {
  final preferred = _preferredAddress(interfaces, prefer);
  if (preferred != null) return preferred;
  return _bestLanAddress(interfaces);
}

LanAddress? _preferredAddress(
  Iterable<LanInterface> interfaces,
  String? prefer,
) {
  if (prefer == null || _excluded.hasMatch(prefer)) return null;
  for (final interface in interfaces) {
    if (interface.name != prefer) continue;
    for (final text in interface.addresses) {
      final octets = _unicastOctets(text);
      if (octets == null) continue;
      final normalized = octets.join('.');
      return LanAddress(
        address: normalized,
        interfaceName: interface.name,
        kind: lanKindOf(interface.name, address: normalized) ?? LanKind.hotspot,
      );
    }
  }
  return null;
}

LanAddress? _bestLanAddress(Iterable<LanInterface> interfaces) {
  LanAddress? best;
  var bestScore = -1;
  for (final interface in interfaces) {
    final baseKind = lanKindOf(interface.name);
    if (baseKind == null) continue;
    for (final text in interface.addresses) {
      final octets = _unicastOctets(text);
      if (octets == null) continue;
      final kind = _addressKind(baseKind, interface.name, octets);
      final score = _rangeScore(octets) * 2 + (kind == LanKind.hotspot ? 1 : 0);
      if (score > bestScore) {
        bestScore = score;
        best = LanAddress(
          address: octets.join('.'),
          interfaceName: interface.name,
          kind: kind,
        );
      }
    }
  }
  return best;
}

LanKind _addressKind(LanKind baseKind, String name, List<int> octets) {
  if (baseKind == LanKind.hotspot || _isAndroidHotspot(name, octets)) {
    return LanKind.hotspot;
  }
  return LanKind.wifi;
}

/// La IPv4 escrita en [text] en su forma corriente (sin espacios ni ceros a
/// la izquierda), o nulo si no es una dirección de anfitrión válida: cuatro
/// números de 0 a 255 separados por puntos, el primero de 1 a 223 y sin ser
/// loopback (127/8).
String? normalizeIpv4(String text) => _unicastOctets(text.trim())?.join('.');

/// Los cuatro números de una IPv4 de otro anfitrión (no `0.x`, ni loopback,
/// ni multidifusión), o nulo.
List<int>? _unicastOctets(String text) {
  final parts = text.split('.');
  if (parts.length != 4) return null;
  final octets = <int>[];
  for (final part in parts) {
    if (part.isEmpty || part.length > 3) return null;
    if (part.codeUnits.any((unit) => unit < 0x30 || unit > 0x39)) return null;
    final value = int.parse(part);
    if (value > 255) return null;
    octets.add(value);
  }
  final first = octets.first;
  if (first == 0 || first == 127 || first >= 224) return null;
  return octets;
}

/// 2 si es privada, 0 si es autoasignada (169.254/16) y 1 en lo demás.
int _rangeScore(List<int> octets) {
  final a = octets[0];
  final b = octets[1];
  if (a == 169 && b == 254) return 0;
  final private =
      a == 10 || (a == 172 && b >= 16 && b <= 31) || (a == 192 && b == 168);
  return private ? 2 : 1;
}

/// Si [name] es `wlanN` con un prefijo típico de zona Wi-Fi de Android
/// (`192.168.43.` o `192.168.49.`).
bool _isAndroidHotspot(String name, List<int> octets) =>
    _wlan.hasMatch(name) &&
    octets[0] == 192 &&
    octets[1] == 168 &&
    (octets[2] == 43 || octets[2] == 49);
