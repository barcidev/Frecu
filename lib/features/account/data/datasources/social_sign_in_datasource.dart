import 'dart:async';

import 'package:frecu/core/constants/account_config.dart';
import 'package:frecu/core/constants/cloud_config.dart';
import 'package:frecu/core/error/failure.dart';
import 'package:frecu/core/logging/app_logger.dart';
import 'package:frecu/core/result/result.dart';
import 'package:frecu/features/account/domain/entities/auth_provider.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

/// Lo que entregan Google o Apple al entrar, para canjearlo en el servidor.
sealed class SocialCredential {
  const SocialCredential();
}

/// Token de identidad de Google.
final class GoogleCredential extends SocialCredential {
  /// Crea la credencial con su [idToken].
  const GoogleCredential(this.idToken);

  /// JWT firmado por Google.
  final String idToken;
}

/// Credencial de Apple. Los nombres solo llegan la primera vez.
final class AppleCredential extends SocialCredential {
  /// Crea la credencial.
  const AppleCredential({
    required this.identityToken,
    required this.authorizationCode,
    this.givenName,
    this.familyName,
  });

  /// JWT firmado por Apple.
  final String identityToken;

  /// Código de un solo uso para que el servidor pida el token de Apple.
  final String authorizationCode;

  /// Nombre de pila, solo la primera vez.
  final String? givenName;

  /// Apellido, solo la primera vez.
  final String? familyName;
}

/// Las hojas de Google y Apple del sistema.
abstract interface class SocialSignInDataSource {
  /// Con qué se puede entrar, en el orden en que se muestra.
  List<AuthProvider> get providers;

  /// Abre la hoja de [provider]. Falla con `cancelled` si la persona la
  /// cierra.
  Future<Result<SocialCredential>> signIn(AuthProvider provider);

  /// Olvida la cuenta de Google elegida, para poder elegir otra la próxima
  /// vez. Apple no guarda nada en la app.
  Future<void> signOut();
}

/// [SocialSignInDataSource] con `google_sign_in` y `sign_in_with_apple`.
class PluginSocialSignInDataSource implements SocialSignInDataSource {
  /// Crea la fuente para iOS ([ios]) o Android.
  PluginSocialSignInDataSource({
    required this.ios,
    this.config = AccountConfig.fromEnvironment,
    this.cloud = CloudConfig.fromEnvironment,
  });

  /// Si corre en iOS (si no, Android).
  final bool ios;

  /// Ids de cliente.
  final AccountConfig config;

  /// Punto de encuentro (el retorno de Apple en Android pasa por él).
  final CloudConfig cloud;

  Future<void>? _googleReady;

  bool get _googleConfigured =>
      config.googleServerClientId.isNotEmpty &&
      (!ios || config.googleIosClientId.isNotEmpty);

  bool get _appleConfigured =>
      ios || (config.appleServiceId.isNotEmpty && cloud.isEnabled);

  @override
  List<AuthProvider> get providers {
    if (!cloud.isEnabled) return const [];
    final google = _googleConfigured;
    final apple = _appleConfigured;
    return [
      if (ios && apple) AuthProvider.apple,
      if (google) AuthProvider.google,
      if (!ios && apple) AuthProvider.apple,
    ];
  }

  @override
  Future<Result<SocialCredential>> signIn(AuthProvider provider) async {
    try {
      return switch (provider) {
        AuthProvider.google => await _google(),
        AuthProvider.apple => await _apple(),
      };
    } on GoogleSignInException catch (e) {
      return _fail(e.code == GoogleSignInExceptionCode.canceled, e);
    } on SignInWithAppleAuthorizationException catch (e) {
      // En iOS, sin cuenta de Apple en el teléfono el sistema ya avisó
      // («Inicia sesión en Configuración») y responde `unknown`: es como
      // cancelar, no un fallo que reintentar.
      return _fail(
        e.code == AuthorizationErrorCode.canceled ||
            (ios && e.code == AuthorizationErrorCode.unknown),
        e,
      );
    } on Object catch (e) {
      return _fail(false, e);
    }
  }

  Future<Result<SocialCredential>> _google() async {
    try {
      await (_googleReady ??= GoogleSignIn.instance.initialize(
        clientId: ios ? config.googleIosClientId : null,
        serverClientId: config.googleServerClientId,
      ));
    } on Object {
      // Una inicialización fallida no se guarda: el próximo intento la repite.
      _googleReady = null;
      rethrow;
    }
    final account = await GoogleSignIn.instance.authenticate();
    final token = account.authentication.idToken;
    if (token == null || token.isEmpty) {
      return const Result.failure(
        Failure.account(AccountFailureReason.invalidToken),
      );
    }
    return Result.success(GoogleCredential(token));
  }

  Future<Result<SocialCredential>> _apple() async {
    final credential = await SignInWithApple.getAppleIDCredential(
      scopes: const [
        AppleIDAuthorizationScopes.email,
        AppleIDAuthorizationScopes.fullName,
      ],
      webAuthenticationOptions: ios
          ? null
          : WebAuthenticationOptions(
              clientId: config.appleServiceId,
              redirectUri: cloud.appleCallback,
            ),
    );
    final token = credential.identityToken;
    if (token == null || token.isEmpty) {
      return const Result.failure(
        Failure.account(AccountFailureReason.invalidToken),
      );
    }
    return Result.success(
      AppleCredential(
        identityToken: token,
        authorizationCode: credential.authorizationCode,
        givenName: credential.givenName,
        familyName: credential.familyName,
      ),
    );
  }

  Result<SocialCredential> _fail(bool cancelled, Object error) {
    if (cancelled) {
      return const Result.failure(
        Failure.account(AccountFailureReason.cancelled),
      );
    }
    AppLogger.w('Social sign-in failed: $error');
    return const Result.failure(Failure.account(AccountFailureReason.failed));
  }

  @override
  Future<void> signOut() async {
    if (_googleReady == null) return;
    try {
      await _googleReady;
      await GoogleSignIn.instance.signOut();
    } on Object catch (e) {
      AppLogger.w('Google sign-out failed: $e');
    }
  }
}
