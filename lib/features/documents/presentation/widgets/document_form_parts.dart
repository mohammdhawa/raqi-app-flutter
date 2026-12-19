import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/reorderable_approver_list.dart';
import '../../../../shared/widgets/sunaa_page.dart';
import '../../../../shared/widgets/sunaa_ui.dart';
import '../../../auth/domain/user.dart';
import '../../domain/document.dart';

/// «تسلسلي / متوازي» — the approval mode of a new document.
class ApprovalModeSegmented extends StatelessWidget {
  const ApprovalModeSegmented({
    required this.mode,
    required this.onChanged,
    super.key,
  });

  final WorkflowMode mode;
  final ValueChanged<WorkflowMode> onChanged;

  @override
  Widget build(BuildContext context) {
    return SunaaSegmented<WorkflowMode>(
      segments: const [
        SunaaSegment(
          value: WorkflowMode.sequential,
          label: 'تسلسلي',
          key: ValueKey('mode-sequential'),
        ),
        SunaaSegment(
          value: WorkflowMode.parallel,
          label: 'متوازي',
          key: ValueKey('mode-parallel'),
        ),
      ],
      selected: mode,
      onChanged: onChanged,
    );
  }
}

/// One line under the approval-mode control saying what the mode does.
class ApprovalModeHint extends StatelessWidget {
  const ApprovalModeHint(this.mode, {super.key});

  final WorkflowMode mode;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 7),
      child: Text(
        mode == WorkflowMode.sequential
            ? 'يُرسل المستند للمعتمدين واحداً تلو الآخر بالترتيب.'
            : 'يُرسل المستند لجميع المعتمدين في الوقت نفسه.',
        style: TextStyle(fontSize: 11, color: AppColors.text2),
      ),
    );
  }
}

/// «المعتمدون» — the chosen approvers as one grouped card, numbered and
/// draggable when the workflow is sequential.
class DocumentApproversCard extends StatelessWidget {
  const DocumentApproversCard({
    required this.approvers,
    required this.isSequential,
    required this.onAdd,
    required this.onReorder,
    required this.onRemove,
    this.error,
    super.key,
  });

  final List<User> approvers;
  final bool isSequential;
  final VoidCallback onAdd;
  final void Function(int oldIndex, int newIndex) onReorder;
  final void Function(int index) onRemove;
  final String? error;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SunaaSubhead(
          'المعتمدون',
          meta: approvers.isEmpty ? null : 'تعديل القائمة',
          onMeta: approvers.isEmpty ? null : onAdd,
          metaKey: const ValueKey('approvers-edit'),
          top: 20,
        ),
        if (approvers.isEmpty)
          SunaaUploadBox(
            key: const ValueKey('approvers-pick'),
            label: 'اختيار المعتمدين',
            icon: Icons.person_add_alt_1_outlined,
            onTap: onAdd,
            error: error != null,
          )
        else
          Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: error != null ? AppColors.rejected : AppColors.border,
              ),
            ),
            child: ReorderableApproverList(
              itemCount: approvers.length,
              itemKey: (index) => ValueKey(approvers[index].id),
              onReorder: onReorder,
              proxyDecorator: (child, index, animation) => Material(
                color: AppColors.surface,
                elevation: 4,
                borderRadius: BorderRadius.circular(12),
                child: child,
              ),
              itemBuilder: (context, index, reorder) => _ApproverRow(
                user: approvers[index],
                index: index,
                isSequential: isSequential,
                showDivider: index < approvers.length - 1,
                reorder: reorder,
                onRemove: () => onRemove(index),
              ),
            ),
          ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              error!,
              style: TextStyle(
                fontSize: 12,
                color: AppColors.rejected,
                fontWeight: FontWeight.w600,
                height: 1.5,
              ),
            ),
          ),
      ],
    );
  }
}

class _ApproverRow extends StatelessWidget {
  const _ApproverRow({
    required this.user,
    required this.index,
    required this.isSequential,
    required this.showDivider,
    required this.reorder,
    required this.onRemove,
  });

  final User user;
  final int index;
  final bool isSequential;
  final bool showDivider;
  final ApproverReorder reorder;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final placement = [
      if ((user.sectionName ?? '').isNotEmpty) user.sectionName!,
      if ((user.departmentName ?? '').isNotEmpty) user.departmentName!,
    ].join(' · ');
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: showDivider
            ? Border(bottom: BorderSide(color: AppColors.border))
            : null,
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 4, 10),
        child: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.sage,
                shape: BoxShape.circle,
              ),
              child: isSequential
                  ? Text(
                      '${index + 1}',
                      textScaler: TextScaler.noScaling,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    )
                  : Text(
                      initialsOf(user.name),
                      textScaler: TextScaler.noScaling,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    user.name,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.text,
                    ),
                  ),
                  if (placement.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        placement,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          color: AppColors.text2,
                        ),
                      ),
                    ),
                  if (user.isChief)
                    Padding(
                      padding: const EdgeInsets.only(top: 5),
                      child: SunaaPill(
                        label: 'المسؤول الأعلى',
                        foreground: AppColors.pendingText,
                        background: AppColors.accentSoft,
                      ),
                    ),
                ],
              ),
            ),
            if (isSequential)
              reorder.handle(
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: Icon(
                    Icons.drag_indicator_rounded,
                    size: 20,
                    color: AppColors.text3,
                  ),
                ),
              ),
            IconButton(
              tooltip: 'إزالة',
              onPressed: onRemove,
              visualDensity: VisualDensity.compact,
              icon: Icon(
                Icons.close_rounded,
                size: 18,
                color: AppColors.text3,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The main file of an upload document, as a dashed box: empty it prompts,
/// filled it names the file and its size.
class DocumentMainFileBox extends StatelessWidget {
  const DocumentMainFileBox({
    required this.fileName,
    required this.fileSize,
    required this.onPick,
    this.onClear,
    this.error = false,
    super.key,
  });

  final String? fileName;
  final int? fileSize;
  final VoidCallback onPick;
  final VoidCallback? onClear;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final name = fileName;
    return SunaaUploadBox(
      key: const ValueKey('document-main-file'),
      label: name == null
          ? 'اضغط لاختيار الملف'
          : '$name · ${formatFileSize(fileSize ?? 0)}',
      icon: name == null
          ? Icons.upload_file_outlined
          : Icons.description_outlined,
      onTap: onPick,
      error: error,
      trailing: name == null || onClear == null
          ? null
          : InkResponse(
              onTap: onClear,
              radius: 18,
              child: Padding(
                padding: const EdgeInsets.all(2),
                child:
                    Icon(Icons.close_rounded, size: 18, color: AppColors.text3),
              ),
            ),
    );
  }
}

/// «1.2 ميغابايت», «340 كيلوبايت».
String formatFileSize(int bytes) {
  if (bytes < 1024) return '$bytes بايت';
  if (bytes < 1024 * 1024) {
    return '${(bytes / 1024).toStringAsFixed(0)} كيلوبايت';
  }
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} ميغابايت';
}

/// A fine-print line under a form control.
class DocumentFormHint extends StatelessWidget {
  const DocumentFormHint(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 7),
      child: Text(
        text,
        style:
            TextStyle(fontSize: 11, color: AppColors.text3, height: 1.5),
      ),
    );
  }
}

/// The red banner for a submit failure.
class DocumentFormError extends StatelessWidget {
  const DocumentFormError(this.message, {super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.rejectedBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.rejected.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.error_outline, size: 20, color: AppColors.rejected),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontSize: 12,
                color: AppColors.rejected,
                fontWeight: FontWeight.w600,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
