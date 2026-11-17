import 'dart:io';

import 'package:app_links/app_links.dart';
import 'package:frecu/core/constants/cloud_config.dart';
import 'package:frecu/core/logging/app_logger.dart';

/// Enlaces de invitación que abren la app: `frecu://join?…` desde otra
/// app, la cámara del sistema o, en Android, al acercar una etiqueta o el
/// teléfono del anfitrión (NFC), y los enlaces https del punto de
/// encuentro (`join.frecu.app/…`). Incluye el que la abrió.
///
/// Solo en Android e iOS: en otra plataforma (las pruebas) no llega
/// ninguno. Las pruebas reemplazan los enlaces.
class InviteLinksDataSource {
  /// Crea la fuente con el [config] del modo internet (si falta, el de la
  /// compilación); [links] reemplaza a los del sistema en pruebas.
  InviteLinksDataSource({this.links, CloudConfig? config})
    : config = config ?? CloudConfig.fromEnvironment;

  /// Enlaces de prueba; si faltan, los del sistema.
  final Stream<Uri>? links;

  /// Punto de encuentro: sus enlaces `http(s)` también pasan. Sin él, solo
  /// `frecu://join`.
  final CloudConfig config;

  /// Cada enlace de invitación que llega.
  Stream<Uri> watch() {
    final incoming =
        links ??
        (Platform.isAndroid || Platform.isIOS
            ? AppLinks().uriLinkStream
            : const Stream<Uri>.empty());
    return incoming
        .where(
          (uri) =>
              (uri.scheme.toLowerCase() == 'frecu' &&
                  uri.host.toLowerCase() == 'join') ||
              config.isOwnLink(uri),
        )
        .handleError((Object error) => AppLogger.d('Invite links: $error'));
  }
}
