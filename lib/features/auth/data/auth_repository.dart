import 'dart:convert';
import 'package:dio/dio.dart' show DioException, Options;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/api_failure.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/device_label.dart';
import '../../../core/storage/token_storage.dart';
import '../domain/user.dart';

/// Result of a successful login: the user + the bearer token.
class AuthResult {
  AuthResult({required this.user, required this.token});
  final User user;
  final String token;
}

/// Talks to the auth endpoints. The exact login endpoint isn't in the
/// provided documentation ("auth endpoints assumed to already exist"), so
/// we follow the standard Sanctum-issuing convention: POST /login with
/// email + password, returning `{ user, token }`. Adjust if your backend
/// uses a different shape.
class AuthRepository {
  AuthRepository(this._api, this._storage);

  final ApiClient _api;
  final TokenStorage _storage;

  Future<T> _run<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on DioException catch (e) {
      if (e.error is ApiFailure) throw e.error as ApiFailure;
      rethrow;
    }
  }

  Future<AuthResult> login({
    required String email,
    required String password,
  }) async {
    final deviceName = await currentDeviceLabel();
    final response = await _run(() => _api.dio.post<Map<String, dynamic>>(
          '/login',
          data: {
            'email': email,
            'password': password,
            'platform': 'mobile',
            'device_name': deviceName,
          },
        ));
    final data = response.data!;
    final token = data['token'] as String;
    final user = await _profileWithPermissions(
      token,
      User.fromJson(data['user'] as Map<String, dynamic>),
    );

    // One atomic write: a half-stored session is worse than none, because the
    // API client re-reads the token on every request and would hand the user a
    // working-looking screen that 401s on its first call. writeSession()
    // guarantees all-or-nothing, so a TokenStorageException here means nothing
    // was kept — let it reach the login screen.
    await _storage.writeSession(
      token: token,
      userJson: jsonEncode(user.toJson()),
    );

    return AuthResult(user: user, token: token);
  }

  /// The login response carries the user but not their permission keys, which
  /// only `/me` sends. Asked once here so permission-gated screens work from
  /// the first session rather than the next launch. Best effort: on any
  /// failure the login profile is kept and the role-based fallbacks apply.
  Future<User> _profileWithPermissions(String token, User fallback) async {
    try {
      final response = await _api.dio.get<Map<String, dynamic>>(
        '/me',
        // Not stored yet, so the interceptor has nothing to attach.
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      final data = response.data;
      return data == null ? fallback : User.fromJson(data);
    } catch (_) {
      return fallback;
    }
  }

  Future<void> logout({bool logoutFromAll = false}) async {
    // Best-effort: hit the backend, but always clear local state.
    try {
      await _api.dio.post(
        '/logout',
        data: logoutFromAll ? {'logout_from_all': true} : null,
      );
    } catch (_) {
      // Ignore — token might already be invalid; we still clear locally.
    }
    await _storage.clear();
  }

  /// Restore a previously-saved session on app start.
  Future<User?> restoreSession() async {
    final token = await _storage.read();
    if (token == null || token.isEmpty) return null;
    final userJson = await _storage.readUserJson();
    if (userJson == null) {
      // Half a session — most likely one key survived a corruption wipe. The
      // token would still be attached to every request on behalf of a user we
      // cannot reconstruct, so drop it rather than leave it lying around.
      await _storage.clear();
      return null;
    }
    late final User cachedUser;
    try {
      cachedUser = User.fromJson(
        jsonDecode(userJson) as Map<String, dynamic>,
      );
    } catch (_) {
      await _storage.clear();
      return null;
    }

    try {
      // The server is authoritative for role and boolean capabilities. Do not
      // render a role-dependent screen from the cached profile first: a user
      // may have been transferred or demoted while the app was closed.
      final response = await _run(
        () => _api.dio.get<Map<String, dynamic>>('/me'),
      );
      final freshUser = User.fromJson(response.data!);

      await _storage.writeSession(
        token: token,
        userJson: jsonEncode(freshUser.toJson()),
      );

      return freshUser;
    } on ApiFailure catch (failure) {
      if (failure.code == ApiErrorCode.unauthenticated ||
          failure.statusCode == 401) {
        await _storage.clear();
        return null;
      }

      final status = failure.statusCode;
      final isServerFailure = status != null && status >= 500 && status <= 599;
      if (failure.code == ApiErrorCode.network || isServerFailure) {
        // Offline attendance capture is intentionally local-first. A temporary
        // server outage is equivalent at bootstrap: the token was not
        // rejected, so preserve the cached session while marking every cached
        // capability as stale until a later launch can refresh it.
        return cachedUser.copyWith(sessionStale: true);
      }

      rethrow;
    }
  }
}

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(
    ref.watch(apiClientProvider),
    ref.watch(tokenStorageProvider),
  );
});
