import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/home.dart';
import 'package:ruddr_flutter/src/shell/changes_state.dart';
import 'package:ruddr_flutter/src/shell/whats_new.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';

import '../support/app.dart';
import '../support/changes_fixtures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/system.dart';

/// Finds What's new's sheet.
final sheet = find.byType(WhatsNewSheet);

/// Taps What's new in Home's ⋮, and lets its sheet rise.
Future<void> tapWhatsNewInMore(WidgetTester tester) async {
  await tester.tap(findGlyph(Glyphs.more));
  await settle(tester);
  await tester.tap(find.text('What\'s new'));
  await settle(tester);
}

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

      testWidgets('then the sheet stands at the screen\'s top, under the '
          'system\'s bar.', (tester) async {
        await tapAllChanges(tester);

        expect(
          tester.getTopLeft(sheet).dy,
          MediaQuery.paddingOf(tester.element(sheet)).top,
        );
      });

      testWidgets('then its grab still heads it.', (tester) async {
        await tapAllChanges(tester);

        expect(
          find.descendant(of: sheet, matching: find.byType(SheetGrab)),
          findsOneWidget,
        );
      });

      testWidgets('then the sheet shows each build\'s node, the newest '
          'first.', (tester) async {
        await tapAllChanges(tester);

        final tops = [
          for (final label in ['Today 14:20', 'Today 12:45', 'Yesterday 20:26'])
            tester
                .getTopLeft(
                  find.descendant(of: sheet, matching: find.text(label)),
                )
                .dy,
        ];
        expect(tops, orderedEquals([...tops]..sort()));
      });
    });

    testWidgets('when All changes is tapped, '
        'then halfway the sheet\'s top is between where it stood and the '
        'screen\'s top.', (tester) async {
      await startWith(tester, PageChanges.afterReopen);
      final stood = tester.getTopLeft(sheet).dy;

      await tester.tap(find.text('All changes'));
      await tester.pump();
      await tester.pump(midMotion);
      final midway = tester.getTopLeft(sheet).dy;
      await settle(tester);
      final grown = tester.getTopLeft(sheet).dy;

      expect(midway, lessThan(stood));
      expect(midway, greaterThan(grown));
    });

    testWidgets('when All changes is tapped, '
        'then the sheet has grown within motion.md\'s limit.', (tester) async {
      await startWith(tester, PageChanges.afterReopen);

      await tester.tap(find.text('All changes'));
      await tester.pump();
      final moved = await settle(tester);

      expect(moved, lessThanOrEqualTo(motionLimit));
    });

    testWidgets('under reduced motion, '
        'when All changes is tapped, '
        'then the sheet stands at the screen\'s top in one frame.', (
      tester,
    ) async {
      setReducedMotion(tester);
      await startWith(tester, PageChanges.afterReopen);

      await tester.tap(find.text('All changes'));
      await tester.pump();
      final first = tester.getTopLeft(sheet).dy;
      await settle(tester);

      expect(first, tester.getTopLeft(sheet).dy);
      expect(first, MediaQuery.paddingOf(tester.element(sheet)).top);
    });

    testWidgets("when All changes is tapped and the sheet's grab swiped down "
        'by its height, '
        "then within motion.md's limit after you let go the sheet is gone, "
        'leaving Home.', (tester) async {
      await startWith(tester, PageChanges.afterReopen);
      await tester.tap(find.text('All changes'));
      await settle(tester);

      await tester.drag(
        find.descendant(of: sheet, matching: find.byType(SheetGrab)),
        Offset(0, tester.getSize(sheet).height),
      );
      await tester.pump();
      final moved = await settle(tester);

      expect(moved, lessThanOrEqualTo(motionLimit));
      expect(sheet, findsNothing);
      expect(find.byType(Home), findsOneWidget);
    });

    testWidgets('when All changes and then Close are tapped, '
        'then the sheet goes back down, leaving Home.', (tester) async {
      await startWith(tester, PageChanges.afterReopen);
      await tester.tap(find.text('All changes'));
      await settle(tester);

      await tester.tap(find.bySemanticsLabel('Close'));
      await settle(tester);

      expect(sheet, findsNothing);
      expect(find.byType(Home), findsOneWidget);
    });
  });

  group('Given the phone started again on the build it ran before,', () {
    testWidgets('when it starts, '
        'then no What\'s new shows.', (tester) async {
      await startWith(tester, PageChanges.again);

      expect(sheet, findsNothing);
    });

    testWidgets('when What\'s new is tapped in Home\'s ⋮, '
        'then What\'s new\'s sheet stands over Home, with what the running '
        'build 5ecfe92 brought, and not the builds before.', (tester) async {
      await startWith(tester, PageChanges.again);

      await tapWhatsNewInMore(tester);

      expect(
        find.descendant(of: sheet, matching: find.text('What\'s new')),
        findsOneWidget,
      );
      expect(find.byType(Home), findsOneWidget);
      expect(find.text(PageChanges.bold.text), findsOneWidget);
      expect(find.text(PageChanges.moves.text), findsOneWidget);
      expect(find.text(PageChanges.wraps.text), findsOneWidget);
      expect(find.text(PageChanges.age.text), findsNothing);
    });

    testWidgets('when What\'s new is tapped in Home\'s ⋮ and Back is '
        'pressed, '
        'then the sheet goes down, leaving Home.', (tester) async {
      await startWith(tester, PageChanges.again);

      await tapWhatsNewInMore(tester);
      final rose = sheet.evaluate().length;
      await tester.binding.handlePopRoute();
      await tester.pump(Duration.zero);
      await settle(tester);

      expect(rose, 1);
      expect(sheet, findsNothing);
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
