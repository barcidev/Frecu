import 'package:frecu/core/result/result.dart';
import 'package:frecu/features/account/domain/entities/account.dart';
import 'package:frecu/features/account/domain/entities/auth_provider.dart';
import 'package:frecu/features/pro/domain/entities/store_purchase.dart';

/// Cuenta de Frecu con Google o Apple, guardada en el punto de encuentro
/// (el Worker de join.frecu.app). Los fallos llegan como
/// `Failure.account` con su motivo.
abstract interface class AccountRepository {
  /// Con qué se puede entrar en esta compilación y plataforma, en el orden
  /// en que se muestran (Apple primero en iOS, Google primero en Android).
  /// Vacío si no hay cuentas.
  List<AuthProvider> get providers;

  /// La cuenta con sesión en este teléfono, o nula; empieza con la guardada
  /// y cambia al entrar, salir, borrarla o actualizarla.
  Stream<Account?> watchAccount();

  /// Abre la hoja de Google o Apple y entra a la cuenta de Frecu.
  Future<Result<Account>> signIn(AuthProvider provider);

  /// Pide al servidor la cuenta al día (por ejemplo, un Pro renovado). Si la
  /// sesión ya no vale, sale de la cuenta y responde nula.
  Future<Result<Account?>> refresh();

  /// Sale de la cuenta en este teléfono. El Pro sigue en la cuenta.
  Future<void> signOut();

  /// Borra la cuenta en el servidor (y revoca el acceso de Apple) y sale.
  Future<Result<void>> delete();

  /// Guarda en la cuenta la compra [purchase] de la tienda, tras validarla
  /// el servidor. Falla con `taken` si ya es de otra cuenta.
  Future<Result<Account>> linkPurchase(StorePurchase purchase);

  /// La sesión para el servidor, o nula sin cuenta.
  Future<String?> session();
}
