import 'package:doc_approval/features/auth/domain/user.dart';
import 'package:doc_approval/features/documents/domain/document.dart';
import 'package:flutter_test/flutter_test.dart';

/// Only the designated manager of a unit may decide, with that unit's own
/// stamp; a unit never borrows a parent's. `GET /documents/{id}` explains
/// which of the two is missing so the screen can say so before the user taps.
void main() {
  group('StampStatus.fromEnvelope', () {
    test('ok lets the approver decide', () {
      final status = StampStatus.fromEnvelope({
        'stamp_status': {'state': 'ok', 'unit': null},
        'stamp_missing': false,
      });
      expect(status.blocksDecision, isFalse);
    });

    test('a unit without a stamp is named in the message', () {
      final status = StampStatus.fromEnvelope({
        'stamp_status': {
          'state': 'unit_stamp_missing',
          'unit': {
            'type': 'section',
            'id': 4,
            'name': 'قسم النقدية',
            'label': 'القسم',
            'has_stamp': false,
          },
        },
        'stamp_missing': true,
      });
      expect(status.state, StampState.unitStampMissing);
      expect(status.blocksDecision, isTrue);
      expect(status.message, contains('القسم «قسم النقدية»'));
    });

    test('a manager of no unit is blocked', () {
      final status = StampStatus.fromEnvelope({
        'stamp_status': {'state': 'not_unit_manager', 'unit': null},
        'stamp_missing': true,
      });
      expect(status.state, StampState.notUnitManager);
      expect(status.blocksDecision, isTrue);
    });

    test('an older server sending only stamp_missing still blocks', () {
      expect(
        StampStatus.fromEnvelope({'stamp_missing': true}).blocksDecision,
        isTrue,
      );
      expect(StampStatus.fromEnvelope({}).blocksDecision, isFalse);
    });
  });

  test('copyWith keeps the stamp status', () {
    final doc = Document(
      id: 1,
      title: 'مستند',
      status: DocumentStatus.pending,
      workflowMode: WorkflowMode.sequential,
      createdAt: DateTime(2026, 12, 15),
      creator: User.empty(),
      workflows: const [],
      logs: const [],
      stampStatus: const StampStatus(state: StampState.unitStampMissing),
    );
    expect(doc.copyWith(nextPendingUsers: const []).stampStatus.blocksDecision,
        isTrue);
  });

  group('User', () {
    test('reads the office and the unit it manages', () {
      final user = User.fromJson({
        'id': 7,
        'name': 'مدير',
        'role': 'manager',
        'office': {'id': 3, 'name': 'أمانة الصندوق'},
        'managed_unit': {
          'type': 'office',
          'id': 3,
          'name': 'أمانة الصندوق',
          'label': 'المكتب',
          'has_stamp': true,
        },
      });
      expect(user.officeName, 'أمانة الصندوق');
      expect(user.isDesignatedUnitManager, isTrue);
      expect(user.managedUnitLabel, 'المكتب');

      // The cached session keeps them across restarts.
      final again = User.fromJson(user.toJson());
      expect(again.officeName, 'أمانة الصندوق');
      expect(again.managedUnitName, 'أمانة الصندوق');
    });

    test('a manager without a unit is not a designated manager', () {
      final user = User.fromJson({'id': 8, 'name': 'مدير', 'role': 'manager'});
      expect(user.isDesignatedUnitManager, isFalse);
    });
  });
}
