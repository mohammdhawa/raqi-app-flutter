import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:doc_approval/core/network/api_client.dart';
import 'package:doc_approval/core/storage/token_storage.dart';
import 'package:doc_approval/features/devices/data/devices_repository.dart';
import 'package:doc_approval/features/devices/domain/device_session.dart';
import 'package:doc_approval/features/devices/presentation/devices_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Answers by method + path; records every request.
class _RoutedAdapter implements HttpClientAdapter {
  _RoutedAdapter(this.routes);

  final Map<String, (int, Object)> routes;
  final List<String> calls = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final key = '${options.method} ${options.path}';
    calls.add(key);
    final (status, body) = routes[key] ?? (404, {'message': 'Not found'});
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

DevicesRepository _repo(_RoutedAdapter adapter) {
  final client = ApiClient(
    tokenStorage: _TokenStorage(),
    onUnauthenticated: () {},
  );
  client.dio.httpClientAdapter = adapter;
  return DevicesRepository(client);
}

Map<String, Object?> _device(
  int id, {
  bool current = false,
  String? name,
  String platform = 'mobile',
  String? lastUsed,
}) =>
    {
      'id': id,
      'platform': platform,
      'device_name': name,
      'created_at': '2026-11-01T08:00:00.000000Z',
      'last_used_at': lastUsed,
      'expires_at': '2026-12-01T08:00:00.000000Z',
      'is_current': current,
    };

void main() {
  group('DeviceSession.displayName', () {
    DeviceSession s(String? name, {String platform = 'mobile'}) =>
        DeviceSession.fromJson(
          _device(1, name: name, platform: platform),
        );

    test('uses the phone model sent at login', () {
      expect(s('Samsung SM-A515F').displayName, 'Samsung SM-A515F');
    });

    test('names the generic label older builds sent', () {
      expect(s('Flutter android').displayName, 'هاتف أندرويد');
      expect(s(null).displayName, 'هاتف أندرويد');
    });

    test('names a dashboard session', () {
      expect(s(null, platform: 'web').displayName, 'لوحة التحكم (متصفح)');
      // Stored before the backend kept `platform`: only the name says "Web".
      expect(s('Web', platform: 'api').displayName, 'لوحة التحكم (متصفح)');
      expect(s('Web', platform: 'api').isWeb, isTrue);
    });

    test('names the login fallback for a phone', () {
      expect(s('Mobile', platform: 'api').displayName, 'هاتف أندرويد');
    });
  });

  group('DevicesRepository', () {
    test('lists the current device first, then most recently used', () async {
      final adapter = _RoutedAdapter({
        'GET /devices': (
          200,
          {
            'devices': [
              _device(1, lastUsed: '2026-11-05T08:00:00Z'),
              _device(2, lastUsed: '2026-11-10T08:00:00Z'),
              _device(3, current: true, lastUsed: '2026-11-01T08:00:00Z'),
            ],
          }
        ),
      });

      final devices = await _repo(adapter).list();

      expect(devices.map((d) => d.id), [3, 2, 1]);
      expect(devices.first.isCurrent, isTrue);
    });

    test('signing out the others never touches the current session', () async {
      final adapter = _RoutedAdapter({
        'DELETE /devices/1': (200, {'message': 'ok'}),
        // Already revoked from another phone: counts as done.
        'DELETE /devices/2': (404, {'message': 'Token not found'}),
        'DELETE /devices/4': (500, {'message': 'boom'}),
      });
      final devices = [
        DeviceSession.fromJson(_device(1)),
        DeviceSession.fromJson(_device(2)),
        DeviceSession.fromJson(_device(3, current: true)),
        DeviceSession.fromJson(_device(4)),
      ];

      final failed = await _repo(adapter).revokeOthers(devices);

      expect(adapter.calls, [
        'DELETE /devices/1',
        'DELETE /devices/2',
        'DELETE /devices/4',
      ]);
      expect(failed, 1);
    });
  });

  test('devicesCount uses the Arabic dual and plural forms', () {
    expect(devicesCount(1), 'جهاز واحد آخر');
    expect(devicesCount(2), 'جهازين آخرين');
    expect(devicesCount(5), '5 أجهزة أخرى');
    expect(devicesCount(12), '12 جهازاً آخر');
  });

  test('formatWhen reads naturally', () {
    final now = DateTime(2026, 11, 12, 15);
    expect(formatWhen(DateTime(2026, 11, 12, 9, 5), now: now), 'اليوم 09:05');
    expect(formatWhen(DateTime(2026, 11, 11, 18, 30), now: now), 'أمس 18:30');
    expect(formatWhen(DateTime(2026, 11, 3, 10), now: now), '2026/11/03');
  });

  testWidgets('DevicesScreen marks this device and offers sign-out for others',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          devicesProvider.overrideWith(
            (ref) async => [
              DeviceSession.fromJson(_device(3, current: true, name: 'Pixel 7')),
              DeviceSession.fromJson(_device(1, name: 'Samsung SM-A515F')),
            ],
          ),
        ],
        child: const MaterialApp(home: DevicesScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Pixel 7'), findsOneWidget);
    expect(find.text('الجهاز الحالي'), findsOneWidget);
    // Only the other device has its own sign-out button.
    expect(find.byTooltip('تسجيل الخروج من هذا الجهاز'), findsOneWidget);
    expect(find.text('تسجيل الخروج من كل الأجهزة الأخرى'), findsOneWidget);
  });
}
