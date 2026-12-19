/// Geographic attendance (work locations): what the server's policy is, what
/// the device read, and what the server made of an attempt.
///
/// The server decides everything — whether the reading is inside the work
/// location, whether the attempt is accepted. The app only reports the
/// reading honestly (with its accuracy, age and mock flag) and shows the
/// answer. Nothing here tracks the employee: a reading is taken only when
/// they tap check-in or check-out.
library;

import 'attendance_record.dart';
import 'open_attempt.dart';

/// The server's attendance policy for the signed-in employee —
/// `GET /attendance/context`.
class AttendanceContext {
  const AttendanceContext({
    required this.mode,
    required this.onlineOnly,
    required this.showsGeoResult,
    required this.maxFixAgeSeconds,
    this.modeLabel,
    this.workLocationName,
    this.maxAccuracyMeters,
    this.workLocationConfigured = false,
  });

  /// A server without `/attendance/context` (or one with geographic
  /// attendance switched off): the classic offline-capable flow, unchanged.
  static const legacy = AttendanceContext(
    mode: modeDisabled,
    onlineOnly: false,
    showsGeoResult: false,
    maxFixAgeSeconds: 60,
  );

  static const modeDisabled = 'disabled';
  static const modeMonitoring = 'monitoring';
  static const modeEnforced = 'enforced';

  final String mode;
  final String? modeLabel;

  /// When true, attendance is submitted live to `POST /attendance/attempts`
  /// and stamped with the server's clock — there is no offline queue, since
  /// a reading cannot be judged hours after it was taken.
  final bool onlineOnly;

  /// Whether the employee is shown the geographic result (enforced mode
  /// only; during monitoring only HR sees it).
  final bool showsGeoResult;

  /// The oldest reading the server accepts, in seconds.
  final int maxFixAgeSeconds;

  final String? workLocationName;

  /// The work location's GPS accuracy tolerance — a reading less precise than
  /// this cannot be judged, so the app keeps refining up to it.
  final double? maxAccuracyMeters;
  final bool workLocationConfigured;

  bool get isEnforced => mode == modeEnforced;

  factory AttendanceContext.fromJson(Map<String, dynamic> json) {
    final location = json['work_location'];
    final wl = location is Map ? location : null;
    final mode = (json['mode'] as String?) ?? modeDisabled;
    return AttendanceContext(
      mode: mode,
      modeLabel: json['mode_label'] as String?,
      onlineOnly: json['online_only'] == true,
      showsGeoResult: json['shows_geo_result'] == true,
      maxFixAgeSeconds: _int(json['max_fix_age_s']) ?? 60,
      workLocationName: wl?['name'] as String?,
      maxAccuracyMeters: _double(wl?['max_accuracy_m']),
      workLocationConfigured: wl?['configured'] == true,
    );
  }

  /// Just what an offline start needs: whether the last known policy was
  /// online-only, and how to describe it.
  Map<String, dynamic> toCacheJson() => {
        'mode': mode,
        'mode_label': modeLabel,
        'online_only': onlineOnly,
        'shows_geo_result': showsGeoResult,
        'max_fix_age_s': maxFixAgeSeconds,
      };
}

/// Why no usable reading could be taken. Values are the API's
/// `location_error` codes.
enum GeoReadingError {
  gpsDisabled('gps_disabled'),
  permissionDenied('permission_denied'),
  timeout('timeout'),
  unavailable('unavailable');

  const GeoReadingError(this.apiValue);
  final String apiValue;

  /// What the employee can do about it.
  String get message => switch (this) {
        GeoReadingError.gpsDisabled =>
          'خدمة الموقع متوقفة. فعّل الموقع (GPS) ثم حاول مجدداً.',
        GeoReadingError.permissionDenied =>
          'لم يُمنح التطبيق إذن الوصول إلى الموقع. امنحه الإذن من الإعدادات ثم حاول مجدداً.',
        GeoReadingError.timeout =>
          'تعذّر تحديد موقعك في الوقت المحدد. انتقل إلى مكان مكشوف وحاول مجدداً.',
        GeoReadingError.unavailable =>
          'تعذّر تحديد موقعك. تأكد من تفعيل خدمة الموقع وحاول مجدداً.',
      };
}

/// One location fix, as the device reported it.
class GeoReading {
  const GeoReading({
    required this.latitude,
    required this.longitude,
    required this.accuracyMeters,
    required this.takenAt,
    this.isMocked = false,
  });

  final double latitude;
  final double longitude;

  /// The radius (68% confidence) the device gives for this fix.
  final double accuracyMeters;

  /// When the fix was taken, by this device's clock.
  final DateTime takenAt;

  /// The OS flagged it as coming from a mock-location provider.
  final bool isMocked;

  /// Whole seconds since the fix, never negative — measured on the same
  /// clock as [takenAt], so a wrong device clock does not distort it.
  int ageSeconds(DateTime now) {
    final age = now.difference(takenAt).inSeconds;
    return age < 0 ? 0 : age;
  }
}

/// Whether [reading] has grown old enough that it should be re-read before
/// sending — the selfie can take a while. Re-reads at 60% of the limit (and
/// never under 5 s) so a fix sent just under the limit does not arrive over it.
bool needsFreshReading(GeoReading reading, int maxFixAgeSeconds, DateTime now) {
  final threshold = (maxFixAgeSeconds * 0.6).floor();
  return reading.ageSeconds(now) > (threshold < 5 ? 5 : threshold);
}

/// The better of two fixes for judging presence: the more precise one.
GeoReading moreAccurate(GeoReading a, GeoReading b) =>
    b.accuracyMeters < a.accuracyMeters ? b : a;

/// The capture's operation id (32 hex characters) in the UUID form the API
/// requires for `client_request_id`. The same capture always maps to the same
/// id, so a re-send after a lost response cannot record twice.
String attemptRequestId(String operationId) {
  final hex = operationId.toLowerCase().replaceAll(RegExp('[^0-9a-f]'), '');
  if (hex.length != 32) {
    throw ArgumentError.value(operationId, 'operationId', 'not 128-bit hex');
  }
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
      '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}

/// What became of one `POST /attendance/attempts`.
sealed class AttendanceAttemptOutcome {
  const AttendanceAttemptOutcome(this.message);
  final String message;
}

/// Recorded. [record] is the attendance record the server created, when it
/// sent one back.
class AttemptAccepted extends AttendanceAttemptOutcome {
  const AttemptAccepted(super.message, {this.record});
  final AttendanceRecord? record;
}

/// The server answered and did not record it — outside the work location,
/// location unverified, an attendance rule, an outdated client. Sending the
/// same attempt again would get the same answer.
///
/// [justifiableAttemptId] is set when the server says the employee may still
/// justify this attempt (`attempt.can_justify`) — outside the work location
/// or location unverified, within the submission window.
///
/// [openAttempt] is set when nothing was attempted at all: the day already
/// has an open attempt of this type (`error: attempt_open`) — the employee
/// justifies it, waits for HR, or withdraws it before trying again.
class AttemptRefused extends AttendanceAttemptOutcome {
  const AttemptRefused(super.message,
      {this.justifiableAttemptId, this.justifyDeadline, this.openAttempt});
  final int? justifiableAttemptId;
  final DateTime? justifyDeadline;
  final OpenAttempt? openAttempt;
}

/// No definite answer — no connection, a timeout, a server error. The
/// attempt may or may not have arrived; re-sending it with the same request
/// id is safe.
class AttemptUndelivered extends AttendanceAttemptOutcome {
  const AttemptUndelivered(super.message);
}

const attemptUndeliveredMessage =
    'تعذّر الاتصال بالخادم. يتطلب تسجيل الحضور اتصالاً بالإنترنت، حاول مجدداً.';

/// Reads the server's answer. [status] is null when no response arrived.
AttendanceAttemptOutcome classifyAttemptResponse(
  int? status,
  Object? data, {
  required AttendanceType type,
}) {
  final body = data is Map ? data : const {};
  final message = body['message'] is String ? body['message'] as String : null;

  if (status == 201) {
    final record = body['record'];
    return AttemptAccepted(
      message ??
          (type == AttendanceType.checkIn
              ? 'تم تسجيل الحضور.'
              : 'تم تسجيل الانصراف.'),
      record: _recordOrNull(record),
    );
  }
  final attempt = body['attempt'] is Map ? body['attempt'] as Map : const {};
  // A check-out made while the day's check-in awaits HR's review of its
  // justification: the server keeps it and records it at its own time if
  // the check-in is approved. Nothing to retry and nothing to justify.
  if (status == 200 && attempt['status'] == 'held') {
    return AttemptAccepted(message ?? 'سُجّل طلب الانصراف بانتظار المراجعة.');
  }
  // 200 is a recorded refusal (outside the area, location unverified); 422
  // an attendance rule or invalid input; 426 a client too old for the mode;
  // 403 a user who may not record attendance at all.
  if (status == 200 || status == 422 || status == 426 || status == 403) {
    final justifiable = attempt['can_justify'] == true;
    final open = body['error'] == 'attempt_open' &&
            attempt is Map<String, dynamic>
        ? OpenAttempt.fromJson(attempt)
        : null;
    return AttemptRefused(
      message ?? 'لم يُسجَّل الحضور.',
      justifiableAttemptId: justifiable ? _int(attempt['id']) : null,
      justifyDeadline: justifiable && attempt['justify_deadline'] is String
          ? DateTime.tryParse(attempt['justify_deadline'] as String)?.toLocal()
          : null,
      openAttempt: open,
    );
  }
  if (status == 429) {
    return const AttemptRefused(
        'محاولات كثيرة خلال وقت قصير. انتظر دقيقة ثم حاول مجدداً.');
  }
  return const AttemptUndelivered(attemptUndeliveredMessage);
}

int? _int(Object? v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}');

double? _double(Object? v) =>
    v is num ? v.toDouble() : double.tryParse('${v ?? ''}');

/// The accepted record, if it parses — an unexpected shape must not turn a
/// check-in the server recorded into a reported failure.
AttendanceRecord? _recordOrNull(Object? json) {
  if (json is! Map<String, dynamic>) return null;
  try {
    return AttendanceRecord.fromJson(json);
  } catch (_) {
    return null;
  }
}
