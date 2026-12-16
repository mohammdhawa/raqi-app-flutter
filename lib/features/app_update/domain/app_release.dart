/// The published release, as `GET /app-version` describes it.
///
/// Builds are compared by [latestBuild] / [minBuild] — the integer after the
/// `+` in pubspec.yaml (Android versionCode) — never by the display string.
class AppRelease {
  const AppRelease({
    required this.latestVersion,
    required this.latestBuild,
    required this.minBuild,
    required this.downloadPageUrl,
    this.notes = const [],
    this.releasedAt,
    this.apkAvailable = true,
  });

  final String latestVersion;
  final int latestBuild;
  final int minBuild;
  final String downloadPageUrl;
  final List<String> notes;
  final String? releasedAt;
  final bool apkAvailable;

  factory AppRelease.fromJson(Map<String, dynamic> json) {
    int asInt(Object? v) =>
        v is int ? v : int.tryParse(v?.toString() ?? '') ?? 0;

    return AppRelease(
      latestVersion: json['latest_version']?.toString() ?? '',
      latestBuild: asInt(json['latest_build']),
      minBuild: asInt(json['min_build']),
      downloadPageUrl: json['download_page_url']?.toString() ?? '',
      notes: (json['notes'] as List?)?.map((e) => e.toString()).toList() ??
          const [],
      releasedAt: json['released_at']?.toString(),
      apkAvailable: json['apk_available'] != false,
    );
  }
}

/// Where the installed build stands against the published release.
sealed class AppUpdateStatus {
  const AppUpdateStatus();

  /// Compares [currentBuild] with [release].
  ///
  /// Fails open: an unknown build, a malformed manifest, or no download page
  /// to send the user to never blocks the app. Attendance has to keep working
  /// offline, and a broken update check must not lock everyone out.
  factory AppUpdateStatus.evaluate({
    required int? currentBuild,
    required AppRelease? release,
  }) {
    if (currentBuild == null || currentBuild <= 0 || release == null) {
      return const AppUpToDate();
    }
    if (release.downloadPageUrl.isEmpty || !release.apkAvailable) {
      return const AppUpToDate();
    }
    if (currentBuild < release.minBuild) return AppUpdateRequired(release);
    if (currentBuild < release.latestBuild) return AppUpdateAvailable(release);
    return const AppUpToDate();
  }
}

/// Current, or the check could not tell (offline, server error).
class AppUpToDate extends AppUpdateStatus {
  const AppUpToDate();
}

/// A newer build exists; the user may keep using this one.
class AppUpdateAvailable extends AppUpdateStatus {
  const AppUpdateAvailable(this.release);
  final AppRelease release;
}

/// This build is below the server's minimum; the app is blocked until updated.
class AppUpdateRequired extends AppUpdateStatus {
  const AppUpdateRequired(this.release);
  final AppRelease release;
}
