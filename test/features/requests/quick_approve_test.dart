import 'package:doc_approval/core/theme/app_theme.dart';
import 'package:doc_approval/features/attendance/data/leave_repository.dart';
import 'package:doc_approval/features/attendance/domain/leave.dart';
import 'package:doc_approval/features/auth/presentation/providers/auth_controller.dart';
import 'package:doc_approval/features/requests/presentation/requests_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/redesign_fakes.dart';

class _FakeLeaveRepo extends Fake implements LeaveRepository {
  final reviewed = <(int, LeaveStatus)>[];

  @override
  Future<LeaveRequestsPage> approvalsPage({
    LeaveStatusFilter status = LeaveStatusFilter.all,
    int? perPage,
    int page = 1,
  }) async =>
      (requests: sampleLeaves, hasMore: false);

  @override
  Future<List<LeaveRequest>> approvals({
    LeaveStatusFilter status = LeaveStatusFilter.all,
    int? perPage,
  }) async =>
      sampleLeaves;

  @override
  Future<List<LeaveRequest>> myRequests({
    LeaveStatusFilter status = LeaveStatusFilter.all,
    int? year,
    int? perPage,
  }) async =>
      const [];

  @override
  Future<LeaveRequestsPage> myRequestsPage({
    LeaveStatusFilter status = LeaveStatusFilter.all,
    int? year,
    int? perPage,
    int page = 1,
  }) async =>
      (requests: const <LeaveRequest>[], hasMore: false);

  @override
  Future<LeaveRequest> review({
    required int id,
    required LeaveStatus status,
  }) async {
    reviewed.add((id, status));
    final r = sampleLeaves.firstWhere((l) => l.id == id);
    return LeaveRequest(
      id: r.id,
      startDate: r.startDate,
      endDate: r.endDate,
      status: status,
      requesterName: r.requesterName,
      days: r.days,
    );
  }
}

void main() {
  testWidgets('a leave is approved from the Requests list after confirming',
      (tester) async {
    tester.view.physicalSize = const Size(390, 1400) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final repo = _FakeLeaveRepo();

    await tester.pumpWidget(ProviderScope(
      overrides: [
        ...redesignOverrides(user: manager),
        currentUserProvider.overrideWithValue(manager),
        leaveRepositoryProvider.overrideWithValue(repo),
      ],
      child: MaterialApp(theme: AppTheme.light(), home: const RequestsScreen()),
    ));
    await tester.pumpAndSettle();

    final approve = find.byKey(const Key('decision-leave-approve-201'));
    await tester.scrollUntilVisible(approve, 200,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(approve);
    await tester.pumpAndSettle();

    // Nothing is sent before the confirmation.
    expect(repo.reviewed, isEmpty);
    expect(find.text('اعتماد الطلب'), findsOneWidget);

    await tester.tap(find.byKey(const Key('quick-approve-confirm')));
    await tester.pumpAndSettle();
    expect(repo.reviewed, [(201, LeaveStatus.approved)]);
    expect(find.text('تم اعتماد طلب الإجازة.'), findsOneWidget);
  });

  testWidgets('dismissing the confirmation sends nothing', (tester) async {
    tester.view.physicalSize = const Size(390, 1400) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final repo = _FakeLeaveRepo();

    await tester.pumpWidget(ProviderScope(
      overrides: [
        ...redesignOverrides(user: manager),
        currentUserProvider.overrideWithValue(manager),
        leaveRepositoryProvider.overrideWithValue(repo),
      ],
      child: MaterialApp(theme: AppTheme.light(), home: const RequestsScreen()),
    ));
    await tester.pumpAndSettle();

    final approve = find.byKey(const Key('decision-leave-approve-202'));
    await tester.scrollUntilVisible(approve, 200,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(approve);
    await tester.pumpAndSettle();
    await tester.tap(find.text('إلغاء'));
    await tester.pumpAndSettle();
    expect(repo.reviewed, isEmpty);
  });
}
