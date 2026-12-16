import 'package:dio/dio.dart' show DioException;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/errors/api_failure.dart';
import '../../../core/network/api_client.dart';
import '../domain/team_day.dart';

/// Reads the day's attendance board and records a return to work.
/// Throws [ApiFailure] on errors.
class TeamRepository {
  TeamRepository(this._api);

  final ApiClient _api;

  /// The backend's hard ceiling for `per_page`.
  static const _pageSize = 100;

  /// Stop paging the absentee list after this many pages (1 000 people). The
  /// screen shows the server's total either way.
  static const _maxPages = 10;

  Future<T> _run<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on DioException catch (e) {
      if (e.error is ApiFailure) throw e.error as ApiFailure;
      rethrow;
    }
  }

  static String _day(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

  /// The report and the absentee list for [date], fetched together.
  Future<TeamDay> day(DateTime date) async {
    final results = await Future.wait([
      _report(date),
      _absent(date),
    ]);
    final report = results[0] as Map<String, dynamic>;
    final (absent, absentTotal) = results[1] as (List<TeamMember>, int);

    List<Map<String, dynamic>> rows(String key) =>
        ((report[key] as List?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .toList();

    return TeamDay(
      date: DateTime(date.year, date.month, date.day),
      workingDay: report['working_day'] != false,
      present: rows('present').map(TeamAttendanceRow.fromJson).toList(),
      absent: absent,
      absentTotal: absentTotal,
      onLeave: rows('on_leave').map(TeamLeaveRow.fromJson).toList(),
      excused: rows('excused').map(TeamLeaveRow.fromJson).toList(),
      missingCheckout:
          rows('missing_checkout').map(TeamAttendanceRow.fromJson).toList(),
      rejected: rows('rejected')
          .map((r) => TeamAttendanceRow.fromJson(r, statusOverride: 'rejected'))
          .toList(),
    );
  }

  /// `GET /attendance/report?date=`
  Future<Map<String, dynamic>> _report(DateTime date) async {
    final response = await _run(() => _api.dio.get<Map<String, dynamic>>(
          '/attendance/report',
          queryParameters: {'date': _day(date)},
        ));
    return response.data ?? const {};
  }

  /// `GET /attendance/absent-today?date=`, every page up to [_maxPages].
  Future<(List<TeamMember>, int)> _absent(DateTime date) async {
    final members = <TeamMember>[];
    var total = 0;
    for (var page = 1; page <= _maxPages; page++) {
      final response = await _run(() => _api.dio.get<Map<String, dynamic>>(
            '/attendance/absent-today',
            queryParameters: {
              'date': _day(date),
              'per_page': _pageSize,
              'page': page,
            },
          ));
      final employees = response.data?['employees'];
      if (employees is! Map) break;
      final data = (employees['data'] as List?) ?? const [];
      members.addAll(
        data.whereType<Map<String, dynamic>>().map(TeamMember.fromJson),
      );
      total = (employees['total'] as num?)?.toInt() ?? members.length;
      final lastPage = (employees['last_page'] as num?)?.toInt() ?? 1;
      if (page >= lastPage) break;
    }
    return (members, total);
  }

  /// `POST /attendance/leave-requests/{id}/return-to-work` — the employee came
  /// back on [returnedOn]; the leave is cut to the days actually taken.
  Future<ReturnToWorkResult> returnToWork(
    int leaveRequestId, {
    required DateTime returnedOn,
    String? reason,
  }) async {
    final response = await _run(() => _api.dio.post<Map<String, dynamic>>(
          '/attendance/leave-requests/$leaveRequestId/return-to-work',
          data: {
            'returned_on': _day(returnedOn),
            if (reason != null && reason.trim().isNotEmpty)
              'reason': reason.trim(),
          },
        ));
    return ReturnToWorkResult.fromJson(response.data ?? const {});
  }
}

final teamRepositoryProvider = Provider<TeamRepository>(
  (ref) => TeamRepository(ref.watch(apiClientProvider)),
);

/// The board for one day (date only — time is ignored).
final teamDayProvider =
    FutureProvider.autoDispose.family<TeamDay, DateTime>((ref, date) {
  return ref.watch(teamRepositoryProvider).day(date);
});
