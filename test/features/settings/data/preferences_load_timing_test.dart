// AC1: CUANDO la app lee las preferencias al arrancar ENTONCES hace una sola ida al almacenamiento del sistema (no una por preferencia) y lee la zona Wi-Fi del almacén cifrado al mismo tiempo, no después.
// AC2: CUANDO cada ida al sistema tarda como en un teléfono ENTONCES la lectura completa tarda poco más que la más lenta de las dos, no su suma.

import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/features/settings/data/datasources/secure_key_value_store.dart';
import 'package:frecu/features/settings/data/repositories/preferences_repository_impl.dart';
import 'package:frecu/features/settings/domain/entities/theme_preference.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:shared_preferences_platform_interface/types.dart';

/// Ida y vuelta simulada por el canal de plataforma de `shared_preferences`.
const _prefsLatency = Duration(milliseconds: 4);

/// Primera lectura simulada del almacén cifrado (Keystore / Keychain).
const _secureLatency = Duration(milliseconds: 20);

/// `shared_preferences` en memoria que tarda [_prefsLatency] por llamada y
/// cuenta las idas al sistema.
final class _SlowPreferences extends InMemorySharedPreferencesAsync {
  _SlowPreferences(super.data) : super.withData();

  int calls = 0;

  Future<void> _roundTrip() {
    calls++;
    return Future<void>.delayed(_prefsLatency);
  }

  @override
  Future<String?> getString(
    String key,
    SharedPreferencesOptions options,
  ) async {
    await _roundTrip();
    return super.getString(key, options);
  }

  @override
  Future<Map<String, Object>> getPreferences(
    GetPreferencesParameters parameters,
    SharedPreferencesOptions options,
  ) async {
    await _roundTrip();
    return super.getPreferences(parameters, options);
  }
}

/// Almacén cifrado que tarda [_secureLatency] en leer y anota cuándo empieza.
final class _SlowSecureStore implements SecureKeyValueStore {
  final Stopwatch clock = Stopwatch()..start();
  Duration? readStartedAt;

  @override
  Future<String?> read(String key) async {
    readStartedAt ??= clock.elapsed;
    await Future<void>.delayed(_secureLatency);
    return null;
  }

  @override
  Future<void> write(String key, String value) async {}

  @override
  Future<void> delete(String key) async {}
}

void main() {
  tearDown(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  test('AC1 y AC2: una sola ida al sistema y el almacén cifrado en paralelo; '
      'imprime el tiempo medido', () async {
    const runs = 20;
    var total = Duration.zero;
    late _SlowPreferences storage;
    late _SlowSecureStore secure;
    for (var i = 0; i < runs; i++) {
      storage = _SlowPreferences({
        PreferencesRepositoryImpl.themePreferenceKey: ThemePreference.dark.name,
        PreferencesRepositoryImpl.vibrationKey: 'false',
      });
      SharedPreferencesAsyncPlatform.instance = storage;
      secure = _SlowSecureStore();
      final repository = PreferencesRepositoryImpl(
        preferences: SharedPreferencesAsync(),
        secureStore: secure,
      );

      final watch = Stopwatch()..start();
      final result = await repository.load();
      watch.stop();
      total += watch.elapsed;

      expect(result.dataOrNull?.themePreference, ThemePreference.dark);
      expect(result.dataOrNull?.vibration, isFalse);
    }
    final mean = total ~/ runs;
    // Medición para el informe: con 4 ms por ida y 20 ms del almacén cifrado.
    // ignore: avoid_print
    print(
      'PreferencesRepositoryImpl.load(): ${storage.calls} idas a '
      'shared_preferences, almacén cifrado desde '
      '${secure.readStartedAt?.inMicroseconds} µs, media '
      '${(mean.inMicroseconds / 1000).toStringAsFixed(1)} ms en $runs corridas',
    );

    expect(storage.calls, 1);
    expect(secure.readStartedAt, lessThan(_prefsLatency));
    // En serie serían 10 idas más el almacén cifrado (60 ms o más); con
    // margen para una máquina cargada.
    expect(mean, lessThan(_secureLatency + _prefsLatency * 5));
  });
}
