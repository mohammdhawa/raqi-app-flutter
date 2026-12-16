import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../domain/user.dart';
import '../providers/auth_controller.dart';

/// The signed-in user's direct manager, as `/me` reports it: the manager of
/// their office, else their section, else their department. Shows nothing
/// when there is none (the General Manager, or an older server).
///
/// [compact] is a single line, for a hint under a form field.
class DirectManagerCard extends ConsumerWidget {
  const DirectManagerCard({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final manager =
        ref.watch(currentUserProvider.select((u) => u?.directManager));
    if (manager == null) return const SizedBox.shrink();
    return compact ? _Line(manager: manager) : _Card(manager: manager);
  }
}

String _via(DirectManager manager) {
  final unit = manager.unitName;
  return unit == null ||
          unit.isEmpty ||
          manager.unitType == 'general_management'
      ? manager.title
      : '${manager.title} · $unit';
}

class _Card extends StatelessWidget {
  const _Card({required this.manager});

  final DirectManager manager;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppColors.r2xl),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: AppColors.accentTint,
              borderRadius: BorderRadius.circular(AppColors.rMd),
            ),
            child: const Icon(
              Icons.supervisor_account_outlined,
              size: 20,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'المدير المباشر',
                  style: AppTheme.captionS(color: AppColors.text3),
                ),
                const SizedBox(height: 2),
                Text(manager.name, style: AppTheme.title()),
                const SizedBox(height: 2),
                Text(
                  _via(manager),
                  style: AppTheme.captionS(color: AppColors.text2),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.manager});

  final DirectManager manager;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.supervisor_account_outlined,
            size: 16,
            color: AppColors.text2,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              'مديرك المباشر: ${manager.name} (${_via(manager)})',
              style: AppTheme.captionS(color: AppColors.text2),
            ),
          ),
        ],
      ),
    );
  }
}
