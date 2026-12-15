import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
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
  /// Crea la credencial con su [idToken] y el [nonce] con que se pidió.
  const GoogleCredential(this.idToken, {this.nonce});

  /// JWT firmado por Google.
  final String idToken;

  /// Nonce en claro; el token lleva su SHA-256 ([SignInNonce.hash]).
  final String? nonce;
}

/// Credencial de Apple. Los nombres solo llegan la primera vez.
final class AppleCredential extends SocialCredential {
  /// Crea la credencial.
  const AppleCredential({
    required this.identityToken,
    required this.authorizationCode,
    this.givenName,
    this.familyName,
    this.nonce,
    this.userIdentifier,
  });

  /// JWT firmado por Apple.
  final String identityToken;

  /// Código de un solo uso para que el servidor pida el token de Apple.
  final String authorizationCode;

  /// Nombre de pila, solo la primera vez.
  final String? givenName;

  /// Apellido, solo la primera vez.
  final String? familyName;

  /// Nonce en claro; el token lleva su SHA-256 ([SignInNonce.hash]).
  final String? nonce;

  /// Id de la persona en Apple (`sub`), si el sistema lo entrega.
  final String? userIdentifier;
}

/// Nonce de un inicio de sesión: la app manda su SHA-256 (hex) a Google o
/// Apple, que lo copian en el token, y el valor en claro al servidor, que
/// exige que coincidan (un token robado no sirve sin el valor en claro).
abstract final class SignInNonce {
  /// Un valor aleatorio nuevo (32 bytes en base64url).
  static String generate([Random? random]) {
    final source = random ?? Random.secure();
    final bytes = List<int>.generate(32, (_) => source.nextInt(256));
    return base64Url.encode(bytes).replaceAll('=', '');
  }

  /// El SHA-256 en hex de [nonce], lo que va al proveedor.
  static String hash(String nonce) =>
      sha256.convert(utf8.encode(nonce)).toString();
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

  /// Nonce de Google: `google_sign_in` 7 lo fija una sola vez, en
  /// `initialize`, así que vale para todos los inicios de este arranque.
  String? _googleNonce;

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
        nonce: SignInNonce.hash(_googleNonce = SignInNonce.generate()),
      ));
    } on Object {
      // Una inicialización fallida no se guarda: el próximo intento la repite.
      _googleReady = null;
      _googleNonce = null;
      rethrow;
    }
    final account =
        (ios ? null : await _googleBottomSheet()) ??
        await GoogleSignIn.instance.authenticate();
    final token = account.authentication.idToken;
    if (token == null || token.isEmpty) {
      return const Result.failure(
        Failure.account(AccountFailureReason.invalidToken),
      );
    }
    return Result.success(GoogleCredential(token, nonce: _googleNonce));
  }

  /// Android: la hoja inferior de Google (`authenticate` abre el diálogo
  /// grande). Nula si no hay cuentas o Google no la muestra (enfriamiento
  /// tras cerrarla), para caer en `authenticate`. Si la persona la cierra,
  /// lanza `canceled`: es cancelar, sin abrir el diálogo.
  Future<GoogleSignInAccount?> _googleBottomSheet() async {
    try {
      return await GoogleSignIn.instance.attemptLightweightAuthentication(
        reportAllExceptions: true,
      );
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) rethrow;
      AppLogger.w('Google bottom sheet unavailable: ${e.code}');
      return null;
    }
  }

  Future<Result<SocialCredential>> _apple() async {
    final nonce = SignInNonce.generate();
    final state = SignInNonce.generate();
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
      nonce: SignInNonce.hash(nonce),
      state: state,
    );
    final token = credential.identityToken;
    if (token == null || token.isEmpty) {
      return const Result.failure(
        Failure.account(AccountFailureReason.invalidToken),
      );
    }
    // El retorno (en Android, por el navegador) debe ser el de esta petición.
    if (credential.state != state) {
      AppLogger.w('Sign in with Apple answered another request');
      return const Result.failure(Failure.account(AccountFailureReason.failed));
    }
    return Result.success(
      AppleCredential(
        identityToken: token,
        authorizationCode: credential.authorizationCode,
        givenName: credential.givenName,
        familyName: credential.familyName,
        nonce: nonce,
        userIdentifier: credential.userIdentifier,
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
