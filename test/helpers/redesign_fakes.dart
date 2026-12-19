// Test data and fakes for the redesigned shell: the screenshot harness and
// the router test render the real tabs on top of these.

import 'package:doc_approval/core/providers/app_info_provider.dart';
import 'package:doc_approval/features/app_update/domain/app_release.dart';
import 'package:doc_approval/features/app_update/presentation/app_update_providers.dart';
import 'package:doc_approval/features/attendance/data/attendance_repository.dart';
import 'package:doc_approval/features/attendance/domain/attendance_geo.dart';
import 'package:doc_approval/features/attendance/domain/attendance_record.dart';
import 'package:doc_approval/features/attendance/domain/leave.dart';
import 'package:doc_approval/features/attendance/domain/today_attendance_item.dart';
import 'package:doc_approval/features/attendance/presentation/attendance_action.dart';
import 'package:doc_approval/features/attendance/presentation/attendance_nav_state.dart';
import 'package:doc_approval/features/attendance/presentation/providers/attendance_controller.dart';
import 'package:doc_approval/features/attendance/presentation/providers/leave_providers.dart';
import 'package:doc_approval/features/auth/domain/user.dart';
import 'package:doc_approval/features/documents/domain/document.dart';
import 'package:doc_approval/features/notifications/data/notifications_repository.dart';
import 'package:doc_approval/features/notifications/domain/notification_model.dart';
import 'package:doc_approval/features/requests/presentation/pending_decisions_provider.dart';
import 'package:doc_approval/features/team/data/team_repository.dart';
import 'package:doc_approval/features/team/domain/team_day.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

// ── Test data ───────────────────────────────────────────────────────────

const manager = User(
  id: 1,
  name: 'أحمد الخطيب',
  email: 'ahmad@example.test',
  role: 'manager',
  departmentName: 'إدارة المشاريع',
  managedUnitLabel: 'الإدارة',
  managedUnitName: 'إدارة المشاريع',
  attendanceCheck: true,
  permissions: {'attendance.report.view'},
);

const employee = User(
  id: 2,
  name: 'سارة يوسف',
  email: 'sara@example.test',
  role: 'employee',
  departmentName: 'إدارة المشاريع',
  sectionName: 'قسم التصميم',
  attendanceCheck: true,
  permissions: {},
);

const samplePolicy = AttendanceContext(
  mode: AttendanceContext.modeEnforced,
  onlineOnly: true,
  showsGeoResult: true,
  maxFixAgeSeconds: 60,
  workLocationName: 'المقر الرئيسي — دمشق',
  workLocationConfigured: true,
);

WorkflowStep _step(int userId, int order, String name, String role,
        [WorkflowStepStatus status = WorkflowStepStatus.pending]) =>
    WorkflowStep(
      id: userId * 10 + order,
      userId: userId,
      order: order,
      status: status,
      role: role,
      user: User(id: userId, name: name, email: ''),
    );

final fixtureNow = DateTime.now();

final sampleDocuments = [
  Document(
    id: 101,
    title: 'طلب صرف دفعة المورد — مشروع البرج',
    status: DocumentStatus.pending,
    workflowMode: WorkflowMode.sequential,
    createdAt: fixtureNow.subtract(const Duration(hours: 2)),
    creator: const User(id: 9, name: 'رامي حداد', email: ''),
    documentNumber: 'PRJ-2026-118',
    workflows: [_step(1, 1, 'أحمد الخطيب', 'manager')],
    logs: const [],
  ),
  Document(
    id: 102,
    title: 'محضر استلام مواد الموقع',
    status: DocumentStatus.pending,
    workflowMode: WorkflowMode.parallel,
    createdAt: fixtureNow.subtract(const Duration(days: 1, hours: 3)),
    creator: const User(id: 10, name: 'لينا عيسى', email: ''),
    workflows: [
      _step(1, 1, 'أحمد الخطيب', 'manager'),
      _step(11, 2, 'مدير المالية', 'manager'),
    ],
    logs: const [],
  ),
];

final sampleLeaves = [
  LeaveRequest(
    id: 201,
    startDate: fixtureNow.add(const Duration(days: 3)),
    endDate: fixtureNow.add(const Duration(days: 5)),
    status: LeaveStatus.pending,
    leaveType: 'إجازة سنوية',
    requesterName: 'خالد منصور',
    canReview: true,
    days: 3,
  ),
  LeaveRequest(
    id: 202,
    startDate: fixtureNow.add(const Duration(days: 1)),
    endDate: fixtureNow.add(const Duration(days: 1)),
    status: LeaveStatus.pending,
    isExcuse: true,
    requesterName: 'نور الحسن',
    canReview: true,
    days: 1,
  ),
];

Map<String, Object?> _row(int id, String name, String status, {String? out}) {
  final d = fixtureNow;
  String at(int h, int m) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')} '
      '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:00';
  return {
    'record_id': id,
    'user_id': id,
    'name': name,
    'department': 'إدارة المشاريع',
    'section': id.isEven ? 'قسم التصميم' : 'قسم التنفيذ',
    'status': status,
    'check_in_time': at(7, 50 + id % 9),
    'check_out_time': out == null ? null : at(16, 5),
    'work_hours': out == null ? null : 8.2,
  };
}

TeamDay teamDayFixture() => TeamDay(
      date: DateTime(fixtureNow.year, fixtureNow.month, fixtureNow.day),
      workingDay: true,
      present: [
        TeamAttendanceRow.fromJson(_row(11, 'سارة يوسف', 'checked_in')),
        TeamAttendanceRow.fromJson(_row(12, 'رامي حداد', 'checked_in')),
        TeamAttendanceRow.fromJson(_row(13, 'لينا عيسى', 'checked_in')),
        TeamAttendanceRow.fromJson(
            _row(14, 'عمر الشامي', 'checked_out', out: 'x')),
        TeamAttendanceRow.fromJson(_row(15, 'هبة درويش', 'checked_in')),
      ],
      absent: const [
        TeamMember(id: 21, name: 'خالد منصور', department: 'إدارة المشاريع'),
      ],
      absentTotal: 1,
      onLeave: [
        TeamLeaveRow.fromJson({
          'leave_request_id': 31,
          'user_id': 31,
          'name': 'نور الحسن',
          'department': 'إدارة المشاريع',
          'section': 'قسم التصميم',
          'status': 'on_leave',
          'leave_type_name': 'إجازة سنوية',
          'is_excuse': false,
          'start_date': '2026-12-17',
          'end_date': '2026-12-21',
          'approved_by': 'أحمد الخطيب',
        }),
      ],
      excused: const [],
      missingCheckout: const [],
    );

class FakeNotifications extends Fake implements NotificationsRepository {
  @override
  Future<NotificationsPage> list({int page = 1}) async => NotificationsPage(
        notifications: [
          AppNotification(
            id: 1,
            title: 'تمت الموافقة على طلب الإجازة',
            body: 'وافق مدير الإدارة على إجازتك السنوية.',
            type: NotificationType.leave,
            createdAt: fixtureNow.subtract(const Duration(minutes: 40)),
          ),
        ],
        currentPage: 1,
        lastPage: 1,
        total: 1,
      );
}

class FakeAttendance extends Fake implements AttendanceRepository {
  @override
  Future<AttendanceRecordsPage> myRecords({
    DateTime? date,
    DateTime? from,
    DateTime? to,
    bool? rejected,
    int page = 1,
  }) async {
    final records = <AttendanceRecord>[];
    for (var day = 0; day < 4; day++) {
      final d = DateTime(fixtureNow.year, fixtureNow.month, fixtureNow.day)
          .subtract(Duration(days: day));
      records.add(AttendanceRecord(
        id: day * 2 + 2,
        userId: 2,
        type: AttendanceType.checkOut,
        latitude: 0,
        longitude: 0,
        recordedAt: d.add(const Duration(hours: 16, minutes: 4)),
        createdAt: d,
        workHours: 8.1,
      ));
      records.add(AttendanceRecord(
        id: day * 2 + 1,
        userId: 2,
        type: AttendanceType.checkIn,
        latitude: 0,
        longitude: 0,
        recordedAt: d.add(Duration(hours: 7, minutes: 52 + day)),
        createdAt: d,
      ));
    }
    return AttendanceRecordsPage(
      records: day0(records),
      currentPage: 1,
      lastPage: 1,
      total: records.length,
    );
  }

  // Today has only the check-in so far.
  List<AttendanceRecord> day0(List<AttendanceRecord> all) =>
      all.where((r) => !(r.id == 2)).toList();
}

/// Overrides that let the redesigned tabs build without a server: the
/// signed-in [user] is supplied separately (currentUserProvider or a fake
/// auth controller).
List<Override> redesignOverrides({
  required User user,
  AttendanceNavState nav =
      const AttendanceNavState(AttendanceNavPhase.beforeCheckIn),
  List<TodayAttendanceItem> today = const [],
  String? blockReason,
}) =>
    [
      appBuildNumberProvider.overrideWithValue(null),
      appVersionProvider.overrideWithValue('1.2.0'),
      appUpdateStatusProvider.overrideWith((ref) async => const AppUpToDate()),
      notificationsRepositoryProvider.overrideWithValue(FakeNotifications()),
      attendanceRepositoryProvider.overrideWithValue(FakeAttendance()),
      pendingDecisionsProvider.overrideWith(
        (ref) async => user.isManager
            ? PendingDecisions(documents: sampleDocuments, leaves: sampleLeaves)
            : const PendingDecisions(),
      ),
      attendanceNavStateProvider.overrideWith((ref) => nav),
      attendanceCapturingProvider.overrideWith((ref) => false),
      attendancePolicyProvider.overrideWith((ref) => samplePolicy),
      attendanceBlockReasonProvider.overrideWith((ref) => blockReason),
      todayAttendanceProvider.overrideWith((ref) => today),
      approvedLeaveTodayProvider.overrideWith((ref) async => null),
      teamDayProvider.overrideWith((ref, date) async => teamDayFixture()),
    ];

/// Loads the bundled Cairo, Inter and Poppins faces and the Material icons,
/// so text is measured as on a device rather than in the test font.
Future<void> loadAppFonts() async {
  Future<void> family(String name, List<String> files) async {
    final loader = FontLoader(name);
    for (final f in files) {
      loader.addFont(rootBundle.load(f));
    }
    await loader.load();
  }

  await family('Cairo', [
    'assets/fonts/Cairo/Cairo-Regular.otf',
    'assets/fonts/Cairo/Cairo-SemiBold.ttf',
    'assets/fonts/Cairo/Cairo-Bold.ttf',
  ]);
  await family('Inter', ['assets/fonts/Inter/Inter-Variable.ttf']);
  await family('Poppins', [
    'assets/fonts/Poppins/Poppins-Regular.ttf',
    'assets/fonts/Poppins/Poppins-SemiBold.ttf',
  ]);
  await family('MaterialIcons', ['fonts/MaterialIcons-Regular.otf']);
}
