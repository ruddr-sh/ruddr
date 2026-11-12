import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/changes_screen.dart';
import 'package:ruddr_flutter/src/phone/home.dart';
import 'package:ruddr_flutter/src/shell/changes_state.dart';
import 'package:ruddr_flutter/src/shell/whats_new.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/app.dart';
import '../support/changes_fixtures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';

/// Finds What's new's sheet.
final sheet = find.byType(WhatsNewSheet);

/// Finds the Changes screen.
final changesScreen = find.byType(ChangesScreen);

/// Starts the app on the phone, as it starts with [changes], on [backend]
/// when given, else a server older than its changes.
Future<void> startWith(
  WidgetTester tester,
  KnownChanges changes, {
  FakeBackend? backend,
}) async {
  setPhoneDrawingSize(tester);
  await pumpApp(
    tester,
    backend: backend ?? FakeBackend(chats: ChatState.atRest),
    overrides: [changesAtStartProvider.overrideWithValue(changes)],
  );
  await settle(tester);
}

void main() {
  group('Given the phone starting after the update that brought 5ecfe92,', () {
    testWidgets('when it starts, '
        'then What\'s new\'s sheet stands over Home, with what 5ecfe92 '
        'brought.', (tester) async {
      await startWith(tester, PageChanges.afterReopen);

      expect(sheet, findsOneWidget);
      expect(find.byType(Home), findsOneWidget);
      expect(find.text(PageChanges.bold.text), findsOneWidget);
      expect(find.text(PageChanges.wraps.text), findsOneWidget);
      expect(find.text(PageChanges.age.text), findsNothing);
    });

    testWidgets('when it starts, '
        'then What\'s new\'s sheet is as wide as the screen.', (tester) async {
      await startWith(tester, PageChanges.afterReopen);

      expect(
        tester.getSize(sheet).width,
        tester.getSize(find.byType(Home)).width,
      );
    });

    testWidgets('when Close is tapped, '
        'then the sheet goes down, leaving Home.', (tester) async {
      await startWith(tester, PageChanges.afterReopen);

      await tester.tap(
        find.descendant(of: sheet, matching: find.text('Close')),
      );
      await settle(tester);

      expect(sheet, findsNothing);
    });

    group('when All changes is tapped,', () {
      Future<void> tapAllChanges(WidgetTester tester) async {
        await startWith(tester, PageChanges.afterReopen);
        await tester.tap(find.text('All changes'));
        await settle(tester);
      }

      testWidgets('then the Changes screen shows each build\'s node, the '
          'newest first.', (tester) async {
        await tapAllChanges(tester);

        final tops = [
          for (final label in ['Today 14:20', 'Today 12:45', 'Yesterday 20:26'])
            tester
                .getTopLeft(
                  find.descendant(
                    of: changesScreen,
                    matching: find.text(label),
                  ),
                )
                .dy,
        ];
        expect(tops, orderedEquals([...tops]..sort()));
      });

      testWidgets('then the sheet is gone from under the screen.', (
        tester,
      ) async {
        await tapAllChanges(tester);

        expect(sheet, findsNothing);
      });
    });

    testWidgets('when All changes is tapped, '
        'then halfway the screen is rising from where the sheet was.', (
      tester,
    ) async {
      await startWith(tester, PageChanges.afterReopen);
      final sheetTop = tester.getTopLeft(sheet).dy;

      await tester.tap(find.text('All changes'));
      await tester.pump();
      await tester.pump(midMotion);
      final midway = tester.getTopLeft(changesScreen).dy;
      await settle(tester);
      final risen = tester.getTopLeft(changesScreen).dy;

      expect(midway, lessThan(sheetTop));
      expect(midway, greaterThan(risen));
    });
  });

  group('Given the phone started again on the build it ran before,', () {
    testWidgets('when it starts, '
        'then no What\'s new shows.', (tester) async {
      await startWith(tester, PageChanges.again);

      expect(sheet, findsNothing);
    });

    testWidgets('when What\'s new is tapped in Home\'s ⋮, '
        'then the Changes screen shows, and Back takes it back to Home.', (
      tester,
    ) async {
      await startWith(tester, PageChanges.again);

      await tester.tap(findGlyph(Glyphs.more));
      await settle(tester);
      await tester.tap(find.text('What\'s new'));
      await settle(tester);
      final opened = changesScreen.evaluate().length;
      await tester.binding.handlePopRoute();
      await tester.pump(Duration.zero);
      await settle(tester);

      expect(opened, 1);
      expect(changesScreen, findsNothing);
      expect(find.byType(Home), findsOneWidget);
    });
  });

  testWidgets('Given the phone starting after the update that brought '
      '5ecfe92, with the server running 88be31a, which brings S86 and S83, '
      'when it starts, '
      'then What\'s new\'s sheet lists S86 and S83, each marked server.', (
    tester,
  ) async {
    await startWith(
      tester,
      PageChanges.afterReopen,
      backend: FakeBackend(
        chats: ChatState.atRest,
        serverRuns: PageChanges.serverRuns,
      ),
    );

    for (final change in [PageChanges.approve, PageChanges.takeBack]) {
      expect(
        find.descendant(
          of: find.ancestor(
            of: find.text(change.text),
            matching: find.byType(ChangeLine),
          ),
          matching: find.text('server'),
        ),
        findsOneWidget,
      );
    }
  });

  testWidgets('Given the phone started again on the build it ran before, '
      'with the server running 88be31a, which brings S86 and S83, '
      'when it starts, '
      'then What\'s new\'s sheet rises with S86 and S83 alone.', (
    tester,
  ) async {
    await startWith(
      tester,
      PageChanges.againBeforeServer,
      backend: FakeBackend(
        chats: ChatState.atRest,
        serverRuns: PageChanges.serverRuns,
      ),
    );

    expect(sheet, findsOneWidget);
    expect(find.byType(ChangeLine), findsNWidgets(2));
  });
}
