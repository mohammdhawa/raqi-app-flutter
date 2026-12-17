import 'package:doc_approval/features/auth/domain/user.dart';
import 'package:doc_approval/features/auth/presentation/providers/auth_controller.dart';
import 'package:doc_approval/features/auth/presentation/widgets/direct_manager_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _me({Object? directManager}) => {
      'id': 7,
      'name': 'موظف',
      'role': 'employee',
      if (directManager != null) 'direct_manager': directManager,
    };

Future<void> _pump(WidgetTester tester, User user, {bool compact = false}) {
  return tester.pumpWidget(
    ProviderScope(
      overrides: [currentUserProvider.overrideWith((ref) => user)],
      child: MaterialApp(
        home: Scaffold(
          body: Directionality(
            textDirection: TextDirection.rtl,
            child: DirectManagerCard(compact: compact),
          ),
        ),
      ),
    ),
  );
}

void main() {
  group('User.fixedLeaveApprovers', () {
    Map<String, dynamic> approver(int id, String type) => {
          'id': id,
          'name': 'مدير $id',
          'can_approve_leave': true,
          'unit': {'type': type, 'name': 'وحدة $id'},
        };

    test('reads the chain in order and keeps it through the cache', () {
      final user = User.fromJson({
        ..._me(directManager: approver(4, 'section')),
        'leave_approvers': [
          approver(4, 'section'),
          approver(9, 'department'),
        ],
      });

      expect(user.fixedLeaveApprovers.map((a) => a.id), [4, 9]);
      expect(user.fixedLeaveApprovers.last.title, 'مدير الإدارة');

      final restored = User.fromJson(user.toJson());
      expect(restored.fixedLeaveApprovers.map((a) => a.id), [4, 9]);
      expect(
        restored.copyWith(sessionStale: true).fixedLeaveApprovers.length,
        2,
      );
    });

    test('an empty chain means the user picks it', () {
      final user = User.fromJson({
        ..._me(directManager: approver(4, 'section')),
        'leave_approvers': const [],
      });
      expect(user.fixedLeaveApprovers, isEmpty);
    });

    test('an older server fixes the chain to the direct manager alone', () {
      expect(
        User.fromJson(_me(directManager: approver(4, 'section')))
            .fixedLeaveApprovers
            .map((a) => a.id),
        [4],
      );
      expect(
        User.fromJson(_me(directManager: {'id': 4, 'name': 'x'}))
            .fixedLeaveApprovers,
        isEmpty,
      );
      expect(User.fromJson(_me()).fixedLeaveApprovers, isEmpty);
    });
  });

  group('User.directManager', () {
    test('reads the manager and the unit they manage', () {
      final user = User.fromJson(_me(directManager: {
        'id': 3,
        'name': 'مدير المكتب',
        'email': 'o@example.test',
        'unit': {
          'type': 'office',
          'id': 9,
          'name': 'مكتب السكرتارية',
          'label': 'المكتب'
        },
      }));

      expect(user.directManager?.id, 3);
      expect(user.directManager?.name, 'مدير المكتب');
      expect(user.directManager?.unitType, 'office');
      expect(user.directManager?.unitName, 'مكتب السكرتارية');
      expect(user.directManager?.title, 'مدير المكتب');
    });

    test('is null when the server sends none or an older server omits it', () {
      expect(User.fromJson(_me()).directManager, isNull);
      expect(
        User.fromJson({..._me(), 'direct_manager': null}).directManager,
        isNull,
      );
    });

    test('survives the cached session round trip', () {
      final user = User.fromJson(_me(directManager: {
        'id': 4,
        'name': 'مدير القسم',
        'can_approve_leave': true,
        'unit': {'type': 'section', 'name': 'قسم النقدية'},
      }));

      final restored = User.fromJson(user.toJson());

      expect(restored.directManager?.id, 4);
      expect(restored.directManager?.unitType, 'section');
      expect(restored.directManager?.unitName, 'قسم النقدية');
      expect(restored.directManager?.canApproveLeave, isTrue);
      expect(restored.copyWith(sessionStale: true).directManager?.id, 4);
    });

    test('names the post for each kind of unit', () {
      String titleOf(String type) =>
          DirectManager(id: 1, name: 'x', unitType: type).title;

      expect(titleOf('office'), 'مدير المكتب');
      expect(titleOf('section'), 'مدير القسم');
      expect(titleOf('department'), 'مدير الإدارة');
      expect(titleOf('general_management'), 'المدير العام');
    });
  });

  group('DirectManagerCard', () {
    testWidgets('shows the manager and the unit', (tester) async {
      await _pump(
        tester,
        const User(
          id: 7,
          name: 'موظف',
          directManager: DirectManager(
            id: 4,
            name: 'سعاد',
            unitType: 'department',
            unitName: 'الإدارة المالية',
          ),
        ),
      );

      expect(find.text('المدير المباشر'), findsOneWidget);
      expect(find.text('سعاد'), findsOneWidget);
      expect(find.text('مدير الإدارة · الإدارة المالية'), findsOneWidget);
    });

    testWidgets('the compact form is one line', (tester) async {
      await _pump(
        tester,
        const User(
          id: 7,
          name: 'موظف',
          directManager: DirectManager(
            id: 4,
            name: 'سعاد',
            unitType: 'general_management',
            unitName: 'الإدارة العامة',
          ),
        ),
        compact: true,
      );

      expect(find.text('مديرك المباشر: سعاد (المدير العام)'), findsOneWidget);
    });

    testWidgets('shows nothing when there is no direct manager',
        (tester) async {
      await _pump(tester, const User(id: 1, name: 'المدير العام'));

      expect(find.text('المدير المباشر'), findsNothing);
      expect(find.byType(Container), findsNothing);
    });
  });
}
