import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/found.dart' hide FoundList;
import 'package:ruddr_flutter/src/shell/bring_in_view.dart';
import 'package:ruddr_flutter/src/shell/on_its_way.dart';

import '../support/app.dart';
import '../support/bring_in.dart';
import '../support/fixtures.dart';

// Bring in's list stays in place as each one comes in (L616): the line over
// it keeps the room of the longest it says, and the list the order it opened
// with; and what it says with none running, and with none at all.

const designPages = 'Design pages';
const reviewPages = "Review the server's pages";
const syncV2 = 'Sync v2: conflict resolution';
const poolTest = 'Why the pool test flakes';

/// Where each of the four running sessions' rows stands, down the window.
List<double> topsIn(WidgetTester tester) => [
  for (final name in [designPages, reviewPages, syncV2, poolTest])
    tester.getTopLeft(foundRowOf(name)).dy,
];

/// Where Bring in stands on the row of the session named [name].
Offset bringInAt(WidgetTester tester, String name) =>
    tester.getCenter(inFoundRow(name, find.text('Bring in')));

/// Moves [mouse] to [at] and clicks there, and lets what it asked for come.
Future<void> clickAt(WidgetTester tester, TestGesture mouse, Offset at) async {
  await mouse.moveTo(at);
  await tester.pump();
  await mouse.down(at);
  await mouse.up();
  await letBringInCome(tester);
}

/// Has the chat numbered [chat] come in, and lets what that changes end.
Future<void> letComeIn(
  WidgetTester tester,
  FakeBackend backend,
  int chat,
) async {
  backend.comeIn(ChatId(chat));
  await letBringInCome(tester);
}

/// What the server finds once Sync v2, pebble_sync's last one running, came
/// in: pebble_sync after the repositories where one runs.
final pebbleSyncLast = [
  BringInPage.kestrel,
  BringInPage.basalt,
  BringInPage.pebbleSync,
];

/// A repository with no project yet, Fix the flaky test running in it.
final tide = FoundRepository(
  name: 'tide',
  folder: '~/code/tide',
  agents: [BringInPage.flakyTest],
);

void main() {
  group("Given a first start and page 17's sessions found, on the desktop,", () {
    late FakeBackend backend;

    setUp(() => backend = BringInPage.backend());

    testWidgets(
      "when you click where Design pages', Sync v2's and Why the pool test flakes' Bring in stood at first, each in before the next, "
      'then the server is asked for each of the three (L616).',
      (tester) async {
        await showBringInPage(tester, backend);
        final (first, second, third) = (
          bringInAt(tester, designPages),
          bringInAt(tester, syncV2),
          bringInAt(tester, poolTest),
        );
        final mouse = await mouseIn(tester);

        await clickAt(tester, mouse, first);
        await letComeIn(tester, backend, 1);
        await clickAt(tester, mouse, second);
        await letComeIn(tester, backend, 2);
        await clickAt(tester, mouse, third);
        await letComeIn(tester, backend, 3);

        expect(
          [for (final (session, _, _) in backend.bringIns) session],
          ['design-pages', 'sync-v2', 'pool-test'],
        );
      },
    );

    testWidgets(
      'when you click Bring in on Design pages and it comes in, '
      'then every row stands where it stood, as it comes and once it is in (L616).',
      (tester) async {
        await showBringInPage(tester, backend);
        final before = topsIn(tester);
        final mouse = await mouseIn(tester);

        await clickAt(tester, mouse, bringInAt(tester, designPages));
        final coming = topsIn(tester);
        await letComeIn(tester, backend, 1);

        expect([coming, topsIn(tester)], [before, before]);
      },
    );

    testWidgets(
      "when you bring in Sync v2, pebble_sync's last one running, and the server lists pebble_sync last from then on, "
      'then every row stands where it stood (L616).',
      (tester) async {
        await showBringInPage(tester, backend);
        final before = topsIn(tester);
        final mouse = await mouseIn(tester);

        await clickAt(tester, mouse, bringInAt(tester, syncV2));
        backend.found = pebbleSyncLast;
        await letComeIn(tester, backend, 1);

        expect(topsIn(tester), before);
      },
    );

    testWidgets(
      "when you bring in Sync v2, the server lists pebble_sync last from then on, and you open Bring in again, "
      'then pebble_sync stands under Basalt upkeep.',
      (tester) async {
        await showBringInPage(tester, backend);
        final mouse = await mouseIn(tester);
        await clickAt(tester, mouse, bringInAt(tester, syncV2));
        backend.found = pebbleSyncLast;
        await letComeIn(tester, backend, 1);

        await tester.tap(bringInButton('Done'));
        await letBringInCome(tester);
        await tester.tap(railBringIn);
        await letBringInCome(tester);

        expect(
          tester.getTopLeft(heading('pebble_sync')).dy,
          greaterThan(tester.getTopLeft(heading('Basalt upkeep')).dy),
        );
      },
    );

    testWidgets(
      'when the server finds a repository it lists first, tide, with Fix the flaky test started in it, '
      "then Fix the flaky test shows at the list's end, and every other row stands where it stood (L616).",
      (tester) async {
        await showBringInPage(tester, backend);
        final before = topsIn(tester);

        backend.found = [tide, ...BringInPage.found];
        await letBringInCome(tester);

        expect(
          [topsIn(tester), foundRows(tester).last],
          [before, 'Fix the flaky test'],
        );
      },
    );
  });

  testWidgets(
    'Given a first start on the desktop, the server refusing every Bring in, '
    'when you click Bring in on Design pages, '
    'then it and its Bring in, under the pointer again, stand where they stood, the rows under it moved down together by the line that says why (L616; L697).',
    (tester) async {
      final backend = BringInPage.backend()
        ..bringInRefusal = const Refused('no folder at ~/code/kestrel');
      await showBringInPage(tester, backend);
      final before = topsIn(tester);
      final at = bringInAt(tester, designPages);
      final mouse = await mouseIn(tester);

      await clickAt(tester, mouse, at);

      final after = topsIn(tester);
      final moved = {
        for (var row = 1; row < after.length; row++) after[row] - before[row],
      };
      expect(
        (after.first, bringInAt(tester, designPages), moved.length),
        (before.first, at, 1),
      );
      expect(moved.single, isPositive);
    },
  );

  testWidgets(
    'Given chats on the desktop and three sessions of kestrel found, none running, '
    'when Bring in is clicked, '
    'then its line says none is running now, and that any of the 3 can come in (L616).',
    (tester) async {
      await showBringInPage(
        tester,
        BringInPage.backend(
          chats: ChatState.atRest,
          found: [BringInPage.kestrelAtRest(3)],
        ),
      );

      await tester.tap(railBringIn);
      await letBringInCome(tester);

      expect(
        heading(
          'No agents are running now. You can bring in any of the 3 sessions under their repositories.',
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Given chats on the desktop and one session of kestrel found, not running, '
    'when Bring in is clicked, '
    'then its line says none is running now, and that the one can come in (L616).',
    (tester) async {
      await showBringInPage(
        tester,
        BringInPage.backend(
          chats: ChatState.atRest,
          found: [BringInPage.kestrelAtRest(1)],
        ),
      );

      await tester.tap(railBringIn);
      await letBringInCome(tester);

      expect(
        heading(
          'No agents are running now. You can bring in the session under its repository.',
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Given chats on the desktop and no session found, '
    'when Bring in is clicked, '
    'then a face at rest stands over No agents found, with no list and no line under the heading (L616).',
    (tester) async {
      await showBringInPage(
        tester,
        BringInPage.backend(chats: ChatState.atRest, found: const []),
      );

      await tester.tap(railBringIn);
      await letBringInCome(tester);

      final face = find.descendant(
        of: bringInShown,
        matching: find.byType(OnItsWayFace),
      );
      expect(
        (
          tester.widget<OnItsWayFace>(face).wait,
          find.byType(FoundList).evaluate().length,
          find
              .descendant(
                of: bringInShown,
                matching: find.textContaining('Ruddr found'),
              )
              .evaluate()
              .length,
        ),
        (const ViewNone('No agents found'), 0, 0),
      );
    },
  );

  testWidgets(
    "Given chats on the desktop, three sessions of kestrel at rest in the list the server last read, and its read of what runs still going on, "
    'when Bring in is clicked, '
    'then nothing says yet that none is running (loading.md, No empty state before the view knows).',
    (tester) async {
      final backend = BringInPage.backend(
        chats: ChatState.atRest,
        found: [BringInPage.kestrelAtRest(3)],
      );
      // Made in the test, in its clock's zone, where it can end.
      final read = Completer<void>();
      addTearDown(read.complete);
      backend.foundRead = read.future;
      await showBringInPage(tester, backend);

      await tester.tap(railBringIn);
      await letBringInCome(tester);

      expect(
        (
          heading('kestrel').evaluate().length,
          find.textContaining('No agents are running').evaluate().length,
        ),
        (1, 0),
      );
    },
  );
}
