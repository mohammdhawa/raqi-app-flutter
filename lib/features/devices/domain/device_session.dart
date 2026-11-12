/// One signed-in session (a Sanctum token) on the user's account, as
/// `GET /devices` returns it.
class DeviceSession {
  const DeviceSession({
    required this.id,
    required this.isCurrent,
    this.platform,
    this.deviceName,
    this.createdAt,
    this.lastUsedAt,
    this.expiresAt,
  });

  final int id;
  final bool isCurrent;
  final String? platform;
  final String? deviceName;
  final DateTime? createdAt;
  final DateTime? lastUsedAt;
  final DateTime? expiresAt;

  factory DeviceSession.fromJson(Map<String, dynamic> json) {
    DateTime? date(Object? v) =>
        v == null ? null : DateTime.tryParse(v.toString())?.toLocal();

    return DeviceSession(
      id: json['id'] is int ? json['id'] as int : int.parse('${json['id']}'),
      isCurrent: json['is_current'] == true,
      platform: json['platform']?.toString(),
      deviceName: json['device_name']?.toString(),
      createdAt: date(json['created_at']),
      lastUsedAt: date(json['last_used_at']),
      expiresAt: date(json['expires_at']),
    );
  }

  /// Sessions from before the backend stored `platform` read back as the
  /// column default ("api"); their name ("Web", from the login fallback)
  /// still tells a dashboard session apart.
  bool get isWeb =>
      platform == 'web' || deviceName?.trim().toLowerCase() == 'web';

  /// What to call this session on screen. Builds before 1.1.0 sent the
  /// generic "Flutter android", and a login without a device name is called
  /// "Mobile"/"Web" — none of which says which phone it is.
  String get displayName {
    final name = deviceName?.trim() ?? '';
    final lower = name.toLowerCase();
    final generic = name.isEmpty ||
        lower.startsWith('flutter ') ||
        lower == 'mobile' ||
        lower == 'web';
    if (isWeb) return generic ? 'لوحة التحكم (متصفح)' : name;
    if (generic) return lower.contains('ios') ? 'آيفون' : 'هاتف أندرويد';
    return name;
  }

  /// Most recent sign of life, for sorting and display.
  DateTime? get lastActive => lastUsedAt ?? createdAt;
}
