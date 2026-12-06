import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:frecu/core/constants/cloud_config.dart';
import 'package:frecu/core/error/failure.dart';
import 'package:frecu/core/logging/app_logger.dart';
import 'package:frecu/core/result/result.dart';
import 'package:frecu/features/account/data/datasources/account_json.dart';
import 'package:frecu/features/account/domain/entities/account.dart';
import 'package:frecu/features/pro/domain/entities/store_purchase.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// Sesión nueva de la cuenta, tal como la entrega el servidor al entrar.
typedef SignedIn = ({String session, Account account});

/// La cuenta al día y, si el servidor la renovó, la sesión nueva.
typedef Fetched = ({Account account, String? session});

/// La API de cuentas del punto de encuentro (`docs/cuentas.md`): entrar con
/// el token de Google o Apple, leer y borrar la cuenta, y vincular compras.
class AccountApiDataSource {
  /// Crea la fuente con el [config] del modo internet.
  AccountApiDataSource({
    this.config = CloudConfig.fromEnvironment,
    this.timeout = const Duration(seconds: 15),
    HttpClient Function()? httpClientFactory,
    Future<String> Function()? appVersionLoader,
  }) : _httpClientFactory = httpClientFactory ?? HttpClient.new,
       _appVersionLoader = appVersionLoader ?? _platformVersion;

  /// Tamaño máximo del cuerpo de una respuesta (64 KB).
  static const int maxResponseBytes = 64 * 1024;

  /// Punto de encuentro.
  final CloudConfig config;

  /// Espera máxima de la conexión, la respuesta y su cuerpo.
  final Duration timeout;

  final HttpClient Function() _httpClientFactory;
  final Future<String> Function() _appVersionLoader;
  Future<String>? _appVersion;

  /// Si hay servidor de cuentas en esta compilación.
  bool get isAvailable => config.isEnabled;

  /// Entra con el token de identidad de Google y el [nonce] en claro con
  /// que se pidió (el servidor lo compara con el del token).
  Future<Result<SignedIn>> signInGoogle(
    String idToken, {
    String? nonce,
  }) async => _signedIn(
    await _send(
      'POST',
      '/auth/google',
      body: {'idToken': idToken, 'nonce': ?nonce},
    ),
  );

  /// Entra con la credencial de Apple. Los nombres solo llegan la primera
  /// vez que la persona autoriza a Frecu; [nonce] es el valor en claro.
  Future<Result<SignedIn>> signInApple({
    required String identityToken,
    required String authorizationCode,
    String? givenName,
    String? familyName,
    String? nonce,
  }) async => _signedIn(
    await _send(
      'POST',
      '/auth/apple',
      body: {
        'identityToken': identityToken,
        'authorizationCode': authorizationCode,
        'givenName': ?givenName,
        'familyName': ?familyName,
        'nonce': ?nonce,
      },
    ),
  );

  /// La cuenta de [session], al día, con la sesión renovada (vence a los 90
  /// días: la app la reemplaza cada vez que lee la cuenta).
  Future<Result<Fetched>> fetch(String session) async =>
      _fetched(await _send('GET', '/account', session: session));

  /// Borra la cuenta de [session].
  Future<Result<void>> delete(String session) async {
    final result = await _send('DELETE', '/account', session: session);
    return switch (result) {
      Success() => const Result.success(null),
      FailureResult(:final failure) => Result.failure(failure),
    };
  }

  /// Vincula [purchase] a la cuenta de [session].
  Future<Result<Account>> link(String session, StorePurchase purchase) async =>
      _account(
        await _send(
          'POST',
          '/pro/link',
          session: session,
          body: switch (purchase) {
            AppStorePurchase(:final productId, :final transactionId) => {
              'platform': 'ios',
              'productId': productId,
              'transactionId': transactionId,
            },
            PlayPurchase(:final productId, :final purchaseToken) => {
              'platform': 'android',
              'productId': productId,
              'purchaseToken': purchaseToken,
            },
          },
        ),
      );

  Result<SignedIn> _signedIn(Result<Object?> result) => switch (result) {
    FailureResult(:final failure) => Result.failure(failure),
    Success(:final data) => switch (data) {
      {'session': final String session, 'account': final Object? json}
          when session.isNotEmpty && AccountJson.parse(json) != null =>
        Result.success((session: session, account: AccountJson.parse(json)!)),
      _ => _malformed(),
    },
  };

  Result<Fetched> _fetched(Result<Object?> result) =>
      switch (_account(result)) {
        FailureResult(:final failure) => Result.failure(failure),
        Success(data: final account) => Result.success((
          account: account,
          session: switch (result) {
            Success(data: {'session': final String renewed})
                when renewed.isNotEmpty =>
              renewed,
            _ => null,
          },
        )),
      };

  Result<Account> _account(Result<Object?> result) => switch (result) {
    FailureResult(:final failure) => Result.failure(failure),
    Success(:final data) => switch (data) {
      {'account': final Object? json} when AccountJson.parse(json) != null =>
        Result.success(AccountJson.parse(json)!),
      _ => _malformed(),
    },
  };

  static Result<T> _malformed<T>() {
    AppLogger.w('Account API answered something unexpected');
    return const Result.failure(Failure.account(AccountFailureReason.failed));
  }

  /// Hace la solicitud y devuelve el JSON de la respuesta (nulo si no hay
  /// cuerpo), o la falla según el código HTTP.
  Future<Result<Object?>> _send(
    String method,
    String path, {
    String? session,
    Map<String, Object?>? body,
  }) async {
    if (!isAvailable) {
      return const Result.failure(
        Failure.account(AccountFailureReason.notConfigured),
      );
    }
    final client = _httpClientFactory();
    try {
      final request = await client
          .openUrl(method, config.accountApi(path))
          .timeout(timeout);
      request.headers.set(
        CloudConfig.appVersionHeader,
        await (_appVersion ??= _loadVersion()),
        preserveHeaderCase: true,
      );
      if (session != null) {
        request.headers.set(
          CloudConfig.sessionHeader,
          session,
          preserveHeaderCase: true,
        );
      }
      if (body != null) {
        request.headers.contentType = ContentType.json;
        request.add(utf8.encode(jsonEncode(body)));
      }
      final response = await request.close().timeout(timeout);
      final text = await _readBody(response).timeout(timeout);
      final json = _decode(text);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return Result.success(json);
      }
      return Result.failure(_failureFor(response.statusCode, json));
    } on Object catch (e) {
      AppLogger.w('Account API $method $path failed: $e');
      return const Result.failure(
        Failure.account(AccountFailureReason.network),
      );
    } finally {
      client.close(force: true);
    }
  }

  /// La falla del código HTTP [status] y el cuerpo `{"error": …}`.
  static Failure _failureFor(int status, Object? json) {
    final error = json is Map<String, dynamic> ? json['error'] : null;
    final hint = json is Map<String, dynamic> ? json['hint'] : null;
    AppLogger.w('Account API refused: $status $error');
    final reason = switch (error) {
      'invalid_token' => AccountFailureReason.invalidToken,
      'no_session' => AccountFailureReason.noSession,
      'taken' => AccountFailureReason.taken,
      'invalid_receipt' => AccountFailureReason.invalidReceipt,
      'not_configured' => AccountFailureReason.notConfigured,
      'store_unavailable' || 'rate_limited' => AccountFailureReason.unavailable,
      _ when status == HttpStatus.unauthorized =>
        AccountFailureReason.noSession,
      _ when status >= 500 || status == HttpStatus.tooManyRequests =>
        AccountFailureReason.unavailable,
      _ => AccountFailureReason.failed,
    };
    return Failure.account(reason, hint: hint is String ? hint : null);
  }

  static Object? _decode(String? text) {
    if (text == null || text.isEmpty) return null;
    try {
      return jsonDecode(text);
    } on FormatException {
      return null;
    }
  }

  Future<String> _loadVersion() async {
    try {
      final version = (await _appVersionLoader()).trim();
      return version.isEmpty ? CloudConfig.fallbackAppVersion : version;
    } on Object {
      return CloudConfig.fallbackAppVersion;
    }
  }

  static Future<String> _platformVersion() async =>
      (await PackageInfo.fromPlatform()).version;

  static Future<String?> _readBody(HttpClientResponse response) async {
    if (response.contentLength > maxResponseBytes) return null;
    final builder = BytesBuilder(copy: false);
    var total = 0;
    await for (final chunk in response) {
      total += chunk.length;
      if (total > maxResponseBytes) return null;
      builder.add(chunk);
    }
    return utf8.decode(builder.takeBytes());
  }
}
