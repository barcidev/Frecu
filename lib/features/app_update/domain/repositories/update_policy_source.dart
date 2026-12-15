import 'package:frecu/core/result/result.dart';
import 'package:frecu/features/app_update/domain/entities/update_policy.dart';

/// Contrato para leer la [UpdatePolicy] de la configuración remota.
abstract interface class UpdatePolicySource {
  /// Si hay punto de encuentro al que preguntar. Sin él, [fetch] falla con
  /// `Failure.network()` sin pedir nada.
  bool get isAvailable;

  /// La política vigente. Si el punto de encuentro exige actualizar la app
  /// (`426`), una política forzada. Sin conexión, con otro estado o sin
  /// punto de encuentro, `Failure.network()`.
  Future<Result<UpdatePolicy>> fetch();
}
