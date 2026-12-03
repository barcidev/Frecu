import 'dart:convert';

import 'package:frecu/core/error/failure.dart';
import 'package:frecu/core/logging/app_logger.dart';
import 'package:frecu/core/result/result.dart';
import 'package:frecu/features/network/domain/entities/wifi_credentials.dart';
import 'package:frecu/features/room/domain/entities/talk_mode.dart';
import 'package:frecu/features/settings/data/datasources/secure_key_value_store.dart';
import 'package:frecu/features/settings/domain/entities/locale_preference.dart';
import 'package:frecu/features/settings/domain/entities/preferences.dart';
import 'package:frecu/features/settings/domain/entities/theme_preference.dart';
import 'package:frecu/features/settings/domain/repositories/preferences_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Implementación de [PreferencesRepository] con `shared_preferences` y
/// almacenamiento seguro para credenciales sensibles.
///
/// Los enums se guardan como texto con su `name`; un valor que no se
/// reconoce se lee como el valor por defecto.
class PreferencesRepositoryImpl implements PreferencesRepository {
  /// Constructor con inyección de `shared_preferences` y almacén seguro.
  PreferencesRepositoryImpl({
    required SharedPreferencesAsync preferences,
    SecureKeyValueStore? secureStore,
  }) : _storage = preferences,
       _secureStore = secureStore ?? FlutterSecureKeyValueStore();

  /// Clave del nombre visible.
  static const displayNameKey = 'settings.displayName';

  /// Clave del tema de la app.
  static const themePreferenceKey = 'settings.themePreference';

  /// Clave del modo de habla por defecto.
  static const defaultTalkModeKey = 'settings.defaultTalkMode';

  /// Clave del idioma de la app.
  static const localePreferenceKey = 'settings.localePreference';

  /// Clave de la vibración (`true` o `false`).
  static const vibrationKey = 'settings.vibration';

  /// Clave del botón de volumen para hablar (`true` o `false`).
  static const volumePttKey = 'settings.volumePtt';

  /// Clave del auricular al acercar (`true` o `false`).
  static const earpieceOnRaiseKey = 'settings.earpieceOnRaise';

  /// Clave del filtro de viento (`true` o `false`).
  static const windFilterKey = 'settings.windFilter';

  /// Clave de los controles en pantalla bloqueada (`true` o `false`).
  static const lockScreenControlsKey = 'settings.lock_screen_controls';

  /// Clave de la zona Wi-Fi guardada para invitar por Bluetooth (JSON).
  static const hotspotKey = 'settings.hotspot';

  final SharedPreferencesAsync _storage;
  final SecureKeyValueStore _secureStore;

  @override
  Future<Result<Preferences>> load() async {
    try {
      const defaults = Preferences();
      final displayName = await _storage.getString(displayNameKey);
      return Result.success(
        Preferences(
          displayName: displayName == null
              ? null
              : Preferences.normalizeDisplayName(displayName),
          themePreference: await _readEnum(
            themePreferenceKey,
            ThemePreference.values,
            defaults.themePreference,
          ),
          defaultTalkMode: await _readEnum(
            defaultTalkModeKey,
            TalkMode.values,
            defaults.defaultTalkMode,
          ),
          localePreference: await _readEnum(
            localePreferenceKey,
            LocalePreference.values,
            defaults.localePreference,
          ),
          vibration: await _readBool(vibrationKey, defaults.vibration),
          volumePtt: await _readBool(volumePttKey, defaults.volumePtt),
          earpieceOnRaise: await _readBool(
            earpieceOnRaiseKey,
            defaults.earpieceOnRaise,
          ),
          windFilter: await _readBool(windFilterKey, defaults.windFilter),
          lockScreenControls: await _readBool(
            lockScreenControlsKey,
            defaults.lockScreenControls,
          ),
          hotspot: await _loadHotspot(),
        ),
      );
    } on Object catch (e, st) {
      AppLogger.e('Error reading preferences', e, st);
      return Result.failure(
        Failure.unexpected(message: e.toString(), error: e),
      );
    }
  }

  @override
  Future<Result<String>> saveDisplayName(String displayName) async {
    final name = Preferences.normalizeDisplayName(displayName);
    if (name == null) {
      return const Result.failure(
        Failure.unexpected(message: 'Invalid display name'),
      );
    }
    final saved = await _save(displayNameKey, name);
    return switch (saved) {
      Success() => Result.success(name),
      FailureResult(:final failure) => Result.failure(failure),
    };
  }

  @override
  Future<Result<void>> saveThemePreference(ThemePreference themePreference) =>
      _save(themePreferenceKey, themePreference.name);

  @override
  Future<Result<void>> saveDefaultTalkMode(TalkMode talkMode) =>
      _save(defaultTalkModeKey, talkMode.name);

  @override
  Future<Result<void>> saveLocalePreference(
    LocalePreference localePreference,
  ) => _save(localePreferenceKey, localePreference.name);

  @override
  Future<Result<void>> saveVibration({required bool enabled}) =>
      _save(vibrationKey, '$enabled');

  @override
  Future<Result<void>> saveVolumePtt({required bool enabled}) =>
      _save(volumePttKey, '$enabled');

  @override
  Future<Result<void>> saveEarpieceOnRaise({required bool enabled}) =>
      _save(earpieceOnRaiseKey, '$enabled');

  @override
  Future<Result<void>> saveWindFilter({required bool enabled}) =>
      _save(windFilterKey, '$enabled');

  @override
  Future<Result<void>> setLockScreenControls(bool enabled) =>
      _save(lockScreenControlsKey, '$enabled');

  @override
  Future<Result<void>> saveHotspot(WifiCredentials? hotspot) async {
    if (hotspot == null) {
      try {
        await _secureStore.delete(hotspotKey);
        await _storage.remove(hotspotKey);
        return const Result.success(null);
      } on Object catch (e, st) {
        AppLogger.e('Error removing preference $hotspotKey', e, st);
        return Result.failure(
          Failure.unexpected(message: e.toString(), error: e),
        );
      }
    }
    try {
      await _secureStore.write(hotspotKey, jsonEncode(hotspot.toJson()));
      await _storage.remove(hotspotKey);
      return const Result.success(null);
    } on Object catch (e, st) {
      AppLogger.e('Error saving preference $hotspotKey', e, st);
      return Result.failure(
        Failure.unexpected(message: e.toString(), error: e),
      );
    }
  }

  /// Lee la zona Wi-Fi desde almacenamiento seguro; si no existe allí pero sí
  /// en `shared_preferences` (versión anterior), la migra automáticamente y
  /// borra la copia heredada en texto claro.
  Future<WifiCredentials?> _loadHotspot() async {
    final secureRaw = await _secureStore.read(hotspotKey);
    if (secureRaw != null) return _hotspotOf(secureRaw);

    final legacyRaw = await _storage.getString(hotspotKey);
    if (legacyRaw == null) return null;

    final parsed = _hotspotOf(legacyRaw);
    if (parsed != null) {
      await _secureStore.write(hotspotKey, jsonEncode(parsed.toJson()));
    }
    await _storage.remove(hotspotKey);
    return parsed;
  }

  /// La zona Wi-Fi guardada; nula si falta o no se entiende.
  static WifiCredentials? _hotspotOf(String? raw) {
    if (raw == null) return null;
    try {
      final json = jsonDecode(raw);
      if (json is! Map<String, dynamic>) return null;
      final hotspot = WifiCredentials.fromJson(json);
      return hotspot.ssid.isEmpty ? null : hotspot;
    } on Object {
      return null;
    }
  }

  /// `true` o `false` guardados como texto; nulo si es otra cosa.
  static bool? _boolOf(String? raw) => switch (raw) {
    'true' => true,
    'false' => false,
    _ => null,
  };

  Future<bool> _readBool(String key, bool fallback) async =>
      _boolOf(await _storage.getString(key)) ?? fallback;

  Future<T> _readEnum<T extends Enum>(
    String key,
    List<T> values,
    T fallback,
  ) async => values.asNameMap()[await _storage.getString(key)] ?? fallback;

  Future<Result<void>> _save(String key, String value) async {
    try {
      await _storage.setString(key, value);
      return const Result.success(null);
    } on Object catch (e, st) {
      AppLogger.e('Error saving preference $key', e, st);
      return Result.failure(
        Failure.unexpected(message: e.toString(), error: e),
      );
    }
  }
}
