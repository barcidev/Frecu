import 'package:freezed_annotation/freezed_annotation.dart';

part 'shared_audio_tone.freezed.dart';

/// Tipo de filtro RBJ de la curva del audio compartido.
enum ToneFilter {
  /// Paso alto (sin ganancia: su `db` es 0).
  highPass,

  /// Estante bajo.
  lowShelf,

  /// Campana.
  peaking,

  /// Estante alto.
  highShelf,
}

/// Salida por la que suena el audio compartido en quien lo oye: el altavoz o
/// el auricular del teléfono, o audífonos (cable, USB o Bluetooth).
enum SharedAudioOutput {
  /// Altavoz o auricular integrados (también si aún no se conoce).
  builtIn,

  /// Audífonos de cable, USB o Bluetooth.
  headphones,
}

/// Un filtro de la curva: [filter] a [hz] con [q] y [db] de ganancia.
@freezed
abstract class ToneBand with _$ToneBand {
  /// Crea el filtro.
  const factory ToneBand({
    required ToneFilter filter,
    required double hz,
    required double q,
    required double db,
  }) = _ToneBand;
}

/// Curva de ecualización del audio compartido: [preGainDb] y luego [bands]
/// en orden. Lo nativo calcula los coeficientes con la frecuencia real.
@Freezed(makeCollectionsUnmodifiable: false)
abstract class SharedAudioTone with _$SharedAudioTone {
  /// Crea la curva.
  const factory SharedAudioTone({
    required double preGainDb,
    required List<ToneBand> bands,
  }) = _SharedAudioTone;
}
