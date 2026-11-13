// Canal `frecu/share_audio` (épica compartir el audio, corte C4): CUANDO se
// comparte ENTONCES el enlace aparte se negocia con los métodos del contrato
// de C3 y C6 y sus eventos llegan leídos (`ice`, `level`, `stopped`); CUANDO
// se detiene ENTONCES se piden `stop` y `closePeer`.
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/features/share_audio/data/datasources/share_audio_capture_datasource.dart';
import 'package:frecu/features/share_audio/data/datasources/share_audio_channel.dart';
import 'package:frecu/features/share_audio/data/datasources/shared_audio_receiver_datasource.dart';
import 'package:frecu/features/share_audio/data/models/share_audio_event.dart';

void main() {
  late List<List<Object?>> calls;
  late Map<String, Object?> replies;
  late StreamController<Object?> raw;
  late ShareAudioChannel channel;
  late ShareAudioCaptureDataSource capture;
  late SharedAudioReceiverDataSource receiver;

  const iceServers = <Map<String, Object?>>[
    {
      'urls': ['turn:turn.example:3478'],
      'username': 'u',
      'credential': 'c',
    },
  ];

  setUp(() {
    calls = [];
    replies = {};
    raw = StreamController<Object?>.broadcast();
    channel = ShareAudioChannel(
      invoke: (method, arguments) async {
        calls.add([method, arguments]);
        final reply = replies[method];
        if (reply is Exception) throw reply;
        return reply;
      },
      events: raw.stream,
    );
    capture = ShareAudioCaptureDataSource(channel);
    receiver = SharedAudioReceiverDataSource(channel);
  });

  tearDown(() => raw.close());

  test(
    'AC7: supported dice si se puede compartir; sin canal es falso',
    () async {
      replies['supported'] = true;
      expect(await capture.supported(), isTrue);

      replies['supported'] = MissingPluginException();
      expect(await capture.supported(), isFalse);
    },
  );

  test('AC7: start devuelve si se concedió el permiso', () async {
    replies['start'] = true;
    expect(await capture.start(), isTrue);
    replies['start'] = false;
    expect(await capture.start(), isFalse);
    expect(calls.map((c) => c.first), ['start', 'start']);
  });

  test(
    'AC7: la oferta y la respuesta del enlace aparte van con el contrato',
    () async {
      replies['createOffer'] = 'offer-sdp';
      replies['createAnswer'] = 'answer-sdp';

      expect(await capture.createOffer('peer_2', iceServers), 'offer-sdp');
      await capture.setLocalOffer('peer_2', 'tuned-offer');
      await capture.setRemoteAnswer('peer_2', 'remote-answer');
      expect(
        await receiver.createAnswer('peer_1', 'remote-offer', iceServers),
        'answer-sdp',
      );
      await receiver.setLocalAnswer('peer_1', 'tuned-answer');

      expect(calls, [
        [
          'createOffer',
          {'peerId': 'peer_2', 'iceServers': iceServers},
        ],
        [
          'setLocalOffer',
          {'peerId': 'peer_2', 'sdp': 'tuned-offer'},
        ],
        [
          'setRemoteAnswer',
          {'peerId': 'peer_2', 'sdp': 'remote-answer'},
        ],
        [
          'createAnswer',
          {'peerId': 'peer_1', 'sdp': 'remote-offer', 'iceServers': iceServers},
        ],
        [
          'setLocalAnswer',
          {'peerId': 'peer_1', 'sdp': 'tuned-answer'},
        ],
      ]);
    },
  );

  test(
    'AC3: con la política el canal lleva iceTransportPolicy relay',
    () async {
      replies['createOffer'] = 'offer-sdp';
      replies['createAnswer'] = 'answer-sdp';
      final relayCapture = ShareAudioCaptureDataSource(
        channel,
        iceTransportPolicy: 'relay',
      );
      final relayReceiver = SharedAudioReceiverDataSource(
        channel,
        iceTransportPolicy: 'relay',
      );

      await relayCapture.createOffer('peer_2', iceServers);
      await relayReceiver.createAnswer('peer_1', 'remote-offer', iceServers);

      expect(calls, [
        [
          'createOffer',
          {
            'peerId': 'peer_2',
            'iceServers': iceServers,
            'iceTransportPolicy': 'relay',
          },
        ],
        [
          'createAnswer',
          {
            'peerId': 'peer_1',
            'sdp': 'remote-offer',
            'iceServers': iceServers,
            'iceTransportPolicy': 'relay',
          },
        ],
      ]);
    },
  );

  test('AC4: sin la política el canal no la lleva', () async {
    replies['createOffer'] = 'offer-sdp';
    replies['createAnswer'] = 'answer-sdp';

    await capture.createOffer('peer_2', iceServers);
    await receiver.createAnswer('peer_1', 'remote-offer', iceServers);

    for (final call in calls) {
      expect((call.last! as Map).containsKey('iceTransportPolicy'), isFalse);
    }
  });

  test('AC7: sin SDP de vuelta la oferta y la respuesta fallan', () async {
    await expectLater(
      capture.createOffer('peer_2', const []),
      throwsA(isA<StateError>()),
    );
    await expectLater(
      receiver.createAnswer('peer_1', 'remote-offer', const []),
      throwsA(isA<StateError>()),
    );
  });

  test('AC7: candidatos, envío y volumen van con sus argumentos', () async {
    await capture.addIce(
      'peer_2',
      candidate: 'candidate:1',
      sdpMid: '0',
      sdpMLineIndex: 0,
    );
    await receiver.addIce('peer_1', candidate: 'candidate:2');
    await capture.setSending(enabled: false);
    await receiver.setVolume(0.25);
    await receiver.setVolume(1.5);

    expect(calls, [
      [
        'addIce',
        {
          'peerId': 'peer_2',
          'candidate': 'candidate:1',
          'sdpMid': '0',
          'sdpMLineIndex': 0,
        },
      ],
      [
        'addIce',
        {
          'peerId': 'peer_1',
          'candidate': 'candidate:2',
          'sdpMid': null,
          'sdpMLineIndex': null,
        },
      ],
      [
        'setSending',
        {'enabled': false},
      ],
      [
        'setVolume',
        {'volume': 0.25},
      ],
      [
        'setVolume',
        {'volume': 1.0},
      ],
    ]);
  });

  test('AC14: detener pide stop y cerrar cada enlace pide closePeer', () async {
    await capture.closePeer('peer_2');
    await receiver.closePeer('peer_1');
    await capture.stop();

    expect(calls, [
      [
        'closePeer',
        {'peerId': 'peer_2'},
      ],
      [
        'closePeer',
        {'peerId': 'peer_1'},
      ],
      ['stop', null],
    ]);
  });

  test(
    'AC7, AC14: los eventos llegan leídos y los desconocidos se descartan',
    () async {
      final seen = <ShareAudioEvent>[];
      final sub = channel.events.listen(seen.add);

      raw
        ..add({
          'type': 'ice',
          'peerId': 'peer_2',
          'candidate': 'candidate:1',
          'sdpMid': '0',
          'sdpMLineIndex': 0,
        })
        ..add({'type': 'level', 'value': 0.5})
        ..add({'type': 'level', 'value': 1})
        ..add({'type': 'otro'})
        ..add('basura')
        ..add({'type': 'ice'})
        ..add({'type': 'stopped'});
      await Future<void>.delayed(Duration.zero);

      expect(seen, const [
        ShareAudioEvent.ice(
          peerId: 'peer_2',
          candidate: 'candidate:1',
          sdpMid: '0',
          sdpMLineIndex: 0,
        ),
        ShareAudioEvent.level(0.5),
        ShareAudioEvent.level(1),
        ShareAudioEvent.stopped(),
      ]);
      await sub.cancel();
    },
  );
}
