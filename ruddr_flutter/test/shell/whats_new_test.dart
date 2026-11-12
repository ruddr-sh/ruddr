import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/change.dart';
import 'package:ruddr_flutter/src/shell/changes_state.dart';
import 'package:ruddr_flutter/src/shell/reopen.dart';
import 'package:ruddr_flutter/src/shell/whats_new.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/changes_fixtures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/system.dart';

/// Finds the sheet of What's new and Changes.
final sheet = find.byType(WhatsNewSheet);

/// Finds the app's name at the rail's top, the door to Changes.
final appName = find.descendant(
  of: find.byType(ChangesDoor),
  matching: find.text('ruddr'),
);

/// What the server runs at a5c2e10, which it didn't at 88be31a.
final s88 = Change(
  file: '20261112192552-S88.md',
  kind: ChangeKind.fixed,
  text:
      'Reads a message another session sends mid-turn as that session\'s, '
      'not yours.',
  at: DateTime.utc(2026, 11, 12, 22, 25),
  server: true,
);

/// Finds the line of [change].
Finder lineOf(String text) =>
    find.ancestor(of: find.text(text), matching: find.byType(ChangeLine));

/// Starts the app in a desktop window, as it starts with [changes], on
/// [backend] when given, else a server older than its changes.
Future<void> startWith(
  WidgetTester tester,
  KnownChanges changes, {
  FakeBackend? backend,
}) async {
  setDesktopDrawingSize(tester);
  await pumpApp(
    tester,
    backend: backend ?? FakeBackend(chats: ChatState.atRest),
    frame: FakeFrame(),
    overrides: [changesAtStartProvider.overrideWithValue(changes)],
  );
  await settle(tester);
}

/// Whether [finder]'s lines stand one under the other, in its order.
bool inOrder(WidgetTester tester, List<Finder> finders) {
  final tops = [for (final f in finders) tester.getTopLeft(f).dy];
  for (var i = 1; i < tops.length; i++) {
    if (tops[i] <= tops[i - 1]) return false;
  }
  return true;
}

void main() {
  group('Given the app starting after the Reopen that brought 5ecfe92,', () {
    testWidgets('when it starts, '
        'then What\'s new shows over the window, with what 5ecfe92 '
        'brought, the new first, then the fixed.', (tester) async {
      await startWith(tester, PageChanges.afterReopen);

      expect(
        find.descendant(of: sheet, matching: find.text('What\'s new')),
        findsOneWidget,
      );
      expect(
        inOrder(tester, [
          lineOf(PageChanges.bold.text),
          lineOf(PageChanges.moves.text),
          lineOf(PageChanges.wraps.text),
        ]),
        isTrue,
      );
      expect(find.text('3 changes'), findsOneWidget);
      expect(lineOf(PageChanges.age.text), findsNothing);
    });

    testWidgets('when Escape is pressed, '
        'then What\'s new closes.', (tester) async {
      await startWith(tester, PageChanges.afterReopen);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(tester);

      expect(sheet, findsNothing);
    });

    testWidgets('when the window outside it is clicked, '
        'then What\'s new closes.', (tester) async {
      await startWith(tester, PageChanges.afterReopen);

      await tester.tapAt(const Offset(40, 760));
      await settle(tester);

      expect(sheet, findsNothing);
    });

    testWidgets('when Close is clicked, '
        'then What\'s new closes, and the app\'s name opens Changes in '
        'its place.', (tester) async {
      await startWith(tester, PageChanges.afterReopen);

      await tester.tap(
        find.descendant(of: sheet, matching: find.text('Close')),
      );
      await settle(tester);
      final closed = sheet.evaluate().length;
      await tester.tap(appName);
      await settle(tester);

      expect(closed, 0);
      expect(
        find.descendant(of: sheet, matching: find.text('Changes')),
        findsOneWidget,
      );
    });

    group('when All changes is clicked,', () {
      late Rect before;
      late Rect midway;
      late Duration moved;

      Future<void> clickAllChanges(WidgetTester tester) async {
        await startWith(tester, PageChanges.afterReopen);
        before = tester.getRect(sheet);
        await tester.tap(find.text('All changes'));
        await tester.pump();
        await tester.pump(midMotion);
        midway = tester.getRect(sheet);
        moved = await settle(tester);
      }

      testWidgets('then the sheet keeps its top and grows down, lying '
          'between halfway.', (tester) async {
        await clickAllChanges(tester);
        final after = tester.getRect(sheet);

        expect(after.top, before.top);
        expect(midway.top, before.top);
        expect(midway.height, greaterThan(before.height));
        expect(midway.height, lessThan(after.height));
      });

      testWidgets('then the sheet settles within motion.md\'s limit.', (
        tester,
      ) async {
        await clickAllChanges(tester);

        expect(moved, lessThanOrEqualTo(motionLimit));
      });

      testWidgets('then Changes shows the older builds under the first, '
          'the newest first, each with what it brought.', (tester) async {
        await clickAllChanges(tester);

        expect(
          find.descendant(of: sheet, matching: find.text('Changes')),
          findsOneWidget,
        );
        expect(
          inOrder(tester, [
            find.text('Today 14:20'),
            lineOf(PageChanges.wraps.text),
            find.text('Today 12:45'),
            lineOf(PageChanges.age.text),
            lineOf(PageChanges.crash.text),
            find.text('Yesterday 20:26'),
            lineOf(PageChanges.sharp.text),
          ]),
          isTrue,
        );
      });
    });

    testWidgets('under reduced motion, '
        'when All changes is clicked, '
        'then the sheet reaches Changes in one frame.', (tester) async {
      setReducedMotion(tester);
      await startWith(tester, PageChanges.afterReopen);

      await tester.tap(find.text('All changes'));
      await tester.pump();
      final first = tester.getRect(sheet);
      await settle(tester);

      expect(tester.getRect(sheet), first);
      expect(find.text('Yesterday 20:26'), findsOneWidget);
    });
  });

  group('Given the app starting after the Reopen that brought 5ecfe92, with '
      'the server running 88be31a, which brings S86 and S83,', () {
    late FakeBackend backend;

    setUp(() {
      backend = FakeBackend(
        chats: ChatState.atRest,
        serverRuns: PageChanges.serverRuns,
      );
    });

    testWidgets('when it starts, '
        'then What\'s new lists S86 and S83 after the app\'s new ones, each '
        'marked server.', (tester) async {
      await startWith(tester, PageChanges.afterReopen, backend: backend);

      expect(
        inOrder(tester, [
          lineOf(PageChanges.bold.text),
          lineOf(PageChanges.moves.text),
          lineOf(PageChanges.approve.text),
          lineOf(PageChanges.takeBack.text),
          lineOf(PageChanges.wraps.text),
        ]),
        isTrue,
      );
      expect(
        find.descendant(
          of: lineOf(PageChanges.approve.text),
          matching: find.text('server'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: lineOf(PageChanges.takeBack.text),
          matching: find.text('server'),
        ),
        findsOneWidget,
      );
      expect(find.text('server'), findsNWidgets(2));
      expect(find.text('5 changes'), findsOneWidget);
    });

    testWidgets('when What\'s new is closed and the app\'s name clicked, '
        'then Changes says the server runs 88be31a.', (tester) async {
      await startWith(tester, PageChanges.afterReopen, backend: backend);

      await tester.tap(
        find.descendant(of: sheet, matching: find.text('Close')),
      );
      await settle(tester);
      await tester.tap(appName);
      await settle(tester);

      expect(
        find.descendant(
          of: sheet,
          matching: find.text('the server runs 88be31a'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('when What\'s new is closed and the server is reached again, '
        'running the same, '
        'then What\'s new stays closed.', (tester) async {
      await startWith(tester, PageChanges.afterReopen, backend: backend);

      await tester.tap(
        find.descendant(of: sheet, matching: find.text('Close')),
      );
      await settle(tester);
      backend.relist(ChatState.atRest);
      await settle(tester);

      expect(sheet, findsNothing);
    });

    testWidgets('when What\'s new is closed and the server is reached again, '
        'installed anew running S88 too, '
        'then What\'s new stays closed.', (tester) async {
      await startWith(tester, PageChanges.afterReopen, backend: backend);

      await tester.tap(
        find.descendant(of: sheet, matching: find.text('Close')),
      );
      await settle(tester);
      backend.serverRuns = ServerChanges(
        build: 'a5c2e10',
        changes: [s88, ...PageChanges.serverRuns.changes],
      );
      backend.relist(ChatState.atRest);
      await settle(tester);

      expect(sheet, findsNothing);
    });

    testWidgets('when What\'s new is closed, the server is reached again, '
        'installed anew running S88 too, and the app\'s name clicked, '
        'then Changes lists S88 under 5ecfe92.', (tester) async {
      await startWith(tester, PageChanges.afterReopen, backend: backend);

      await tester.tap(
        find.descendant(of: sheet, matching: find.text('Close')),
      );
      await settle(tester);
      backend.serverRuns = ServerChanges(
        build: 'a5c2e10',
        changes: [s88, ...PageChanges.serverRuns.changes],
      );
      backend.relist(ChatState.atRest);
      await settle(tester);
      await tester.tap(appName);
      await settle(tester);

      expect(
        inOrder(tester, [
          find.text('Today 14:20'),
          lineOf(s88.text),
          find.text('Today 12:45'),
        ]),
        isTrue,
      );
    });

    group('when Changes shows from the app\'s name and the server is reached '
        'again, installed anew running S88 too,', () {
      late Rect before;
      late Rect midway;
      late Duration moved;

      Future<void> reachAgain(WidgetTester tester) async {
        await startWith(tester, PageChanges.afterReopen, backend: backend);
        await tester.tap(
          find.descendant(of: sheet, matching: find.text('Close')),
        );
        await settle(tester);
        await tester.tap(appName);
        await settle(tester);
        before = tester.getRect(lineOf(PageChanges.age.text));
        backend.serverRuns = ServerChanges(
          build: 'a5c2e10',
          changes: [s88, ...PageChanges.serverRuns.changes],
        );
        backend.relist(ChatState.atRest);
        await tester.pump();
        await tester.pump();
        await tester.pump(midMotion);
        midway = tester.getRect(lineOf(PageChanges.age.text));
        moved = await settle(tester);
      }

      testWidgets('then S88 opens in among the fixed, the older builds '
          'gliding down, between halfway.', (tester) async {
        await reachAgain(tester);
        final after = tester.getRect(lineOf(PageChanges.age.text));

        expect(
          inOrder(tester, [lineOf(PageChanges.wraps.text), lineOf(s88.text)]),
          isTrue,
        );
        expect(midway.top, greaterThan(before.top));
        expect(midway.top, lessThan(after.top));
      });

      testWidgets('then the list settles within motion.md\'s limit.', (
        tester,
      ) async {
        await reachAgain(tester);

        expect(moved, lessThanOrEqualTo(motionLimit));
      });
    });

    testWidgets('under reduced motion, '
        'when Changes shows from the app\'s name and the server is reached '
        'again, installed anew running S88 too, '
        'then S88 is in its place in one frame.', (tester) async {
      setReducedMotion(tester);
      await startWith(tester, PageChanges.afterReopen, backend: backend);
      await tester.tap(
        find.descendant(of: sheet, matching: find.text('Close')),
      );
      await settle(tester);
      await tester.tap(appName);
      await settle(tester);

      backend.serverRuns = ServerChanges(
        build: 'a5c2e10',
        changes: [s88, ...PageChanges.serverRuns.changes],
      );
      backend.relist(ChatState.atRest);
      await tester.pump();
      await tester.pump();
      final first = tester.getRect(lineOf(PageChanges.age.text));
      await settle(tester);

      expect(tester.getRect(lineOf(PageChanges.age.text)), first);
      expect(lineOf(s88.text), findsOneWidget);
    });
  });

  testWidgets('Given the app started again on 5ecfe92, on a device that heard '
      'the server before, with a server older than its changes, '
      'when the server is reached again, installed anew running S86 and '
      'S83, '
      'then What\'s new stays closed.', (tester) async {
    final backend = FakeBackend(chats: ChatState.atRest);
    await startWith(tester, PageChanges.againBeforeServer, backend: backend);

    backend.serverRuns = PageChanges.serverRuns;
    backend.relist(ChatState.atRest);
    await settle(tester);

    expect(sheet, findsNothing);
  });

  testWidgets('Given the app starting after the Reopen that brought 5ecfe92, '
      'with a server older than its changes, '
      'when it starts, '
      'then What\'s new lists the app\'s own alone, with no server mark.', (
    tester,
  ) async {
    await startWith(
      tester,
      PageChanges.afterReopen,
      backend: FakeBackend(chats: ChatState.atRest),
    );

    expect(find.text('3 changes'), findsOneWidget);
    expect(find.text('server'), findsNothing);
  });

  testWidgets('Given the app started again on the build it ran before, '
      'when it starts, '
      'then no What\'s new shows.', (tester) async {
    await startWith(tester, PageChanges.again);

    expect(sheet, findsNothing);
  });

  group('Given the app started again on the build it ran before,', () {
    testWidgets('when the app\'s name is clicked, '
        'then Changes opens with a node for each build, the newest first.', (
      tester,
    ) async {
      await startWith(tester, PageChanges.again);

      await tester.tap(appName);
      await settle(tester);

      expect(
        inOrder(tester, [
          find.text('Today 14:20'),
          find.text('Today 12:45'),
          find.text('Yesterday 20:26'),
        ]),
        isTrue,
      );
    });

    testWidgets('when the app\'s name is clicked, '
        'then halfway the sheet is fading in, growing from the name.', (
      tester,
    ) async {
      await startWith(tester, PageChanges.again);

      await tester.tap(appName);
      await tester.pump();
      await tester.pump(midMotion);
      final opacity = opacityOf(tester, find.text('Changes'));
      await settle(tester);

      expect(opacity, inExclusiveRange(0, 1));
    });
  });

  group('Given the app running 5ecfe92, with a build installed that carries '
      'its changes and Draws the chats\' rows lighter,', () {
    const lighter = 'Draws the chats\' rows lighter.';

    Future<void> start(WidgetTester tester) async {
      setDesktopDrawingSize(tester);
      final install = FakeInstall(
        build: 'b9',
        carries: [
          const Change(
            file: '20261113090000-L90.md',
            kind: ChangeKind.added,
            text: lighter,
          ),
          ...PageChanges.own,
        ],
      );
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        frame: FakeFrame(),
        overrides: [
          ...runningBuild(PageChanges.running, install: install),
          changesAtStartProvider.overrideWithValue(PageChanges.again),
        ],
      );
      await settle(tester);
    }

    testWidgets('when the pointer rests on Reopen, '
        'then Reopen brings lists that change alone.', (tester) async {
      await start(tester);

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      await mouse.moveTo(tester.getCenter(find.byType(ReopenButton)));
      await settle(tester);

      expect(find.text('Reopen brings'), findsOneWidget);
      expect(find.text('1 change'), findsOneWidget);
      expect(lineOf(lighter), findsOneWidget);
      expect(lineOf(PageChanges.moves.text), findsNothing);
    });

    testWidgets('when the pointer rests on Reopen, then leaves it, '
        'then its list closes.', (tester) async {
      await start(tester);

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      await mouse.moveTo(tester.getCenter(find.byType(ReopenButton)));
      await settle(tester);
      await mouse.moveTo(const Offset(640, 600));
      await tester.pump(const Duration(milliseconds: 200));
      await settle(tester);

      expect(find.text('Reopen brings'), findsNothing);
    });
  });
}
