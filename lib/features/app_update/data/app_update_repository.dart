import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../domain/app_release.dart';

/// Reads the public release manifest, `GET /app-version`.
class AppUpdateRepository {
  AppUpdateRepository(this._api);

  final ApiClient _api;

  /// Short timeouts: this runs while the splash screen is up, and a slow or
  /// unreachable server must not hold the app back.
  static const _timeout = Duration(seconds: 4);

  Future<AppRelease> fetch() async {
    final response = await _api.dio.get<Map<String, dynamic>>(
      '/app-version',
      options: Options(sendTimeout: _timeout, receiveTimeout: _timeout),
    );
    return AppRelease.fromJson(response.data!);
  }
}

final appUpdateRepositoryProvider = Provider<AppUpdateRepository>(
  (ref) => AppUpdateRepository(ref.watch(apiClientProvider)),
);
