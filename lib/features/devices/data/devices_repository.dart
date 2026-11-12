import 'package:dio/dio.dart' show DioException;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/api_failure.dart';
import '../../../core/network/api_client.dart';
import '../domain/device_session.dart';

/// The user's own signed-in sessions. Throws [ApiFailure] on errors.
class DevicesRepository {
  DevicesRepository(this._api);

  final ApiClient _api;

  Future<T> _run<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on DioException catch (e) {
      if (e.error is ApiFailure) throw e.error as ApiFailure;
      rethrow;
    }
  }

  /// `GET /devices` — current device first, then most recently active.
  Future<List<DeviceSession>> list() async {
    final response = await _run(
      () => _api.dio.get<Map<String, dynamic>>('/devices'),
    );
    final raw = (response.data?['devices'] as List?) ?? const [];
    final devices = raw
        .whereType<Map<String, dynamic>>()
        .map(DeviceSession.fromJson)
        .toList()
      ..sort((a, b) {
        if (a.isCurrent != b.isCurrent) return a.isCurrent ? -1 : 1;
        final at = a.lastActive, bt = b.lastActive;
        if (at == null || bt == null) return at == null ? 1 : -1;
        return bt.compareTo(at);
      });
    return devices;
  }

  /// `DELETE /devices/{id}` — signs that session out. The backend refuses the
  /// current one (that is what logout is for).
  Future<void> revoke(int id) async {
    await _run(() => _api.dio.delete<Map<String, dynamic>>('/devices/$id'));
  }

  /// Signs out every session except this one. There is no single endpoint
  /// for that (`/logout-all-devices` also ends the current session), so each
  /// is revoked in turn. Returns how many could not be revoked.
  Future<int> revokeOthers(List<DeviceSession> devices) async {
    var failed = 0;
    for (final d in devices.where((d) => !d.isCurrent)) {
      try {
        await revoke(d.id);
      } on ApiFailure catch (f) {
        // Already gone (expired, or revoked from another phone) is success.
        if (f.statusCode != 404) failed++;
      }
    }
    return failed;
  }
}

final devicesRepositoryProvider = Provider<DevicesRepository>(
  (ref) => DevicesRepository(ref.watch(apiClientProvider)),
);

final devicesProvider =
    FutureProvider.autoDispose<List<DeviceSession>>((ref) {
  return ref.watch(devicesRepositoryProvider).list();
});
