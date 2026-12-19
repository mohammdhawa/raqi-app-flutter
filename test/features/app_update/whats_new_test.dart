import 'dart:io';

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

    await tester.tap(find.text('متابعة'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('whats-new-sheet')), findsNothing);
  });

  testWidgets('does not show again for a build already seen', (tester) async {
    SharedPreferences.setMockInitialValues({WhatsNewLauncher.prefsKey: 11});
    await _pump(tester);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('whats-new-sheet')), findsNothing);
  });

  testWidgets('a build without notes shows the latest ones not yet seen',
      (tester) async {
    // Someone jumping from build 10 straight to 12 still hears about 11.
    SharedPreferences.setMockInitialValues({WhatsNewLauncher.prefsKey: 10});
    await _pump(tester, build: 12);
    await tester.pumpAndSettle();

    expect(find.text('عنوان التجربة'), findsOneWidget);
  });

  testWidgets('a build without notes shows nothing once the latest are seen',
      (tester) async {
    SharedPreferences.setMockInitialValues({WhatsNewLauncher.prefsKey: 11});
    await _pump(tester, build: 12);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('whats-new-sheet')), findsNothing);
  });

  testWidgets('a second home screen in the same run does not reopen it',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await _pump(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.text('متابعة'));
    await tester.pumpAndSettle();

    SharedPreferences.setMockInitialValues({});
    await _pump(tester);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('whats-new-sheet')), findsNothing);
  });

  test('the build in pubspec.yaml has notes of its own', () {
    // Guards the release step that is easiest to forget: bumping the version
    // without telling users what changed.
    final version = RegExp(r'^version:\s*\S+\+(\d+)', multiLine: true)
        .firstMatch(File('pubspec.yaml').readAsStringSync())!;
    final build = int.parse(version.group(1)!);
    expect(kWhatsNew[build], isNotNull, reason: 'add kWhatsNew[$build]');
    expect(kWhatsNew[build]!.items, isNotEmpty);
  });

  testWidgets('a long list keeps the close button on screen', (tester) async {
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(
      ProviderScope(
        overrides: [appBuildNumberProvider.overrideWithValue(11)],
        child: MaterialApp(
          home: Scaffold(
            body: WhatsNewLauncher(
              notes: {
                11: WhatsNew(
                  version: '1',
                  title: 'كثير',
                  items: [
                    for (var i = 0; i < 20; i++) WhatsNewItem('بند $i', 'شرح ' * 30),
                  ],
                ),
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Tappable without scrolling first.
    await tester.tap(find.text('متابعة'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('whats-new-sheet')), findsNothing);
  });

  test('picks the newest unseen entry up to the installed build', () {
    const a = WhatsNew(version: 'a', title: 'a', items: []);
    const b = WhatsNew(version: 'b', title: 'b', items: []);
    const notes = {11: a, 13: b};

    expect(whatsNewFor(notes, build: 13, seen: 10), same(b));
    expect(whatsNewFor(notes, build: 14, seen: 10), same(b)); // no entry for 14
    expect(whatsNewFor(notes, build: 12, seen: 10), same(a));
    expect(whatsNewFor(notes, build: 14, seen: 13), isNull); // already seen
    expect(whatsNewFor(notes, build: 10, seen: 0), isNull);
  });
}
