import 'package:doc_approval/features/attendance/domain/attendance_capture_draft.dart';
import 'package:doc_approval/features/attendance/domain/attendance_geo.dart';
import 'package:doc_approval/features/attendance/domain/attendance_record.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AttendanceContext', () {
    test('reads the server policy, work location included', () {
      final context = AttendanceContext.fromJson({
        'mode': 'monitoring',
        'mode_label': 'مراقبة تجريبية',
        'online_only': true,
        'shows_geo_result': false,
        'max_fix_age_s': 45,
        'work_location': {
          'id': 1,
          'name': 'مكتب حلب',
          'code': 'ALEPPO',
          'radius_m': 100,
          'max_accuracy_m': '75.5',
          'configured': true,
        },
      });

      expect(context.mode, AttendanceContext.modeMonitoring);
      expect(context.onlineOnly, isTrue);
      expect(context.showsGeoResult, isFalse);
      expect(context.isEnforced, isFalse);
      expect(context.maxFixAgeSeconds, 45);
      expect(context.workLocationName, 'مكتب حلب');
      expect(context.maxAccuracyMeters, 75.5);
      expect(context.workLocationConfigured, isTrue);
    });

    test('anything missing reads as the classic offline flow', () {
      final context = AttendanceContext.fromJson(const {});
      expect(context.mode, AttendanceContext.modeDisabled);
      expect(context.onlineOnly, isFalse);
      expect(context.maxFixAgeSeconds, 60);
      expect(context.workLocationName, isNull);
      expect(AttendanceContext.legacy.onlineOnly, isFalse);
    });

    test('the cached copy restores whether the policy was online-only', () {
      const live = AttendanceContext(
        mode: 'monitoring',
        onlineOnly: true,
        showsGeoResult: false,
        maxFixAgeSeconds: 60,
      );
      final restored = AttendanceContext.fromJson(live.toCacheJson());
      expect(restored.onlineOnly, isTrue);
      expect(restored.mode, 'monitoring');
    });
  });

  group('GeoReading age', () {
    final takenAt = DateTime(2026, 6, 21, 8, 0, 0);
    final reading = GeoReading(
      latitude: 36.2,
      longitude: 37.13,
      accuracyMeters: 12,
      takenAt: takenAt,
    );

    test('is whole seconds since the fix, never negative', () {
      expect(reading.ageSeconds(takenAt.add(const Duration(seconds: 7))), 7);
      expect(
          reading.ageSeconds(takenAt.subtract(const Duration(seconds: 3))), 0);
    });

    test('is re-read once past 60% of the server limit (5 s minimum)', () {
      DateTime at(int s) => takenAt.add(Duration(seconds: s));
      expect(needsFreshReading(reading, 60, at(36)), isFalse);
      expect(needsFreshReading(reading, 60, at(37)), isTrue);
      expect(needsFreshReading(reading, 5, at(5)), isFalse);
      expect(needsFreshReading(reading, 5, at(6)), isTrue);
    });

    test('the more precise of two fixes wins', () {
      final coarse = GeoReading(
          latitude: 1, longitude: 1, accuracyMeters: 80, takenAt: takenAt);
      final fine = GeoReading(
          latitude: 2, longitude: 2, accuracyMeters: 9, takenAt: takenAt);
      expect(moreAccurate(coarse, fine), same(fine));
      expect(moreAccurate(fine, coarse), same(fine));
    });
  });

  group('attemptRequestId', () {
    test('formats a capture operation id as the UUID the API requires', () {
      expect(
        attemptRequestId('0123456789abcdef0123456789ABCDEF'),
        '01234567-89ab-cdef-0123-456789abcdef',
      );
    });

    test('is stable per capture, so a re-send cannot record twice', () {
      final id = newAttendanceOperationId();
      expect(attemptRequestId(id), attemptRequestId(id));
    });

    test('an unparseable accepted record still counts as accepted', () {
      final outcome = classifyAttemptResponse(
        201,
        {
          'record': {'id': 'x'}
        },
        type: AttendanceType.checkOut,
      );
      expect(outcome, isA<AttemptAccepted>());
      expect((outcome as AttemptAccepted).record, isNull);
      expect(outcome.message, 'تم تسجيل الانصراف.');
    });

    test('refuses anything that is not 128 bits of hex', () {
      expect(() => attemptRequestId('op-1'), throwsArgumentError);
    });
  });

  group('classifyAttemptResponse', () {
    test('a justifiable refusal carries the attempt id and deadline', () {
      final outcome = classifyAttemptResponse(
        200,
        {
          'message': 'أنت خارج نطاق مكان عملك.',
          'attempt': {
            'id': 41,
            'status': 'geo_rejected',
            'can_justify': true,
            'justify_deadline': '2026-06-24T08:05:00+03:00',
          },
        },
        type: AttendanceType.checkIn,
      ) as AttemptRefused;
      expect(outcome.justifiableAttemptId, 41);
      expect(outcome.justifyDeadline,
          DateTime.parse('2026-06-24T05:05:00Z').toLocal());
    });

    test('a refusal that cannot be justified offers nothing', () {
      for (final attempt in [
        {'id': 41, 'status': 'rule_rejected', 'can_justify': false},
        {'id': 41, 'status': 'geo_rejected'},
      ]) {
        final outcome = classifyAttemptResponse(
          422,
          {'message': 'x', 'attempt': attempt},
          type: AttendanceType.checkIn,
        ) as AttemptRefused;
        expect(outcome.justifiableAttemptId, isNull);
      }
    });

    test('a check-out held behind a check-in under review is not a refusal',
        () {
      final outcome = classifyAttemptResponse(
        200,
        {
          'message': 'سُجّل طلب الانصراف، وهو بانتظار مراجعة تبرير حضورك.',
          'attempt': {'id': 42, 'status': 'held'},
        },
        type: AttendanceType.checkOut,
      );
      expect(outcome, isA<AttemptAccepted>());
      expect((outcome as AttemptAccepted).record, isNull);
      expect(outcome.message, contains('بانتظار'));
    });

    test('201 is accepted, with the server record', () {
      final outcome = classifyAttemptResponse(
        201,
        {
          'message': 'تم تسجيل الحضور بنجاح.',
          'record': {
            'id': 9,
            'user_id': 4,
            'type': 'check_in',
            'latitude': 36.2,
            'longitude': 37.13,
            'recorded_at': '2026-06-21T08:05:00+03:00',
          },
        },
        type: AttendanceType.checkIn,
      );
      expect(outcome, isA<AttemptAccepted>());
      expect(outcome.message, 'تم تسجيل الحضور بنجاح.');
      expect((outcome as AttemptAccepted).record?.id, 9);
    });

    test(
        'a recorded refusal (200), a rule (422) and an outdated client (426) '
        'are final, with the server message', () {
      for (final status in [200, 422, 426]) {
        final outcome = classifyAttemptResponse(
          status,
          {'message': 'رسالة الخادم $status'},
          type: AttendanceType.checkIn,
        );
        expect(outcome, isA<AttemptRefused>(), reason: '$status');
        expect(outcome.message, 'رسالة الخادم $status');
      }
    });

    test('throttling is final too, with its own message', () {
      final outcome =
          classifyAttemptResponse(429, null, type: AttendanceType.checkOut);
      expect(outcome, isA<AttemptRefused>());
      expect(outcome.message, contains('انتظر'));
    });

    test('no response, or a server error, is undelivered — safe to re-send',
        () {
      for (final status in [null, 500, 502, 503]) {
        final outcome = classifyAttemptResponse(status, '<html>',
            type: AttendanceType.checkIn);
        expect(outcome, isA<AttemptUndelivered>(), reason: '$status');
        expect(outcome.message, attemptUndeliveredMessage);
      }
    });
  });

  test('every location error has an Arabic message and an API code', () {
    for (final error in GeoReadingError.values) {
      expect(error.message, isNotEmpty);
      expect(['gps_disabled', 'permission_denied', 'timeout', 'unavailable'],
          contains(error.apiValue));
    }
  });
}
