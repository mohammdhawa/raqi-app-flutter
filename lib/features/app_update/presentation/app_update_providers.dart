import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/providers/app_info_provider.dart';
import '../data/app_update_repository.dart';
import '../domain/app_release.dart';

/// The installed build against the published release. Checked at launch,
/// again whenever the app returns to the foreground ([onAppResumed]), and on
/// demand from the About screen.
///
/// Never errors: any failure — offline, timeout, server error — resolves to
/// [AppUpToDate], so the update check can never lock the app.
final appUpdateStatusProvider = FutureProvider<AppUpdateStatus>((ref) async {
  final currentBuild = ref.watch(appBuildNumberProvider);
  try {
    final release = await ref.watch(appUpdateRepositoryProvider).fetch();
    return AppUpdateStatus.evaluate(
      currentBuild: currentBuild,
      release: release,
    );
  } catch (e) {
    debugPrint('[AppUpdate] version check failed: $e');
    return const AppUpToDate();
  }
});

/// Whether the user closed the "update available" banner. In memory only:
/// closing it means "not now", so it comes back the next time the app is
/// opened — a fresh launch, or a return from the background, where
/// [onAppResumed] clears it.
final updateBannerDismissedProvider = StateProvider<bool>((ref) => false);

/// Called when the app returns to the foreground: bring a closed banner back
/// and ask the server again, so a release published while the app sat in
/// the background is noticed without a full restart.
void onAppResumed(WidgetRef ref) {
  ref.read(updateBannerDismissedProvider.notifier).state = false;
  ref.invalidate(appUpdateStatusProvider);
}

/// Opens the download page in the phone's browser. Returns false when no
/// browser could take it, so the caller can show the link instead.
Future<bool> openDownloadPage(String url) async {
  final uri = Uri.tryParse(url);
  if (uri == null || !uri.hasScheme) return false;
  try {
    return await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    return false;
  }
}
