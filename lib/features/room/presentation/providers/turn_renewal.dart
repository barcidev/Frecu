import 'dart:async';

import 'package:frecu/core/logging/app_logger.dart';
import 'package:frecu/features/room/domain/entities/ice_server.dart';
import 'package:frecu/features/room/domain/entities/room_status.dart';
import 'package:frecu/features/room/domain/repositories/room_repository.dart';
import 'package:frecu/features/room/domain/repositories/voice_repository.dart';

/// Cada cuánto se renuevan las credenciales TURN de una frecu por internet:
/// el punto de encuentro las da por 15 min (`TURN_TTL_SECONDS = 900`), así
/// que se renuevan con 5 min de margen.
const Duration turnRenewalInterval = Duration(minutes: 10);

/// Renueva las credenciales TURN de la frecu por internet antes de que
/// venzan ([turnRenewalInterval]) y en cada `welcome`.
class TurnRenewal {
  /// Reloj de la renovación periódica.
  Timer? _timer;

  /// Cada `welcome` de la frecu por internet, que también las renueva.
  StreamSubscription<RoomStatus>? _welcomes;

  /// Mientras [active] (la sesión de voz de la frecu por internet), pide
  /// credenciales TURN nuevas con [fetch] cada [turnRenewalInterval] y en
  /// cada `welcome` de [rooms] (al reconectar o al tomar la frecu), y se las
  /// da a [voice] para los enlaces que se creen después; los vivos siguen
  /// igual. Una respuesta sin TURN (el punto de encuentro falló) no
  /// reemplaza las que había.
  void start({
    required RoomRepository rooms,
    required VoiceRepository voice,
    required Future<List<IceServer>> Function() fetch,
    required bool Function() active,
  }) {
    Future<void> renew() async {
      try {
        final servers = await fetch();
        if (active() && _carriesTurn(servers)) {
          voice.useIceServers(servers);
        }
      } on Object catch (error, stackTrace) {
        AppLogger.w('Could not renew the TURN credentials', error, stackTrace);
      }
    }

    _timer = Timer.periodic(turnRenewalInterval, (_) => unawaited(renew()));
    try {
      // `watchStatus` empieza con el estado actual; después, cada
      // `connected` es un `welcome`.
      _welcomes = rooms.watchStatus().skip(1).listen(
        (status) {
          if (status == const RoomStatus.connected()) unawaited(renew());
        },
        onError: (Object error) =>
            AppLogger.w('Room status error while renewing TURN: $error'),
      );
    } on Object catch (error, stackTrace) {
      AppLogger.w('Could not follow the room welcomes', error, stackTrace);
    }
  }

  /// Deja de renovar.
  void stop() {
    _timer?.cancel();
    _timer = null;
    unawaited(_welcomes?.cancel());
    _welcomes = null;
  }

  /// Si [servers] trae algún TURN (`turn:` o `turns:`).
  static bool _carriesTurn(List<IceServer> servers) => servers.any(
    (server) => server.urls.any(
      (url) => url.startsWith('turn:') || url.startsWith('turns:'),
    ),
  );
}
