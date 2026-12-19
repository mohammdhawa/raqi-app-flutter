import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';

import '../../../../core/errors/api_failure.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/app_constants.dart';
import '../../../../shared/widgets/authed_network_image.dart';
import '../../../../shared/widgets/state_views.dart';
import '../../../auth/presentation/providers/auth_controller.dart';
import '../../data/documents_repository.dart';
import '../../domain/document.dart';
import '../providers/document_details_controller.dart';
import '../providers/documents_list_controller.dart';
import '../widgets/document_comments_section.dart';
import '../../../../core/storage/token_storage.dart';
import '../../../../shared/widgets/sunaa_page.dart';
import '../../../../shared/widgets/sunaa_ui.dart';
import '../../../requests/presentation/decision_rows.dart';

// ============================================================================
// ROOT-CAUSE FIX for: '_dependents.isEmpty': is not true (framework.dart:6268)
//
// The previous version did this inside onApprove/onReject:
//
//   final updated = await controller.approve(note: note);
//   if (!context.mounted) return;
//   if (updated != null) {
//     WidgetsBinding.instance.addPostFrameCallback((_) {
//       for (final type in DocumentListType.values) {
//         if (ref.exists(documentsListProvider(type))) {
//           ref.read(documentsListProvider(type).notifier)
//              .replaceDocument(updated);
//         }
//       }
//     });
//     ScaffoldMessenger.of(context).showSnackBar(...);   // <-- and this
//   }
//
// Why that triggered '_dependents.isEmpty':
//   1. `controller.approve()` finishes and synchronously sets
//      `state = DocumentDetailsState(document: updated)` — Riverpod marks
//      every widget that watches this provider dirty for the NEXT frame.
//   2. We are now back in the await-completion microtask. The widget tree
//      hasn't rebuilt yet, but it WILL during the next frame.
//   3. addPostFrameCallback queues a callback for AFTER that next frame
//      finishes drawing — i.e. during the _InactiveElements processing
//      pass at the tail of the frame.
//   4. Inside that post-frame callback we then mutate documentsListProvider
//      for BOTH tabs. Those tabs are kept alive (AutomaticKeepAliveClient
//      Mixin) underneath the navigator, so their state notifier listeners
//      fire and they get marked dirty MID-DEACTIVATION.
//   5. ScaffoldMessenger.showSnackBar inserts an OverlayEntry into the
//      MaterialApp's Overlay — also at exactly this fragile moment.
//   6. Result: an InheritedElement (Scaffold's own, ScaffoldMessenger's,
//      or Overlay's) gets deactivated while widgets are still registered
//      against it as dependents. That's the exact precondition for
//      InheritedElement.debugDeactivated's `assert(_dependents.isEmpty)`.
//
// What this rewrite changes:
//   * Approve/reject are State methods, not build-scope closures.
//   * After the await, the cross-provider replaceDocument call runs
//     SYNCHRONOUSLY in the await-completion microtask — i.e. BEFORE the
//     next frame, not after. All affected providers are mutated together,
//     and the next frame's rebuild pass processes them coherently.
//   * The SnackBar is the ONLY thing deferred to addPostFrameCallback —
//     it's safe there because by then the rebuild has already run, and
//     showing a SnackBar after a settled frame is a normal pattern.
//   * _ActionBar always returns a Visibility-wrapped widget of the same
//     shape regardless of state, instead of flipping between
//     SizedBox.shrink and a full SafeArea>Container subtree. This kills
//     the most common element-deactivation race.
//   * The nested ListView.separated inside _LogsSection is replaced with
//     a plain Column, removing one source of nested-scrollable surprises.
// ============================================================================

class DocumentDetailsScreen extends ConsumerStatefulWidget {
  const DocumentDetailsScreen({super.key, required this.documentId});

  final int documentId;

  @override
  ConsumerState<DocumentDetailsScreen> createState() =>
      _DocumentDetailsScreenState();
}

class _DocumentDetailsScreenState extends ConsumerState<DocumentDetailsScreen> {
  int get documentId => widget.documentId;

  // ── Delete ────────────────────────────────────────────────────────────────

  bool _canDelete(Document? doc, dynamic user) {
    if (doc == null || user == null) return false;
    // Deletable through the whole pending phase — a manager approving an
    // intermediate step no longer blocks it; only the chief's final
    // decision (approved/rejected) does. Mirrors DELETE /api/documents/{id}.
    if (doc.status != DocumentStatus.pending) return false;
    if (doc.creator.id != user.id) return false;
    return true;
  }

  Future<void> _confirmAndDelete() async {
    final confirmed = await showSunaaConfirmSheet(
      context,
      title: 'حذف المستند؟',
      subtitle: 'هل تريد حذف هذا المستند؟ لا يمكن التراجع عن هذا الإجراء.',
      confirmLabel: 'حذف المستند',
      confirmIcon: Icons.delete_outline,
      danger: true,
      confirmKey: const ValueKey('document-delete-confirm'),
    );
    if (confirmed == null || !mounted) return;

    final controller = ref.read(documentDetailsProvider(documentId).notifier);
    final success = await controller.delete();
    if (!mounted) return;

    if (success) {
      _removeFromLists(documentId);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم حذف الوثيقة بنجاح.')),
      );
      Navigator.maybePop(context);
    } else {
      _scheduleErrorSnack();
    }
  }

  void _removeFromLists(int id) {
    for (final type in DocumentListType.values) {
      if (ref.exists(documentsListProvider(type))) {
        ref.read(documentsListProvider(type).notifier).removeDocument(id);
      }
    }
  }

  // ── Approve / Reject ─────────────────────────────────────────────────────

  Future<void> _approve(String? note) async {
    final controller = ref.read(documentDetailsProvider(documentId).notifier);
    final updated = await controller.approve(note: note);
    if (!mounted) return;
    if (updated != null) {
      _propagateToLists(updated);
      _scheduleSnack('تم اعتماد المستند.');
    } else {
      _scheduleErrorSnack();
    }
  }

  Future<void> _reject(String? note) async {
    final controller = ref.read(documentDetailsProvider(documentId).notifier);
    final updated = await controller.reject(note: note);
    if (!mounted) return;
    if (updated != null) {
      _propagateToLists(updated);
      _scheduleSnack('تم رفض المستند.');
    } else {
      _scheduleErrorSnack();
    }
  }

  /// "Contact the administration": asks the admins to add the official
  /// stamp of the unit this user manages. Returns true once the request was
  /// accepted, so the button can stay in its sent state.
  Future<bool> _requestStamp() async {
    try {
      final message =
          await ref.read(documentsRepositoryProvider).requestUnitStamp();
      _scheduleSnack(message);
      return true;
    } on ApiFailure catch (failure) {
      if (!mounted) return false;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.statusRejected,
          content: Text(
            arabicMessageFor(failure.code, fallback: failure.message),
          ),
        ),
      );
      return false;
    }
  }

  void _propagateToLists(Document updated) {
    for (final type in DocumentListType.values) {
      final exists = ref.exists(documentsListProvider(type));
      if (exists) {
        ref.read(documentsListProvider(type).notifier).replaceDocument(updated);
      }
    }
  }

  void _scheduleSnack(String message) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    });
  }

  void _scheduleErrorSnack() {
    final failure = ref.read(documentDetailsProvider(documentId)).error;
    if (failure == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.statusRejected,
          content: Text(
            arabicMessageFor(failure.code, fallback: failure.message),
          ),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(documentDetailsProvider(documentId));
    final user = ref.watch(currentUserProvider);
    final controller = ref.read(documentDetailsProvider(documentId).notifier);

    final doc = state.document;
    final canDelete = _canDelete(doc, user);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AppColors.bg,
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              SunaaSubnav(
                context: 'المستندات',
                action: state.isDeleting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : canDelete
                        ? SunaaSubnavLink(
                            key: const ValueKey('document-delete'),
                            label: 'حذف',
                            onTap: _confirmAndDelete,
                          )
                        : null,
              ),
              Expanded(
                child: _DetailsBody(
                  state: state,
                  onRefresh: controller.load,
                  documentId: documentId,
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: _ActionBar(
          document: state.document,
          currentUser: user,
          isActing: state.isActing,
          onApprove: _approve,
          onReject: _reject,
          onRequestStamp: _requestStamp,
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Body
// ---------------------------------------------------------------------------

class _DetailsBody extends StatefulWidget {
  const _DetailsBody({
    required this.state,
    required this.onRefresh,
    required this.documentId,
  });

  final DocumentDetailsState state;
  final Future<void> Function() onRefresh;
  final int documentId;

  @override
  State<_DetailsBody> createState() => _DetailsBodyState();
}

class _DetailsBodyState extends State<_DetailsBody> {
  final _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }


  @override
  Widget build(BuildContext context) {
    if (widget.state.isLoading && widget.state.document == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (widget.state.error != null && widget.state.document == null) {
      final failure = widget.state.error!;
      // A 404 here means the document is gone — e.g. it was deleted by its
      // creator (while still pending) and then re-opened from a lingering
      // notification. Show a clear "no longer exists" state instead of a
      // generic connection error with a retry that can never succeed.
      final isMissing = failure.statusCode == 404 ||
          failure.code == ApiErrorCode.notFound ||
          failure.code == ApiErrorCode.routeNotFound;
      if (isMissing) {
        return EmptyStateView(
          icon: Icons.delete_outline,
          title: 'هذا المستند لم يعد موجوداً',
          subtitle: 'ربما تم حذفه. يمكنك العودة إلى القائمة.',
          action: OutlinedButton.icon(
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(Icons.chevron_right, size: 18),
            label: const Text('رجوع'),
          ),
        );
      }
      return ErrorStateView(failure: failure, onRetry: widget.onRefresh);
    }
    final doc = widget.state.document;
    if (doc == null) {
      return const SizedBox.shrink();
    }
    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: widget.onRefresh,
      child: ListView(
        controller: _scrollController,
        padding: const EdgeInsets.fromLTRB(19, 6, 19, 28),
        children: [
          SunaaPageIntro(
            title: doc.title,
            subtitle: [
              'من ${doc.creator.name}',
              if ((doc.creator.departmentName ?? '').isNotEmpty)
                doc.creator.departmentName!,
              '${arabicShortDate(doc.createdAt.toLocal())} ${doc.createdAt.toLocal().year}',
            ].join(' · '),
          ),
          const SizedBox(height: 16),
          _Header(document: doc),
          _WorkflowCard(document: doc),
          SunaaSubhead(
            'المرفقات',
            meta: _filesCount(1 + doc.attachments.length),
            top: 20,
          ),
          // ONE file row, stamped or not: `GET /documents/{id}/file` serves
          // `stamped_file_path` whenever it exists, so a second "stamped"
          // row would preview the same bytes. The row says which version it
          // is holding.
          SunaaCardList(
            children: [
              _FilePreviewCard(document: doc),
              for (final a in doc.attachments)
                _AttachmentTile(documentId: doc.id, attachment: a),
            ],
          ),
          const SizedBox(height: 10),
          SunaaCardList(
            children: [
              SunaaRow(
                key: const ValueKey('document-activity-entry'),
                title: 'التعليقات وسجل النشاط',
                subtitle: doc.logs.isEmpty
                    ? 'لا توجد سجلات بعد'
                    : '${doc.logs.length} ${doc.logs.length <= 10 ? 'تحديثات' : 'تحديثاً'}',
                leading: const SunaaRowIcon(
                  Icons.chat_bubble_outline_rounded,
                  tint: SunaaTint.sky,
                ),
                trailing: const SunaaChevron(),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) =>
                        DocumentActivityScreen(documentId: widget.documentId),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static String _filesCount(int n) => switch (n) {
        1 => 'ملف واحد',
        2 => 'ملفان',
        <= 10 => '$n ملفات',
        _ => '$n ملفاً',
      };
}

// ---------------------------------------------------------------------------
// Header card
// ---------------------------------------------------------------------------

class _Header extends ConsumerWidget {
  const _Header({required this.document});
  final Document document;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final myTurn = document.isTurnOf(user);
    final waiting = document.nextPendingUsers;
    final headline = switch (document.status) {
      DocumentStatus.approved => 'اعتُمد المستند',
      DocumentStatus.rejected => 'رُفض المستند',
      _ when myTurn => 'بانتظار قرارك',
      _ when waiting.length == 1 => 'بانتظار ${waiting.first.name}',
      _ when waiting.length > 1 => 'بانتظار ${waiting.length} معتمدين',
      _ => 'قيد الانتظار',
    };
    final numbers = [
      if (document.exportNumber != null) 'صادر ${document.exportNumber}',
      if (document.importNumber != null) 'وارد ${document.importNumber}',
      if (document.isGenerated)
        'من قالب: ${document.templateName ?? "غير معروف"}',
    ];
    final desc = document.description?.trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SunaaHeroMini(
          key: const ValueKey('document-hero'),
          eyebrow: myTurn
              ? 'دورك الآن'
              : (document.documentNumber ?? 'DOC-${document.id}'),
          title: headline,
          subtitle: numbers.isEmpty ? null : numbers.join(' · '),
        ),
        if (desc != null && desc.isNotEmpty) ...[
          const SizedBox(height: 10),
          SunaaPaddedCard(
            key: const ValueKey('document-description'),
            child: Text(
              desc,
              style: TextStyle(
                fontSize: 13,
                height: 1.7,
                color: AppColors.text,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// File preview card
// ---------------------------------------------------------------------------

class _FilePreviewCard extends ConsumerStatefulWidget {
  const _FilePreviewCard({required this.document});
  final Document document;

  @override
  ConsumerState<_FilePreviewCard> createState() => _FilePreviewCardState();
}

class _FilePreviewCardState extends ConsumerState<_FilePreviewCard> {
  /// The authenticated endpoint that streams this document's current file.
  ///
  /// `file_path` is still what tells us a file exists at all, but it is
  /// metadata — the bytes come from `GET /documents/{id}/file`, not from a
  /// `/storage/{file_path}` URL (which is served unauthenticated).
  ///
  /// A stamped copy counts as a file even if `file_path` is somehow absent:
  /// the endpoint serves `stamped_file_path ?: file_path`, so there are bytes
  /// to fetch either way, and this card is now the only place offering them.
  String? get _fileUrl {
    if (widget.document.filePath == null &&
        !widget.document.servesStampedFile) {
      return null;
    }
    return AppConstants.documentFileUrl(widget.document.id);
  }

  /// Filename for downloads/sharing — `.pdf` once a stamped copy is what the
  /// endpoint serves, whatever was originally uploaded.
  String get _downloadFileName => widget.document.servedFileName;

  // These describe the BYTES THE ENDPOINT RETURNS, not the upload. After the
  // first approval that is a stamped PDF even for a document uploaded as a
  // JPEG or a .docx — see Document.servesStampedFile.
  bool get _isPdf => widget.document.servedIsPdf;

  bool get _isImage => widget.document.servedIsImage;

  Future<void> _openPreview() async {
    final url = _fileUrl;
    if (url == null) return;

    if (_isPdf) {
      final storage = ref.read(tokenStorageProvider);
      final token = await storage.read();
      if (!mounted) return;
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => _PdfPreviewDialog(
            url: url,
            fileName: _downloadFileName,
            token: token,
          ),
        ),
      );
    } else if (_isImage) {
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => _ImagePreviewDialog(
            url: url,
            fileName: _downloadFileName,
          ),
        ),
      );
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('معاينة هذا النوع من الملفات غير مدعومة.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final doc = widget.document;
    final url = _fileUrl;
    final (icon, tint) = _isPdf
        ? (Icons.description_outlined, SunaaTint.rose)
        : _isImage
            ? (Icons.image_outlined, SunaaTint.sky)
            : (Icons.insert_drive_file_outlined, SunaaTint.sage);
    final ext = _downloadFileName.contains('.')
        ? _downloadFileName.split('.').last.toUpperCase()
        : 'FILE';
    final meta = _formatMeta(doc);
    return SunaaRow(
      key: const ValueKey('document-main-file-row'),
      // The name of what will actually be fetched, so the label cannot
      // promise a .docx and hand over a PDF.
      title: _downloadFileName,
      titleMaxLines: 1,
      subtitleWidget: Wrap(
        spacing: 6,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            doc.servesStampedFile ? meta : '$ext · $meta',
            textDirection:
                doc.servesStampedFile ? TextDirection.rtl : TextDirection.ltr,
            style: TextStyle(fontSize: 11, color: AppColors.text2),
          ),
          // These bytes are the stamped copy, not the upload.
          if (doc.servesStampedFile) const _StampedBadge(),
        ],
      ),
      leading: SunaaRowIcon(icon, tint: tint),
      onTap: url == null ? null : _openPreview,
      trailing: url == null
          ? null
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _RowIconButton(
                  key: const ValueKey('document-preview'),
                  icon: Icons.visibility_outlined,
                  tooltip: 'معاينة',
                  onTap: _openPreview,
                ),
                _FileActionButtons(
                  url: url,
                  fileName: _downloadFileName,
                  requiresAuth: true,
                ),
              ],
            ),
    );
  }

  String _formatMeta(Document doc) {
    // `file_size` measures the upload. Once the stamped copy is what gets
    // served, its size is not reported anywhere, so showing the old number
    // would just be wrong — name the version instead. Final vs. interim is
    // the distinction the removed stamped card drew, and it still matters:
    // an in-progress stamp is a snapshot that will change again.
    if (doc.servesStampedFile) {
      return doc.status == DocumentStatus.approved
          ? 'النسخة النهائية المعتمدة'
          : 'نسخة مؤقتة — قيد المراجعة';
    }
    return _formatSize(doc.fileSize);
  }

  String _formatSize(int? bytes) {
    if (bytes == null) return '—';
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }
}

// ---------------------------------------------------------------------------
// Image preview
// ---------------------------------------------------------------------------

class _ImagePreviewDialog extends StatelessWidget {
  const _ImagePreviewDialog({required this.url, required this.fileName});
  final String url;
  final String fileName;

  @override
  Widget build(BuildContext context) {
    return SunaaPushedPage(
      context: 'مرفقات المستند',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(19, 6, 19, 16),
            child: SunaaPageIntro(title: fileName, subtitle: 'مرفق صورة'),
          ),
          Flexible(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(19, 0, 19, 24),
              child: SunaaPaper(
                key: const ValueKey('image-preview-paper'),
                padding: const EdgeInsets.all(12),
                child: InteractiveViewer(
                  minScale: 1,
                  maxScale: 5.0,
                  child: AuthedNetworkImage(
                    url: url,
                    fit: BoxFit.contain,
                    placeholder: const SizedBox(
                      height: 240,
                      child: Center(child: CircularProgressIndicator()),
                    ),
                    errorWidget: SizedBox(
                      height: 240,
                      child: Center(
                        child: Icon(Icons.broken_image_outlined,
                            color: AppColors.text3, size: 56),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// PDF preview
// ---------------------------------------------------------------------------

class _PdfPreviewDialog extends StatefulWidget {
  const _PdfPreviewDialog({
    required this.url,
    required this.fileName,
    this.token,
  });
  final String url;
  final String fileName;
  final String? token;

  @override
  State<_PdfPreviewDialog> createState() => _PdfPreviewDialogState();
}

class _PdfPreviewDialogState extends State<_PdfPreviewDialog> {
  int _page = 1;
  int? _pages;
  bool _failed = false;

  @override
  Widget build(BuildContext context) {
    final headers = <String, String>{
      'Accept': 'application/pdf',
      if (widget.token != null && widget.token!.isNotEmpty)
        'Authorization': 'Bearer ${widget.token}',
    };
    final pages = _pages;

    return SunaaPushedPage(
      context: 'مرفقات المستند',
      bottomBar: SunaaActionBar(
        children: [
          _FileActionButtons(
            url: widget.url,
            fileName: widget.fileName,
            requiresAuth: true,
            asBar: true,
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(19, 6, 19, 16),
            child: SunaaPageIntro(
              title: widget.fileName,
              subtitle: pages == null
                  ? 'PDF'
                  : 'PDF · صفحة $_page من $pages',
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(19, 0, 19, 16),
              child: SunaaPaper(
                key: const ValueKey('pdf-preview-paper'),
                padding: EdgeInsets.zero,
                child: _failed
                    ? const SunaaCentreState(
                        icon: Icons.picture_as_pdf_outlined,
                        title: 'تعذّر عرض الملف',
                        message: 'يمكنك تنزيله وفتحه على الجهاز.',
                        compact: true,
                      )
                    : SfPdfViewer.network(
                        widget.url,
                        headers: headers,
                        canShowScrollHead: true,
                        canShowScrollStatus: false,
                        pageSpacing: 4,
                        onDocumentLoaded: (d) => setState(
                            () => _pages = d.document.pages.count),
                        onDocumentLoadFailed: (_) =>
                            setState(() => _failed = true),
                        onPageChanged: (d) =>
                            setState(() => _page = d.newPageNumber),
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Stamped-copy badge
// ---------------------------------------------------------------------------

/// Marks the file card as holding the stamped copy rather than the upload.
///
/// This replaces the separate "النسخة المختومة" card. That card fetched
/// `GET /documents/{id}/stamped-pdf`, which serves the same
/// `stamped_file_path` bytes the main file endpoint already returns once a
/// stamp exists — so it duplicated the preview, download and share controls
/// for an identical PDF. Only the labelling was worth keeping, and a badge
/// plus the card's version line carry it.
class _StampedBadge extends StatelessWidget {
  const _StampedBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.accent.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppColors.rSm),
        border: Border.all(color: AppColors.accent.withValues(alpha: 0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.verified, size: 12, color: AppColors.accent),
          const SizedBox(width: 4),
          Text(
            'مختومة',
            style: TextStyle(
              fontSize: 10,
              height: 1.4,
              fontWeight: FontWeight.w700,
              color: AppColors.accent,
            ),
          ),
        ],
      ),
    );
  }
}

class _AttachmentTile extends ConsumerWidget {
  const _AttachmentTile({
    required this.documentId,
    required this.attachment,
  });

  /// Passed down from the parent document rather than read off the
  /// attachment, so the tile is bound to the document it is rendered under.
  final int documentId;
  final DocumentAttachment attachment;

  /// `GET /documents/{id}/attachments/{attachmentId}/file` — authorized
  /// through the parent document's `view` ability. `attachment.filePath`
  /// remains metadata and is not turned into a `/storage` URL.
  String get _url =>
      AppConstants.documentAttachmentFileUrl(documentId, attachment.id);

  Future<void> _openPreview(BuildContext context, WidgetRef ref) async {
    if (attachment.isPdf) {
      final token = await ref.read(tokenStorageProvider).read();
      if (!context.mounted) return;
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => _PdfPreviewDialog(
            url: _url,
            fileName: attachment.fileName,
            token: token,
          ),
        ),
      );
    } else if (attachment.isImage) {
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) =>
              _ImagePreviewDialog(url: _url, fileName: attachment.fileName),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('معاينة هذا النوع من الملفات غير مدعومة.')),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final canPreview = attachment.isPdf || attachment.isImage;
    final ext = attachment.fileName.contains('.')
        ? attachment.fileName.split('.').last.toUpperCase()
        : 'FILE';
    final (icon, tint) = attachment.isPdf
        ? (Icons.description_outlined, SunaaTint.rose)
        : attachment.isImage
            ? (Icons.image_outlined, SunaaTint.sky)
            : (Icons.table_chart_outlined, SunaaTint.sage);
    return SunaaRow(
      key: ValueKey('document-attachment-${attachment.id}'),
      title: attachment.fileName,
      titleMaxLines: 1,
      subtitleWidget: Text(
        '$ext · ${_formatSize(attachment.fileSize)}',
        textDirection: TextDirection.ltr,
        style: TextStyle(fontSize: 11, color: AppColors.text2),
      ),
      leading: SunaaRowIcon(icon, tint: tint),
      onTap: canPreview ? () => _openPreview(context, ref) : null,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (canPreview)
            _RowIconButton(
              icon: Icons.visibility_outlined,
              tooltip: 'معاينة',
              onTap: () => _openPreview(context, ref),
            ),
          _FileActionButtons(
            url: _url,
            fileName: attachment.fileName,
            requiresAuth: true,
          ),
        ],
      ),
    );
  }

  String _formatSize(int? bytes) {
    if (bytes == null) return '';
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }
}

// ---------------------------------------------------------------------------
// Approval path
// ---------------------------------------------------------------------------

class _WorkflowCard extends ConsumerWidget {
  const _WorkflowCard({required this.document});
  final Document document;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentUserProvider);
    final isSequential = document.workflowMode == WorkflowMode.sequential;
    final steps = [...document.workflows]
      ..sort((a, b) => a.order.compareTo(b.order));
    final decided =
        steps.where((s) => s.status != WorkflowStepStatus.pending).length;
    final now = DateTime.now();
    final waitingOn = document.status == DocumentStatus.pending
        ? document.nextPendingUsers.map((u) => u.id).toSet()
        : const <int>{};

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SunaaSubhead(
          'سير الاعتماد',
          meta: '${isSequential ? 'تسلسلي' : 'متوازي'} · $decided من ${steps.length}',
          top: 20,
        ),
        SunaaPaddedCard(
          child: steps.isEmpty
              ? Text(
                  'لا يوجد معتمدون في هذا المسار.',
                  style: TextStyle(fontSize: 12, color: AppColors.text2),
                )
              : Column(
                  children: [
                    for (var i = 0; i < steps.length; i++)
                      Padding(
                        padding: EdgeInsets.only(
                            top: i == 0 ? 0 : 6, bottom: 6),
                        child: _stage(steps[i], i, me?.id, waitingOn, now),
                      ),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _stage(
      WorkflowStep step, int i, int? myId, Set<int> waitingOn, DateTime now) {
    final isMe = step.userId == myId;
    final name = isMe ? 'أنت' : step.user.name;
    // Only the chief's role says something the name does not.
    final title =
        step.role == 'chief' && !isMe ? '$name · المسؤول الأعلى' : name;
    switch (step.status) {
      case WorkflowStepStatus.approved:
        return SunaaStageRow(
          key: ValueKey('stage-${step.id}'),
          index: i + 1,
          title: title,
          subtitle: step.signedAt == null
              ? 'اعتمد'
              : 'اعتمد ${relativeWhen(step.signedAt!, now)}',
          state: SunaaStageState.done,
        );
      case WorkflowStepStatus.rejected:
        return SunaaStageRow(
          key: ValueKey('stage-${step.id}'),
          index: i + 1,
          title: title,
          subtitle: [
            step.signedAt == null
                ? 'رفض'
                : 'رفض ${relativeWhen(step.signedAt!, now)}',
            if ((step.note ?? '').trim().isNotEmpty) step.note!.trim(),
          ].join(' · '),
          state: SunaaStageState.rejected,
          subtitleColor: AppColors.rejected,
        );
      case WorkflowStepStatus.pending:
        final current = waitingOn.contains(step.userId);
        return SunaaStageRow(
          key: ValueKey('stage-${step.id}'),
          index: i + 1,
          title: title,
          subtitle: current
              ? (isMe ? 'بانتظار قرارك' : 'بانتظار القرار')
              : document.status == DocumentStatus.pending
                  ? 'لاحقاً'
                  : 'لم يُطلب',
          state: current ? SunaaStageState.current : SunaaStageState.waiting,
        );
    }
  }
}

/// A small square icon button inside a file row.
class _RowIconButton extends StatelessWidget {
  const _RowIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    super.key,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onTap,
      visualDensity: VisualDensity.compact,
      icon: Icon(icon, size: 20, color: AppColors.text2),
    );
  }
}

// ---------------------------------------------------------------------------
// Comments and activity (its own page)
// ---------------------------------------------------------------------------

/// «التعليقات وسجل النشاط»: the document's comment thread and its log,
/// opened from the details page.
class DocumentActivityScreen extends ConsumerStatefulWidget {
  const DocumentActivityScreen({super.key, required this.documentId});

  final int documentId;

  @override
  ConsumerState<DocumentActivityScreen> createState() =>
      _DocumentActivityScreenState();
}

class _DocumentActivityScreenState
    extends ConsumerState<DocumentActivityScreen> {
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(documentDetailsProvider(widget.documentId));
    final doc = state.document;
    final logs = [...?doc?.logs]..sort((a, b) {
        final t = b.createdAt.compareTo(a.createdAt);
        return t != 0 ? t : b.id.compareTo(a.id);
      });
    final now = DateTime.now();
    return SunaaPushedPage(
      context: 'تفاصيل المستند',
      title: 'التعليقات وسجل النشاط',
      subtitleWidget: doc == null
          ? null
          : Text.rich(
              TextSpan(children: [
                TextSpan(text: '${doc.title} · '),
                TextSpan(
                  text: doc.documentNumber ?? 'DOC-${doc.id}',
                  style: const TextStyle(fontFamily: 'Inter'),
                ),
              ]),
              style: TextStyle(fontSize: 12, color: AppColors.text2),
            ),
      controller: _scroll,
      onRefresh: ref
          .read(documentDetailsProvider(widget.documentId).notifier)
          .load,
      children: [
        const SizedBox(height: 6),
        DocumentCommentsSection(
          documentId: widget.documentId,
          onScrollToBottom: _scrollToBottom,
        ),
        const SunaaSubhead('سجل النشاط', top: 22),
        SunaaPaddedCard(
          key: const ValueKey('document-activity-log'),
          child: logs.isEmpty
              ? Text(
                  'لا توجد سجلات بعد.',
                  style: TextStyle(fontSize: 12, color: AppColors.text2),
                )
              : Column(
                  children: [
                    for (var i = 0; i < logs.length; i++)
                      Padding(
                        padding:
                            EdgeInsets.only(top: i == 0 ? 0 : 6, bottom: 6),
                        child: _logRow(logs[i], logs.length - i, now),
                      ),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _logRow(DocumentLog log, int n, DateTime now) {
    final name = log.user.name;
    final (title, state) = switch (log.action) {
      LogAction.created => ('أنشأ $name المستند', SunaaStageState.waiting),
      LogAction.sent => ('أرسل $name المستند للاعتماد', SunaaStageState.waiting),
      LogAction.approved => ('اعتمد $name المستند', SunaaStageState.done),
      LogAction.rejected => ('رفض $name المستند', SunaaStageState.rejected),
      _ => ('حدث على المستند · $name', SunaaStageState.waiting),
    };
    final note = (log.note ?? '').trim();
    return SunaaStageRow(
      key: ValueKey('log-${log.id}'),
      index: n,
      title: title,
      subtitle: [
        relativeWhen(log.createdAt, now),
        if (note.isNotEmpty) note,
      ].join(' · '),
      state: state,
    );
  }
}

// ---------------------------------------------------------------------------
// File action buttons (download + share)
// ---------------------------------------------------------------------------

class _FileActionButtons extends ConsumerStatefulWidget {
  const _FileActionButtons({
    required this.url,
    required this.fileName,
    this.requiresAuth = false,
    this.asBar = false,
  });

  final String url;
  final String fileName;
  final bool requiresAuth;

  /// Full-width «تنزيل الملف» with a share button beside it, for the bottom
  /// bar of a preview page, instead of the two small row icons.
  final bool asBar;

  // There was also an `accentColor`, used only by the removed stamped-copy
  // card to tint these buttons gold. With one file card left there is one
  // tone, so the parameter and its branches are gone rather than sitting
  // unused.

  @override
  ConsumerState<_FileActionButtons> createState() => _FileActionButtonsState();
}

class _FileActionButtonsState extends ConsumerState<_FileActionButtons> {
  bool _isDownloading = false;
  bool _isSharing = false;

  bool get _busy => _isDownloading || _isSharing;

  /// Reduces a server-supplied filename to a safe basename so it can't escape
  /// the temp directory via path separators or `..` segments.
  String _safeFileName(String name) {
    // Take the last segment after any kind of slash, drop traversal/control
    // characters, and fall back to a generic name if nothing usable remains.
    final base = name.split(RegExp(r'[/\\]')).last;
    final cleaned = base.replaceAll(RegExp(r'[^A-Za-z0-9._؀-ۿ -]'), '_');
    final stripped = cleaned.replaceAll(RegExp(r'^\.+'), '').trim();
    return stripped.isEmpty ? 'download' : stripped;
  }

  Future<String?> _fetchToTemp() async {
    String? token;
    if (widget.requiresAuth) {
      token = await ref.read(tokenStorageProvider).read();
    }
    try {
      final dir = await getTemporaryDirectory();
      final filePath = '${dir.path}/${_safeFileName(widget.fileName)}';
      await Dio().download(
        widget.url,
        filePath,
        options: Options(
          headers: {
            if (token != null && token.isNotEmpty)
              'Authorization': 'Bearer $token',
          },
        ),
      );
      return filePath;
    } catch (_) {
      return null;
    }
  }

  void _showError() {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('فشل التنزيل. حاول مرة أخرى.')),
    );
  }

  Future<void> _onDownload() async {
    if (_busy) return;
    setState(() => _isDownloading = true);
    final path = await _fetchToTemp();
    if (!mounted) return;
    setState(() => _isDownloading = false);
    if (path != null) {
      OpenFilex.open(path);
    } else {
      _showError();
    }
  }

  Future<void> _onShare() async {
    if (_busy) return;
    setState(() => _isSharing = true);
    final path = await _fetchToTemp();
    if (!mounted) return;
    setState(() => _isSharing = false);
    if (path != null) {
      await Share.shareXFiles([XFile(path)]);
    } else {
      _showError();
    }
  }

  Widget _btn({
    required IconData icon,
    required VoidCallback? onTap,
    bool loading = false,
  }) {
    return SizedBox(
      width: 38,
      height: 38,
      child: loading
          ? Padding(
              padding: const EdgeInsets.all(10),
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.text2,
              ),
            )
          : IconButton(
              onPressed: onTap,
              padding: EdgeInsets.zero,
              icon: Icon(icon, color: AppColors.text2, size: 20),
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.asBar) {
      return Row(
        children: [
          SizedBox(
            width: 56,
            child: SunaaButton.outline(
              key: const ValueKey('file-share'),
              label: '',
              icon: Icons.share_outlined,
              loading: _isSharing,
              onPressed: _busy ? null : _onShare,
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: SunaaButton(
              key: const ValueKey('file-download'),
              label: 'تنزيل الملف',
              icon: Icons.download_rounded,
              loading: _isDownloading,
              onPressed: _busy ? null : _onDownload,
            ),
          ),
        ],
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _btn(
          icon: Icons.download_outlined,
          onTap: _busy ? null : _onDownload,
          loading: _isDownloading,
        ),
        _btn(
          icon: Icons.share_outlined,
          onTap: _busy ? null : _onShare,
          loading: _isSharing,
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Action bar
// ---------------------------------------------------------------------------

class _ActionBar extends StatefulWidget {
  const _ActionBar({
    required this.document,
    required this.currentUser,
    required this.isActing,
    required this.onApprove,
    required this.onReject,
    required this.onRequestStamp,
  });

  final Document? document;
  final dynamic currentUser;
  final bool isActing;
  final Future<void> Function(String? note) onApprove;
  final Future<void> Function(String? note) onReject;
  final Future<bool> Function() onRequestStamp;

  @override
  State<_ActionBar> createState() => _ActionBarState();
}

class _ActionBarState extends State<_ActionBar> {
  bool _requesting = false;
  bool _requested = false;

  Future<void> _sendStampRequest() async {
    setState(() => _requesting = true);
    final sent = await widget.onRequestStamp();
    if (!mounted) return;
    setState(() {
      _requesting = false;
      _requested = sent;
    });
  }

  @override
  Widget build(BuildContext context) {
    final canAct = widget.document != null &&
        widget.document!.isTurnOf(widget.currentUser);
    final stamp = widget.document?.stampStatus ?? StampStatus.ok;
    // The server refuses the decision too; the buttons stay visible but
    // disabled so the manager sees what is waiting for them.
    final blocked = canAct && stamp.blocksDecision;
    final disabled = widget.isActing || blocked;

    final doc = widget.document;
    final ref = doc == null ? '' : (doc.documentNumber ?? 'DOC-${doc.id}');
    final sheetSubtitle = doc == null ? null : '${doc.title} · $ref';
    return Visibility(
      visible: canAct,
      maintainState: true,
      maintainAnimation: true,
      maintainSize: false,
      child: SunaaActionBar(
        top: blocked
            ? _StampBlockedNotice(
                message: stamp.message,
                requesting: _requesting,
                requested: _requested,
                onRequest: _sendStampRequest,
              )
            : null,
        children: [
          SunaaButton(
            key: const ValueKey('document-approve'),
            label: 'اعتماد المستند',
            icon: Icons.check_rounded,
            loading: widget.isActing,
            onPressed: disabled
                ? null
                : () => _promptForNote(
                      context,
                      title: 'تأكيد اعتماد المستند',
                      subtitle: sheetSubtitle,
                      confirmLabel: 'تأكيد الاعتماد',
                      confirmIcon: Icons.check_rounded,
                      danger: false,
                      noteLabel: 'تعليق (اختياري)',
                      noteHint: 'أضف ملاحظة إلى سجل الاعتماد...',
                      isNoteRequired: false,
                      onConfirm: widget.onApprove,
                    ),
          ),
          SunaaButton.danger(
            key: const ValueKey('document-reject'),
            label: 'رفض',
            onPressed: disabled
                ? null
                : () => _promptForNote(
                      context,
                      title: 'تأكيد رفض المستند',
                      subtitle: sheetSubtitle,
                      confirmLabel: 'تأكيد الرفض',
                      confirmIcon: Icons.close_rounded,
                      danger: true,
                      noteLabel: 'سبب الرفض',
                      noteHint: 'اكتب سبب الرفض ليظهر في سجل الاعتماد...',
                      isNoteRequired: true,
                      onConfirm: widget.onReject,
                    ),
          ),
        ],
      ),
    );
  }

  Future<void> _promptForNote(
    BuildContext context, {
    required String title,
    required String? subtitle,
    required String confirmLabel,
    required IconData confirmIcon,
    required bool danger,
    required String noteLabel,
    required String noteHint,
    required bool isNoteRequired,
    required Future<void> Function(String? note) onConfirm,
  }) async {
    final note = await showSunaaConfirmSheet(
      context,
      title: title,
      subtitle: subtitle,
      confirmLabel: confirmLabel,
      confirmIcon: confirmIcon,
      danger: danger,
      noteLabel: noteLabel,
      noteHint: noteHint,
      noteRequired: isNoteRequired,
      confirmKey: const ValueKey('document-decision-confirm'),
    );

    if (note == null) return;
    await onConfirm(note.trim().isEmpty ? null : note.trim());
  }
}

/// Why the approver cannot decide yet, with the way out: ask the system
/// administration to add the unit's official stamp.
class _StampBlockedNotice extends StatelessWidget {
  const _StampBlockedNotice({
    required this.message,
    required this.requesting,
    required this.requested,
    required this.onRequest,
  });

  final String message;
  final bool requesting;
  final bool requested;
  final VoidCallback onRequest;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.rejectedBg,
        borderRadius: BorderRadius.circular(AppColors.rMd),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.error_outline,
                  size: 18, color: AppColors.rejected),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  message,
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.6,
                    color: AppColors.rejected,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.rejected,
                side: BorderSide(color: AppColors.rejected),
                visualDensity: VisualDensity.compact,
              ),
              onPressed: requesting || requested ? null : onRequest,
              icon: requesting
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Icon(requested ? Icons.check : Icons.support_agent,
                      size: 16),
              label: Text(requested
                  ? 'تم إرسال الطلب'
                  : 'التواصل مع إدارة النظام لطلب إضافة الختم'),
            ),
          ),
        ],
      ),
    );
  }
}
