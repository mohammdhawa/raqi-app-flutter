import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/errors/api_failure.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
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
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        backgroundColor: AppColors.approved,
        content: Text('أُرسل التبرير، وسيصلك إشعار بقرار الموارد البشرية.'),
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
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AppColors.bg,
        body: Column(
          children: [
            const _Header(
              title: 'إرسال تبرير',
              subtitle: 'تراجعه الموارد البشرية وتعتمد التسجيل بوقته الأصلي',
            ),
            Expanded(
              child: Form(
                key: _formKey,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 40),
                  children: [
                    Text('السبب', style: AppTheme.title()),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final (key, label) in justificationCategories)
                          ChoiceChip(
                            key: Key('justification-category-$key'),
                            label: Text(label),
                            selected: _category == key,
                            onSelected: _sending
                                ? null
                                : (_) => setState(() => _category = key),
                          ),
                      ],
                    ),
                    if (_fieldErrors['category'] case [final first, ...])
                      _FieldError(first),
                    const SizedBox(height: 22),
                    Text('الشرح', style: AppTheme.title()),
                    const SizedBox(height: 10),
                    TextFormField(
                      key: const Key('justification-explanation'),
                      controller: _explanation,
                      enabled: !_sending,
                      minLines: 4,
                      maxLines: 8,
                      maxLength: justificationExplanationMax,
                      validator: validateJustificationExplanation,
                      decoration: InputDecoration(
                        hintText:
                            'اشرح أين كنت ولماذا، مثل اسم الجهة أو المهمة.',
                        filled: true,
                        fillColor: AppColors.surface,
                        errorText: _fieldErrors['explanation']?.first,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text('مرفق (اختياري)', style: AppTheme.title()),
                    const SizedBox(height: 4),
                    Text('صورة أو ملف PDF حتى 5 ميغابايت، مثل كتاب التكليف.',
                        style: AppTheme.body(color: AppColors.text3)),
                    const SizedBox(height: 10),
                    if (_attachment == null)
                      OutlinedButton.icon(
                        key: const Key('justification-attach'),
                        onPressed: _sending ? null : _pickAttachment,
                        icon: const Icon(Icons.attach_file),
                        label: const Text('إرفاق ملف'),
                      )
                    else
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.insert_drive_file_outlined,
                                size: 20, color: AppColors.primary),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(_attachment!.name,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTheme.body()),
                            ),
                            IconButton(
                              tooltip: 'إزالة',
                              onPressed: _sending
                                  ? null
                                  : () => setState(() => _attachment = null),
                              icon: const Icon(Icons.close, size: 18),
                            ),
                          ],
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
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(_error!,
                            style:
                                AppTheme.body(color: AppColors.rejectedText)),
                      ),
                    ],
                    const SizedBox(height: 24),
                    FilledButton(
                      key: const Key('justification-submit'),
                      onPressed: _sending ? null : _submit,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        minimumSize: const Size.fromHeight(48),
                      ),
                      child: _sending
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white),
                            )
                          : const Text('إرسال التبرير'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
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

/// The green page header the attendance sub-screens share.
class _Header extends StatelessWidget {
  const _Header({required this.title, required this.subtitle});
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.of(context).padding.top;
    return Container(
      padding: EdgeInsets.fromLTRB(16, topPadding + 10, 16, 14),
      decoration: const BoxDecoration(color: AppColors.primary),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => context.pop(),
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(4),
              ),
              child: const Icon(Icons.chevron_right,
                  color: Colors.white, size: 24),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(title,
                    style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: Colors.white)),
                const SizedBox(height: 2),
                Text(subtitle,
                    style: const TextStyle(
                        fontSize: 11, color: AppColors.textOnDark2)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
