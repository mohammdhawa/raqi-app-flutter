import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/api_failure.dart';
import '../../attendance/data/leave_repository.dart';
import '../../attendance/domain/leave.dart';
import '../../auth/domain/user.dart';
import '../../auth/presentation/providers/auth_controller.dart';
import '../../documents/data/documents_repository.dart';
import '../../documents/domain/document.dart';

/// Everything waiting on the signed-in user's decision right now: documents
/// whose current workflow step is theirs, and leave requests they may review.
class PendingDecisions {
  const PendingDecisions({
    this.documents = const [],
    this.leaves = const [],
    this.documentsFailed = false,
    this.leavesFailed = false,
    this.documentsTruncated = false,
  });

  final List<Document> documents;
  final List<LeaveRequest> leaves;

  /// A source that could not be read. Its items are simply absent; the
  /// screens say so instead of presenting a partial count as complete.
  final bool documentsFailed;
  final bool leavesFailed;

  /// More pending inbox pages existed than we read (see [maxDocumentPages]).
  final bool documentsTruncated;

  /// Documents and leave requests are separate records, and each list is
  /// de-duplicated by id, so the sum never counts one item twice.
  int get total => documents.length + leaves.length;

  bool get anyFailed => documentsFailed || leavesFailed;
}

/// The inbox is paginated; the badge reads at most this many pages.
const int maxDocumentPages = 5;

/// Pure selection, exposed for tests: keeps the items awaiting [userId] and
/// drops duplicate ids (a page boundary moving under a concurrent update can
/// return one document twice).
PendingDecisions selectPendingDecisions({
  required int? userId,
  required Iterable<Document> pendingInbox,
  required Iterable<LeaveRequest> pendingApprovals,
  bool documentsFailed = false,
  bool leavesFailed = false,
  bool documentsTruncated = false,
}) {
  final docIds = <int>{};
  final docs = <Document>[];
  for (final d in pendingInbox) {
    if (d.awaitsDecisionFrom(userId) && docIds.add(d.id)) docs.add(d);
  }
  final leaveIds = <int>{};
  final leaves = <LeaveRequest>[];
  for (final r in pendingApprovals) {
    if (r.isPending && r.canBeReviewedBy(userId) && leaveIds.add(r.id)) {
      leaves.add(r);
    }
  }
  return PendingDecisions(
    documents: docs,
    leaves: leaves,
    documentsFailed: documentsFailed,
    leavesFailed: leavesFailed,
    documentsTruncated: documentsTruncated,
  );
}

/// Which sources apply to [user]: the document workflow for its roles, the
/// leave approvals list for managers (the same gate as the approvals tab).
bool readsDocumentDecisions(User? user) => user?.canUseDocumentWorkflow == true;
bool readsLeaveDecisions(User? user) => user?.isManager == true;

final pendingDecisionsProvider =
    FutureProvider.autoDispose<PendingDecisions>((ref) async {
  final user = ref.watch(currentUserProvider);
  final wantDocs = readsDocumentDecisions(user);
  final wantLeaves = readsLeaveDecisions(user);
  if (!wantDocs && !wantLeaves) return const PendingDecisions();

  final docsRepo = ref.watch(documentsRepositoryProvider);
  final leaveRepo = ref.watch(leaveRepositoryProvider);

  Future<(List<Document>, bool, bool)> loadDocs() async {
    if (!wantDocs) return (const <Document>[], false, false);
    try {
      final all = <Document>[];
      var page = 1;
      var lastPage = 1;
      do {
        final res = await docsRepo.list(
          type: DocumentListType.inbox,
          statusFilter: DocumentStatusFilter.pending,
          page: page,
        );
        all.addAll(res.documents);
        lastPage = res.lastPage;
        page++;
      } while (page <= lastPage && page <= maxDocumentPages);
      return (all, false, lastPage > maxDocumentPages);
    } on ApiFailure {
      return (const <Document>[], true, false);
    }
  }

  Future<(List<LeaveRequest>, bool)> loadLeaves() async {
    if (!wantLeaves) return (const <LeaveRequest>[], false);
    try {
      final list = await leaveRepo.approvals(
        status: LeaveStatusFilter.pending,
        perPage: LeaveRepository.maxPerPage,
      );
      return (list, false);
    } on ApiFailure {
      return (const <LeaveRequest>[], true);
    }
  }

  final docsF = loadDocs();
  final leavesF = loadLeaves();
  final (docs, docsFailed, truncated) = await docsF;
  final (leaves, leavesFailed) = await leavesF;
  return selectPendingDecisions(
    userId: user?.id,
    pendingInbox: docs,
    pendingApprovals: leaves,
    documentsFailed: docsFailed,
    leavesFailed: leavesFailed,
    documentsTruncated: truncated,
  );
});

/// The الطلبات badge: the count of items awaiting the user, or 0 while
/// loading or when nothing could be read.
final pendingDecisionsCountProvider = Provider.autoDispose<int>((ref) {
  return ref.watch(pendingDecisionsProvider).valueOrNull?.total ?? 0;
});
