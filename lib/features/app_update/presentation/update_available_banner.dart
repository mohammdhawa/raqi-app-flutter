import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../domain/app_release.dart';
import 'app_update_providers.dart';
import 'update_required_screen.dart' show openDownloadPageOrShowLink;

/// "A new version is available" strip for the home screens. Hidden when the
/// app is current, the check failed, or the user dismissed this build.
class UpdateAvailableBanner extends ConsumerWidget {
  const UpdateAvailableBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(appUpdateStatusProvider).valueOrNull;
    if (status is! AppUpdateAvailable) return const SizedBox.shrink();

    final release = status.release;
    final dismissed = ref.watch(dismissedUpdateBuildProvider);
    // Wait for the stored dismissal before showing, so a dismissed banner
    // doesn't flash on every launch.
    if (dismissed.isLoading) return const SizedBox.shrink();
    if (dismissed.valueOrNull == release.latestBuild) {
      return const SizedBox.shrink();
    }

    return Semantics(
      container: true,
      liveRegion: true,
      child: Container(
        key: const Key('update-available-banner'),
        width: double.infinity,
        color: AppColors.accentSoft,
        padding: const EdgeInsetsDirectional.fromSTEB(16, 6, 4, 6),
        child: Row(
          children: [
            const Icon(
              Icons.system_update_alt_rounded,
              size: 20,
              color: AppColors.accent,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'إصدار جديد متاح (${release.latestVersion})',
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  color: AppColors.text,
                ),
              ),
            ),
            TextButton(
              onPressed: () =>
                  openDownloadPageOrShowLink(context, release.downloadPageUrl),
              child: const Text('تحديث'),
            ),
            IconButton(
              tooltip: 'لاحقاً',
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.close, size: 18, color: AppColors.text3),
              onPressed: () => ref
                  .read(dismissedUpdateBuildProvider.notifier)
                  .dismiss(release.latestBuild),
            ),
          ],
        ),
      ),
    );
  }
}
