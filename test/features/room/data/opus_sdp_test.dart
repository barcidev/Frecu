// AC1: CUANDO se crea una oferta o una respuesta con Opus ENTONCES la descripción local y la que se envía llevan en el `a=fmtp` de Opus `maxaveragebitrate=48000`, `maxplaybackrate=48000`, `useinbandfec=1`, `stereo=0` y `usedtx=1`, conservan los demás parámetros y no cambian otros códecs ni los saltos de línea.
// AC2: CUANDO el SDP trae Opus sin línea `a=fmtp` ENTONCES se añade una tras su `a=rtpmap`; CUANDO no trae Opus ENTONCES queda igual; aplicarlo dos veces da lo mismo que una.
import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/features/room/data/datasources/opus_sdp.dart';

const _rates = 'maxaveragebitrate=48000;maxplaybackrate=48000';
const _voice = '$_rates;useinbandfec=1;stereo=0;usedtx=1';

String _sdp(List<String> lines, {String eol = '\r\n'}) =>
    '${lines.join(eol)}$eol';

const _head = [
  'v=0',
  'o=- 4611 2 IN IP4 127.0.0.1',
  's=-',
  't=0 0',
  'm=audio 9 UDP/TLS/RTP/SAVPF 111 63 9 0 8 126',
  'c=IN IP4 0.0.0.0',
];

void main() {
  test('AC1: fusiona los parámetros de voz en el fmtp de Opus y conserva '
      'los demás, otros códecs y los saltos CRLF', () {
    final sdp = _sdp([
      ..._head,
      'a=rtpmap:111 opus/48000/2',
      'a=rtcp-fb:111 transport-cc',
      'a=fmtp:111 minptime=10;useinbandfec=0;stereo=1',
      'a=rtpmap:63 red/48000/2',
      'a=fmtp:63 111/111',
      'a=rtpmap:9 G722/8000',
      'a=rtpmap:126 telephone-event/8000',
    ]);

    final tuned = tuneOpus(sdp);

    expect(
      tuned,
      _sdp([
        ..._head,
        'a=rtpmap:111 opus/48000/2',
        'a=rtcp-fb:111 transport-cc',
        'a=fmtp:111 minptime=10;useinbandfec=1;stereo=0;$_rates;usedtx=1',
        'a=rtpmap:63 red/48000/2',
        'a=fmtp:63 111/111',
        'a=rtpmap:9 G722/8000',
        'a=rtpmap:126 telephone-event/8000',
      ]),
    );
  });

  test('AC1: sobrescribe valores distintos y respeta los saltos LF', () {
    final sdp = _sdp([
      ..._head,
      'a=rtpmap:109 OPUS/48000/2',
      'a=fmtp:109 maxaveragebitrate=20000;maxplaybackrate=16000',
    ], eol: '\n');

    final tuned = tuneOpus(sdp);

    expect(tuned.contains('\r'), isFalse);
    expect(
      tuned,
      _sdp([
        ..._head,
        'a=rtpmap:109 OPUS/48000/2',
        'a=fmtp:109 $_voice',
      ], eol: '\n'),
    );
  });

  test('AC2: añade el fmtp de Opus tras su rtpmap cuando falta', () {
    final sdp = _sdp([
      ..._head,
      'a=rtpmap:111 opus/48000/2',
      'a=rtcp-fb:111 transport-cc',
      'a=rtpmap:0 PCMU/8000',
    ]);

    expect(
      tuneOpus(sdp),
      _sdp([
        ..._head,
        'a=rtpmap:111 opus/48000/2',
        'a=fmtp:111 $_voice',
        'a=rtcp-fb:111 transport-cc',
        'a=rtpmap:0 PCMU/8000',
      ]),
    );
  });

  test('AC2: un SDP sin Opus queda igual', () {
    final sdp = _sdp([
      ..._head,
      'a=rtpmap:0 PCMU/8000',
      'a=fmtp:0 foo=1',
      'a=rtpmap:8 PCMA/8000',
    ]);

    expect(tuneOpus(sdp), sdp);
    expect(tuneOpus(''), '');
  });

  test('AC2: aplicarlo dos veces da lo mismo que una', () {
    final withFmtp = _sdp([
      ..._head,
      'a=rtpmap:111 opus/48000/2',
      'a=fmtp:111 minptime=10;useinbandfec=1',
    ]);
    final withoutFmtp = _sdp([
      ..._head,
      'a=rtpmap:111 opus/48000/2',
    ], eol: '\n');

    for (final sdp in [withFmtp, withoutFmtp]) {
      final once = tuneOpus(sdp);
      expect(tuneOpus(once), once);
    }
  });

  test(
    'AC1: sobrescribe usedtx=0 con usedtx=1 en voz sin añadirlo a música',
    () {
      final sdp = _sdp([
        ..._head,
        'a=rtpmap:111 opus/48000/2',
        'a=fmtp:111 minptime=10;usedtx=0',
      ]);

      expect(
        tuneOpus(sdp),
        _sdp([
          ..._head,
          'a=rtpmap:111 opus/48000/2',
          'a=fmtp:111 minptime=10;usedtx=1;$_rates;useinbandfec=1;stereo=0',
        ]),
      );
      expect(opusVoiceParams['usedtx'], '1');
      expect(opusMusicParams.containsKey('usedtx'), isFalse);
    },
  );
}
