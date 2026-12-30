import 'dart:async';

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/pairing.dart';
import 'package:ruddr_flutter/src/phone/home.dart';
import 'package:ruddr_flutter/src/shell/changes_state.dart';
import 'package:ruddr_flutter/src/shell/whats_new.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';

import '../support/app.dart';
import '../support/changes_fixtures.dart';
import '../support/fixtures.dart';
import '../support/machine.dart' show openMachineSheet;
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/semantics.dart';
import '../support/system.dart';

/// Finds What's new's sheet.
final sheet = find.byType(WhatsNewSheet);

/// Opens Machine's sheet from Home's foot, taps its What's new, and lets
/// What's new's sheet rise.
Future<void> tapWhatsNewInMachine(WidgetTester tester) async {
  await openMachineSheet(tester);
  await tester.tap(find.text('What\'s new'));
  await settle(tester);
}

/// Starts the app on the phone, as it starts with [changes], on [backend]
/// when given, else a server older than its changes.
Future<void> startWith(
  WidgetTester tester,
  KnownChanges changes, {
  FakeBackend? backend,
  String version = '',
}) async {
  setPhoneDrawingSize(tester);
  await pumpApp(
    tester,
    backend: backend ?? FakeBackend(chats: ChatState.atRest),
    overrides: [
      changesAtStartProvider.overrideWithValue(changes),
      installedVersionProvider.overrideWithValue(version),
    ],
  );
  await settle(tester);
}

/// What Changes' head says the server runs, as drawn.
RenderParagraph serverRunsIn(WidgetTester tester) => tester.renderObject(
  find.descendant(
    of: find.descendant(
      of: sheet,
      matching: find.textContaining('server on 88be31a'),
    ),
    matching: find.byType(RichText),
  ),
);

void main() {
  readsSemantics();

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
      // Its own growth alone: what it holds, and what it covers, move by theirs.
      final tops = await eachFrame(
        tester,
        motionLimit,
        () => tester.getTopLeft(sheet).dy,
      );
      await settle(tester);

      expect(tops.last, tester.getTopLeft(sheet).dy);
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

  testWidgets(
    'Given the phone running a build its install stamped 0.3.0, the newest of the changes the phone ships in 0.2.0, '
    "when Machine's sheet opens from Home's foot, "
    "then it reads Ruddr 0.3.0, What's new beside it.",
    (tester) async {
      await startWith(
        tester,
        PageChanges.againIn(first: '0.1.0', before: '0.2.0', running: '0.2.0'),
        version: '0.3.0',
      );

      await openMachineSheet(tester);

      expect(
        (
          version: find.text('Ruddr 0.3.0').evaluate().length,
          whatsNew: find.text("What's new").evaluate().length,
        ),
        (version: 1, whatsNew: 1),
      );
    },
  );

  testWidgets(
    'Given the phone running a build of your own, which no install stamped with a version, '
    "when Machine's sheet opens from Home's foot, "
    "then it reads Ruddr alone, What's new beside it.",
    (tester) async {
      await startWith(tester, KnownChanges.none, version: '');

      await openMachineSheet(tester);

      expect(
        (
          version: find.text('Ruddr').evaluate().length,
          whatsNew: find.text("What's new").evaluate().length,
        ),
        (version: 1, whatsNew: 1),
      );
    },
  );

  group('Given the phone started again on the build it ran before,', () {
    testWidgets('when it starts, '
        'then no What\'s new shows.', (tester) async {
      await startWith(tester, PageChanges.again);

      expect(sheet, findsNothing);
    });

    testWidgets('when What\'s new is tapped in Machine\'s sheet, '
        'then What\'s new\'s sheet stands over Home, with what the running '
        'build 5ecfe92 brought, and not the builds before.', (tester) async {
      await startWith(tester, PageChanges.again);

      await tapWhatsNewInMachine(tester);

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

    testWidgets(
      "when What's new is tapped in Machine's sheet and Back is pressed, "
      'then the sheet goes down, leaving Home.',
      (tester) async {
        await startWith(tester, PageChanges.again);

        await tapWhatsNewInMachine(tester);
        final rose = sheet.evaluate().length;
        await tester.binding.handlePopRoute();
        await tester.pump(Duration.zero);
        await settle(tester);

        expect(rose, 1);
        expect(sheet, findsNothing);
        expect(find.byType(Home), findsOneWidget);
      },
    );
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

  testWidgets(
    'Given the phone 412 points wide, starting after the update that brought 5ecfe92, with the server running 88be31a, '
    'when All changes is tapped, '
    "then Changes' head says server on 88be31a on one line, between its title and Licences.",
    (tester) async {
      await startWith(
        tester,
        PageChanges.afterReopen,
        backend: FakeBackend(
          chats: ChatState.atRest,
          serverRuns: PageChanges.serverRuns,
        ),
      );
      setWindowSize(tester, const Size(412, 915));
      await settle(tester);

      await tester.tap(find.text('All changes'));
      await settle(tester);

      final line = serverRunsIn(tester);
      final whole = line.getMaxIntrinsicWidth(double.infinity);
      expect(line.size.width, greaterThanOrEqualTo(whole - 0.5));
    },
  );

  testWidgets(
    'Given the phone 360 points wide, starting after the update that brought 5ecfe92, with the server running 88be31a, '
    'when All changes is tapped, '
    "then Changes' head says all of what the server runs, on two lines, before Licences.",
    (tester) async {
      await startWith(
        tester,
        PageChanges.afterReopen,
        backend: FakeBackend(
          chats: ChatState.atRest,
          serverRuns: PageChanges.serverRuns,
        ),
      );
      setWindowSize(tester, const Size(360, 800));
      await settle(tester);

      await tester.tap(find.text('All changes'));
      await settle(tester);

      final line = serverRunsIn(tester);
      final lineEnd = line.localToGlobal(line.size.topRight(Offset.zero)).dx;
      final licences = tester.getTopLeft(
        find.descendant(of: sheet, matching: find.text('Licences')),
      );
      expect(line.size.height, 2 * line.getMinIntrinsicHeight(1000));
      expect(line.didExceedMaxLines, isFalse);
      expect(lineEnd, lessThanOrEqualTo(licences.dx));
    },
  );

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

  group(
    "Given the phone starting after the update that brought 5ecfe92, with the server's first answer, which brings S86 and S83, held back,",
    () {
      testWidgets("when What's new is closed and the answer comes, "
          "then What's new, which rose once, stays down (L437).", (
        tester,
      ) async {
        final answer = Completer<void>();
        final backend = FakeBackend(
          chats: ChatState.atRest,
          serverRuns: PageChanges.serverRuns,
        )..serverChangesWait.add(answer.future);
        await startWith(tester, PageChanges.afterReopen, backend: backend);
        final rose = sheet.evaluate().length;
        await tester.tap(
          find.descendant(of: sheet, matching: find.text('Close')),
        );
        await settle(tester);

        answer.complete();
        await settle(tester);

        expect((rose: rose, now: sheet.evaluate().length), (rose: 1, now: 0));
      });

      testWidgets(
        "when What's new is closed, the answer comes and What's new is tapped in Machine's sheet, "
        "then What's new's sheet stands over Home.",
        (tester) async {
          final answer = Completer<void>();
          final backend = FakeBackend(
            chats: ChatState.atRest,
            serverRuns: PageChanges.serverRuns,
          )..serverChangesWait.add(answer.future);
          await startWith(tester, PageChanges.afterReopen, backend: backend);
          await tester.tap(
            find.descendant(of: sheet, matching: find.text('Close')),
          );
          await settle(tester);
          answer.complete();
          await settle(tester);

          await tapWhatsNewInMachine(tester);

          expect(sheet, findsOneWidget);
          expect(find.byType(Home), findsOneWidget);
        },
      );
    },
  );

  testWidgets(
    "Given the phone starting after the update that brought 5ecfe92, What's new standing over Home, "
    'when its PC resets its pairing and it pairs again, '
    "then Home shows without What's new (L437).",
    (tester) async {
      final backend = FakeBackend(chats: ChatState.atRest);
      await startWith(tester, PageChanges.afterReopen, backend: backend);
      final rose = sheet.evaluate().length;

      backend.pairing.value = AppPairing.unpaired;
      await settle(tester);
      backend.pairing.value = AppPairing.paired;
      await settle(tester);

      expect(
        (
          rose: rose,
          home: find.byType(Home).evaluate().length,
          now: sheet.evaluate().length,
        ),
        (rose: 1, home: 1, now: 0),
      );
    },
  );
}
