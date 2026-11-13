import 'package:frecu/features/share_audio/domain/entities/shared_audio_tone.dart';

/// Pre-ganancia de la curva, para dejar margen al realce de graves.
const double sharedAudioPreGainDb = -6;

/// Q del paso alto (Butterworth).
const double sharedAudioHighPassQ = 0.707;

/// Paso alto con audífonos: subsónico, inaudible.
const double sharedAudioHeadphonesHighPassHz = 20;

/// Paso alto en el altavoz del teléfono, que no da graves profundos.
const double sharedAudioBuiltInHighPassHz = 120;

/// Q del estante bajo.
const double sharedAudioLowShelfQ = 0.7;

/// Estante bajo con audífonos.
const double sharedAudioHeadphonesLowShelfHz = 90;

/// Ganancia del estante bajo con audífonos, sin loudness.
const double sharedAudioHeadphonesLowShelfDb = 5;

/// Estante bajo en el altavoz del teléfono.
const double sharedAudioBuiltInLowShelfHz = 180;

/// Ganancia del estante bajo en el altavoz del teléfono, sin loudness.
const double sharedAudioBuiltInLowShelfDb = 3;

/// Campana que quita el sonido de caja.
const ToneBand sharedAudioBoxCut = ToneBand(
  filter: ToneFilter.peaking,
  hz: 300,
  q: 1,
  db: -2,
);

/// Campana que suaviza la dureza de los medios altos.
const ToneBand sharedAudioHarshCut = ToneBand(
  filter: ToneFilter.peaking,
  hz: 2500,
  q: 1.4,
  db: -1.5,
);

/// Estante alto que da aire.
const ToneBand sharedAudioAir = ToneBand(
  filter: ToneFilter.highShelf,
  hz: 10000,
  q: 0.7,
  db: 2,
);

/// Lo que suma el loudness al estante bajo con el volumen bajo.
const double sharedAudioLoudnessMaxDb = 4;

/// Volumen elegido hasta el que el loudness suma todo
/// [sharedAudioLoudnessMaxDb]; desde ahí baja lineal hasta 0 en 1.
const double sharedAudioLoudnessFullBelow = 0.3;

/// Loudness: dB que se suman al estante bajo con el [volume] elegido (0..1,
/// recortado). [sharedAudioLoudnessMaxDb] hasta
/// [sharedAudioLoudnessFullBelow] y lineal hasta 0 en 1.
double sharedAudioLoudnessDb(double volume) {
  final v = volume.clamp(0.0, 1.0);
  if (v <= sharedAudioLoudnessFullBelow) return sharedAudioLoudnessMaxDb;
  return sharedAudioLoudnessMaxDb *
      (1 - v) /
      (1 - sharedAudioLoudnessFullBelow);
}

/// Curva tipo Bose del audio compartido para [output] con el [volume]
/// elegido en este teléfono (no el aplicado): pre-ganancia, paso alto,
/// estante bajo con el loudness, dos campanas y estante alto, en ese orden
/// y con los mismos filtros en las dos salidas.
SharedAudioTone sharedAudioTone(
  double volume, {
  required SharedAudioOutput output,
}) {
  final headphones = output == SharedAudioOutput.headphones;
  final lowShelfDb = headphones
      ? sharedAudioHeadphonesLowShelfDb
      : sharedAudioBuiltInLowShelfDb;
  return SharedAudioTone(
    preGainDb: sharedAudioPreGainDb,
    bands: [
      ToneBand(
        filter: ToneFilter.highPass,
        hz: headphones
            ? sharedAudioHeadphonesHighPassHz
            : sharedAudioBuiltInHighPassHz,
        q: sharedAudioHighPassQ,
        db: 0,
      ),
      ToneBand(
        filter: ToneFilter.lowShelf,
        hz: headphones
            ? sharedAudioHeadphonesLowShelfHz
            : sharedAudioBuiltInLowShelfHz,
        q: sharedAudioLowShelfQ,
        db: lowShelfDb + sharedAudioLoudnessDb(volume),
      ),
      sharedAudioBoxCut,
      sharedAudioHarshCut,
      sharedAudioAir,
    ],
  );
}
