import 'package:frecu/core/result/result.dart';
import 'package:frecu/features/room/domain/entities/participant.dart';
import 'package:frecu/features/room/domain/entities/room.dart';
import 'package:frecu/features/room/domain/entities/room_note.dart';
import 'package:frecu/features/room/domain/entities/room_reach.dart';
import 'package:frecu/features/room/domain/entities/room_status.dart';

/// Contrato del repositorio para la gestión de salas (frecus).
abstract interface class RoomRepository {
  /// Crea una nueva frecu actuando como anfitrión en el puerto especificado.
  ///
  /// Con [reach] local, la frecu solo se abre en la red local; por
  /// internet, solo por el punto de encuentro, sin invitar por la IP.
  Future<Result<Room>> createRoom({
    required String name,
    required String accessCode,
    String? displayName,
    RoomNote? note,
    RoomReach reach = RoomReach.local,
  });

  /// Se une a una frecu existente dada la dirección del anfitrión y
  /// credenciales. Con [pin] (la huella `f` de la invitación) solo acepta el
  /// servidor con ese certificado; sin ella (mDNS o IP a mano), acepta el
  /// primero que vea y lo exige al reconectar.
  Future<Result<Room>> joinRoom({
    required String hostAddress,
    required int port,
    required String accessCode,
    required String displayName,
    String? pin,
  });

  /// Se une a una frecu abierta por internet, por su [internetId], a
  /// través del punto de encuentro.
  Future<Result<Room>> joinInternetRoom({
    required String internetId,
    required String accessCode,
    required String displayName,
  });

  /// Abandona la frecu activa de forma limpia.
  Future<Result<void>> leaveRoom();

  /// Stream reactivo de la lista de participantes de la frecu: empieza con
  /// la lista actual, así quien la mira después del `welcome` no la pierde.
  /// Quienes ya estaban van antes que quien llega.
  Stream<List<Participant>> watchParticipants();

  /// Stream reactivo del estado de la frecu: empieza con el estado actual.
  Stream<RoomStatus> watchStatus();

  /// Id que el anfitrión asignó a este teléfono en la última bienvenida
  /// (cambia al reconectar), o `null` sin frecu activa.
  String? get localParticipantId;

  /// Obtiene la dirección IP local de la interfaz de red activa.
  Future<String?> getLocalIpAddress();
}
