import 'package:frecu/core/result/result.dart';
import 'package:frecu/features/network/domain/entities/wifi_credentials.dart';
import 'package:frecu/features/room/domain/entities/talk_mode.dart';
import 'package:frecu/features/settings/domain/entities/locale_preference.dart';
import 'package:frecu/features/settings/domain/entities/preferences.dart';
import 'package:frecu/features/settings/domain/entities/theme_preference.dart';

/// Contrato del repositorio de preferencias guardadas en el teléfono.
abstract interface class PreferencesRepository {
  /// Lee las preferencias guardadas; lo que falta o no se reconoce vuelve con
  /// su valor por defecto.
  Future<Result<Preferences>> load();

  /// Guarda el nombre visible sin espacios alrededor y devuelve el guardado.
  ///
  /// Falla sin tocar lo guardado si el nombre queda vacío o pasa de
  /// [Preferences.displayNameMaxLength] caracteres.
  Future<Result<String>> saveDisplayName(String displayName);

  /// Guarda el tema de la app.
  Future<Result<void>> saveThemePreference(ThemePreference themePreference);

  /// Guarda el modo de habla por defecto.
  Future<Result<void>> saveDefaultTalkMode(TalkMode talkMode);

  /// Guarda el idioma de la app.
  Future<Result<void>> saveLocalePreference(LocalePreference localePreference);

  /// Guarda si el teléfono vibra con los avisos de la frecu.
  Future<Result<void>> saveVibration({required bool enabled});

  /// Guarda si el botón de volumen sirve para hablar (Android).
  Future<Result<void>> saveVolumePtt({required bool enabled});

  /// Guarda si el audio pasa al auricular al acercar el teléfono a la oreja.
  Future<Result<void>> saveEarpieceOnRaise({required bool enabled});

  /// Guarda si el filtro de viento está encendido.
  Future<Result<void>> saveWindFilter({required bool enabled});

  /// Guarda si los controles de voz funcionan en pantalla bloqueada.
  Future<Result<void>> setLockScreenControls(bool enabled);

  /// Guarda la zona Wi-Fi de este teléfono para invitar por Bluetooth, o la
  /// borra con `null`.
  Future<Result<void>> saveHotspot(WifiCredentials? hotspot);
}
