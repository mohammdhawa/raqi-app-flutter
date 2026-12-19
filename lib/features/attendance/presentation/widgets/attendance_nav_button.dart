import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../shared/widgets/sunaa_nav_bar.dart';
import '../attendance_action.dart';
import '../attendance_nav_state.dart';
import '../providers/open_attempts_provider.dart';

/// Elapsed time as H:MM — the at-work face of the raised button.
String formatElapsed(Duration d) {
  final h = d.inHours;
  final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
  return '$h:$m';
}

/// The navbar's raised attendance control.
///
/// Before check-in and at work a tap runs the shared check-in/out flow
/// ([runAttendanceAction]) — the same location, selfie, window and offline
/// queue path as the attendance screen. In the other states, and on a long
/// press in any state, it opens the attendance screen with today's records.
class AttendanceNavButton extends ConsumerStatefulWidget {
  const AttendanceNavButton({super.key});

  @override
  ConsumerState<AttendanceNavButton> createState() =>
      _AttendanceNavButtonState();
}

class _AttendanceNavButtonState extends ConsumerState<AttendanceNavButton> {
  Timer? _ticker;

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  /// Keeps the elapsed minutes current while at work, and only then.
  void _syncTicker(bool atWork) {
    if (atWork && _ticker == null) {
      _ticker = Timer.periodic(
        const Duration(seconds: 15),
        (_) => mounted ? setState(() {}) : null,
      );
    } else if (!atWork && _ticker != null) {
      _ticker!.cancel();
      _ticker = null;
    }
  }

  void _openAttendance() => context.push('/attendance');

  Future<void> _onTap(AttendanceNavState state) async {
    switch (state.phase) {
      case AttendanceNavPhase.beforeCheckIn:
      case AttendanceNavPhase.atWork:
        await runAttendanceAction(context, ref);
      case AttendanceNavPhase.loading:
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('جارٍ تحميل حالة الحضور…')),
        );
      case AttendanceNavPhase.unavailable:
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تسجيل الحضور غير مفعّل لحسابك.')),
        );
      case AttendanceNavPhase.dayComplete:
      case AttendanceNavPhase.savedOffline:
      case AttendanceNavPhase.onLeave:
        _openAttendance();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(attendanceNavStateProvider);
    final capturing = ref.watch(attendanceCapturingProvider);
    // Kept warm for the capture flow: an attempt still open today is
    // resolved before the camera opens, not refused after it.
    ref.watch(openAttemptsProvider);
    _syncTicker(state.phase == AttendanceNavPhase.atWork);
    final now = DateTime.now();

    return AttendanceNavFace(
      state: state,
      now: now,
      busy: capturing,
      onTap: capturing ? null : () => _onTap(state),
      onLongPress: state.phase == AttendanceNavPhase.unavailable
          ? null
          : _openAttendance,
    );
  }
}

/// The button's visuals for a given [state] — stateless so tests and the
/// states sheet can render any face directly.
class AttendanceNavFace extends StatelessWidget {
  const AttendanceNavFace({
    required this.state,
    required this.now,
    this.busy = false,
    this.onTap,
    this.onLongPress,
    super.key,
  });

  final AttendanceNavState state;
  final DateTime now;
  final bool busy;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  static const double _ring = SunaaNavBar.raisedSize;
  static const double _action = 60;

  @override
  Widget build(BuildContext context) {
    final look = _Look.of(state.phase);
    final elapsed = state.elapsedAt(now);
    final progress = state.progressAt(now);

    final Widget face;
    if (busy) {
      face = SizedBox(
        width: 24,
        height: 24,
        child: CircularProgressIndicator(
          strokeWidth: 2.4,
          color: look.onAction,
        ),
      );
    } else if (state.phase == AttendanceNavPhase.atWork) {
      face = Text(
        formatElapsed(elapsed),
        key: const Key('nav-elapsed'),
        textDirection: TextDirection.ltr,
        textScaler: TextScaler.noScaling,
        style: AppTheme.latin(
          size: 16,
          weight: FontWeight.w600,
          color: look.onAction,
          height: 1,
        ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
      );
    } else {
      face = Icon(look.icon, size: 26, color: look.onAction);
    }

    return Semantics(
      button: true,
      label: _semanticLabel(elapsed),
      excludeSemantics: true,
      child: GestureDetector(
        key: const Key('attendance-nav-button'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        onLongPress: onLongPress,
        child: SizedBox(
          height: SunaaNavBar.barHeight + SunaaNavBar.raisedLift,
          width: _ring + 8,
          child: Stack(
            alignment: Alignment.topCenter,
            children: [
              SizedBox(
                width: _ring,
                height: _ring,
                child: CustomPaint(
                  painter: _RingPainter(
                    look: look,
                    progress: state.phase == AttendanceNavPhase.atWork
                        ? progress
                        : null,
                  ),
                  child: Center(
                    child: Container(
                      width: _action,
                      height: _action,
                      decoration: BoxDecoration(
                        color: look.action,
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: face,
                    ),
                  ),
                ),
              ),
              PositionedDirectional(
                start: 0,
                end: 0,
                bottom: 6,
                // Scales down rather than overflow at the largest text sizes:
                // the bar leaves 18 px under the ring.
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    state.label,
                    key: const Key('nav-attendance-label'),
                    maxLines: 1,
                    style: TextStyle(
                      fontFamily: AppTheme.arabicFamily,
                      fontSize: 11,
                      height: 1.3,
                      fontWeight: FontWeight.w700,
                      color: look.label,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _semanticLabel(Duration elapsed) => switch (state.phase) {
        AttendanceNavPhase.beforeCheckIn => 'تسجيل الحضور',
        AttendanceNavPhase.atWork =>
          'تسجيل الانصراف، مضى ${formatElapsed(elapsed)} منذ الحضور',
        AttendanceNavPhase.dayComplete => 'أكملت دوام اليوم، عرض السجل',
        AttendanceNavPhase.savedOffline =>
          'تسجيل محفوظ بانتظار المزامنة، عرض التفاصيل',
        AttendanceNavPhase.onLeave => 'إجازة معتمدة اليوم',
        AttendanceNavPhase.loading => 'جارٍ تحميل حالة الحضور',
        AttendanceNavPhase.unavailable => 'الحضور غير مفعّل',
      };
}

enum _Band { solid, progress, dashed }

/// Colours per state, from the approved States sheet.
class _Look {
  const _Look({
    required this.band,
    required this.ring,
    required this.action,
    required this.onAction,
    required this.label,
    required this.icon,
    this.ringAlt,
  });

  final _Band band;
  final Color ring;

  /// Progress arc (at work) or dash colour (saved offline).
  final Color? ringAlt;
  final Color action;
  final Color onAction;
  final Color label;
  final IconData icon;

  static _Look of(AttendanceNavPhase phase) {
    final dark = AppColors.isDark;
    Color pick(int light, int darkValue) => Color(dark ? darkValue : light);
    final label = dark ? AppColors.navActive : AppColors.text;
    return switch (phase) {
      AttendanceNavPhase.beforeCheckIn => _Look(
          band: _Band.solid,
          ring: dark ? const Color(0xFF6F9A78) : AppColors.navRingIdle,
          action: AppColors.primary,
          onAction: AppColors.onPrimary,
          label: label,
          icon: Icons.fingerprint_rounded,
        ),
      AttendanceNavPhase.loading => _Look(
          band: _Band.solid,
          ring: AppColors.navRingIdle,
          action: pick(0xFF5E7D70, 0xFF4F6B5C),
          onAction: Colors.white,
          label: label,
          icon: Icons.fingerprint_rounded,
        ),
      AttendanceNavPhase.atWork => _Look(
          band: _Band.progress,
          ring: AppColors.navRingTrack,
          ringAlt: pick(0xFFAC915C, 0xFFE2C48A),
          action: pick(0xFF205644, 0xFF31573D),
          onAction: Colors.white,
          label: label,
          icon: Icons.logout_rounded,
        ),
      AttendanceNavPhase.dayComplete => _Look(
          band: _Band.solid,
          ring: pick(0xFF377249, 0xFF8CC79A),
          action: pick(0xFF27643D, 0xFF2F5E3E),
          onAction: Colors.white,
          label: label,
          icon: Icons.check_rounded,
        ),
      AttendanceNavPhase.savedOffline => _Look(
          band: _Band.dashed,
          ring: pick(0xFFEBE4D2, 0xFF3A4741),
          ringAlt: pick(0xFF957333, 0xFFE2C48A),
          action: pick(0xFF836C3D, 0xFF6B5530),
          onAction: pick(0xFFFFFFFF, 0xFFF5E6C4),
          label: pick(0xFF765A2B, 0xFFE5CB92),
          icon: Icons.sync_rounded,
        ),
      AttendanceNavPhase.onLeave => _Look(
          band: _Band.solid,
          ring: pick(0xFFE4DECE, 0xFF6B604E),
          action: pick(0xFFE8DFCA, 0xFF4A4033),
          onAction: pick(0xFF69644F, 0xFFE5CB92),
          label: AppColors.text2,
          icon: Icons.event_available_outlined,
        ),
      AttendanceNavPhase.unavailable => _Look(
          band: _Band.solid,
          ring: AppColors.navRingTrack,
          action: pick(0xFFE9ECE6, 0xFF2B3531),
          onAction: AppColors.navInactive,
          label: AppColors.navInactive,
          icon: Icons.fingerprint_rounded,
        ),
    };
  }
}

/// The surround, the coloured band and the inner surround of the ring.
class _RingPainter extends CustomPainter {
  _RingPainter({required this.look, this.progress});

  final _Look look;

  /// 0–1 share of the shift, or null when no shift length is known (the band
  /// is then the plain track).
  final double? progress;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final outer = size.shortestSide / 2;
    // A 3 px page-coloured surround lifts the ring off the bar's edge.
    canvas.drawCircle(c, outer, Paint()..color = AppColors.bg);

    const band = 3.0;
    final r = outer - 3 - band / 2;
    final rect = Rect.fromCircle(center: c, radius: r);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = band;

    canvas.drawCircle(c, r, stroke..color = look.ring);
    switch (look.band) {
      case _Band.solid:
        break;
      case _Band.progress:
        final p = progress;
        if (p != null && p > 0) {
          canvas.drawArc(
            rect,
            -math.pi / 2,
            2 * math.pi * p,
            false,
            stroke..color = look.ringAlt!,
          );
        }
      case _Band.dashed:
        const dash = 10 * math.pi / 180;
        const step = 18 * math.pi / 180;
        for (var a = 0.0; a < 2 * math.pi - 0.001; a += step) {
          canvas.drawArc(
            rect,
            -math.pi / 2 + a,
            dash,
            false,
            stroke..color = look.ringAlt!,
          );
        }
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.look != look || old.progress != progress;
}
