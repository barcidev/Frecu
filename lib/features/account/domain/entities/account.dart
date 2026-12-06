import 'package:frecu/features/account/domain/entities/auth_provider.dart';
import 'package:frecu/features/pro/domain/entities/pro_plan.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'account.freezed.dart';

/// Tienda donde se compró el Pro de la cuenta.
enum ProStore {
  /// App Store (iPhone).
  appStore,

  /// Google Play (Android).
  play,
}

/// Frecu Pro guardado en la cuenta: vale en todos los teléfonos que entren
/// con ella, sea cual sea la tienda donde se compró.
@freezed
abstract class AccountPro with _$AccountPro {
  /// Crea el Pro del [plan] comprado en [store] que vence en [expiresAt].
  const factory AccountPro({
    required ProPlan plan,
    required ProStore store,
    required DateTime expiresAt,
  }) = _AccountPro;

  const AccountPro._();

  /// Si vale en [now].
  bool activeAt(DateTime now) => now.isBefore(expiresAt);
}

/// Cuenta de Frecu, creada al entrar con Google o Apple. Es opcional: solo
/// la piden Pro en varios teléfonos y abrir frecus por internet.
@freezed
abstract class Account with _$Account {
  /// Crea la cuenta [id] de [provider].
  const factory Account({
    required String id,
    required AuthProvider provider,
    String? email,
    String? name,
    AccountPro? pro,

    /// UUID que liga las compras a esta cuenta: va como `appAccountToken`
    /// (App Store) y `obfuscatedAccountId` (Google Play) al comprar. Nulo en
    /// la copia guardada por versiones anteriores, hasta leer la cuenta.
    String? storeToken,
  }) = _Account;

  const Account._();

  /// El nombre de pila (la primera palabra del nombre), o nulo.
  String? get firstName {
    final trimmed = name?.trim() ?? '';
    if (trimmed.isEmpty) return null;
    return trimmed.split(RegExp(r'\s+')).first;
  }

  /// Si la cuenta tiene Pro vigente en [now].
  bool hasProAt(DateTime now) => pro?.activeAt(now) ?? false;
}
