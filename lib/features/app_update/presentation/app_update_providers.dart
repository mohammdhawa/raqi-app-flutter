import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/providers/app_info_provider.dart';
import '../data/app_update_repository.dart';
import '../domain/app_release.dart';

/// The installed build against the published release. Checked once per launch
/// (and again on demand from the About screen via `ref.invalidate`).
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

/// The `latest_build` whose "update available" banner the user dismissed.
/// The banner comes back when a newer build is published.
class DismissedUpdateBuild extends AsyncNotifier<int?> {
  static const _key = 'app_update_dismissed_build';

  @override
  Future<int?> build() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getInt(_key);
    } catch (_) {
      return null;
    }
  }

  Future<void> dismiss(int build) async {
    state = AsyncData(build);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_key, build);
    } catch (_) {
      // Remembered for this session only.
    }
  }
}

final dismissedUpdateBuildProvider =
    AsyncNotifierProvider<DismissedUpdateBuild, int?>(DismissedUpdateBuild.new);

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
