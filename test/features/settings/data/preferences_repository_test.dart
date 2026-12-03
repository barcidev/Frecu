// AC1: CUANDO se leen las preferencias sin nada guardado ENTONCES el nombre visible es nulo, el tema es Auto y el modo de habla por defecto es PTT.
// AC2: CUANDO se guardan el nombre, el tema y el modo de habla por defecto ENTONCES el provider expone los valores nuevos al instante y, al reabrir la app (un repositorio y un provider nuevos sobre el mismo almacenamiento), se leen los mismos valores.
// AC3: CUANDO se guarda un nombre con espacios alrededor ENTONCES se guarda recortado; CUANDO el nombre queda vacío o pasa de 20 caracteres ENTONCES se devuelve un fallo y el nombre guardado no cambia.
// AC4: CUANDO el almacenamiento falla al leer o escribir, o guarda un valor desconocido ENTONCES el repositorio devuelve `Result.failure` sin lanzar excepciones o usa el valor por defecto, y el provider conserva su estado anterior (o los valores por defecto si falla la lectura).
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/features/network/domain/entities/wifi_credentials.dart';
import 'package:frecu/features/room/domain/entities/talk_mode.dart';
import 'package:frecu/features/settings/data/datasources/secure_key_value_store.dart';
import 'package:frecu/features/settings/data/repositories/preferences_repository_impl.dart';
import 'package:frecu/features/settings/domain/entities/preferences.dart';
import 'package:frecu/features/settings/domain/entities/theme_preference.dart';
import 'package:frecu/features/settings/presentation/providers/preferences_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

/// Almacenamiento que falla en cualquier lectura o escritura.
class _FailingPreferences extends Fake implements SharedPreferencesAsync {}

/// Almacén seguro en memoria para probar lectura, escritura, migración y borrado.
class _InMemorySecureStore implements SecureKeyValueStore {
  _InMemorySecureStore([Map<String, String>? initial]) : data = {...?initial};

  final Map<String, String> data;

  @override
  Future<String?> read(String key) async => data[key];

  @override
  Future<void> write(String key, String value) async {
    data[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    data.remove(key);
  }
}

/// Almacén seguro que falla en lectura, escritura y borrado.
class _FailingSecureStore implements SecureKeyValueStore {
  @override
  Future<String?> read(String key) async => throw StateError('read failed');

  @override
  Future<void> write(String key, String value) async =>
      throw StateError('write failed');

  @override
  Future<void> delete(String key) async => throw StateError('delete failed');
}

void main() {
  PreferencesRepositoryImpl openRepository({
    SecureKeyValueStore? secureStore,
  }) => PreferencesRepositoryImpl(
    preferences: SharedPreferencesAsync(),
    secureStore: secureStore,
  );

  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    FlutterSecureStorage.setMockInitialValues({});
  });

  group('PreferencesRepositoryImpl', () {
    test('AC1: sin nada guardado lee sin nombre, tema Auto y PTT', () async {
      final result = await openRepository().load();

      expect(result.isSuccess, isTrue);
      expect(result.dataOrNull, const Preferences());
    });

    test(
      'AC2: lo guardado se lee igual al reabrir con un repositorio nuevo',
      () async {
        final repository = openRepository();

        expect((await repository.saveDisplayName('Ana')).isSuccess, isTrue);
        expect(
          (await repository.saveThemePreference(ThemePreference.dark))
              .isSuccess,
          isTrue,
        );
        expect(
          (await repository.saveDefaultTalkMode(TalkMode.openMic)).isSuccess,
          isTrue,
        );

        final reopened = await openRepository().load();

        expect(
          reopened.dataOrNull,
          const Preferences(
            displayName: 'Ana',
            themePreference: ThemePreference.dark,
            defaultTalkMode: TalkMode.openMic,
          ),
        );

        await openRepository().saveThemePreference(ThemePreference.light);
        await openRepository().saveDefaultTalkMode(TalkMode.pushToTalk);
        final changed = await openRepository().load();

        expect(changed.dataOrNull?.themePreference, ThemePreference.light);
        expect(changed.dataOrNull?.defaultTalkMode, TalkMode.pushToTalk);
      },
    );

    test('AC3: guarda el nombre recortado y rechaza el vacío o el de más de 20 '
        'caracteres sin cambiar el guardado', () async {
      final repository = openRepository();

      final saved = await repository.saveDisplayName('  Ana  ');
      expect(saved.isSuccess, isTrue);
      expect(saved.dataOrNull, 'Ana');

      expect((await repository.saveDisplayName('   ')).isFailure, isTrue);
      expect((await repository.saveDisplayName('')).isFailure, isTrue);
      expect((await repository.saveDisplayName('a' * 21)).isFailure, isTrue);

      final reopened = await openRepository().load();
      expect(reopened.dataOrNull?.displayName, 'Ana');
    });

    test(
      'AC4: un valor desconocido guardado se lee como el valor por defecto',
      () async {
        final storage = SharedPreferencesAsync();
        await storage.setString(
          PreferencesRepositoryImpl.displayNameKey,
          '   ',
        );
        await storage.setString(
          PreferencesRepositoryImpl.themePreferenceKey,
          'sepia',
        );
        await storage.setString(
          PreferencesRepositoryImpl.defaultTalkModeKey,
          'shout',
        );

        final result = await openRepository().load();

        expect(result.isSuccess, isTrue);
        expect(result.dataOrNull, const Preferences());
      },
    );

    test('Vibración: encendida por defecto, se guarda y se lee al reabrir; '
        'un valor desconocido vuelve a encendida', () async {
      expect((await openRepository().load()).dataOrNull?.vibration, isTrue);

      final repository = openRepository();
      expect(
        (await repository.saveVibration(enabled: false)).isSuccess,
        isTrue,
      );
      expect((await openRepository().load()).dataOrNull?.vibration, isFalse);

      await SharedPreferencesAsync().setString(
        PreferencesRepositoryImpl.vibrationKey,
        'quizás',
      );
      expect((await openRepository().load()).dataOrNull?.vibration, isTrue);
    });

    test('Filtro de viento: encendido por defecto, se guarda y se lee al '
        'reabrir; un valor desconocido vuelve a encendido', () async {
      expect((await openRepository().load()).dataOrNull?.windFilter, isTrue);

      final repository = openRepository();
      expect(
        (await repository.saveWindFilter(enabled: false)).isSuccess,
        isTrue,
      );
      expect((await openRepository().load()).dataOrNull?.windFilter, isFalse);

      await SharedPreferencesAsync().setString(
        PreferencesRepositoryImpl.windFilterKey,
        'quizás',
      );
      expect((await openRepository().load()).dataOrNull?.windFilter, isTrue);
    });

    test('AC4: lockScreenControls viene encendido por defecto, se persiste en '
        'settings.lock_screen_controls y se actualiza desde el notifier', () async {
      expect(const Preferences().lockScreenControls, isTrue);
      expect(
        PreferencesRepositoryImpl.lockScreenControlsKey,
        'settings.lock_screen_controls',
      );
      expect(
        (await openRepository().load()).dataOrNull?.lockScreenControls,
        isTrue,
      );

      final container = ProviderContainer.test();
      final notifier = container.read(preferencesProvider.notifier);

      expect((await notifier.setLockScreenControls(false)).isSuccess, isTrue);
      expect(
        container.read(preferencesProvider).value?.lockScreenControls,
        isFalse,
      );
      expect(
        await SharedPreferencesAsync().getString(
          'settings.lock_screen_controls',
        ),
        'false',
      );
      expect(
        (await openRepository().load()).dataOrNull?.lockScreenControls,
        isFalse,
      );

      expect((await notifier.setLockScreenControls(true)).isSuccess, isTrue);
      expect(
        container.read(preferencesProvider).value?.lockScreenControls,
        isTrue,
      );

      await SharedPreferencesAsync().setString(
        PreferencesRepositoryImpl.lockScreenControlsKey,
        'quizás',
      );
      expect(
        (await openRepository().load()).dataOrNull?.lockScreenControls,
        isTrue,
      );
    });

    test('Zona Wi-Fi para Bluetooth: sin guardar no hay; se guarda, se lee '
        'al reabrir y se borra; un valor roto cuenta como ninguna', () async {
      expect((await openRepository().load()).dataOrNull?.hotspot, isNull);

      const hotspot = WifiCredentials(ssid: 'Moto', passphrase: 'clave-1234');
      expect((await openRepository().saveHotspot(hotspot)).isSuccess, isTrue);
      expect((await openRepository().load()).dataOrNull?.hotspot, hotspot);

      expect((await openRepository().saveHotspot(null)).isSuccess, isTrue);
      expect((await openRepository().load()).dataOrNull?.hotspot, isNull);

      await SharedPreferencesAsync().setString(
        PreferencesRepositoryImpl.hotspotKey,
        '{roto',
      );
      expect((await openRepository().load()).dataOrNull?.hotspot, isNull);
    });

    test(
      'AC2: settings.hotspot se guarda solo en SecureKeyValueStore y '
      'saveHotspot(null) lo borra de ambos almacenes',
      () async {
        final secure = _InMemorySecureStore();
        final prefs = SharedPreferencesAsync();
        final repository = openRepository(secureStore: secure);
        const hotspot = WifiCredentials(
          ssid: 'Moto de Ana',
          passphrase: 'clave-super-secreta',
        );

        expect((await repository.saveHotspot(hotspot)).isSuccess, isTrue);
        expect(
          secure.data[PreferencesRepositoryImpl.hotspotKey],
          jsonEncode(hotspot.toJson()),
        );
        expect(
          await prefs.getString(PreferencesRepositoryImpl.hotspotKey),
          isNull,
        );
        expect((await repository.load()).dataOrNull?.hotspot, hotspot);

        // Incluso si hubiera una copia heredada en SharedPreferencesAsync,
        // borrarla la elimina de ambos almacenes.
        await prefs.setString(
          PreferencesRepositoryImpl.hotspotKey,
          jsonEncode(hotspot.toJson()),
        );
        expect((await repository.saveHotspot(null)).isSuccess, isTrue);
        expect(
          secure.data.containsKey(PreferencesRepositoryImpl.hotspotKey),
          isFalse,
        );
        expect(
          await prefs.getString(PreferencesRepositoryImpl.hotspotKey),
          isNull,
        );
        expect((await repository.load()).dataOrNull?.hotspot, isNull);
      },
    );

    test(
      'AC2: si SecureKeyValueStore falla devuelve Result.failure sin lanzar y '
      'un valor corrupto en el almacén seguro se lee como nulo',
      () async {
        final failing = openRepository(secureStore: _FailingSecureStore());
        const hotspot = WifiCredentials(ssid: 'Moto', passphrase: 'clave');

        expect((await failing.load()).isFailure, isTrue);
        expect((await failing.saveHotspot(hotspot)).isFailure, isTrue);
        expect((await failing.saveHotspot(null)).isFailure, isTrue);

        final corrupt = _InMemorySecureStore({
          PreferencesRepositoryImpl.hotspotKey: '{roto',
        });
        expect(
          (await openRepository(secureStore: corrupt).load()).dataOrNull
              ?.hotspot,
          isNull,
        );
      },
    );

    test(
      'AC3: migra automáticamente settings.hotspot desde '
      'SharedPreferencesAsync a SecureKeyValueStore y borra la clave heredada',
      () async {
        final secure = _InMemorySecureStore();
        final prefs = SharedPreferencesAsync();
        const legacy = WifiCredentials(
          ssid: 'Zona Heredada',
          passphrase: 'secreto-legacy',
        );
        await prefs.setString(
          PreferencesRepositoryImpl.hotspotKey,
          jsonEncode(legacy.toJson()),
        );

        final loaded = await openRepository(secureStore: secure).load();

        expect(loaded.isSuccess, isTrue);
        expect(loaded.dataOrNull?.hotspot, legacy);
        expect(
          secure.data[PreferencesRepositoryImpl.hotspotKey],
          jsonEncode(legacy.toJson()),
        );
        expect(
          await prefs.getString(PreferencesRepositoryImpl.hotspotKey),
          isNull,
        );

        // Una carga posterior ya lee desde el almacén seguro.
        final reloaded = await openRepository(secureStore: secure).load();
        expect(reloaded.dataOrNull?.hotspot, legacy);
      },
    );

    test(
      'AC4: si el almacenamiento falla devuelve Result.failure sin lanzar',
      () async {
        final repository = PreferencesRepositoryImpl(
          preferences: _FailingPreferences(),
        );

        expect((await repository.load()).isFailure, isTrue);
        expect((await repository.saveDisplayName('Ana')).isFailure, isTrue);
        expect(
          (await repository.saveThemePreference(ThemePreference.dark))
              .isFailure,
          isTrue,
        );
        expect(
          (await repository.saveDefaultTalkMode(TalkMode.openMic)).isFailure,
          isTrue,
        );
        expect(
          (await repository.setLockScreenControls(false)).isFailure,
          isTrue,
        );
      },
    );
  });
}
