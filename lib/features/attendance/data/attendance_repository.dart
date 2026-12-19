import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/errors/api_failure.dart';
import '../../../core/network/api_client.dart';
import '../domain/attendance_geo.dart';
import '../domain/attendance_justification.dart';
import '../domain/attendance_record.dart';
import '../domain/open_attempt.dart';
import '../domain/pending_attendance_record.dart';

/// The one message `POST /attendance/sync` returns for a failure that was
/// NOT a business rule — a database or filesystem error the server swallowed
/// and logged. Documented in ATTENDANCE_API.md §3.2 as "worth retrying
/// later"; every other value of `failed[].error` is a rule from §4 that will
/// reject the same entry identically no matter how often it is re-sent.
///
/// Matching on the message is a stopgap and is deliberately the ONLY place
/// that does it. The backend sends no per-entry `error_code` or `retryable`
/// flag today; when it does, switch [AttendanceSyncFailure.isRetryable] to
/// read that field and delete this constant.
const String attendanceSyncTransientError =
    'تعذر حفظ هذا السجل، يرجى المحاولة لاحقاً.';

/// One failed entry from a bulk sync — `index` refers to its position in
/// the request's `records[]`/`selfies[]` arrays, so callers can map it
/// back to the local queue entry that produced it.
class AttendanceSyncFailure {
  const AttendanceSyncFailure({required this.index, required this.error});

  final int index;
  final String error;

  /// Whether re-sending this entry unchanged could succeed later.
  ///
  /// Business-rule rejections (non-working day, duplicate check-in, outside
  /// the window…) are permanent for that entry and belong in the dismissible
  /// `failed` state. An unexpected server-side failure is not the record's
  /// fault and must stay queued, or a transient database blip silently
  /// discards a real check-in the employee already performed.
  bool get isRetryable =>
      _normalize(error) == _normalize(attendanceSyncTransientError);

  /// Collapses whitespace so trailing spaces or a wrapped line in the
  /// response cannot turn a retryable failure into a terminal one.
  static String _normalize(String value) =>
      value.trim().replaceAll(RegExp(r'\s+'), ' ');

  factory AttendanceSyncFailure.fromJson(Map<String, dynamic> json) =>
      AttendanceSyncFailure(
        index: (json['index'] as num).toInt(),
        error: (json['error'] as String?) ?? 'تعذرت مزامنة هذا السجل.',
      );
}

/// Result of `POST /attendance/sync` — each entry is processed
/// independently, so a batch can partially succeed.
class AttendanceSyncResult {
  const AttendanceSyncResult({required this.succeeded, required this.failed});

  final List<AttendanceRecord> succeeded;
  final List<AttendanceSyncFailure> failed;

  factory AttendanceSyncResult.fromJson(Map<String, dynamic> json) =>
      AttendanceSyncResult(
        succeeded: ((json['succeeded'] as List?) ?? [])
            .map((e) => AttendanceRecord.fromJson(e as Map<String, dynamic>))
            .toList(),
        failed: ((json['failed'] as List?) ?? [])
            .map((e) =>
                AttendanceSyncFailure.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

/// Wraps the non-admin attendance endpoints (`/api/attendance/*`).
/// Returns parsed domain objects; throws [ApiFailure] on errors
/// (mapped by the [ApiClient] interceptor).
class AttendanceRepository {
  AttendanceRepository(this._api);

  final ApiClient _api;

  // Dio rejects with DioException(error: ApiFailure); unwrap so callers can
  // use `on ApiFailure catch` directly.
  Future<T> _run<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on DioException catch (e) {
      if (e.error is ApiFailure) throw e.error as ApiFailure;
      rethrow;
    }
  }

  /// `POST /attendance/record` — multipart, single check-in/out.
  Future<AttendanceRecord> record({
    required AttendanceType type,
    required double latitude,
    required double longitude,
    required File selfie,
    required DateTime recordedAt,
  }) async {
    final form = FormData.fromMap({
      'type': type.apiValue,
      'latitude': latitude,
      'longitude': longitude,
      'recorded_at': recordedAt.toIso8601String(),
      'selfie': await MultipartFile.fromFile(
        selfie.path,
        filename: selfie.path.split(Platform.pathSeparator).last,
      ),
    });

    final response = await _run(() => _api.dio.post<Map<String, dynamic>>(
          '/attendance/record',
          data: form,
          options: Options(contentType: 'multipart/form-data'),
        ));
    return AttendanceRecord.fromJson(
      response.data!['record'] as Map<String, dynamic>,
    );
  }

  /// `POST /attendance/sync` — bulk upload of queued offline records.
  /// `records[]` and `selfies[]` are index-aligned, per the docs.
  Future<AttendanceSyncResult> sync(
      List<PendingAttendanceRecord> entries) async {
    final form = FormData();
    for (var i = 0; i < entries.length; i++) {
      final entry = entries[i];
      form.fields.addAll([
        MapEntry('records[$i][type]', entry.type.apiValue),
        MapEntry('records[$i][latitude]', entry.latitude.toString()),
        MapEntry('records[$i][longitude]', entry.longitude.toString()),
        MapEntry(
          'records[$i][recorded_at]',
          entry.recordedAt.toIso8601String(),
        ),
      ]);
      form.files.add(MapEntry(
        'selfies[$i]',
        await MultipartFile.fromFile(
          entry.selfiePath,
          filename: entry.selfiePath.split(Platform.pathSeparator).last,
        ),
      ));
    }

    final response = await _run(() => _api.dio.post<Map<String, dynamic>>(
          '/attendance/sync',
          data: form,
          options: Options(contentType: 'multipart/form-data'),
        ));
    return AttendanceSyncResult.fromJson(response.data!);
  }

  /// `GET /attendance/context` — the geographic attendance policy for the
  /// signed-in employee. A server that predates it (404) answers with the
  /// classic policy; any other failure is thrown for the caller to decide.
  ///
  /// The server sends the policy as the top-level object
  /// (`{"mode": …, "online_only": …}`, pinned by its AttendanceAttemptTest).
  /// Reading it from a `context` key that does not exist made every answer
  /// look like "disabled", so monitoring and enforced fell back to the offline
  /// queue and every saved check-in was refused at sync. A `context` wrapper is
  /// still accepted. A body that carries no `mode` at all is not a policy:
  /// it is thrown rather than read as "disabled", so the tap falls back to
  /// the last policy remembered instead of quietly going offline-capable.
  Future<AttendanceContext> context() async {
    try {
      final response = await _run(
          () => _api.dio.get<Map<String, dynamic>>('/attendance/context'));
      final data = response.data;
      final wrapped = data?['context'];
      final body = wrapped is Map<String, dynamic> ? wrapped : data;
      if (body == null || body['mode'] is! String) {
        throw const FormatException(
            'GET /attendance/context answered without a policy.');
      }
      return AttendanceContext.fromJson(body);
    } on ApiFailure catch (e) {
      if (e.statusCode == 404) return AttendanceContext.legacy;
      rethrow;
    }
  }

  /// `POST /attendance/attempts` — one live check-in/out, judged and stamped
  /// by the server. Never throws for an HTTP answer: every response, and the
  /// lack of one, is classified into an [AttendanceAttemptOutcome].
  Future<AttendanceAttemptOutcome> submitAttempt({
    required AttendanceType type,
    required String clientRequestId,
    required File selfie,
    GeoReading? reading,
    GeoReadingError? readingError,
    String? appVersion,
    DateTime Function() now = DateTime.now,
  }) async {
    final form = FormData.fromMap({
      'type': type.apiValue,
      'client_request_id': clientRequestId,
      'source': 'app',
      if (appVersion != null) 'app_version': appVersion,
      if (reading != null) ...{
        'latitude': reading.latitude,
        'longitude': reading.longitude,
        'accuracy_m': reading.accuracyMeters.toStringAsFixed(1),
        'fix_age_s': reading.ageSeconds(now()),
        'is_mocked': reading.isMocked ? 1 : 0,
      } else
        'location_error':
            (readingError ?? GeoReadingError.unavailable).apiValue,
      'selfie': await MultipartFile.fromFile(
        selfie.path,
        filename: selfie.path.split(Platform.pathSeparator).last,
      ),
    });

    try {
      final response = await _api.dio.post<Map<String, dynamic>>(
        '/attendance/attempts',
        data: form,
        options: Options(contentType: 'multipart/form-data'),
      );
      return classifyAttemptResponse(response.statusCode, response.data,
          type: type);
    } on DioException catch (e) {
      final response = e.response;
      return classifyAttemptResponse(response?.statusCode, response?.data,
          type: type);
    }
  }

  /// `GET /attendance/my-attempts?from=` — the caller's own attempts, newest
  /// first, kept to the open ones: still justifiable, or still withdrawable.
  Future<List<OpenAttempt>> myOpenAttempts({
    required DateTime from,
  }) =>
      _run(() async {
        final response = await _api.dio.get<Map<String, dynamic>>(
          '/attendance/my-attempts',
          queryParameters: {'from': _formatDate(from), 'per_page': 50},
        );
        final page = response.data?['attempts'];
        final rows = page is Map ? page['data'] : null;
        if (rows is! List) return const <OpenAttempt>[];
        return [
          for (final row in rows)
            if (row is Map<String, dynamic>)
              if (OpenAttempt.fromJson(row) case final a?) a,
        ];
      });

  /// `POST /attendance/attempts/{id}/withdraw` — takes back the caller's own
  /// open attempt (and its pending justification) so they can record again.
  /// Returns the server's message. Throws [ApiFailure]: 404 not theirs, 409
  /// no longer open (HR decided meanwhile).
  Future<String> withdrawAttempt(int attemptId) => _run(() async {
        final response = await _api.dio.post<Map<String, dynamic>>(
          '/attendance/attempts/$attemptId/withdraw',
        );
        final message = response.data?['message'];
        return message is String && message.isNotEmpty
            ? message
            : 'سُحبت المحاولة. يمكنك التسجيل من جديد.';
      });

  /// `GET /attendance/my-records?date=&from=&to=&rejected=&page=`
  ///
  /// [rejected] narrows to rows HR refused (`true`) or to the ones still
  /// standing (`false`); `null` — the default — sends no parameter and
  /// returns both. Note the backend does NOT accept `rejection_reason` here;
  /// that filter belongs to the admin listing only.
  Future<AttendanceRecordsPage> myRecords({
    DateTime? date,
    DateTime? from,
    DateTime? to,
    bool? rejected,
    int page = 1,
  }) async {
    final response = await _run(() => _api.dio.get<Map<String, dynamic>>(
          '/attendance/my-records',
          queryParameters: {
            'page': page,
            if (date != null) 'date': _formatDate(date),
            if (from != null) 'from': _formatDate(from),
            if (to != null) 'to': _formatDate(to),
            if (rejected != null) 'rejected': rejected ? 1 : 0,
          },
        ));
    return AttendanceRecordsPage.fromJson(response.data!);
  }

  /// `POST /attendance/attempts/{id}/justification` — multipart when there
  /// is an attachment. Throws [ApiFailure]: 409 already justified, 422 not
  /// justifiable / window closed / invalid input.
  Future<AttendanceJustification> submitJustification({
    required int attemptId,
    required String category,
    required String explanation,
    File? attachment,
    String? attachmentName,
  }) =>
      _run(() async {
        final form = FormData.fromMap({
          'category': category,
          'explanation': explanation.trim(),
          if (attachment != null)
            'attachment': await MultipartFile.fromFile(
              attachment.path,
              filename: attachmentName ??
                  attachment.path.split(Platform.pathSeparator).last,
            ),
        });
        final response = await _api.dio.post<Map<String, dynamic>>(
          '/attendance/attempts/$attemptId/justification',
          data: form,
          options: Options(contentType: 'multipart/form-data'),
        );
        return AttendanceJustification.fromJson(
            response.data!['justification'] as Map<String, dynamic>);
      });

  /// `GET /attendance/my-justifications` — newest first.
  Future<JustificationsPage> myJustifications({int page = 1}) =>
      _run(() async {
        final response = await _api.dio.get<Map<String, dynamic>>(
          '/attendance/my-justifications',
          queryParameters: {'page': page},
        );
        return JustificationsPage.fromJson(response.data!);
      });

  String _formatDate(DateTime date) => DateFormat('yyyy-MM-dd').format(date);
}

final attendanceRepositoryProvider = Provider<AttendanceRepository>((ref) {
  return AttendanceRepository(ref.watch(apiClientProvider));
});
