// AC5: CUANDO se leen los mensajes de contrato de `cloud/test/fixtures/protocolo/` (`join` web, `join` de la app, `welcome` y `peer_joined` con un participante web) ENTONCES Dart los decodifica con `client` y `web`, y al codificar un `join` web produce el mismo JSON que su archivo.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/features/room/data/models/signaling_message.dart';

/// Mensaje de contrato compartido con las pruebas del invitado web.
Map<String, dynamic> _fixture(String name) =>
    jsonDecode(File('cloud/test/fixtures/protocolo/$name').readAsStringSync())
        as Map<String, dynamic>;

void main() {
  test('AC5: the web join decodes with its client and encodes to the same '
      'JSON', () {
    final json = _fixture('join_web.json');

    final join = SignalingMessage.fromJson(json) as SignalingJoinMessage;

    expect(join.displayName, 'Sofi');
    expect(join.accessCode, '7788');
    expect(join.protocolVersion, signalingProtocolVersion);
    expect(join.client, JoinClient.web);
    const encoded = SignalingMessage.join(
      displayName: 'Sofi',
      accessCode: '7788',
      client: JoinClient.web,
    );
    expect(jsonDecode(jsonEncode(encoded.toJson())), json);
  });

  test('AC5: the app join has no client and encodes to the same JSON', () {
    final json = _fixture('join_app.json');

    final join = SignalingMessage.fromJson(json) as SignalingJoinMessage;

    expect(join.client, isNull);
    const encoded = SignalingMessage.join(
      displayName: 'Leo',
      accessCode: '7788',
    );
    expect(jsonDecode(jsonEncode(encoded.toJson())), json);
  });

  test('AC5: welcome carries the web participant, and one without the field '
      'is not web', () {
    final welcome = SignalingMessage.fromJson(
      _fixture('welcome_web.json'),
    ) as SignalingWelcomeMessage;

    expect(welcome.peerId, 'peer_3');
    expect(welcome.roomName, 'Ruta');
    final host = welcome.participants.firstWhere((p) => p.id == 'peer_1');
    final web = welcome.participants.firstWhere((p) => p.id == 'peer_3');
    expect(host.isHost, isTrue);
    expect(host.web, isFalse);
    expect(web.web, isTrue);
    expect(web.remote, isTrue);
  });

  test('AC5: peer_joined carries the web participant', () {
    final joined = SignalingMessage.fromJson(
      _fixture('peer_joined_web.json'),
    ) as SignalingPeerJoinedMessage;

    expect(joined.participant.displayName, 'Sofi');
    expect(joined.participant.web, isTrue);
    expect(
      joined.participant.toJson(),
      _fixture('peer_joined_web.json')['participant'],
    );
  });
}
