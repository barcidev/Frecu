import 'dart:convert';

import 'package:frecu/features/account/data/datasources/account_json.dart';
import 'package:frecu/features/account/domain/entities/account.dart';
import 'package:frecu/features/settings/data/datasources/secure_key_value_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Nombre que Apple entregó al entrar (solo la primera vez) y que el servidor
/// todavía no confirmó.
typedef PendingAppleName = ({
  String? userIdentifier,
  String? givenName,
  String? familyName,
});

/// La sesión y una copia de la cuenta, cifradas en el teléfono: así la app
/// sabe quién eres (y si tienes Pro) aunque abra sin internet.
class AccountLocalDataSource {
  /// Crea la fuente sobre el almacén cifrado `store`. Con `preferences`
  /// (preferencias normales, que se borran al desinstalar) detecta una
  /// instalación nueva ([forgetIfReinstalled]).
  AccountLocalDataSource(this._store, {this._preferences});

  final SecureKeyValueStore _store;
  final SharedPreferencesAsync? _preferences;

  static const String _sessionKey = 'account.session';
  static const String _accountKey = 'account.data';
  static const String _linkedKey = 'account.linkedPurchase';
  static const String _appleNameKey = 'account.pendingAppleName';

  /// Marca en las preferencias normales de que esta instalación ya arrancó.
  static const String installedKey = 'account.installed';

  /// En iOS el Keychain sobrevive a desinstalar la app: en el primer arranque
  /// de una instalación (sin la marca en las preferencias, que sí se borran)
  /// olvida la sesión guardada. Devuelve si la borró.
  Future<bool> forgetIfReinstalled() async {
    final preferences = _preferences;
    if (preferences == null) return false;
    if (await preferences.getBool(installedKey) ?? false) return false;
    await clear();
    await _store.delete(_appleNameKey);
    await preferences.setBool(installedKey, true);
    return true;
  }

  /// La sesión guardada, o nula.
  Future<String?> readSession() => _store.read(_sessionKey);

  /// La cuenta guardada, o nula si no hay o no se puede leer.
  Future<Account?> readAccount() async {
    final text = await _store.read(_accountKey);
    if (text == null) return null;
    try {
      return AccountJson.parse(jsonDecode(text));
    } on FormatException {
      return null;
    }
  }

  /// Guarda la [session] y la [account].
  Future<void> write({
    required String session,
    required Account account,
  }) async {
    await _store.write(_sessionKey, session);
    await writeAccount(account);
  }

  /// Guarda la [account] al día, con la misma sesión.
  Future<void> writeAccount(Account account) =>
      _store.write(_accountKey, jsonEncode(AccountJson.encode(account)));

  /// La última compra que el servidor confirmó en una cuenta
  /// (`<cuenta>|<tienda>:<id>`), o nula.
  Future<String?> readLinkedPurchase() => _store.read(_linkedKey);

  /// Guarda la última compra vinculada ([readLinkedPurchase]).
  Future<void> writeLinkedPurchase(String key) => _store.write(_linkedKey, key);

  /// El nombre de Apple que espera confirmación del servidor, o nulo.
  Future<PendingAppleName?> readPendingAppleName() async {
    final text = await _store.read(_appleNameKey);
    if (text == null) return null;
    try {
      final json = jsonDecode(text);
      if (json is! Map<String, dynamic>) return null;
      String? field(String key) =>
          json[key] is String ? json[key] as String : null;
      return (
        userIdentifier: field('user'),
        givenName: field('given'),
        familyName: field('family'),
      );
    } on FormatException {
      return null;
    }
  }

  /// Guarda el nombre de Apple hasta que el servidor lo confirme.
  Future<void> writePendingAppleName(PendingAppleName name) => _store.write(
    _appleNameKey,
    jsonEncode({
      'user': name.userIdentifier,
      'given': name.givenName,
      'family': name.familyName,
    }),
  );

  /// Olvida el nombre de Apple pendiente.
  Future<void> clearPendingAppleName() => _store.delete(_appleNameKey);

  /// Borra la sesión, la cuenta y la última compra vinculada.
  Future<void> clear() async {
    await _store.delete(_sessionKey);
    await _store.delete(_accountKey);
    await _store.delete(_linkedKey);
  }
}
