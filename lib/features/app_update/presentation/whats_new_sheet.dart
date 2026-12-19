import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/providers/app_info_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/sunaa_page.dart';
import '../../../shared/widgets/sunaa_ui.dart';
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
  return showSunaaSheet<void>(
    context,
    builder: (ctx) => ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(ctx).size.height * 0.88,
      ),
      child: SunaaSheet(
        key: const Key('whats-new-sheet'),
        title: entry.title,
        subtitle: 'ما الجديد في الإصدار ${entry.version}',
        actions: [
          SunaaButton(
            key: const Key('whats-new-continue'),
            label: 'متابعة',
            icon: Icons.arrow_back_rounded,
            onPressed: () => Navigator.of(ctx).pop(),
          ),
        ],
        children: [
          if (entry.intro != null) ...[
            Text(
              entry.intro!,
              style: TextStyle(
                fontSize: 13,
                height: 1.7,
                color: AppColors.text2,
              ),
            ),
            const SizedBox(height: 12),
          ],
          SunaaCardList(
            children: [
              for (final (i, item) in entry.items.indexed)
                _ItemRow(item: item, index: i),
            ],
          ),
        ],
      ),
    ),
  );
}

class _ItemRow extends StatelessWidget {
  const _ItemRow({required this.item, required this.index});

  final WhatsNewItem item;
  final int index;

  static const _tints = [
    SunaaTint.sage,
    SunaaTint.sky,
    SunaaTint.lav,
    SunaaTint.wheat,
    SunaaTint.rose,
  ];

  @override
  Widget build(BuildContext context) {
    return SunaaRow(
      title: item.title,
      subtitle: item.body,
      titleMaxLines: 2,
      leading: SunaaRowIcon(
        Icons.auto_awesome_outlined,
        tint: _tints[index % _tints.length],
      ),
    );
  }
}
