import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/phone/app_bar.dart';
import 'package:ruddr_flutter/src/phone/bring_in_screen.dart';
import 'package:ruddr_flutter/src/phone/home.dart';
import 'package:ruddr_flutter/src/shell/on_its_way.dart';

import '../support/app.dart';
import '../support/bring_in.dart';
import '../support/fixtures.dart';
import '../support/list_find.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import '../support/buttons.dart';

void main() {
  readsSemantics();

  group(
    "Given a first start on the phone, no chat and page 17's sessions found,",
    () {
      late FakeBackend backend;

      setUp(() => backend = BringInPage.backend());

      testWidgets(
        'when the app starts, '
        'then Bring in shows on its own screen, its app bar saying 4 running in 3 repositories.',
        (tester) async {
          await showBringInPageOnPhone(tester, backend);

          final title = tester.widget<PhoneBarTitle>(
            find.descendant(
              of: find.byType(BringInScreen),
              matching: find.byType(PhoneBarTitle),
            ),
          );
          expect(
            (title: title.title, detail: title.detail),
            (title: 'Bring in', detail: '4 running in 3 repositories'),
          );
        },
      );

      testWidgets(
        'when the app starts, '
        'then each row says its agent and where it runs, and busy where it is.',
        (tester) async {
          await showBringInPageOnPhone(tester, backend);

          expect(
            [
              for (final name in [
                'Design pages',
                "Review the server's pages",
                'Sync v2: conflict resolution',
                'Why the pool test flakes',
              ])
                foundLineOf(tester, name),
            ].join(' | '),
            'Claude · herdr | Codex · Orca | Claude · Orca, busy | '
            'Claude · a terminal',
          );
        },
      );

      testWidgets('when the app starts, '
          'then Bring in all 4 stands on the ink with round ends, as Send.', (
        tester,
      ) async {
        await showBringInPageOnPhone(tester, backend);

        final all = bringInButton('Bring in all 4');
        expect(faceOf(tester, all), inkFace(paletteOf(tester, all)));
      });

      testWidgets(
        'when the app starts, '
        'then its foot holds Bring in all 4, and none of the sessions not running shows.',
        (tester) async {
          await showBringInPageOnPhone(tester, backend);

          expect(
            (
              all: bringInButton('Bring in all 4').evaluate().length,
              rows: foundRows(tester).length,
            ),
            (all: 1, rows: 4),
          );
        },
      );

      testWidgets('when you tap Bring in on Design pages and it comes in, '
          'then its row says In.', (tester) async {
        await showBringInPageOnPhone(tester, backend);
        await tester.tap(inFoundRow('Design pages', find.text('Bring in')));
        await letBringInCome(tester);

        backend.comeIn(const ChatId(1));
        await letBringInCome(tester);

        expect(
          inFoundRow('Design pages', find.text('✓ Brought in')),
          findsOneWidget,
        );
      });

      testWidgets('when you tap Bring in on Design pages and it comes in, '
          'then its app bar still says 4 running in 3 repositories.', (
        tester,
      ) async {
        await showBringInPageOnPhone(tester, backend);
        await tester.tap(inFoundRow('Design pages', find.text('Bring in')));
        await letBringInCome(tester);

        backend.comeIn(const ChatId(1));
        await letBringInCome(tester);

        final title = tester.widget<PhoneBarTitle>(
          find.descendant(
            of: find.byType(BringInScreen),
            matching: find.byType(PhoneBarTitle),
          ),
        );
        expect(title.detail, '4 running in 3 repositories');
      });

      testWidgets("when you tap Design pages' name, "
          'then no field opens to rename it.', (tester) async {
        await showBringInPageOnPhone(tester, backend);

        await tester.tap(inFoundRow('Design pages', find.text('Design pages')));
        await letBringInCome(tester);

        expect(
          inFoundRow('Design pages', find.byType(TextField)),
          findsNothing,
        );
      });

      testWidgets('when you tap Back, '
          'then Home shows, saying no chats yet.', (tester) async {
        await showBringInPageOnPhone(tester, backend);

        await tester.tap(
          find.descendant(
            of: find.byType(BringInScreen),
            matching: find.bySemanticsLabel('Back'),
          ),
        );
        await letBringInCome(tester);

        expect(
          (
            screens: find.byType(BringInScreen).evaluate().length,
            empty: find
                .descendant(
                  of: find.byType(Home),
                  matching: find.text(
                    'No chats yet. The agents you bring in show here, each '
                    'with the name and face you gave it.',
                  ),
                )
                .evaluate()
                .length,
          ),
          (screens: 0, empty: 1),
        );
      });
    },
  );

  group("Given chats at rest on the phone and page 17's sessions found,", () {
    late FakeBackend backend;

    setUp(() => backend = BringInPage.backend(chats: ChatState.atRest));

    testWidgets("when you tap Bring in beside +, "
        'then Bring in shows on its own screen.', (tester) async {
      await showBringInPageOnPhone(tester, backend);

      await tester.tap(railBringIn);
      await letBringInCome(tester);

      expect(find.byType(BringInScreen), findsOneWidget);
    });

    testWidgets(
      "when you tap Bring in beside + and half a short motion passes, "
      "then Bring in's screen is sliding in from the right.",
      (tester) async {
        await showBringInPageOnPhone(tester, backend);

        await tester.tap(railBringIn);
        await tester.pump();
        await tester.pump(midMotion);

        expect(
          tester.getTopLeft(find.byType(BringInScreen)).dx,
          inExclusiveRange(0, phoneDrawing.width),
        );
      },
    );

    testWidgets("when you tap Bring in beside + and motion.md's limit passes, "
        "then Bring in's screen stands in its place.", (tester) async {
      await showBringInPageOnPhone(tester, backend);

      await tester.tap(railBringIn);
      await tester.pump();
      await tester.pump(motionLimit);

      expect(tester.getTopLeft(find.byType(BringInScreen)).dx, 0);
    });

    testWidgets(
      "when you tap Bring in beside +, tap its Back and half a short motion passes, "
      "then Bring in's screen is sliding out to the right.",
      (tester) async {
        await showBringInPageOnPhone(tester, backend);
        await tester.tap(railBringIn);
        await letBringInCome(tester);

        await tester.tap(bringInBack);
        await tester.pump();
        await tester.pump(midMotion);

        expect(
          tester.getTopLeft(find.byType(BringInScreen)).dx,
          inExclusiveRange(0, phoneDrawing.width),
        );
      },
    );

    testWidgets(
      "when you tap Bring in beside +, tap its Back and motion.md's limit passes, "
      "then Bring in's screen is gone.",
      (tester) async {
        await showBringInPageOnPhone(tester, backend);
        await tester.tap(railBringIn);
        await letBringInCome(tester);

        await tester.tap(bringInBack);
        await tester.pump();
        await tester.pump(motionLimit);
        await tester.pump();

        expect(find.byType(BringInScreen), findsNothing);
      },
    );
  });

  group(
    "Given reduced motion, chats at rest on the phone and page 17's sessions found,",
    () {
      late FakeBackend backend;

      setUp(() => backend = BringInPage.backend(chats: ChatState.atRest));

      testWidgets("when you tap Bring in beside + and a frame passes, "
          "then Bring in's screen stands in its place at once.", (
        tester,
      ) async {
        setReducedMotion(tester);
        await showBringInPageOnPhone(tester, backend);

        await tester.tap(railBringIn);
        await tester.pump();
        await tester.pump();

        expect(tester.getTopLeft(find.byType(BringInScreen)).dx, 0);
      });

      testWidgets(
        "when you tap Bring in beside +, tap its Back and a frame passes, "
        "then Bring in's screen is gone at once.",
        (tester) async {
          setReducedMotion(tester);
          await showBringInPageOnPhone(tester, backend);
          await tester.tap(railBringIn);
          await letBringInCome(tester);

          await tester.tap(bringInBack);
          await tester.pump();
          await tester.pump();

          expect(find.byType(BringInScreen), findsNothing);
        },
      );
    },
  );

  group(
    "Given Bring in on the phone with two repositories found, kestrel's Design pages and Review the server's pages, and pebble_sync's Sync v2,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = BringInPage.backend(found: BringInPage.twoRepositories),
      );

      testWidgets('when the app starts, '
          'then its app bar holds its Find, reading Find alone (doors/p2 A).', (
        tester,
      ) async {
        await showBringInPageOnPhone(tester, backend);

        expect(
          (
            bar: findIn(find.byType(PhoneAppBar)).evaluate().length,
            hint: find
                .descendant(
                  of: findIn(find.byType(BringInScreen)),
                  matching: find.text('Find'),
                )
                .evaluate()
                .length,
          ),
          (bar: 1, hint: 1),
        );
      });

      testWidgets(
        'when pebble_sync is typed in its Find, '
        "then its list holds pebble_sync's Sync v2 alone, kestrel's heading gone (doors/p2 A).",
        (tester) async {
          await showBringInPageOnPhone(tester, backend);

          await typeInFind(tester, find.byType(BringInScreen), 'pebble_sync');

          expect(
            (
              rows: foundRows(tester).join(', '),
              kestrel: heading('kestrel').evaluate().length,
            ),
            (rows: 'Sync v2: conflict resolution', kestrel: 0),
          );
        },
      );

      testWidgets('when pebble_sync is typed in its Find, '
          'then its Find says 1 found.', (tester) async {
        await showBringInPageOnPhone(tester, backend);

        await typeInFind(tester, find.byType(BringInScreen), 'pebble_sync');

        expect(foundSaid(tester, find.byType(BringInScreen)), '1 found');
      });
    },
  );

  group(
    "Given chats on the phone, and the server holding back Bring in's first list, kestrel's Design pages and Review the server's pages and pebble_sync's Sync v2,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = BringInPage.backend(
          chats: ChatState.atRest,
          found: BringInPage.twoRepositories,
        ),
      );

      testWidgets(
        'when Bring in is tapped on Home and pebble_sync typed in its Find, '
        'then its Find says nothing found, as nothing is known yet (loading.md, No empty state before the view knows).',
        (tester) async {
          // Made in the test, in its clock's zone, where it can end.
          final list = Completer<void>();
          addTearDown(() {
            if (!list.isCompleted) list.complete();
          });
          backend.foundWait.add(list.future);
          await showBringInPageOnPhone(tester, backend);

          await tester.tap(railBringIn);
          await letBringInCome(tester);
          await typeInFind(tester, find.byType(BringInScreen), 'pebble_sync');

          expect(foundSaid(tester, find.byType(BringInScreen)), isNull);
        },
      );

      testWidgets(
        'when Bring in is tapped on Home, pebble_sync typed in its Find, and the list then comes, '
        'then its Find says 1 found.',
        (tester) async {
          // Made in the test, in its clock's zone, where it can end.
          final list = Completer<void>();
          backend.foundWait.add(list.future);
          await showBringInPageOnPhone(tester, backend);

          await tester.tap(railBringIn);
          await letBringInCome(tester);
          await typeInFind(tester, find.byType(BringInScreen), 'pebble_sync');
          list.complete();
          await letBringInCome(tester);

          expect(foundSaid(tester, find.byType(BringInScreen)), '1 found');
        },
      );
    },
  );

  group(
    "Given chats on the phone, and the server telling Bring in the empty list it last read while its read of what runs goes on,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = BringInPage.backend(
          chats: ChatState.atRest,
          found: const [],
        ),
      );

      testWidgets(
        'when Bring in is tapped on Home and pebble_sync typed in its Find, '
        'then its Find says nothing found, as the list from before tells nothing yet (loading.md, No empty state before the view knows).',
        (tester) async {
          // Made in the test, in its clock's zone, where it can end.
          final read = Completer<void>();
          addTearDown(() {
            if (!read.isCompleted) read.complete();
          });
          backend.foundRead = read.future;
          await showBringInPageOnPhone(tester, backend);

          await tester.tap(railBringIn);
          await letBringInCome(tester);
          await typeInFind(tester, find.byType(BringInScreen), 'pebble_sync');

          expect(foundSaid(tester, find.byType(BringInScreen)), isNull);
        },
      );

      testWidgets(
        'when Bring in is tapped on Home, pebble_sync typed in its Find, and the read then ends finding Sync v2, '
        'then its Find says 1 found.',
        (tester) async {
          // Made in the test, in its clock's zone, where it can end.
          final read = Completer<void>();
          backend.foundRead = read.future;
          await showBringInPageOnPhone(tester, backend);

          await tester.tap(railBringIn);
          await letBringInCome(tester);
          await typeInFind(tester, find.byType(BringInScreen), 'pebble_sync');
          backend.found = BringInPage.twoRepositories;
          read.complete();
          await letBringInCome(tester);

          expect(foundSaid(tester, find.byType(BringInScreen)), '1 found');
        },
      );
    },
  );

  group('Given chats at rest on the phone and no session found,', () {
    late FakeBackend backend;

    setUp(
      () => backend = BringInPage.backend(
        chats: ChatState.atRest,
        found: const [],
      ),
    );

    testWidgets(
      'when Bring in is tapped on Home, '
      'then a face at rest stands over No agents found, and its app bar counts none (L616).',
      (tester) async {
        await showBringInPageOnPhone(tester, backend);

        await tester.tap(railBringIn);
        await letBringInCome(tester);

        expect(
          (
            tester
                .widget<OnItsWayFace>(inBringIn(find.byType(OnItsWayFace)))
                .wait,
            inBringIn(find.textContaining('running')).evaluate().length,
          ),
          (const ViewNone('No agents found'), 0),
        );
      },
    );

    testWidgets(
      "when Bring in is tapped on Home, and the server's read of what runs goes on past half a second, "
      'then it says it is looking for your agents, and finds none yet (loading.md, No empty state before the view knows).',
      (tester) async {
        // Made in the test, in its clock's zone, where it can end.
        final read = Completer<void>();
        addTearDown(read.complete);
        backend.foundRead = read.future;
        await showBringInPageOnPhone(tester, backend);

        await tester.tap(railBringIn);
        await letBringInCome(tester);
        await tester.pump(onItsWayAfter);
        await tester.pump(motionLimit);

        expect(
          (
            inBringIn(find.text('Looking for your agents…')).evaluate().length,
            inBringIn(find.text('No agents found')).evaluate().length,
          ),
          (1, 0),
        );
      },
    );
  });

  group(
    'Given chats at rest on the phone and two sessions of kestrel found, none running,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = BringInPage.backend(
          chats: ChatState.atRest,
          found: [BringInPage.kestrelAtRest(2)],
        ),
      );

      testWidgets(
        'when Bring in is tapped on Home, '
        'then kestrel counts 2 more, its app bar says None running now, and no Bring in all shows (L616).',
        (tester) async {
          await showBringInPageOnPhone(tester, backend);

          await tester.tap(railBringIn);
          await letBringInCome(tester);

          expect(
            (
              inBringIn(find.text('2 more')).evaluate().length,
              inBringIn(find.text('None running now')).evaluate().length,
              inBringIn(find.textContaining('Bring in all')).evaluate().length,
            ),
            (1, 1, 0),
          );
        },
      );

      testWidgets('when Bring in and then 2 more under kestrel are tapped, '
          'then both show, each saying when it was last written (L616).', (
        tester,
      ) async {
        await showBringInPageOnPhone(tester, backend);
        await tester.tap(railBringIn);
        await letBringInCome(tester);

        await tester.tap(inBringIn(find.text('2 more')));
        await letBringInCome(tester);

        expect(
          [
            for (final name in foundRows(tester))
              '$name: ${foundLineOf(tester, name)}',
          ],
          [
            "kestrel's session 1: Claude · yesterday",
            "kestrel's session 2: Claude · 2 days ago",
          ],
        );
      });

      testWidgets(
        'when Bring in, 2 more under kestrel and Bring in on the first are tapped, '
        'then the server is asked to bring the first in (L616).',
        (tester) async {
          await showBringInPageOnPhone(tester, backend);
          await tester.tap(railBringIn);
          await letBringInCome(tester);
          await tester.tap(inBringIn(find.text('2 more')));
          await letBringInCome(tester);

          await tester.tap(
            inFoundRow("kestrel's session 1", find.text('Bring in')),
          );
          await letBringInCome(tester);

          expect(backend.bringIns.single.$1, 'kestrel-1');
        },
      );
    },
  );

  testWidgets(
    'Given chats at rest on the phone and one session of pebble_sync running beside nine that are not, '
    'when Bring in is tapped on Home, '
    'then the running one shows with its Bring in, 9 more under pebble_sync, its app bar saying 1 running in 1 repository.',
    (tester) async {
      await showBringInPageOnPhone(
        tester,
        BringInPage.backend(
          chats: ChatState.atRest,
          found: [BringInPage.pebbleSync],
        ),
      );

      await tester.tap(railBringIn);
      await letBringInCome(tester);

      expect(
        (
          foundRows(tester).join(', '),
          inBringIn(find.text('1 running in 1 repository')).evaluate().length,
          bringInButton('Bring in').evaluate().length,
          inBringIn(find.text('9 more')).evaluate().length,
        ),
        ('Sync v2: conflict resolution', 1, 1, 1),
      );
    },
  );
}

/// What [matching] finds in Bring in on the phone.
Finder inBringIn(Finder matching) =>
    find.descendant(of: find.byType(BringInScreen), matching: matching);

/// Bring in's ← on the phone.
Finder get bringInBack => find.descendant(
  of: find.byType(BringInScreen),
  matching: find.bySemanticsLabel('Back'),
);
