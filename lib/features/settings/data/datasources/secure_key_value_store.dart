import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Contrato mínimo de almacenamiento clave-valor cifrado en el dispositivo.
abstract interface class SecureKeyValueStore {
  /// Lee el valor guardado bajo [key], o `null` si no existe.
  Future<String?> read(String key);

  /// Guarda [value] bajo [key].
  Future<void> write(String key, String value);

  /// Elimina la entrada asociada a [key].
  Future<void> delete(String key);
}

/// Implementación de [SecureKeyValueStore] respaldada por
/// `flutter_secure_storage`.
///
/// En Android usa la configuración segura por defecto de v11+ (Android KeyStore
/// RSA-OAEP + AES-GCM sin respaldos en la nube) y en iOS Keychain accesible
/// tras el primer desbloqueo solo en este dispositivo.
class FlutterSecureKeyValueStore implements SecureKeyValueStore {
  /// Crea el almacén usando [storage] o [defaultStorage] por defecto.
  FlutterSecureKeyValueStore({FlutterSecureStorage? storage})
    : _storage = storage ?? defaultStorage;

  /// Instancia por defecto con opciones seguras para Android e iOS
  /// (`AndroidOptions.defaultOptions` usa KeyStore RSA-OAEP + AES-GCM).
  static const FlutterSecureStorage defaultStorage = FlutterSecureStorage(
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock_this_device,
    ),
  );

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}
