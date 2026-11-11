// Curva tipo Bose del audio compartido (épica ecualizar el audio compartido,
// corte C1): CUANDO se calcula con audífonos o con el altavoz del teléfono
// ENTONCES lleva sus cinco filtros en orden; CUANDO el volumen elegido baja
// ENTONCES el estante bajo suma hasta +4 dB (loudness).
import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/features/share_audio/domain/entities/shared_audio_tone.dart';
import 'package:frecu/features/share_audio/domain/usecases/shared_audio_tone.dart';

void main() {
  group('sharedAudioTone', () {
    test('AC1: con audífonos al 100 % es la curva tipo Bose en orden', () {
      expect(
        sharedAudioTone(1, output: SharedAudioOutput.headphones),
        const SharedAudioTone(
          preGainDb: -6,
          bands: [
            ToneBand(filter: ToneFilter.highPass, hz: 20, q: 0.707, db: 0),
            ToneBand(filter: ToneFilter.lowShelf, hz: 90, q: 0.7, db: 5),
            ToneBand(filter: ToneFilter.peaking, hz: 300, q: 1, db: -2),
            ToneBand(filter: ToneFilter.peaking, hz: 2500, q: 1.4, db: -1.5),
            ToneBand(filter: ToneFilter.highShelf, hz: 10000, q: 0.7, db: 2),
          ],
        ),
      );
    });

    test('AC1: en el altavoz del teléfono el paso alto va a 120 Hz y el '
        'estante bajo a 180 Hz con +3 dB', () {
      expect(
        sharedAudioTone(1, output: SharedAudioOutput.builtIn),
        const SharedAudioTone(
          preGainDb: -6,
          bands: [
            ToneBand(filter: ToneFilter.highPass, hz: 120, q: 0.707, db: 0),
            ToneBand(filter: ToneFilter.lowShelf, hz: 180, q: 0.7, db: 3),
            ToneBand(filter: ToneFilter.peaking, hz: 300, q: 1, db: -2),
            ToneBand(filter: ToneFilter.peaking, hz: 2500, q: 1.4, db: -1.5),
            ToneBand(filter: ToneFilter.highShelf, hz: 10000, q: 0.7, db: 2),
          ],
        ),
      );
    });

    test('AC1: las dos curvas tienen los mismos filtros en el mismo orden', () {
      final builtIn = sharedAudioTone(0.5, output: SharedAudioOutput.builtIn);
      final headphones = sharedAudioTone(
        0.5,
        output: SharedAudioOutput.headphones,
      );
      expect(
        builtIn.bands.map((b) => b.filter),
        headphones.bands.map((b) => b.filter),
      );
      expect(builtIn.bands.map((b) => b.filter), [
        ToneFilter.highPass,
        ToneFilter.lowShelf,
        ToneFilter.peaking,
        ToneFilter.peaking,
        ToneFilter.highShelf,
      ]);
    });
  });

  group('sharedAudioLoudnessDb', () {
    test('AC2: suma +4 dB con el volumen en 30 % o menos', () {
      expect(sharedAudioLoudnessDb(0), 4);
      expect(sharedAudioLoudnessDb(0.1), 4);
      expect(sharedAudioLoudnessDb(0.3), 4);
    });

    test('AC2: entre 30 % y 100 % suma lo proporcional y en 100 % nada', () {
      expect(sharedAudioLoudnessDb(0.65), closeTo(2, 1e-9));
      expect(sharedAudioLoudnessDb(0.825), closeTo(1, 1e-9));
      expect(sharedAudioLoudnessDb(1), 0);
    });

    test('AC2: el volumen fuera de 0..1 se recorta', () {
      expect(sharedAudioLoudnessDb(-0.5), 4);
      expect(sharedAudioLoudnessDb(1.5), 0);
    });

    test('AC2: el loudness va solo al estante bajo, con las dos salidas', () {
      for (final output in SharedAudioOutput.values) {
        final full = sharedAudioTone(1, output: output);
        final quiet = sharedAudioTone(0.2, output: output);
        final half = sharedAudioTone(0.65, output: output);
        expect(quiet.preGainDb, full.preGainDb);
        for (var i = 0; i < full.bands.length; i++) {
          final extra = full.bands[i].filter == ToneFilter.lowShelf ? 4 : 0;
          expect(quiet.bands[i].db, closeTo(full.bands[i].db + extra, 1e-9));
          expect(
            half.bands[i].db,
            closeTo(full.bands[i].db + extra / 2, 1e-9),
          );
          expect(quiet.bands[i].hz, full.bands[i].hz);
          expect(quiet.bands[i].q, full.bands[i].q);
        }
      }
    });

    test('AC2: la curva recorta el volumen fuera de 0..1', () {
      for (final output in SharedAudioOutput.values) {
        expect(
          sharedAudioTone(1.7, output: output),
          sharedAudioTone(1, output: output),
        );
        expect(
          sharedAudioTone(-1, output: output),
          sharedAudioTone(0, output: output),
        );
      }
    });
  });
}
