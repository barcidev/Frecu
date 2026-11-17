// AC1: CUANDO la app está en primer plano en una frecu ENTONCES los niveles de voz (`getStats`) se leen como mucho cada 200 ms y la calidad de enlace cada 2 s, y el indicador de quién habla y el detector de voz de micrófono abierto siguen funcionando (sus pruebas siguen verdes).
// AC2: CUANDO la app pasa a segundo plano (`paused` o `hidden`) ENTONCES los niveles se leen como mucho cada 500 ms y la calidad de enlace deja de medirse; CUANDO vuelve a `resumed` ENTONCES ambos vuelven al ritmo de AC1 de inmediato.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/features/room/data/datasources/peer_connection_datasource.dart';
import 'package:frecu/features/room/data/repositories/voice_level_sampler.dart';

void main() {
  group('VoiceLevelSampler según el ciclo de vida', () {
    late int reads;
    late VoiceLevelSampler sampler;

    setUp(() {
      reads = 0;
      sampler = VoiceLevelSampler(() async {
        reads++;
        return (local: reads / 100, peers: const <String, double>{});
      });
    });

    test('AC1: en primer plano lee a lo sumo cada 200 ms (cada 100 ms, lo '
        'que pide el detector de voz) y AC2: en segundo plano cada 500 ms', () {
      expect(
        voiceLevelInterval,
        lessThanOrEqualTo(backgroundVoiceLevelInterval),
      );
      expect(
        voiceLevelInterval,
        lessThanOrEqualTo(const Duration(milliseconds: 200)),
      );
      expect(backgroundVoiceLevelInterval, const Duration(milliseconds: 500));
    });

    testWidgets('AC2: en segundo plano lee cada 500 ms y al volver lee al '
        'instante y sigue cada voiceLevelInterval', (tester) async {
      final sub = sampler.watchLocal().listen((_) {});
      await tester.pump();

      await tester.pump(voiceLevelInterval * 3);
      expect(reads, 3);

      sampler.setInBackground(true);
      await tester.pump(const Duration(milliseconds: 499));
      expect(reads, 3);
      await tester.pump(const Duration(milliseconds: 1));
      expect(reads, 4);
      await tester.pump(const Duration(milliseconds: 1000));
      expect(reads, 6);

      sampler.setInBackground(false);
      await tester.pump();
      expect(reads, 7);
      await tester.pump(voiceLevelInterval * 2);
      expect(reads, 9);

      unawaited(sub.cancel());
      await tester.runAsync(sampler.dispose);
    });

    testWidgets('AC2: el segundo plano sin nadie escuchando no lee, y quien '
        'escucha después lee cada 500 ms', (tester) async {
      sampler.setInBackground(true);
      await tester.pump(const Duration(seconds: 1));
      expect(reads, 0);

      final sub = sampler.watchPeers().listen((_) {});
      await tester.pump(const Duration(milliseconds: 1000));
      expect(reads, 2);

      unawaited(sub.cancel());
      await tester.runAsync(sampler.dispose);
    });
  });
}
