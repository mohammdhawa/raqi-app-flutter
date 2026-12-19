import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/app_constants.dart';
import '../../../../shared/widgets/sunaa_page.dart';
import '../../../../shared/widgets/sunaa_ui.dart';

/// A single attachment the user picked from their device, kept in memory
/// until the document is submitted.
class PickedAttachment {
  const PickedAttachment({
    required this.file,
    required this.name,
    required this.size,
  });

  final File file;
  final String name;
  final int size;
}

/// Result of a pick operation — the merged list to adopt plus an optional
/// Arabic error message to surface (e.g. too many files / file too large).
class AttachmentsPickResult {
  const AttachmentsPickResult(this.attachments, this.error);
  final List<PickedAttachment> attachments;
  final String? error;
}

/// Opens the system file picker (multi-select) and merges the chosen files
/// into [current], enforcing the max count and per-file size limits.
/// Returns the merged list and an error string when something was rejected.
Future<AttachmentsPickResult> pickAttachments(
  List<PickedAttachment> current,
) async {
  final result = await FilePicker.platform.pickFiles(
    type: FileType.custom,
    allowedExtensions: AppConstants.attachmentAllowedExtensions,
    allowMultiple: true,
  );
  if (result == null || result.files.isEmpty) {
    return AttachmentsPickResult(current, null);
  }

  final merged = [...current];
  String? error;
  for (final picked in result.files) {
    if (picked.path == null) continue;
    if (merged.length >= AppConstants.maxAttachments) {
      error = 'يمكن إرفاق ${AppConstants.maxAttachments} ملفات كحد أقصى.';
      break;
    }
    if (picked.size > AppConstants.maxAttachmentBytes) {
      error =
          'الملف "${picked.name}" يتجاوز الحد الأقصى للمرفقات (50 ميجابايت).';
      continue;
    }
    merged.add(PickedAttachment(
      file: File(picked.path!),
      name: picked.name,
      size: picked.size,
    ));
  }
  return AttachmentsPickResult(merged, error);
}

/// Renders the optional-attachments area: an empty dashed prompt when nothing
/// is selected, otherwise the list of selected files plus an "add more"
/// button. Section header + helper text are supplied by the host screen so
/// the styling matches each form.
class AttachmentsField extends StatelessWidget {
  const AttachmentsField({
    super.key,
    required this.attachments,
    required this.onPick,
    required this.onRemove,
  });

  final List<PickedAttachment> attachments;
  final VoidCallback onPick;
  final void Function(int index) onRemove;

  @override
  Widget build(BuildContext context) {
    final canAdd = attachments.length < AppConstants.maxAttachments;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (attachments.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: SunaaCardList(
              children: [
                for (var i = 0; i < attachments.length; i++)
                  _AttachmentRow(
                    attachment: attachments[i],
                    onRemove: () => onRemove(i),
                  ),
              ],
            ),
          ),
        if (canAdd)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: SunaaPillButton(
              key: const ValueKey('attachments-add'),
              label: attachments.isEmpty ? 'مرفقات إضافية' : 'إضافة مرفق آخر',
              onPressed: onPick,
            ),
          ),
        Padding(
          padding: const EdgeInsets.only(top: 7),
          child: Text(
            'اختياري · حتى ${AppConstants.maxAttachments} ملفات، 50 ميجابايت للملف',
            style: TextStyle(fontSize: 11, color: AppColors.text3),
          ),
        ),
      ],
    );
  }
}

class _AttachmentRow extends StatelessWidget {
  const _AttachmentRow({required this.attachment, required this.onRemove});

  final PickedAttachment attachment;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final ext = attachment.name.contains('.')
        ? attachment.name.split('.').last.toUpperCase()
        : 'FILE';
    return SunaaRow(
      title: attachment.name,
      titleMaxLines: 1,
      subtitleWidget: Text(
        '$ext · ${_formatSize(attachment.size)}',
        textDirection: TextDirection.ltr,
        style: TextStyle(fontSize: 11, color: AppColors.text2),
      ),
      leading:
          const SunaaRowIcon(Icons.attach_file_rounded, tint: SunaaTint.sky),
      trailing: IconButton(
        tooltip: 'إزالة المرفق',
        onPressed: onRemove,
        visualDensity: VisualDensity.compact,
        icon: Icon(Icons.close_rounded, size: 18, color: AppColors.text3),
      ),
    );
  }

  String _formatSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }
}
