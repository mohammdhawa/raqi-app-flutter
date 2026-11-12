import 'package:doc_approval/core/providers/app_info_provider.dart';
import 'package:doc_approval/features/app_update/domain/whats_new.dart';
import 'package:doc_approval/features/app_update/presentation/whats_new_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _notes = {
  11: WhatsNew(
    version: '1.1.0',
    title: 'عنوان التجربة',
    items: [WhatsNewItem('بند', 'شرح')],
  ),
};

Future<void> _pump(WidgetTester tester, {int? build = 11}) {
  return tester.pumpWidget(
    ProviderScope(
      overrides: [appBuildNumberProvider.overrideWithValue(build)],
      child: const MaterialApp(
        home: Scaffold(body: WhatsNewLauncher(notes: _notes)),
      ),
    ),
  );
}

void main() {
  setUp(WhatsNewLauncher.resetForTest);

  testWidgets('shows once after updating to a build with notes',
      (tester) async {
    SharedPreferences.setMockInitialValues({WhatsNewLauncher.prefsKey: 10});
    await _pump(tester);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('whats-new-sheet')), findsOneWidget);
    expect(find.text('عنوان التجربة'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt(WhatsNewLauncher.prefsKey), 11);

    await tester.tap(find.text('حسناً'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('whats-new-sheet')), findsNothing);
  });

  testWidgets('does not show again for a build already seen', (tester) async {
    SharedPreferences.setMockInitialValues({WhatsNewLauncher.prefsKey: 11});
    await _pump(tester);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('whats-new-sheet')), findsNothing);
  });

  testWidgets('shows nothing for a build without notes', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await _pump(tester, build: 12);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('whats-new-sheet')), findsNothing);
  });

  testWidgets('a second home screen in the same run does not reopen it',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await _pump(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.text('حسناً'));
    await tester.pumpAndSettle();

    SharedPreferences.setMockInitialValues({});
    await _pump(tester);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('whats-new-sheet')), findsNothing);
  });

  test('the shipped build has notes', () {
    expect(kWhatsNew[11], isNotNull);
    expect(kWhatsNew[11]!.items, isNotEmpty);
  });
}
