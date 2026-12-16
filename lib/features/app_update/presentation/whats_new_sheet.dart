import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/providers/app_info_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../domain/whats_new.dart';

/// Shows the "What's new" sheet once per build, the first time a home screen
/// opens after an update. Renders nothing itself.
///
/// The build is marked seen as soon as the sheet opens, not when it closes,
/// so a user who kills the app with the sheet up isn't shown it again.
class WhatsNewLauncher extends ConsumerStatefulWidget {
  const WhatsNewLauncher({super.key, this.notes = kWhatsNew});

  final Map<int, WhatsNew> notes;

  static const prefsKey = 'whats_new_seen_build';

  /// Both home screens host a launcher; only the first may open the sheet.
  static bool _checkedThisRun = false;

  @visibleForTesting
  static void resetForTest() => _checkedThisRun = false;

  @override
  ConsumerState<WhatsNewLauncher> createState() => _WhatsNewLauncherState();
}

class _WhatsNewLauncherState extends ConsumerState<WhatsNewLauncher> {
  @override
  void initState() {
    super.initState();
    if (WhatsNewLauncher._checkedThisRun) return;
    WhatsNewLauncher._checkedThisRun = true;
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeShow());
  }

  Future<void> _maybeShow() async {
    final build = ref.read(appBuildNumberProvider);
    if (build == null) return;

    final WhatsNew entry;
    try {
      final prefs = await SharedPreferences.getInstance();
      final seen = prefs.getInt(WhatsNewLauncher.prefsKey) ?? 0;
      final found = whatsNewFor(widget.notes, build: build, seen: seen);
      if (found == null) return;
      entry = found;
      await prefs.setInt(WhatsNewLauncher.prefsKey, build);
    } catch (_) {
      // Prefs unavailable: skip rather than risk showing it on every launch.
      return;
    }

    if (!mounted) return;
    await showWhatsNewSheet(context, entry);
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

/// The newest entry above [seen] and no later than [build], or null.
@visibleForTesting
WhatsNew? whatsNewFor(
  Map<int, WhatsNew> notes, {
  required int build,
  required int seen,
}) {
  final keys = notes.keys.where((k) => k > seen && k <= build).toList()..sort();
  return keys.isEmpty ? null : notes[keys.last];
}

Future<void> showWhatsNewSheet(BuildContext context, WhatsNew entry) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
    ),
    builder: (ctx) => Directionality(
      textDirection: TextDirection.rtl,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(ctx).size.height * 0.85,
        ),
        child: SafeArea(
          top: false,
          // The notes scroll; the button stays pinned below them, so a long
          // list (the 1.0.9 → 1.1.4 one) never hides the way to close it.
          child: Column(
            key: const Key('whats-new-sheet'),
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Center(
                        child: Container(
                          width: 36,
                          height: 4,
                          decoration: BoxDecoration(
                            color: AppColors.border,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      Center(
                          child:
                              Image.asset('assets/sunaa-mark.png', width: 56)),
                      const SizedBox(height: 12),
                      Text(
                        entry.title,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                          color: AppColors.text,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'ما الجديد في الإصدار ${entry.version}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            fontSize: 12, color: AppColors.text3),
                      ),
                      if (entry.intro != null) ...[
                        const SizedBox(height: 12),
                        Text(
                          entry.intro!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 14,
                            height: 1.7,
                            color: AppColors.text2,
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      for (final item in entry.items) _ItemRow(item: item),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: FilledButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('حسناً'),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _ItemRow extends StatelessWidget {
  const _ItemRow({required this.item});

  final WhatsNewItem item;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            margin: const EdgeInsets.only(top: 7),
            width: 8,
            height: 8,
            decoration: const BoxDecoration(
              color: AppColors.accent,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppColors.text,
                  ),
                ),
                Text(
                  item.body,
                  style: const TextStyle(
                    fontSize: 13,
                    height: 1.6,
                    color: AppColors.text2,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
