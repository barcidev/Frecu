import 'package:frecu/features/account/domain/entities/account.dart';
import 'package:frecu/features/account/domain/entities/auth_provider.dart';
import 'package:frecu/features/pro/domain/entities/pro_plan.dart';

/// Lee y escribe la cuenta en el JSON del servidor (`docs/cuentas.md`), que
/// también es el formato de la copia guardada en el teléfono.
abstract final class AccountJson {
  /// La cuenta de [json], o nula si no tiene la forma esperada.
  static Account? parse(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    final id = json['id'];
    final provider = _provider(json['provider']);
    if (id is! String || id.isEmpty || provider == null) return null;
    return Account(
      id: id,
      provider: provider,
      email: _text(json['email']),
      name: _text(json['name']),
      pro: _pro(json['pro']),
      storeToken: _uuid(json['storeAccountToken']),
    );
  }

  /// [account] en el JSON del servidor.
  static Map<String, Object?> encode(Account account) => {
    'id': account.id,
    'provider': account.provider.name,
    'email': account.email,
    'name': account.name,
    'storeAccountToken': account.storeToken,
    'pro': switch (account.pro) {
      null => null,
      final pro => {
        'plan': pro.plan.name,
        'store': _storeName(pro.store),
        'expiresAt': pro.expiresAt.toUtc().toIso8601String(),
      },
    },
  };

  static AuthProvider? _provider(Object? value) => switch (value) {
    'google' => AuthProvider.google,
    'apple' => AuthProvider.apple,
    _ => null,
  };

  static String? _text(Object? value) {
    if (value is! String) return null;
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  static final RegExp _uuidPattern = RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  );

  /// Un UUID válido en minúsculas, o nulo (StoreKit exige un UUID).
  static String? _uuid(Object? value) =>
      value is String && _uuidPattern.hasMatch(value)
      ? value.toLowerCase()
      : null;

  static AccountPro? _pro(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    final plan = switch (json['plan']) {
      'monthly' => ProPlan.monthly,
      'annual' => ProPlan.annual,
      _ => null,
    };
    final store = switch (json['store']) {
      'app_store' => ProStore.appStore,
      'play' => ProStore.play,
      _ => null,
    };
    final expires = json['expiresAt'];
    final expiresAt = expires is String ? DateTime.tryParse(expires) : null;
    if (plan == null || store == null || expiresAt == null) return null;
    return AccountPro(plan: plan, store: store, expiresAt: expiresAt);
  }

  static String _storeName(ProStore store) => switch (store) {
    ProStore.appStore => 'app_store',
    ProStore.play => 'play',
  };
}
