import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frecu/features/room/data/datasources/wind_filter_datasource.dart';
import 'package:frecu/features/room/presentation/providers/voice_provider.dart';
import 'package:frecu/features/settings/presentation/providers/preferences_provider.dart';

/// Cadena nativa del micrófono (filtro de viento opcional, ecualización y
/// limitador).
final windFilterProvider = Provider<WindFilterDataSource>(
  (ref) => WindFilterDataSource(),
);

/// Cadena del micrófono en la frecu activa. Se engancha a WebRTC en cuanto
/// la voz arranca, también con el filtro de viento apagado, porque la
/// ecualización va siempre; el viento sigue a Ajustes (encendido por
/// defecto) y se apaga al salir.
class RoomWindFilter {
  WindFilterDataSource? _filter;
  ProviderSubscription<(bool?, bool)>? _watch;

  /// Viento que tiene el lado nativo en esta voz; `null` mientras la cadena
  /// no se ha enganchado en ella.
  bool? _applied;

  /// Lo último pedido: (preferencia, voz arrancada).
  (bool?, bool)? _target;

  /// Empieza a seguir la preferencia y el arranque de la voz con [ref] (en
  /// el `initState`).
  void start(WidgetRef ref) {
    _filter = ref.read(windFilterProvider);
    _watch = ref.listenManual<(bool?, bool)>(
      _wanted,
      (_, next) => unawaited(_apply(next)),
      fireImmediately: true,
    );
  }

  /// (Preferencia del viento, o `null` mientras Ajustes carga; voz
  /// arrancada). Si Ajustes falla al cargar, el viento va encendido.
  static final _wanted = Provider.autoDispose<(bool?, bool)>(
    (ref) => (
      ref.watch(
        preferencesProvider.select(
          (p) => p.hasValue
              ? p.requireValue.windFilter
              : (p.hasError ? true : null),
        ),
      ),
      ref.watch(voiceNotifierProvider.select((v) => v.isInitialized)),
    ),
  );

  Future<void> _apply((bool?, bool) wanted) async {
    _target = wanted;
    final filter = _filter;
    if (filter == null) return;
    final (wind, ready) = wanted;
    if (!ready) return _release(filter);
    if (wind == null || wind == _applied) return;
    // WebRTC crea su procesado con la primera conexión: hasta entonces no
    // hay dónde engancharse, así que se reintenta un rato.
    for (var attempt = 0; attempt < _attempts; attempt++) {
      if (_filter == null || _target != wanted) return;
      if (await filter.setEnabled(enabled: wind)) {
        _applied = wind;
        return;
      }
      await Future<void>.delayed(retryEvery);
    }
  }

  /// Sin voz no hay captura: basta con apagar el viento si estaba encendido;
  /// la próxima voz vuelve a enganchar la cadena.
  Future<void> _release(WindFilterDataSource filter) async {
    final was = _applied;
    _applied = null;
    if (was ?? false) await filter.setEnabled(enabled: false);
  }

  /// Cada cuánto se reintenta enganchar la cadena.
  static const Duration retryEvery = Duration(seconds: 2);
  static const int _attempts = 30;

  /// Apaga el viento si estaba encendido y deja de escuchar (en el
  /// `dispose`); la cadena queda enganchada, pero sin frecu no hay captura.
  void stop() {
    _watch?.close();
    _watch = null;
    _target = null;
    if (_applied ?? false) unawaited(_filter?.setEnabled(enabled: false));
    _applied = null;
    _filter = null;
  }
}
