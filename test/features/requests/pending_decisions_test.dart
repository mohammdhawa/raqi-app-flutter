import 'package:doc_approval/features/attendance/domain/leave.dart';
import 'package:doc_approval/features/auth/domain/user.dart';
import 'package:doc_approval/features/documents/domain/document.dart';
import 'package:doc_approval/features/requests/presentation/pending_decisions_provider.dart';
import 'package:flutter_test/flutter_test.dart';

WorkflowStep step(
  int userId,
  int order, {
  String role = 'manager',
  WorkflowStepStatus status = WorkflowStepStatus.pending,
}) =>
    WorkflowStep(
      id: userId * 10 + order,
      userId: userId,
      order: order,
      status: status,
      role: role,
      user: User(id: userId, name: 'U$userId', email: ''),
    );

Document doc(
  int id,
  List<WorkflowStep> steps, {
  WorkflowMode mode = WorkflowMode.sequential,
  DocumentStatus status = DocumentStatus.pending,
}) =>
    Document(
      id: id,
      title: 'Doc $id',
      status: status,
      workflowMode: mode,
      createdAt: DateTime(2026, 12, 18),
      creator: const User(id: 99, name: 'Creator', email: ''),
      workflows: steps,
      logs: const [],
    );

LeaveRequest leave(int id, {bool? canReview, int? managerId}) => LeaveRequest(
      id: id,
      startDate: DateTime(2026, 12, 20),
      endDate: DateTime(2026, 12, 21),
      status: LeaveStatus.pending,
      canReview: canReview,
      managerId: managerId,
    );

void main() {
  group('Document.awaitsDecisionFrom', () {
    test('sequential: only the lowest pending manager order', () {
      final d = doc(1, [
        step(1, 1, status: WorkflowStepStatus.approved),
        step(2, 2),
        step(3, 3),
        step(4, 4, role: 'chief'),
      ]);
      expect(d.awaitsDecisionFrom(2), isTrue);
      expect(d.awaitsDecisionFrom(3), isFalse);
      expect(d.awaitsDecisionFrom(4), isFalse, reason: 'chief waits');
      expect(d.awaitsDecisionFrom(1), isFalse, reason: 'already signed');
    });

    test('parallel: every pending manager', () {
      final d = doc(2, [step(2, 1), step(3, 2), step(4, 3, role: 'chief')],
          mode: WorkflowMode.parallel);
      expect(d.awaitsDecisionFrom(2), isTrue);
      expect(d.awaitsDecisionFrom(3), isTrue);
      expect(d.awaitsDecisionFrom(4), isFalse);
    });

    test('the chief once every manager has acted', () {
      final d = doc(3, [
        step(2, 1, status: WorkflowStepStatus.approved),
        step(4, 2, role: 'chief'),
      ]);
      expect(d.awaitsDecisionFrom(4), isTrue);
      expect(d.awaitsDecisionFrom(2), isFalse);
    });

    test('nothing on a decided document', () {
      final d = doc(4, [step(2, 1)], status: DocumentStatus.rejected);
      expect(d.awaitsDecisionFrom(2), isFalse);
      expect(doc(5, [step(2, 1)]).awaitsDecisionFrom(null), isFalse);
    });
  });

  group('selectPendingDecisions', () {
    test('keeps what awaits the user and never counts an item twice', () {
      final mine = doc(10, [step(7, 1)]);
      final notYet = doc(11, [step(8, 1), step(7, 2)]);
      final result = selectPendingDecisions(
        userId: 7,
        // A page boundary can return the same document twice.
        pendingInbox: [mine, notYet, mine],
        pendingApprovals: [
          leave(1, canReview: true),
          leave(1, canReview: true),
          leave(2, canReview: false),
          leave(3, managerId: 7), // legacy row: falls back to manager_id
        ],
      );
      expect(result.documents.map((d) => d.id), [10]);
      expect(result.leaves.map((l) => l.id), [1, 3]);
      expect(result.total, 3);
    });

    test('a failed source is reported, not presented as zero', () {
      final result = selectPendingDecisions(
        userId: 7,
        pendingInbox: const [],
        pendingApprovals: [leave(1, canReview: true)],
        documentsFailed: true,
      );
      expect(result.total, 1);
      expect(result.anyFailed, isTrue);
    });
  });

  test('sources follow the existing capability gates', () {
    const employee = User(id: 1, name: 'E', email: '', role: 'employee');
    const manager = User(id: 2, name: 'M', email: '', role: 'manager');
    const chief = User(id: 3, name: 'C', email: '', role: 'chief');
    const unknown = User(id: 4, name: 'X', email: '');
    expect(readsDocumentDecisions(employee), isFalse);
    expect(readsLeaveDecisions(employee), isFalse);
    expect(readsDocumentDecisions(manager), isTrue);
    expect(readsLeaveDecisions(manager), isTrue);
    expect(readsDocumentDecisions(chief), isTrue);
    expect(readsLeaveDecisions(chief), isFalse);
    expect(readsDocumentDecisions(unknown), isFalse);
    expect(readsLeaveDecisions(unknown), isFalse);
  });
}
