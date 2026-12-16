import 'package:doc_approval/core/errors/api_failure.dart';
import 'package:doc_approval/features/my_team/data/my_team_repository.dart';
import 'package:doc_approval/features/my_team/domain/my_team.dart';
import 'package:doc_approval/features/my_team/presentation/screens/my_team_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// A section manager's scope: the office manager and a section employee
/// report to them directly; the office's staff report to the office manager.
const _payload = {
  'unit': {'type': 'section', 'id': 4, 'name': 'قسم النقدية'},
  'counts': {'total': 3, 'direct': 2},
  'members': [
    {
      'id': 9,
      'name': 'مدير المكتب',
      'role': 'manager',
      'department': {'id': 1, 'name': 'الإدارة المالية'},
      'managed_unit': {'type': 'office', 'id': 2, 'name': 'أمانة الصندوق'},
      'direct_report': true,
      'direct_manager': {'id': 1, 'name': 'مدير القسم'},
    },
    {
      'id': 12,
      'name': 'أحمد',
      'role': 'employee',
      'department': {'id': 1, 'name': 'الإدارة المالية'},
      'section': {'id': 4, 'name': 'قسم النقدية'},
      'direct_report': true,
      'direct_manager': {'id': 1, 'name': 'مدير القسم'},
    },
    {
      'id': 15,
      'name': 'سعاد',
      'role': 'employee',
      'department': {'id': 1, 'name': 'الإدارة المالية'},
      'section': {'id': 4, 'name': 'قسم النقدية'},
      'office': {'id': 2, 'name': 'أمانة الصندوق'},
      'direct_report': false,
      'direct_manager': {'id': 9, 'name': 'مدير المكتب'},
    },
  ],
};

Future<void> _pump(WidgetTester tester, Future<MyTeam> Function() load) {
  return tester.pumpWidget(
    ProviderScope(
      overrides: [myTeamProvider.overrideWith((ref) => load())],
      child: const MaterialApp(home: MyTeamScreen()),
    ),
  );
}

void main() {
  group('MyTeam.fromJson', () {
    test('separates direct reports from the rest of the scope', () {
      final team = MyTeam.fromJson(_payload);

      expect(team.unitName, 'قسم النقدية');
      expect(team.directReports.map((m) => m.id), [9, 12]);
      expect(team.indirect.map((m) => m.id), [15]);
      expect(team.indirect.single.directManagerName, 'مدير المكتب');
      expect(team.directReports.first.placement, 'مدير المكتب · أمانة الصندوق');
      expect(team.indirect.single.placement, 'أمانة الصندوق · قسم النقدية');
    });

    test('someone who manages no unit gets an empty team', () {
      final team = MyTeam.fromJson({'unit': null, 'members': []});

      expect(team.unitName, isNull);
      expect(team.members, isEmpty);
    });
  });

  group('MyTeamScreen', () {
    testWidgets('shows direct reports, then the rest with whom they report to',
        (tester) async {
      await _pump(tester, () async => MyTeam.fromJson(_payload));
      await tester.pumpAndSettle();

      expect(find.text('3 ضمن نطاق إشرافك · 2 يتبعونك مباشرة'), findsOneWidget);
      expect(find.text('يتبعونك مباشرة (2)'), findsOneWidget);
      expect(find.text('ضمن نطاق إشرافك (1)'), findsOneWidget);
      expect(find.text('يتبع: مدير المكتب'), findsOneWidget);
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('team-member-12'))).dy,
        lessThan(
          tester.getTopLeft(find.byKey(const ValueKey('team-member-15'))).dy,
        ),
      );
    });

    testWidgets('narrows to direct reports, and by search', (tester) async {
      await _pump(tester, () async => MyTeam.fromJson(_payload));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('team-filter-direct')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('team-member-15')), findsNothing);
      expect(find.byKey(const ValueKey('team-member-12')), findsOneWidget);

      await tester.tap(find.byKey(const Key('team-filter-all')));
      await tester.enterText(find.byKey(const Key('team-search')), 'أمانة');
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('team-member-9')), findsOneWidget);
      expect(find.byKey(const ValueKey('team-member-15')), findsOneWidget);
      expect(find.byKey(const ValueKey('team-member-12')), findsNothing);
    });

    testWidgets('explains an empty team', (tester) async {
      await _pump(
        tester,
        () async => MyTeam.fromJson({'unit': null, 'members': []}),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('لست المدير المعتمد لأي وحدة تنظيمية، فلا يتبعك أحد.'),
        findsOneWidget,
      );
    });

    testWidgets('shows the server message and a retry on failure',
        (tester) async {
      await _pump(
        tester,
        () async => throw ApiFailure(
          code: ApiErrorCode.network,
          message: 'تعذّر الاتصال بالخادم.',
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('تعذّر الاتصال بالخادم.'), findsOneWidget);
      expect(find.text('إعادة المحاولة'), findsOneWidget);
    });
  });
}
