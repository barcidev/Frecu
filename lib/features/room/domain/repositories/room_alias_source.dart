/// Alias de la frecu por internet que da el punto de encuentro al
/// anfitrión (`7KQ2X9`), para el enlace corto. Lo implementa el
/// repositorio de la frecu aparte de `RoomRepository`, cuyo contrato no
/// cambia.
abstract interface class RoomAliasSource {
  /// El alias de la frecu que lleva este teléfono, o nulo sin frecu por
  /// internet o antes de que llegue.
  String? get alias;

  /// [alias] y sus cambios: empieza con el actual.
  Stream<String?> watchAlias();
}
