// AC7: CUANDO alguien comparte ENTONCES su oferta y la respuesta llevan en el `a=fmtp` de Opus `stereo=1`, `sprop-stereo=1`, `maxaveragebitrate=96000`, `maxplaybackrate=48000` y `useinbandfec=1`; la voz conserva su Opus a 48 kbps.
import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/features/room/data/datasources/opus_sdp.dart';

const _music =
    'stereo=1;sprop-stereo=1;maxaveragebitrate=96000;'
    'maxplaybackrate=48000;useinbandfec=1';

const _merged =
    'minptime=10;useinbandfec=1;stereo=1;maxaveragebitrate=96000;'
    'sprop-stereo=1;maxplaybackrate=48000';

const _voice =
    'maxaveragebitrate=48000;maxplaybackrate=48000;useinbandfec=1;stereo=0;usedtx=1';

String _sdp(List<String> lines, {String eol = '\r\n'}) =>
    '${lines.join(eol)}$eol';

const _head = [
  'v=0',
  'o=- 4611 2 IN IP4 127.0.0.1',
  's=-',
  't=0 0',
  'm=audio 9 UDP/TLS/RTP/SAVPF 111 63 0 126',
  'c=IN IP4 0.0.0.0',
];

void main() {
  test('AC7: fusiona los parámetros de música en el fmtp de Opus, conserva '
      'los demás, otros códecs y los saltos CRLF', () {
    final sdp = _sdp([
      ..._head,
      'a=rtpmap:111 opus/48000/2',
      'a=rtcp-fb:111 transport-cc',
      'a=fmtp:111 minptime=10;useinbandfec=0;stereo=0;maxaveragebitrate=48000',
      'a=rtpmap:63 red/48000/2',
      'a=fmtp:63 111/111',
      'a=rtpmap:0 PCMU/8000',
      'a=rtpmap:126 telephone-event/8000',
    ]);

    expect(
      tuneOpusMusic(sdp),
      _sdp([
        ..._head,
        'a=rtpmap:111 opus/48000/2',
        'a=rtcp-fb:111 transport-cc',
        'a=fmtp:111 $_merged',
        'a=rtpmap:63 red/48000/2',
        'a=fmtp:63 111/111',
        'a=rtpmap:0 PCMU/8000',
        'a=rtpmap:126 telephone-event/8000',
      ]),
    );
  });

  test('AC7: añade el fmtp de música tras el rtpmap de Opus, respeta los '
      'saltos LF y no cambia un SDP sin Opus', () {
    final sdp = _sdp([
      ..._head,
      'a=rtpmap:109 OPUS/48000/2',
      'a=rtcp-fb:109 transport-cc',
    ], eol: '\n');

    final tuned = tuneOpusMusic(sdp);

    expect(tuned.contains('\r'), isFalse);
    expect(
      tuned,
      _sdp([
        ..._head,
        'a=rtpmap:109 OPUS/48000/2',
        'a=fmtp:109 $_music',
        'a=rtcp-fb:109 transport-cc',
      ], eol: '\n'),
    );

    final noOpus = _sdp([..._head, 'a=rtpmap:0 PCMU/8000']);
    expect(tuneOpusMusic(noOpus), noOpus);
    expect(tuneOpusMusic(''), '');
  });

  test('AC7: aplicarla dos veces da lo mismo que una, también sobre un SDP '
      'ya ajustado para la voz', () {
    final sdp = _sdp([
      ..._head,
      'a=rtpmap:111 opus/48000/2',
      'a=fmtp:111 minptime=10;useinbandfec=1',
    ]);

    final once = tuneOpusMusic(sdp);
    expect(tuneOpusMusic(once), once);
    final fromVoice = tuneOpusMusic(tuneOpus(sdp));
    expect(tuneOpusMusic(fromVoice), fromVoice);
    expect(fromVoice, contains('stereo=1'));
    expect(fromVoice, contains('maxaveragebitrate=96000'));
    expect(fromVoice, isNot(contains('stereo=0')));
    expect(fromVoice, isNot(contains('maxaveragebitrate=48000')));
  });

  test('AC7: la voz conserva su Opus a 48 kbps mono', () {
    final sdp = _sdp([..._head, 'a=rtpmap:111 opus/48000/2']);

    expect(
      tuneOpus(sdp),
      _sdp([..._head, 'a=rtpmap:111 opus/48000/2', 'a=fmtp:111 $_voice']),
    );
    expect(opusMusicParams, {
      'stereo': '1',
      'sprop-stereo': '1',
      'maxaveragebitrate': '96000',
      'maxplaybackrate': '48000',
      'useinbandfec': '1',
    });
  });
}
