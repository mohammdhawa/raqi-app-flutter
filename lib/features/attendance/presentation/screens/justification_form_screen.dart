import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/errors/api_failure.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../shared/widgets/sunaa_page.dart';
import '../../data/attendance_repository.dart';
import '../../domain/attendance_justification.dart';
import '../providers/attendance_controller.dart';

/// «إرسال تبرير» — for one attempt the geographic check refused. Reached from
/// the refusal dialog; the server decides whether the attempt can still be
/// justified (its own, refused, within the window, not yet justified).
class JustificationFormScreen extends ConsumerStatefulWidget {
  const JustificationFormScreen({super.key, required this.attemptId});

  final int attemptId;

  @override
  ConsumerState<JustificationFormScreen> createState() =>
      _JustificationFormScreenState();
}

class _JustificationFormScreenState
    extends ConsumerState<JustificationFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _explanation = TextEditingController();
  String? _category;
  PlatformFile? _attachment;
  String? _attachmentError;
  String? _error;
  Map<String, List<String>> _fieldErrors = const {};
  bool _sending = false;

  @override
  void dispose() {
    _explanation.dispose();
    super.dispose();
  }

  Future<void> _pickAttachment() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: justificationAttachmentExtensions,
    );
    if (result == null || result.files.isEmpty) return;
    final picked = result.files.first;
    if (picked.path == null) return;
    setState(() {
      _attachmentError =
          validateJustificationAttachment(picked.name, picked.size);
      _attachment = _attachmentError == null ? picked : null;
    });
  }

  Future<void> _submit() async {
    setState(() {
      _error = null;
      _fieldErrors = const {};
    });
    if (_category == null) {
      setState(() => _error = 'اختر سبب التبرير.');
      return;
    }
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _sending = true);
    try {
      await ref.read(attendanceRepositoryProvider).submitJustification(
            attemptId: widget.attemptId,
            category: _category!,
            explanation: _explanation.text,
            attachment: _attachment == null ? null : File(_attachment!.path!),
            attachmentName: _attachment?.name,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        backgroundColor: AppColors.approved,
        content: const Text('أُرسل التبرير، وسيصلك إشعار بقرار الموارد البشرية.'),
      ));
      // The attempt is now under review; today's screen shows it as such.
      if (ref.exists(attendanceControllerProvider)) {
        ref.read(attendanceControllerProvider.notifier).reload();
      }
      context.pushReplacement('/attendance/justifications');
    } on ApiFailure catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _fieldErrors = e.fieldErrors ?? const {};
      });
    } catch (_) {
      if (!mounted) return;
      setState(
          () => _error = 'تعذّر إرسال التبرير. تحقق من الاتصال وحاول مجدداً.');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: SunaaPushedPage(
        context: 'سجل الحضور',
        title: 'إرسال تبرير',
        subtitle: 'تراجع الموارد البشرية سبب تعذّر تسجيلك، وتعتمد التسجيل '
            'بوقته الأصلي.',
        bottomBar: SunaaActionBar(
          children: [
            SunaaButton(
              key: const Key('justification-submit'),
              label: 'إرسال التبرير',
              icon: Icons.check_rounded,
              loading: _sending,
              onPressed: _sending ? null : _submit,
            ),
          ],
        ),
        children: [
          const SunaaSubhead('السبب', top: 18),
          SunaaChipWrap(
            children: [
              for (final (key, label) in justificationCategories)
                SunaaChip(
                  key: Key('justification-category-$key'),
                  label: label,
                  selected: _category == key,
                  onTap: _sending
                      ? null
                      : () => setState(() => _category = key),
                ),
            ],
          ),
          if (_fieldErrors['category'] case [final first, ...])
            _FieldError(first),
          SunaaField(
            label: 'الشرح',
            top: 16,
            child: TextFormField(
              key: const Key('justification-explanation'),
              controller: _explanation,
              enabled: !_sending,
              minLines: 3,
              maxLines: 8,
              maxLength: justificationExplanationMax,
              validator: validateJustificationExplanation,
              decoration: InputDecoration(
                hintText: 'اشرح أين كنت ولماذا، مثل اسم الجهة أو المهمة.',
                errorText: _fieldErrors['explanation']?.first,
              ),
            ),
          ),
          const SunaaSubhead('مرفق (اختياري)', top: 14),
          SunaaUploadBox(
            key: const Key('justification-attach'),
            label: _attachment?.name ?? 'إرفاق صورة أو ملف PDF',
            icon: _attachment == null
                ? Icons.attach_file_rounded
                : Icons.insert_drive_file_outlined,
            onTap: _sending ? null : _pickAttachment,
            error: (_attachmentError ?? _fieldErrors['attachment']?.first) !=
                null,
            trailing: _attachment == null
                ? null
                : IconButton(
                    tooltip: 'إزالة',
                    visualDensity: VisualDensity.compact,
                    onPressed: _sending
                        ? null
                        : () => setState(() => _attachment = null),
                    icon: const Icon(Icons.close_rounded, size: 18),
                  ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 7),
            child: Text(
              'صورة أو ملف PDF حتى 5 ميغابايت، مثل كتاب التكليف.',
              style: TextStyle(fontSize: 11, color: AppColors.text3),
            ),
          ),
          if (_attachmentError ?? _fieldErrors['attachment']?.first
              case final String message)
            _FieldError(message),
          if (_error != null) ...[
            const SizedBox(height: 16),
            Container(
              key: const Key('justification-error'),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.rejectedBg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                _error!,
                style: TextStyle(
                    fontSize: 12.5, color: AppColors.rejectedText),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _FieldError extends StatelessWidget {
  const _FieldError(this.message);
  final String message;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text(message,
            style: AppTheme.body(color: AppColors.rejected)
                .copyWith(fontSize: 12)),
      );
}
