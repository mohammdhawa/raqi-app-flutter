import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/presentation/providers/auth_controller.dart';
import 'sunaa_ui.dart';

/// The brand row at the top of a main tab: the SUNAA lockup on the start
/// side, the signed-in user's initials on the end side. The initials open
/// «أنا» unless [onMe] is set (the «أنا» tab itself passes `false`).
class SunaaTabBrandBar extends ConsumerWidget {
  const SunaaTabBrandBar(
      {this.leading = const [], this.linkToMe = true, super.key});

  /// Extra actions placed before the avatar, e.g. the notification bell.
  final List<Widget> leading;
  final bool linkToMe;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = ref.watch(currentUserProvider)?.name ?? '';
    final avatar = SunaaAvatar(name: name);
    return SunaaBrandBar(
      actions: [
        ...leading,
        if (linkToMe)
          InkWell(
            key: const Key('tab-brand-avatar'),
            customBorder: const CircleBorder(),
            onTap: () => context.go('/me'),
            child: avatar,
          )
        else
          avatar,
      ],
    );
  }
}
