import 'package:frecu/features/room/domain/entities/participant.dart';

/// Vigila una frecu por internet para notar, al terminar, que quien estaba
/// en ella nunca vio a nadie más aunque la nube los unía (un anfitrión con
/// invitados que nunca aparecieron, o un invitado sin el anfitrión).
///
/// El aviso lleva solo el papel, cuántos invitados abrió la nube, los
/// segundos y cómo terminó: nunca nombres, códigos ni direcciones.
class InternetRoomWatch {
  /// Crea el vigía; [onIssue] recibe el aviso (en la app, `AppLogger.issue`).
  InternetRoomWatch({required this.onIssue, DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  /// Segundos mínimos de un anfitrión con invitados para avisar: antes, el
  /// invitado puede seguir entrando.
  static const hostGraceSeconds = 10;

  /// Recibe el aviso.
  final void Function(String issue) onIssue;

  final DateTime Function() _clock;

  bool _active = false;
  bool _host = false;
  bool _internet = false;
  DateTime? _welcomedAt;
  int _maxOthers = 0;
  int _guests = 0;

  /// Empieza una sesión nueva como anfitrión ([host]) o invitado.
  void begin({required bool host}) {
    _active = true;
    _host = host;
    _internet = false;
    _welcomedAt = null;
    _maxOthers = 0;
    _guests = 0;
  }

  /// La sesión va por internet.
  void internet() => _internet = true;

  /// Llegó el `welcome`: este teléfono está en la frecu.
  void welcomed() => _welcomedAt ??= _clock();

  /// La nube abrió un invitado hacia este anfitrión.
  void guestArrived() => _guests++;

  /// La lista de la frecu cambió; [localId] es este teléfono.
  void participants(List<Participant> participants, String? localId) {
    final others = participants.where((p) => p.id != localId).length;
    if (others > _maxOthers) _maxOthers = others;
  }

  /// La sesión terminó ([how]: por qué). Avisa si nunca se vio a nadie más
  /// y se esperaba ver a alguien.
  void end(String how) {
    if (!_active) return;
    _active = false;
    final welcomedAt = _welcomedAt;
    if (!_internet || welcomedAt == null || _maxOthers > 0) return;
    final seconds = _clock().difference(welcomedAt).inSeconds;
    if (_host && (_guests == 0 || seconds < hostGraceSeconds)) return;
    onIssue(
      'Internet room without the other side: '
      'role=${_host ? 'host' : 'guest'} guests=$_guests '
      'secs=$seconds end=$how',
    );
  }
}
