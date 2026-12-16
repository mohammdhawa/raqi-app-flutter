import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/attendance_geo.dart';

/// The last attendance policy the server gave this device, per user.
///
/// Read only when the server cannot be reached at the moment of a tap. An
/// employee whose policy was last seen as online-only is then told that a
/// connection is needed, instead of being queued offline — the server would
/// refuse a queued check-in anyway once enforcement is on.
class AttendanceContextCache {
  static String _key(int userId) => 'attendance.context.$userId';

  Future<AttendanceContext?> read(int userId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key(userId));
      if (raw == null) return null;
      final json = jsonDecode(raw);
      return json is Map<String, dynamic>
          ? AttendanceContext.fromJson(json)
          : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> write(int userId, AttendanceContext context) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key(userId), jsonEncode(context.toCacheJson()));
    } catch (_) {
      // A cache that cannot be written only costs the offline hint.
    }
  }
}

final attendanceContextCacheProvider =
    Provider<AttendanceContextCache>((ref) => AttendanceContextCache());
