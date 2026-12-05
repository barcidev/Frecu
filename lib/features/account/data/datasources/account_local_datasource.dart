import 'dart:convert';

import 'package:frecu/features/account/data/datasources/account_json.dart';
import 'package:frecu/features/account/domain/entities/account.dart';
import 'package:frecu/features/settings/data/datasources/secure_key_value_store.dart';

/// La sesión y una copia de la cuenta, cifradas en el teléfono: así la app
/// sabe quién eres (y si tienes Pro) aunque abra sin internet.
class AccountLocalDataSource {
  /// Crea la fuente sobre el almacén cifrado `store`.
  AccountLocalDataSource(this._store);

  final SecureKeyValueStore _store;

  static const String _sessionKey = 'account.session';
  static const String _accountKey = 'account.data';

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

  /// Borra la sesión y la cuenta.
  Future<void> clear() async {
    await _store.delete(_sessionKey);
    await _store.delete(_accountKey);
  }
}
