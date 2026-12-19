import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/errors/api_failure.dart';
import '../../../../core/utils/app_constants.dart';
import '../../../auth/domain/user.dart';
import '../../data/documents_repository.dart';
import '../../domain/document.dart';
import '../providers/documents_list_controller.dart';
import '../../../../core/errors/error_log.dart';
import '../../data/users_repository.dart';
import '../../../../core/validation/approver_validation.dart';
import '../../../../core/widgets/approver_picker_sheet.dart';
import '../../../../shared/widgets/sunaa_page.dart';
import '../widgets/attachments_field.dart';
import '../widgets/document_form_parts.dart';
import 'template_picker_screen.dart';
import '../../../../core/theme/app_colors.dart';

// ═══════════════════════════════════════════════════════════════════════
//  CREATE DOCUMENT SCREEN
// ═══════════════════════════════════════════════════════════════════════

class CreateDocumentScreen extends ConsumerStatefulWidget {
  const CreateDocumentScreen({super.key});

  @override
  ConsumerState<CreateDocumentScreen> createState() =>
      _CreateDocumentScreenState();
}

class _CreateDocumentScreenState extends ConsumerState<CreateDocumentScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  WorkflowMode _mode = WorkflowMode.sequential;
  File? _selectedFile;
  String? _selectedFileName;
  int? _selectedFileSize;
  List<PickedAttachment> _attachments = [];
  List<User> _approvers = [];
  bool _isSubmitting = false;
  String? _formError;
  String? _approverError;

  /// Set when the server rejected one of the chosen approvers. Blocks submit
  /// until the user has re-opened the picker (which re-reads `/managers`)
  /// and confirmed the corrected list.
  bool _approversNeedConfirmation = false;

  static const _allowedExtensions = [
    'pdf',
    'doc',
    'docx',
    'jpg',
    'png',
    'webp'
  ];

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  // ── File picker ────────────────────────────────────────────────────

  Future<void> _pickFile() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: _allowedExtensions,
    );
    if (result == null || result.files.isEmpty) return;
    final picked = result.files.first;
    if (picked.path == null) return;
    // The main document is capped at 20 MB by the backend — attachments are
    // the ones allowed 50 MB. Checking the attachment ceiling here let a
    // 20–50 MB document upload in full before the server rejected it.
    if (picked.size > AppConstants.maxDocumentBytes) {
      setState(() {
        _formError = 'حجم الملف يتجاوز الحد الأقصى للمستند (20 ميجابايت).';
      });
      return;
    }
    setState(() {
      _selectedFile = File(picked.path!);
      _selectedFileName = picked.name;
      _selectedFileSize = picked.size;
      _formError = null;
    });
  }

  // ── Attachments picker ─────────────────────────────────────────────

  Future<void> _pickAttachments() async {
    final result = await pickAttachments(_attachments);
    if (!mounted) return;
    setState(() {
      _attachments = result.attachments;
      _formError = result.error;
    });
  }

  // ── Approver picker ────────────────────────────────────────────────

  /// Who this form may pick, which is not simply "everyone `/managers`
  /// returns".
  ///
  /// The chief is dropped: a document workflow appends them itself as the
  /// final step, so offering them in the list would build a workflow the
  /// backend refuses (`chief_already_exists`). This rule belongs to the
  /// document forms only — the leave form must keep the chief, who commonly
  /// closes an approval chain — which is why the picker asks for the
  /// candidates instead of filtering them itself.
  Future<List<User>> _loadApproverCandidates() async {
    final all =
        await ref.read(usersRepositoryProvider).searchPotentialApprovers();
    // Only a unit's designated manager may decide (and stamp) — the server
    // refuses anyone else as an approver, so they are not offered here.
    return all
        .where((user) => !user.isChief && user.isDesignatedUnitManager)
        .toList();
  }

  Future<void> _pickApprovers() async {
    try {
      final result = await showModalBottomSheet<List<User>>(
        context: context,
        isScrollControlled: true,
        backgroundColor: AppColors.sheet,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(4)),
        ),
        builder: (sheetContext) {
          return FractionallySizedBox(
            heightFactor: 0.85,
            child: ApproverPickerSheet<User>(
              initialSelection: _approvers,
              loadCandidates: _loadApproverCandidates,
              idOf: (user) => user.id,
              nameOf: (user) => user.name,
              departmentOf: (user) => user.departmentName,
              sectionOf: (user) => user.sectionName,
            ),
          );
        },
      );
      if (result != null) {
        setState(() {
          _approvers = result;
          // The sheet re-reads `/managers` on open, so confirming it is the
          // user confirming a freshly fetched roster.
          _approverError = null;
          _approversNeedConfirmation = false;
        });
      }
    } catch (e, stackTrace) {
      logUnexpected('Approver picker failed to open', e, stackTrace);
      if (!mounted) return;
      setState(() {
        _formError = 'تعذّر فتح نافذة اختيار المعتمدين. حاول مرة أخرى.';
      });
    }
  }

  void _reorderApprovers(int oldIndex, int newIndex) {
    setState(() {
      final item = _approvers.removeAt(oldIndex);
      _approvers.insert(newIndex, item);
    });
  }

  void _removeApprover(int index) {
    setState(() => _approvers.removeAt(index));
  }

  // ── Submit ─────────────────────────────────────────────────────────

  Future<void> _submit() async {
    setState(() => _formError = null);
    if (!_formKey.currentState!.validate()) return;
    if (_selectedFile == null) {
      setState(() => _formError = 'الرجاء اختيار ملف.');
      return;
    }
    if (_approvers.isEmpty) {
      setState(() => _formError = 'الرجاء اختيار معتمد واحد على الأقل.');
      return;
    }
    // A previous attempt had an approver rejected. Re-sending before the user
    // has looked at the corrected list would just fail the same way.
    if (_approversNeedConfirmation) {
      setState(() => _approverError ??=
          'يرجى مراجعة قائمة المعتمدين وتأكيدها قبل الإرسال.');
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      final repo = ref.read(documentsRepositoryProvider);
      await repo.create(
        title: _titleController.text.trim(),
        description: _descriptionController.text.trim().isEmpty
            ? null
            : _descriptionController.text.trim(),
        file: _selectedFile!,
        workflowMode: _mode,
        approverIds: _approvers.map((u) => u.id).toList(),
        attachments: _attachments.map((a) => a.file).toList(),
      );

      for (final type in DocumentListType.values) {
        // ignore: unawaited_futures
        ref.read(documentsListProvider(type).notifier).refresh();
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم إنشاء المستند وإرساله للاعتماد.')),
      );
      context.pop();
    } on ApiFailure catch (failure) {
      if (!mounted) return;
      // An approver was deleted or demoted between loading `/managers` and
      // submitting. Drop the rejected entries and make the user re-pick.
      final stale = resolveStaleApprovers(
        failure,
        _approvers,
        nameOf: (user) => user.name,
      );
      if (stale != null) {
        setState(() {
          _approvers = stale.remaining;
          _approverError = stale.message;
          _approversNeedConfirmation = true;
        });
        return;
      }
      setState(() {
        _formError = arabicMessageFor(failure.code, fallback: failure.message);
      });
    } catch (e, stackTrace) {
      // Never surfaced to the user, and never written in full to a release
      // log: the text can carry a local file path or a Dio object dump.
      logUnexpected('Document upload failed', e, stackTrace);
      if (!mounted) return;
      setState(() {
        _formError = arabicMessageFor(ApiErrorCode.unknown);
      });
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  // ── Build ──────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: SunaaPushedPage(
        context: 'المستندات',
        title: 'مستند جديد',
        subtitle: 'إرسال ملف إلى مسار الاعتماد.',
        bottomBar: SunaaActionBar(
          children: [
            SunaaButton(
              key: const ValueKey('create-document-submit'),
              label: 'إنشاء وإرسال للاعتماد',
              icon: Icons.description_outlined,
              loading: _isSubmitting,
              onPressed: _isSubmitting ? null : _submit,
            ),
          ],
        ),
        children: [
          const SizedBox(height: 16),
          SunaaSegmented<int>(
            segments: const [
              SunaaSegment(
                value: 0,
                label: 'رفع ملف',
                key: ValueKey('create-mode-upload'),
              ),
              SunaaSegment(
                value: 1,
                label: 'إنشاء من قالب',
                key: ValueKey('create-mode-template'),
              ),
            ],
            selected: 0,
            onChanged: (v) {
              if (v != 1) return;
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const TemplatePickerScreen(),
                ),
              );
            },
          ),

          // ── Title ──
          SunaaField(
            label: 'العنوان',
            top: 16,
            child: TextFormField(
              key: const ValueKey('create-document-title'),
              controller: _titleController,
              maxLength: 255,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                hintText: 'مثال: عقد توريد أنظمة Q4',
                counterText: '',
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'الرجاء إدخال العنوان';
                }
                return null;
              },
            ),
          ),

          // ── Description ──
          SunaaField(
            label: 'الوصف (اختياري)',
            child: TextFormField(
              key: const ValueKey('create-document-description'),
              controller: _descriptionController,
              minLines: 2,
              maxLines: 6,
              decoration: const InputDecoration(
                hintText:
                    'اكتب وصفاً موجزاً يساعد المعتمدين على فهم سياق المستند...',
              ),
            ),
          ),

          // ── Main file ──
          const SunaaSubhead('الملف الرئيسي', top: 20),
          DocumentMainFileBox(
            fileName: _selectedFileName,
            fileSize: _selectedFileSize,
            onPick: _pickFile,
            onClear: _selectedFile == null
                ? null
                : () => setState(() {
                      _selectedFile = null;
                      _selectedFileName = null;
                      _selectedFileSize = null;
                    }),
          ),
          // 20 MB, matching _pickFile's check and the backend's
          // `file => max:20480`. The 50 MB ceiling belongs to attachments.
          const DocumentFormHint(
            'PDF · DOC · DOCX · JPG · PNG · WEBP — حتى 20 ميجابايت',
          ),

          // ── Attachments (optional) ──
          const SizedBox(height: 10),
          AttachmentsField(
            attachments: _attachments,
            onPick: _pickAttachments,
            onRemove: (i) => setState(() => _attachments.removeAt(i)),
          ),

          // ── Approval mode ──
          const SunaaSubhead('نمط الموافقة', top: 20),
          ApprovalModeSegmented(
            mode: _mode,
            onChanged: (m) => setState(() => _mode = m),
          ),
          ApprovalModeHint(_mode),

          // ── Approvers ──
          DocumentApproversCard(
            approvers: _approvers,
            isSequential: _mode == WorkflowMode.sequential,
            onAdd: _pickApprovers,
            onReorder: _reorderApprovers,
            onRemove: _removeApprover,
            // Approver rejection — shown beside the selector it is about,
            // not in the generic form banner below.
            error: _approverError,
          ),

          if (_formError != null) DocumentFormError(_formError!),
        ],
      ),
    );
  }
}
