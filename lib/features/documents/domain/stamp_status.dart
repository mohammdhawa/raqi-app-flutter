/// Whether the current user may decide on a document, as far as the official
/// stamp is concerned. From `stamp_status` on `GET /documents/{id}`.
///
/// Only the designated manager of an organizational unit (the General
/// Manager, a department, a section or an office) may approve or reject, and
/// only with that unit's own stamp. A unit never borrows a parent's stamp.
/// The backend enforces the rule; this only explains it before the user taps.
enum StampState {
  ok,
  notUnitManager,
  unitStampMissing,
}

class StampStatus {
  const StampStatus({
    this.state = StampState.ok,
    this.unitLabel,
    this.unitName,
  });

  static const ok = StampStatus();

  final StampState state;

  /// «الإدارة» / «القسم» / «المكتب» / «الإدارة العامة».
  final String? unitLabel;
  final String? unitName;

  bool get blocksDecision => state != StampState.ok;

  /// Reads the details envelope. Servers without `stamp_status` only send
  /// the older `stamp_missing` boolean.
  factory StampStatus.fromEnvelope(Map<String, dynamic> json) {
    final raw = json['stamp_status'];
    if (raw is Map<String, dynamic>) {
      final unit = raw['unit'];
      return StampStatus(
        state: switch (raw['state']) {
          'not_unit_manager' => StampState.notUnitManager,
          'unit_stamp_missing' => StampState.unitStampMissing,
          _ => StampState.ok,
        },
        unitLabel: unit is Map ? unit['label'] as String? : null,
        unitName: unit is Map ? unit['name'] as String? : null,
      );
    }
    return json['stamp_missing'] == true
        ? const StampStatus(state: StampState.unitStampMissing)
        : ok;
  }

  String get message => switch (state) {
        StampState.ok => '',
        StampState.notUnitManager =>
          'لا يمكنك الاعتماد أو الرفض لأنك لست المدير المعتمد لأي وحدة تنظيمية، '
              'ولا يُستخدم ختم وحدة أخرى بدلاً من ختم وحدتك.',
        StampState.unitStampMissing => unitName != null
            ? 'لم يتم إعداد ختم رسمي لـ${unitLabel ?? 'الوحدة'} «$unitName» التي تديرها، '
                'لذلك لا يمكنك الاعتماد أو الرفض حتى تضيف إدارة النظام ختمها.'
            : 'لم يتم إعداد ختم رسمي لوحدتك التنظيمية، لذلك لا يمكنك الاعتماد '
                'أو الرفض حتى تضيف إدارة النظام ختمها.',
      };
}
