import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:doc_approval/core/network/api_client.dart';
import 'package:doc_approval/core/storage/token_storage.dart';
import 'package:doc_approval/features/attendance/data/attendance_repository.dart';
import 'package:doc_approval/features/attendance/domain/attendance_geo.dart';
import 'package:flutter_test/flutter_test.dart';

/// Answers every request with one canned response.
class _CannedAdapter implements HttpClientAdapter {
  _CannedAdapter(this.status, this.body);

  final int status;
  final Object body;
  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class _TokenStorage extends Fake implements TokenStorage {
  @override
  Future<String?> read() async => 'token';

  @override
  Future<void> clear() async {}
}

AttendanceRepository _repo(_CannedAdapter adapter) {
  final client = ApiClient(
    tokenStorage: _TokenStorage(),
    onUnauthenticated: () {},
  );
  client.dio.httpClientAdapter = adapter;
  return AttendanceRepository(client);
}

/// GET /api/attendance/context exactly as the server sends it: the policy is
/// the top-level object (AttendanceAttemptService::context, pinned by the
/// backend's AttendanceAttemptTest), not wrapped in a `context` key.
Map<String, Object?> _serverPolicy(String mode) => {
      'mode': mode,
      'mode_label': 'label',
      'online_only': mode != 'disabled',
      'shows_geo_result': mode == 'enforced',
      'max_fix_age_s': 60,
      'work_location': {
        'id': 1,
        'name': 'مكتب حلب — Aleppo Office',
        'code': 'ALEPPO',
        'radius_m': 100,
        'max_accuracy_m': 100,
        'configured': true,
      },
      'server_time': '2026-12-17T03:50:02+03:00',
      'today_attempts': <Object>[],
    };

void main() {
  group('AttendanceRepository.context', () {
    test('reads an enforced policy from the top-level body the server sends',
        () async {
      final adapter = _CannedAdapter(200, _serverPolicy('enforced'));
      final context = await _repo(adapter).context();

      expect(adapter.requests.single.path, '/attendance/context');
      expect(context.mode, AttendanceContext.modeEnforced);
      expect(context.onlineOnly, isTrue,
          reason: 'enforced must take the live path, never the offline queue');
      expect(context.showsGeoResult, isTrue);
      expect(context.workLocationName, 'مكتب حلب — Aleppo Office');
      expect(context.maxAccuracyMeters, 100);
      expect(context.workLocationConfigured, isTrue);
    });

    test('monitoring is online-only too, without showing the result',
        () async {
      final context =
          await _repo(_CannedAdapter(200, _serverPolicy('monitoring'))).context();

      expect(context.mode, 'monitoring');
      expect(context.onlineOnly, isTrue);
      expect(context.showsGeoResult, isFalse);
    });

    test('disabled keeps the offline flow', () async {
      final context =
          await _repo(_CannedAdapter(200, _serverPolicy('disabled'))).context();

      expect(context.mode, AttendanceContext.modeDisabled);
      expect(context.onlineOnly, isFalse);
    });

    test('a policy wrapped in a context key is still read', () async {
      final context = await _repo(
        _CannedAdapter(200, {'context': _serverPolicy('enforced')}),
      ).context();

      expect(context.mode, AttendanceContext.modeEnforced);
      expect(context.onlineOnly, isTrue);
    });

    test('a server that predates the endpoint (404) gets the classic policy',
        () async {
      final context = await _repo(
        _CannedAdapter(404, {'message': 'Not Found'}),
      ).context();

      expect(context.mode, AttendanceContext.modeDisabled);
      expect(context.onlineOnly, isFalse);
    });

    test('a 200 without a mode is not read as "disabled"', () async {
      await expectLater(
        _repo(_CannedAdapter(200, {'unexpected': true})).context(),
        throwsA(isA<FormatException>()),
      );
    });
  });
}
