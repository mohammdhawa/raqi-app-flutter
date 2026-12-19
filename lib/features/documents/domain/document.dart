import '../../auth/domain/user.dart';
import 'stamp_status.dart';

export 'stamp_status.dart';

enum DocumentStatus {
  pending,
  approved,
  rejected;

  static DocumentStatus fromString(String? raw) => switch (raw) {
        'approved' => DocumentStatus.approved,
        'rejected' => DocumentStatus.rejected,
        _ => DocumentStatus.pending,
      };
}

enum WorkflowMode {
  sequential,
  parallel;

  static WorkflowMode fromString(String? raw) =>
      raw == 'parallel' ? WorkflowMode.parallel : WorkflowMode.sequential;

  String get apiValue => name;
}

enum WorkflowStepStatus {
  pending,
  approved,
  rejected;

  static WorkflowStepStatus fromString(String? raw) => switch (raw) {
        'approved' => WorkflowStepStatus.approved,
        'rejected' => WorkflowStepStatus.rejected,
        _ => WorkflowStepStatus.pending,
      };
}

enum LogAction {
  created,
  sent,
  approved,
  rejected,
  unknown;

  static LogAction fromString(String? raw) => switch (raw) {
        'created' => LogAction.created,
        'sent' => LogAction.sent,
        'approved' => LogAction.approved,
        'rejected' => LogAction.rejected,
        _ => LogAction.unknown,
      };
}

/// A single approver step in a document's workflow.
class WorkflowStep {
  const WorkflowStep({
    required this.id,
    required this.userId,
    required this.order,
    required this.status,
    required this.role,
    required this.user,
    this.signedAt,
    this.note,
  });

  final int id;
  final int userId;
  final int order;
  final WorkflowStepStatus status;

  /// `"manager"` or `"chief"` — null means no role-derived capability.
  final String? role;
  final User user;
  final DateTime? signedAt;
  final String? note;

  bool get isChief => role == 'chief';
  bool get isManager => role == 'manager';

  factory WorkflowStep.fromJson(Map<String, dynamic> json) => WorkflowStep(
        id: json['id'] as int,
        userId: json['user_id'] as int,
        order: (json['order'] as num?)?.toInt() ?? 0,
        status: WorkflowStepStatus.fromString(json['status'] as String?),
        role: json['role'] as String?,
        user: json['user'] != null
            ? User.fromJson(json['user'] as Map<String, dynamic>)
            : User.empty(),
        signedAt: _parseDate(json['signed_at']),
        note: json['note'] as String?,
      );
}

/// A single audit log entry.
class DocumentLog {
  const DocumentLog({
    required this.id,
    required this.action,
    required this.doneBy,
    required this.createdAt,
    required this.user,
    this.note,
  });

  final int id;
  final LogAction action;
  final int doneBy;
  final DateTime createdAt;
  final User user;
  final String? note;

  factory DocumentLog.fromJson(Map<String, dynamic> json) => DocumentLog(
        id: json['id'] as int,
        action: LogAction.fromString(json['action'] as String?),
        doneBy: json['done_by'] as int,
        createdAt: _parseDate(json['created_at']) ?? DateTime.now(),
        user: User.fromJson(json['user'] as Map<String, dynamic>),
        note: json['note'] as String?,
      );
}

/// A file attached to a document alongside the main file. Returned in the
/// `attachments` array on create/generate/details responses (empty if none).
class DocumentAttachment {
  const DocumentAttachment({
    required this.id,
    required this.documentId,
    required this.filePath,
    required this.fileName,
    this.mimeType,
    this.fileSize,
    this.uploadedBy,
    this.createdAt,
    this.uploader,
  });

  final int id;
  final int documentId;
  final String filePath;
  final String fileName;
  final String? mimeType;
  final int? fileSize;
  final int? uploadedBy;
  final DateTime? createdAt;
  final User? uploader;

  bool get isImage {
    final mime = mimeType ?? '';
    if (mime.isNotEmpty) return mime.startsWith('image/');
    final ext = fileName.toLowerCase().split('.').last;
    return ['jpg', 'jpeg', 'png', 'gif', 'webp', 'bmp'].contains(ext);
  }

  bool get isPdf {
    if ((mimeType ?? '').isNotEmpty) return mimeType == 'application/pdf';
    return fileName.toLowerCase().endsWith('.pdf');
  }

  factory DocumentAttachment.fromJson(Map<String, dynamic> json) =>
      DocumentAttachment(
        id: json['id'] as int,
        documentId: (json['document_id'] as num).toInt(),
        filePath: json['file_path'] as String,
        fileName: json['file_name'] as String,
        mimeType: json['mime_type'] as String?,
        fileSize: (json['file_size'] as num?)?.toInt(),
        uploadedBy: (json['uploaded_by'] as num?)?.toInt(),
        createdAt: _parseDate(json['created_at']),
        uploader: json['uploader'] != null
            ? User.fromJson(json['uploader'] as Map<String, dynamic>)
            : null,
      );
}

/// A document plus its workflow + logs. Returned by both the list
/// endpoint and the details endpoint (logs may be empty in lists).
class Document {
  const Document({
    required this.id,
    required this.title,
    required this.status,
    required this.workflowMode,
    required this.createdAt,
    required this.creator,
    required this.workflows,
    required this.logs,
    this.description,
    this.filePath,
    this.fileName,
    this.fileMime,
    this.fileSize,
    this.stampedFilePath,
    this.origin = 'uploaded',
    this.templateName,
    this.documentNumber,
    this.sectionId,
    this.exportNumber,
    this.importNumber,
    this.attachments = const [],
    this.nextPendingUsers = const [],
    this.stampStatus = StampStatus.ok,
  });

  final int id;
  final String title;
  final String? description;
  final String? filePath;
  final String? fileName;
  final String? fileMime;
  final int? fileSize;

  /// Populated incrementally after each approve/reject action.
  /// Non-null even while status is still `pending`.
  final String? stampedFilePath;
  final DocumentStatus status;
  final WorkflowMode workflowMode;
  final DateTime createdAt;
  final User creator;
  final List<WorkflowStep> workflows;
  final List<DocumentLog> logs;

  /// `'uploaded'` or `'generated'`. Defaults to `'uploaded'` for
  /// backwards compatibility with existing documents.
  final String origin;

  /// The template name, if this document was generated from one.
  final String? templateName;

  /// Human-readable sequential reference, e.g. "PR-2026-0042".
  final String? documentNumber;

  /// The section that owns this document.
  final int? sectionId;

  /// رقم الصادر — outgoing document number. Always shown in UI (use '-' if null).
  final int? exportNumber;

  /// رقم الوارد — incoming document number. Hide the row in UI if null.
  final int? importNumber;

  /// Optional supporting files uploaded alongside the main document.
  /// Empty when none were provided.
  final List<DocumentAttachment> attachments;

  /// Only populated by the details endpoint. Tells us who needs to act
  /// next — for sequential mode this is one user, for parallel it can
  /// be many.
  final List<User> nextPendingUsers;

  /// Only populated by the details endpoint: whether the current user's
  /// unit stamp lets them decide. See [StampStatus].
  final StampStatus stampStatus;

  bool get isGenerated => origin == 'generated';
  bool get isUploaded => origin == 'uploaded';

  /// True if the given [user] is currently expected to act on this doc.
  /// Per the docs, this is the canonical "is it my turn?" check.
  bool isTurnOf(User? user) {
    if (user == null) return false;
    if (status != DocumentStatus.pending) return false;
    return nextPendingUsers.any((u) => u.id == user.id);
  }

  /// Whether [userId] is one of the approvers whose decision the document
  /// waits on now, read from the list payload's `workflows`.
  ///
  /// Mirrors the server's `DocumentWorkflowService::getNextPendingUsers`:
  /// pending managers first (in sequential mode only the lowest pending
  /// order), then the chief once every manager has acted. The details
  /// endpoint's `next_pending_users` stays authoritative where loaded.
  bool awaitsDecisionFrom(int? userId) {
    if (userId == null || status != DocumentStatus.pending) return false;
    if (nextPendingUsers.isNotEmpty) {
      return nextPendingUsers.any((u) => u.id == userId);
    }
    final pendingManagers = workflows
        .where((w) => w.isManager && w.status == WorkflowStepStatus.pending)
        .toList();
    if (pendingManagers.isNotEmpty) {
      if (workflowMode == WorkflowMode.parallel) {
        return pendingManagers.any((w) => w.userId == userId);
      }
      final next =
          pendingManagers.map((w) => w.order).reduce((a, b) => a < b ? a : b);
      return pendingManagers.any((w) => w.order == next && w.userId == userId);
    }
    for (final w in workflows) {
      if (w.isChief && w.status == WorkflowStepStatus.pending) {
        return w.userId == userId;
      }
    }
    return false;
  }

  // ── What `GET /documents/{id}/file` actually serves ─────────────────
  //
  // The endpoint streams `stamped_file_path ?: file_path`, so once a single
  // approver has signed, it returns the freshly rendered stamped PDF — NOT
  // the file that was uploaded. `file_mime` and `file_name` still describe
  // the upload, and the backend says so at DocumentController::file():
  // "derive the type from whichever file is actually being served rather
  // than trusting that column".
  //
  // Trusting `file_mime` here previewed PDF bytes in an image viewer and
  // saved them as `report.docx`. There are deliberately no `isPdf()` /
  // `isImage()` helpers reading `file_mime` any more — a caller reaching for
  // one to decide how to render fetched bytes is the bug itself.

  /// True once a stamped copy exists, i.e. the file endpoint no longer
  /// returns the original upload.
  bool get servesStampedFile => stampedFilePath != null;

  /// MIME type of the bytes the file endpoint returns.
  String? get servedMime => servesStampedFile ? 'application/pdf' : fileMime;

  bool get servedIsPdf {
    if (servesStampedFile) return true;
    final mime = fileMime ?? '';
    if (mime.isNotEmpty) return mime == 'application/pdf';
    return (filePath ?? '').toLowerCase().endsWith('.pdf');
  }

  bool get servedIsImage {
    // A stamped document is a PDF whatever was uploaded.
    if (servesStampedFile) return false;
    final mime = fileMime ?? '';
    if (mime.isNotEmpty) return mime.startsWith('image/');
    final ext = (filePath ?? '').toLowerCase().split('.').last;
    return const ['jpg', 'jpeg', 'png', 'gif', 'webp', 'bmp'].contains(ext);
  }

  /// Filename to save the fetched bytes under.
  ///
  /// The URL no longer ends in a filename, so it cannot be the fallback. When
  /// a stamped copy is being served the extension is forced to `.pdf`, so an
  /// uploaded `تقرير.docx` downloads as `تقرير.pdf` rather than as a Word
  /// file Windows then refuses to open.
  String get servedFileName {
    final base = fileName ?? _basename(filePath) ?? 'document-$id';
    if (!servesStampedFile) return base;
    final dot = base.lastIndexOf('.');
    final stem = dot > 0 ? base.substring(0, dot) : base;
    return '$stem.pdf';
  }

  static String? _basename(String? path) {
    if (path == null || path.isEmpty) return null;
    final base = path.split(RegExp(r'[/\\]')).last;
    return base.isEmpty ? null : base;
  }

  factory Document.fromJson(
    Map<String, dynamic> json, {
    List<User> nextPendingUsers = const [],
    StampStatus stampStatus = StampStatus.ok,
  }) {
    // Extract template name — may come nested or flat.
    String? templateName;
    final tpl = json['template'];
    if (tpl is Map<String, dynamic>) {
      templateName = tpl['name'] as String?;
    }

    return Document(
      id: json['id'] as int,
      title: json['title'] as String,
      description: json['description'] as String?,
      filePath: json['file_path'] as String?,
      fileName: json['file_name'] as String?,
      fileMime: json['file_mime'] as String?,
      fileSize: json['file_size'] as int?,
      stampedFilePath: json['stamped_file_path'] as String?,
      status: DocumentStatus.fromString(json['status'] as String?),
      workflowMode: WorkflowMode.fromString(json['workflow_mode'] as String?),
      createdAt: _parseDate(json['created_at']) ?? DateTime.now(),
      origin: (json['origin'] as String?) ?? 'uploaded',
      templateName: templateName,
      documentNumber: json['document_number'] as String?,
      sectionId: (json['section_id'] as num?)?.toInt(),
      exportNumber: (json['export_number'] as num?)?.toInt(),
      importNumber: (json['import_number'] as num?)?.toInt(),
      attachments: ((json['attachments'] as List?) ?? [])
          .map((e) => DocumentAttachment.fromJson(e as Map<String, dynamic>))
          .toList(),
      creator: json['creator'] != null
          ? User.fromJson(json['creator'] as Map<String, dynamic>)
          : User.empty(),
      workflows: ((json['workflows'] as List?) ?? [])
          .map((e) => WorkflowStep.fromJson(e as Map<String, dynamic>))
          .toList(),
      logs: ((json['logs'] as List?) ?? [])
          .map((e) => DocumentLog.fromJson(e as Map<String, dynamic>))
          .toList(),
      nextPendingUsers: nextPendingUsers,
      stampStatus: stampStatus,
    );
  }

  Document copyWith({
    List<User>? nextPendingUsers,
    StampStatus? stampStatus,
  }) =>
      Document(
        id: id,
        title: title,
        description: description,
        filePath: filePath,
        fileName: fileName,
        fileMime: fileMime,
        fileSize: fileSize,
        stampedFilePath: stampedFilePath,
        status: status,
        workflowMode: workflowMode,
        createdAt: createdAt,
        origin: origin,
        templateName: templateName,
        documentNumber: documentNumber,
        sectionId: sectionId,
        exportNumber: exportNumber,
        importNumber: importNumber,
        attachments: attachments,
        creator: creator,
        workflows: workflows,
        logs: logs,
        nextPendingUsers: nextPendingUsers ?? this.nextPendingUsers,
        stampStatus: stampStatus ?? this.stampStatus,
      );
}

/// A page of documents with pagination metadata.
class DocumentsPage {
  const DocumentsPage({
    required this.documents,
    required this.currentPage,
    required this.lastPage,
    required this.total,
  });

  final List<Document> documents;
  final int currentPage;
  final int lastPage;
  final int total;

  bool get hasMore => currentPage < lastPage;

  factory DocumentsPage.fromJson(Map<String, dynamic> json) {
    final paginator = json['documents'] as Map<String, dynamic>;
    return DocumentsPage(
      documents: ((paginator['data'] as List?) ?? [])
          .map((e) => Document.fromJson(e as Map<String, dynamic>))
          .toList(),
      currentPage: (paginator['current_page'] as num?)?.toInt() ?? 1,
      lastPage: (paginator['last_page'] as num?)?.toInt() ?? 1,
      total: (paginator['total'] as num?)?.toInt() ?? 0,
    );
  }
}

/// A comment posted on a document.
class DocumentComment {
  const DocumentComment({
    required this.id,
    required this.comment,
    required this.visibility,
    required this.createdAt,
    required this.user,
  });

  final int id;
  final String comment;
  final String visibility; // "all" | "approvers"
  final DateTime createdAt;
  final User user;

  factory DocumentComment.fromJson(Map<String, dynamic> json) =>
      DocumentComment(
        id: json['id'] as int,
        comment: json['comment'] as String,
        visibility: (json['visibility'] as String?) ?? 'all',
        createdAt: _parseDate(json['created_at']) ?? DateTime.now(),
        user: User.fromJson(json['user'] as Map<String, dynamic>),
      );
}

DateTime? _parseDate(dynamic raw) {
  if (raw == null) return null;
  return DateTime.tryParse(raw.toString())?.toLocal();
}
