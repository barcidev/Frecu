import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:frecu/features/room/data/repositories/current_then.dart';
import 'package:frecu/features/room/domain/entities/participant.dart';
import 'package:frecu/features/room/domain/entities/room_note.dart';
import 'package:frecu/features/room/domain/entities/room_reach.dart';
import 'package:frecu/features/room/domain/entities/room_succession.dart';

/// Sucesión de la frecu que lleva este teléfono como anfitrión: el turno,
/// el tipo de frecu y quiénes están, en orden de llegada, con su IP y su
/// hora de llegada. El servidor de señalización la reparte en `room_state`.
class SuccessionLedger {
  int _term = 1;
  RoomReach _reach = RoomReach.local;
  bool _hostOwnsNetwork = false;
  String? _hostAddress;
  String? _internetId;
  String? _hostSecret;
  String? _hostId;
  final Map<String, RoomMember> _members = {};
  final Set<String> _knownAddresses = {};
  final Map<String, String> _heirSecrets = {};
  final Map<String, String> _pins = {};
  final Map<String, String> _peerPins = {};

  /// Si [address] perteneció alguna vez a la sucesión de esta sesión.
  bool knowsAddress(String address) => _knownAddresses.contains(address);

  /// Huella del certificado TLS que anunció quien estuvo en [address] en
  /// esta sesión, o nula.
  String? pinAt(String address) => _pins[address];

  /// Huella del certificado TLS que anunció [peerId] en esta sesión (aunque
  /// ya no esté en la sucesión), o nula.
  String? pinOf(String peerId) => _members[peerId]?.pin ?? _peerPins[peerId];

  /// Resumen SHA-256 en hexadecimal minúsculas de [value].
  static String sha256Hex(String value) =>
      sha256.convert(utf8.encode(value)).toString();

  /// Secreto que corresponde a [peerId] en `room_state`: el secreto maestro
  /// únicamente para el anfitrión vigente, y un secreto de relevo individual
  /// para cada heredero no web.
  String? secretFor(String peerId) {
    if (_hostSecret == null) return null;
    if (peerId == _hostId) return _hostSecret;
    return _heirSecrets[peerId];
  }

  /// Hash SHA-256 del secreto individual de [peerId], o `null` si no es
  /// heredero elegible con secreto asignado.
  String? hashFor(String peerId) {
    final secret = _heirSecrets[peerId];
    return secret == null ? null : sha256Hex(secret);
  }

  /// Hashes SHA-256 de los herederos activos (en orden de llegada, máx. 16).
  List<String> get successorHashes => List<String>.unmodifiable(
    [
      for (final id in _members.keys)
        if (id != _hostId && _heirSecrets[id] != null)
          sha256Hex(_heirSecrets[id]!),
    ].take(16),
  );

  /// Turno vigente del anfitrión.
  int get term => _term;

  /// La frecu sobrevive a la salida del anfitrión, como `Room.handover`.
  bool get handover => _reach == RoomReach.internet || !_hostOwnsNetwork;

  /// Fija cómo es la frecu antes de abrirla: su tipo, si su red la crea el
  /// anfitrión, la IPv4 de su invitación y, por internet, su id y el
  /// secreto de anfitrión.
  void configure({
    required RoomReach reach,
    required bool hostOwnsNetwork,
    String? hostAddress,
    String? internetId,
    String? hostSecret,
    int term = 1,
  }) {
    _term = term;
    _reach = reach;
    _hostOwnsNetwork = hostOwnsNetwork;
    _hostAddress = hostAddress;
    _internetId = internetId;
    _hostSecret = hostSecret;
  }

  /// Suma a [participant] al final de la sucesión. El anfitrión lleva la
  /// IPv4 de la invitación; un invitado, la de su socket local ([address]).
  /// [pin] es la huella del certificado con el que abrirá su servidor.
  /// Quien vuelve a su lugar heredado lo conserva, con su hora de llegada.
  void add(Participant participant, {String? address, String? pin}) {
    if (participant.isHost) {
      _hostId = participant.id;
      _heirSecrets.remove(participant.id);
    } else if (_hostSecret != null) {
      _heirSecrets[participant.id] ??= _newHeirSecret();
    }
    final memberAddress = participant.isHost ? _hostAddress : address;
    final memberPin = pin ?? _members[participant.id]?.pin;
    if (memberPin != null) _peerPins[participant.id] = memberPin;
    _rememberAddress(memberAddress, pin: memberPin);
    _rememberAddress(address, pin: memberPin);
    _members[participant.id] = RoomMember(
      id: participant.id,
      displayName: participant.displayName,
      joinedAt: _members[participant.id]?.joinedAt ?? DateTime.now(),
      address: memberAddress,
      pin: memberPin,
    );
  }

  /// Guarda el lugar heredado de [member] en una frecu que se toma, con su
  /// id y su hora de llegada, hasta que vuelva o se vaya.
  void seed(RoomMember member) {
    _rememberAddress(member.address, pin: member.pin);
    if (member.pin case final pin?) _peerPins[member.id] = pin;
    _members[member.id] = member;
    if (_hostSecret != null && member.id != _hostId) {
      _heirSecrets[member.id] ??= _newHeirSecret();
    }
  }

  /// Saca a [peerId] de la sucesión.
  void remove(String peerId) {
    _members.remove(peerId);
    _heirSecrets.remove(peerId);
  }

  /// Vacía la sucesión al abrir una frecu nueva.
  void clear() {
    _members.clear();
    _knownAddresses.clear();
    _heirSecrets.clear();
    _pins.clear();
    _peerPins.clear();
    _hostId = null;
  }

  static String _newHeirSecret() {
    final rng = Random.secure();
    final buffer = StringBuffer();
    for (var i = 0; i < 16; i++) {
      buffer.write(rng.nextInt(256).toRadixString(16).padLeft(2, '0'));
    }
    return buffer.toString();
  }

  void _rememberAddress(String? address, {String? pin}) {
    if (address == null || address.isEmpty) return;
    _knownAddresses.add(address);
    if (pin != null) _pins[address] = pin;
  }

  /// La sucesión con el estado de la frecu, para `room_state`.
  RoomSuccession snapshot({
    required String name,
    required String accessCode,
    RoomNote? note,
  }) => RoomSuccession(
    term: _term,
    handover: handover,
    name: name,
    accessCode: accessCode,
    note: note,
    reach: _reach,
    internetId: _internetId,
    hostSecret: _hostSecret,
    // El anfitrión primero; los demás, por orden de llegada.
    members: List.unmodifiable([
      ?_members[_hostId],
      for (final member in _members.values)
        if (member.id != _hostId) member,
    ]),
  );
}

/// Frecu que toma este teléfono: su sucesión ([state]), quién la toma
/// ([host]), quién la llevaba ([previous]) y por qué cambió ([reason]:
/// `left` si se la pasó al salir, `lost` si se cayó).
class InheritedRoom {
  /// Crea la frecu heredada.
  const InheritedRoom(
    this.state, {
    required this.host,
    required this.previous,
    this.reason = 'left',
    this.webGuests = const [],
  });

  /// Sucesión y estado heredados.
  final RoomSuccession state;

  /// Id de quien la toma.
  final String host;

  /// Id de quien la llevaba.
  final String previous;

  /// Por qué cambió el anfitrión.
  final String reason;

  /// Invitados desde el navegador que estaban en la frecu: no están en la
  /// sucesión, pero se les guarda el lugar con su id, como a los heredados.
  final List<Participant> webGuests;

  /// A quiénes se guarda lugar: todos menos quien la llevaba.
  Iterable<RoomMember> get seats =>
      state.members.where((member) => member.id != previous);

  /// El lugar de cada invitado web, con su id y su nombre, desde el
  /// navegador y por internet.
  Iterable<Participant> get webSeats => webGuests.map(
    (guest) => Participant(
      id: guest.id,
      displayName: guest.displayName,
      remote: true,
      web: true,
    ),
  );

  /// El mayor número de los ids heredados (`peer_N`), también los de los
  /// invitados web: los nuevos siguen.
  int get lastPeerNumber =>
      [
            for (final member in state.members) member.id,
            for (final guest in webGuests) guest.id,
          ]
          .map((id) => int.tryParse(id.replaceFirst('peer_', '')) ?? 0)
          .fold(0, (a, b) => a > b ? a : b);
}

/// La última sucesión que mandó el anfitrión a este teléfono.
class KnownSuccession {
  final StreamController<RoomSuccession?> _controller =
      StreamController<RoomSuccession?>.broadcast();
  RoomSuccession? _current;

  /// La sucesión vigente, o nula sin frecu o antes del primer `room_state`.
  RoomSuccession? get current => _current;

  /// La sucesión vigente y sus cambios.
  Stream<RoomSuccession?> watch() =>
      currentThen(() => _current, _controller.stream);

  /// Guarda la sucesión que llegó, o la olvida con `null`.
  void update(RoomSuccession? succession) {
    if (succession == _current) return;
    _current = succession;
    if (!_controller.isClosed) _controller.add(succession);
  }

  /// Libera el stream.
  Future<void> dispose() => _controller.close();
}
