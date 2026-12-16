import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/change.dart';
import 'package:ruddr_flutter/src/shell/changes_state.dart';
import 'package:ruddr_flutter/src/shell/page_card.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart';
import 'package:ruddr_flutter/src/shell/reopen.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/shell/whats_new.dart';
import 'package:ruddr_flutter/src/theme/motion.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/changes_fixtures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/state_strip.dart' show restMouseReading;
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/system.dart';
import '../support/selection.dart' show paragraphOf;
import '../support/keys.dart';
import '../support/threads.dart' show iconNamed, restOn;
import '../support/buttons.dart';
import '../support/templates.dart' show buttonSaying;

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

/// Finds the lines of the changes in [file], one for each of its entries.
Finder linesOfFile(String file) => find.byWidgetPredicate(
  (widget) => widget is ChangeLine && widget.change.file == file,
);

/// How many lines the sentence [text] takes where it is drawn.
int linesTaken(WidgetTester tester, String text) {
  final words = paragraphOf(tester, find.text(text));
  final boxes = words.getBoxesForSelection(
    TextSelection(baseOffset: 0, extentOffset: text.length),
  );
  return {for (final box in boxes) box.top}.length;
}

/// Starts the app in a desktop window, as it starts with [changes], on
/// [backend] when given, else a server older than its changes.
Future<void> startWith(
  WidgetTester tester,
  KnownChanges changes, {
  FakeBackend? backend,
  List<Override> overrides = const [],
}) async {
  await launchWith(tester, changes, backend: backend, overrides: overrides);
  await settle(tester);
}

/// Starts the app as [startWith] does, before what it opens settles.
Future<void> launchWith(
  WidgetTester tester,
  KnownChanges changes, {
  FakeBackend? backend,
  List<Override> overrides = const [],
}) async {
  setDesktopDrawingSize(tester);
  await pumpApp(
    tester,
    backend: backend ?? FakeBackend(chats: ChatState.atRest),
    frame: FakeFrame(),
    overrides: [
      changesAtStartProvider.overrideWithValue(changes),
      ...overrides,
    ],
  );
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

    testWidgets(
      'when it starts, '
      "then What's new stands where it rests from the first frame it shows, as the window shows (corners/p2 A; changelog.md, *Motion*).",
      (tester) async {
        await launchWith(tester, PageChanges.afterReopen);
        for (var frame = 0; sheet.evaluate().isEmpty; frame++) {
          if (frame == 6) throw StateError("What's new never showed");
          await tester.pump();
        }
        final first = tester.getRect(sheet);
        await tester.pump(motionLimit);
        final rest = tester.getRect(sheet);

        expect(first, rest);
      },
    );

    testWidgets('when Escape is pressed, '
        'then What\'s new closes.', (tester) async {
      await startWith(tester, PageChanges.afterReopen);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(tester);

      expect(sheet, findsNothing);
    });

    testWidgets('when All changes is clicked and the pointer rests on its ✕, '
        'then its tip says Close.', (tester) async {
      await startWith(tester, PageChanges.afterReopen);
      await tester.tap(find.text('All changes'));
      await settle(tester);
      final close = find.descendant(of: sheet, matching: iconNamed('Close'));

      await restOn(tester, close);

      expect(tipSays(close, 'Close'), findsOneWidget);
    });

    testWidgets('when the window outside it is clicked, '
        'then What\'s new closes.', (tester) async {
      await startWith(tester, PageChanges.afterReopen);

      await tester.tapAt(const Offset(40, 760));
      await settle(tester);

      expect(sheet, findsNothing);
    });

    testWidgets('when it starts, '
        "then What's new's Close stands on the ink with round ends, as Send.", (
      tester,
    ) async {
      await startWith(tester, PageChanges.afterReopen);

      final close = find.descendant(of: sheet, matching: buttonSaying('Close'));
      expect(faceOf(tester, close), inkFace(paletteOf(tester, close)));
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

  group('Given the app starting after the Reopen that brought 5ecfe92, '
      "which handed over Design pages with P9's thread open on the "
      'decisions page, its threads taking the window,', () {
    /// Starts the app as that Reopen starts it.
    Future<void> startUnderThreads(WidgetTester tester) => startWith(
      tester,
      PageChanges.afterReopen,
      backend: KestrelPages.backend(),
      overrides: [
        pageWebProvider.overrideWithValue(FakePageWeb()),
        ...startedWith([
          '--chat=${PagesPage.chat.id.value}',
          '--panel=pages',
          '--page=${KestrelPages.decisions.id.value}',
          '--page-question=${PagesPage.p9.id.value}',
          '--page-threads',
        ]),
      ],
    );

    testWidgets('when Close is clicked, '
        'then What\'s new closes.', (tester) async {
      await startUnderThreads(tester);

      await tester.tap(
        find.descendant(of: sheet, matching: find.text('Close')),
      );
      await settle(tester);

      expect(sheet, findsNothing);
    });

    testWidgets('when Close is clicked and Threads puts the threads away, '
        "then Design pages shows its thread.", (tester) async {
      await startUnderThreads(tester);

      await tester.tap(
        find.descendant(of: sheet, matching: find.text('Close')),
      );
      await settle(tester);
      await tester.tap(threadsButton);
      await letPageSettle(tester);

      expect(
        find.descendant(
          of: find.byType(ThreadView),
          matching: find.byType(PageCardView),
        ),
        findsOneWidget,
      );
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
        'then Changes stands L77\'s and L66\'s sentences each on one '
        'line.', (tester) async {
      await startWith(tester, PageChanges.again);

      await tester.tap(appName);
      await settle(tester);

      expect(linesTaken(tester, PageChanges.age.text), 1);
      expect(linesTaken(tester, PageChanges.working.text), 1);
    });
  });

  testWidgets(
    "Given the app started again on the build it ran before, the first build's changes in 0.1.0, the build before's in 0.2.0 and the running one's pending, "
    "when the app's name is clicked, "
    'then Changes names the nodes Since 0.2.0, 0.2.0 and 0.1.0, the newest first.',
    (tester) async {
      await startWith(
        tester,
        PageChanges.againIn(first: '0.1.0', before: '0.2.0', running: null),
      );

      await tester.tap(appName);
      await settle(tester);

      expect(
        inOrder(tester, [
          find.text('Since 0.2.0'),
          find.text('0.2.0'),
          find.text('0.1.0'),
        ]),
        isTrue,
      );
    },
  );

  testWidgets('Given the app starting after the Reopen that brought 5ecfe92 '
      'with L54\'s three changes, with a server older than its changes, '
      'when it starts, '
      'then What\'s new draws each of L54\'s three changes once.', (
    tester,
  ) async {
    await startWith(tester, PageChanges.afterReopenWithL54);

    expect(linesOfFile(PageChanges.l54), findsNWidgets(3));
    expect(lineOf(PageChanges.ctrlClick.text), findsOneWidget);
    expect(lineOf(PageChanges.lighterOutline.text), findsOneWidget);
    expect(lineOf(PageChanges.nestedOutline.text), findsOneWidget);
  });

  group('Given the app starting after the Reopen that brought 5ecfe92 with '
      'L54\'s three changes, with the server running 88be31a, which brings '
      'S86 and S83,', () {
    late FakeBackend backend;

    setUp(() {
      backend = FakeBackend(
        chats: ChatState.atRest,
        serverRuns: PageChanges.serverRuns,
      );
    });

    testWidgets('when it starts and the server\'s lines arrive, '
        'then What\'s new draws each of L54\'s three changes once, with S86 '
        'and S83.', (tester) async {
      await startWith(tester, PageChanges.afterReopenWithL54, backend: backend);

      expect(linesOfFile(PageChanges.l54), findsNWidgets(3));
      expect(lineOf(PageChanges.ctrlClick.text), findsOneWidget);
      expect(lineOf(PageChanges.lighterOutline.text), findsOneWidget);
      expect(lineOf(PageChanges.nestedOutline.text), findsOneWidget);
      expect(lineOf(PageChanges.approve.text), findsOneWidget);
      expect(lineOf(PageChanges.takeBack.text), findsOneWidget);
    });

    testWidgets('when Changes shows from the app\'s name and the server is '
        'reached again, installed anew running S88 too, '
        'then Changes draws each of L54\'s three changes once, with '
        'S88.', (tester) async {
      await startWith(tester, PageChanges.afterReopenWithL54, backend: backend);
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
      await settle(tester);

      expect(linesOfFile(PageChanges.l54), findsNWidgets(3));
      expect(lineOf(PageChanges.ctrlClick.text), findsOneWidget);
      expect(lineOf(PageChanges.lighterOutline.text), findsOneWidget);
      expect(lineOf(PageChanges.nestedOutline.text), findsOneWidget);
      expect(lineOf(s88.text), findsOneWidget);
    });
  });

  testWidgets('Given the app started again on 5ecfe92, the build before it '
      'having brought L54\'s three changes, '
      'when the app\'s name is clicked, '
      'then Changes draws each of L54\'s three changes once, under the build '
      'before.', (tester) async {
    await startWith(tester, PageChanges.againWithL54Before);

    await tester.tap(appName);
    await settle(tester);

    expect(linesOfFile(PageChanges.l54), findsNWidgets(3));
    expect(
      inOrder(tester, [
        find.text('Today 12:45'),
        lineOf(PageChanges.ctrlClick.text),
        lineOf(PageChanges.lighterOutline.text),
        lineOf(PageChanges.nestedOutline.text),
        find.text('Yesterday 20:26'),
      ]),
      isTrue,
    );
  });

  testWidgets('Given the app running be20b11, with 5ecfe92 installed, which '
      'brings L80 and L82, '
      'when the pointer rests on Reopen, '
      'then Reopen brings stands L82\'s sentence on one line.', (tester) async {
    setDesktopDrawingSize(tester);
    await pumpApp(
      tester,
      backend: FakeBackend(chats: ChatState.atRest),
      frame: FakeFrame(),
      overrides: [
        ...runningBuild(
          PageChanges.before,
          install: FakeInstall(
            build: PageChanges.running,
            carries: PageChanges.own,
          ),
        ),
        changesAtStartProvider.overrideWithValue(PageChanges.staged),
      ],
    );
    await settle(tester);

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(find.byType(ReopenButton)));
    await tester.pump(Motion.hoverDelay);
    await settle(tester);

    expect(linesTaken(tester, PageChanges.bold.text), 1);
  });

  testWidgets('Given the app started again on 5ecfe92, with the server '
      'running S69\'s two changes besides S86 and S83, '
      'when the app\'s name is clicked, '
      'then Changes draws both of S69\'s changes, each marked server.', (
    tester,
  ) async {
    await startWith(
      tester,
      PageChanges.againHeardS69,
      backend: FakeBackend(
        chats: ChatState.atRest,
        serverRuns: PageChanges.serverRunsS69,
      ),
    );

    await tester.tap(appName);
    await settle(tester);

    expect(linesOfFile(PageChanges.s69), findsNWidgets(2));
    expect(
      find.descendant(
        of: lineOf(PageChanges.callNamed.text),
        matching: find.text('server'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: lineOf(PageChanges.jobAnswers.text),
        matching: find.text('server'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('Given the app started again on 5ecfe92, which carries S69\'s '
      'two changes too, with the server running them besides S86 and S83, '
      'when the app\'s name is clicked, '
      'then Changes draws each of S69\'s changes once, as the server\'s.', (
    tester,
  ) async {
    await startWith(
      tester,
      PageChanges.againHeardCarryingS69,
      backend: FakeBackend(
        chats: ChatState.atRest,
        serverRuns: PageChanges.serverRunsS69,
      ),
    );

    await tester.tap(appName);
    await settle(tester);

    expect(linesOfFile(PageChanges.s69), findsNWidgets(2));
    expect(find.text(PageChanges.callNamed.text), findsOneWidget);
    expect(find.text(PageChanges.jobAnswers.text), findsOneWidget);
    expect(
      find.descendant(
        of: lineOf(PageChanges.callNamed.text),
        matching: find.text('server'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: lineOf(PageChanges.jobAnswers.text),
        matching: find.text('server'),
      ),
      findsOneWidget,
    );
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
      await tester.pump(Motion.hoverDelay);
      await settle(tester);

      expect(find.text('Reopen brings'), findsOneWidget);
      expect(find.text('1 change'), findsOneWidget);
      expect(lineOf(lighter), findsOneWidget);
      expect(lineOf(PageChanges.moves.text), findsNothing);
    });

    testWidgets('when the pointer rests on Reopen, '
        "then Reopen brings shows only once a hover's wait has passed.", (
      tester,
    ) async {
      await start(tester);

      final shown = await restMouseReading(
        tester,
        find.byType(ReopenButton),
        () => find.text('Reopen brings').evaluate().length,
      );

      expect(shown, (halfway: 0, rested: 1));
    });

    testWidgets('when the pointer rests on Reopen, then leaves it, '
        'then its list closes.', (tester) async {
      await start(tester);

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      await mouse.moveTo(tester.getCenter(find.byType(ReopenButton)));
      await tester.pump(Motion.hoverDelay);
      await settle(tester);
      await mouse.moveTo(const Offset(640, 600));
      await tester.pump(const Duration(milliseconds: 200));
      await settle(tester);

      expect(find.text('Reopen brings'), findsNothing);
    });
  });
}
