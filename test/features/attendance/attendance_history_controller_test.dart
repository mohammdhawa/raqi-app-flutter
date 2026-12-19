import 'package:doc_approval/features/attendance/data/attendance_repository.dart';
import 'package:doc_approval/features/attendance/domain/attendance_record.dart';
import 'package:doc_approval/features/attendance/presentation/providers/attendance_history_controller.dart';
import 'package:flutter_test/flutter_test.dart';

/// Records what each `myRecords` call asked for.
class _Repo extends Fake implements AttendanceRepository {
  final calls = <({DateTime? from, DateTime? to})>[];

  @override
  Future<AttendanceRecordsPage> myRecords({
    DateTime? date,
    DateTime? from,
    DateTime? to,
    bool? rejected,
    int page = 1,
  }) async {
    calls.add((from: from, to: to));
    return const AttendanceRecordsPage(
        records: [], currentPage: 1, lastPage: 1, total: 0);
  }
}

void main() {
  // The server answers a request with no date filter with today's rows only.
  test('«كل التواريخ» asks for every date, not just today', () async {
    final repo = _Repo();
    final c = AttendanceHistoryController(repo);
    await Future<void>.delayed(Duration.zero);
    expect(repo.calls.single.from, AttendanceHistoryController.allDatesFrom);
    expect(repo.calls.single.to, isNull);
    expect(c.state.hasDateFilter, isFalse);
    c.dispose();
  });

  test('a chosen range is sent as chosen', () async {
    final repo = _Repo();
    final c = AttendanceHistoryController(repo);
    await Future<void>.delayed(Duration.zero);
    await c.applyDateRange(from: DateTime(2026, 12, 1), to: DateTime(2026, 12, 7));
    expect(repo.calls.last, (from: DateTime(2026, 12, 1), to: DateTime(2026, 12, 7)));

    await c.applyDateRange(to: DateTime(2026, 12, 7));
    expect(repo.calls.last, (from: null, to: DateTime(2026, 12, 7)));
    c.dispose();
  });

  test('a notification opening one day still asks for that day', () async {
    final repo = _Repo();
    final day = DateTime(2026, 12, 18);
    final c = AttendanceHistoryController(repo, initialDate: day);
    await Future<void>.delayed(Duration.zero);
    expect(repo.calls.single, (from: day, to: day));
    c.dispose();
  });
}
