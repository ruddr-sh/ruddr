import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/found.dart';
import 'package:ruddr_flutter/src/shell/bring_in_view.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/shell/rail.dart';
import 'package:ruddr_flutter/src/widgets/avatar.dart';
import 'package:ruddr_flutter/src/widgets/beam.dart';
import 'package:ruddr_flutter/src/widgets/fold.dart';

import '../support/app.dart';
import '../support/bring_in.dart';
import '../support/fixtures.dart';
import '../support/list_find.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/system.dart';
import '../support/buttons.dart';

/// The rail's row of the chat named [name].
Finder railRowOf(String name) => find.descendant(
  of: find.byType(Rail),
  matching: find.byWidgetPredicate(
    (widget) => widget is ChatRow && widget.chat.name == name,
  ),
);

/// Clicks Bring in on the row of the session named [name], and lets what it
/// asked for come.
Future<void> bringInRow(WidgetTester tester, String name) async {
  await tester.tap(inFoundRow(name, find.text('Bring in')));
  await letBringInCome(tester);
}

/// Where the row of the session named [name] stands, down the window.
double topOf(WidgetTester tester, String name) =>
    tester.getTopLeft(foundRowOf(name)).dy;

/// How much of the row of the session named [name] shows as it folds: whole
/// at 1, none at 0.
double shownOf(WidgetTester tester, String name) {
  final fold = find
      .ancestor(of: foundRowOf(name), matching: find.byType(FoldTransition))
      .first;
  return tester.getSize(fold).height / tester.getSize(foundRowOf(name)).height;
}

/// The running sessions page 17 finds, as Bring in's list shows them.
final running = [
  'Design pages',
  "Review the server's pages",
  'Sync v2: conflict resolution',
  'Why the pool test flakes',
].join(', ');

/// Where the face of the session named [name] stands, across the window.
double faceLeftOf(WidgetTester tester, String name) =>
    tester.getTopLeft(inFoundRow(name, find.byType(Avatar))).dx;

void main() {
  group("Given a first start, no chat and page 17's sessions found,", () {
    late FakeBackend backend;

    setUp(() => backend = BringInPage.backend());

    testWidgets('when the app starts, '
        'then Bring in shows in the chat area, headed Your running agents.', (
      tester,
    ) async {
      await showBringInPage(tester, backend);

      expect(heading('Your running agents'), findsOneWidget);
    });

    testWidgets(
      'when the app starts, '
      "then its line says Ruddr found 4 running in 3 repositories, beside 27 sessions that aren't.",
      (tester) async {
        await showBringInPage(tester, backend);

        expect(
          find.descendant(
            of: bringInShown,
            matching: find.text(
              'Ruddr found 4 running in 3 repositories, beside 27 sessions '
              "that aren't. Bring only a few or all at once. You can always "
              'bring the others later if you need.',
            ),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'when the app starts, '
      "then its list holds kestrel's two, pebble_sync's one and Basalt upkeep's one, each repository's running ones alone.",
      (tester) async {
        await showBringInPage(tester, backend);

        expect(
          foundRows(tester).join(', '),
          [
            'Design pages',
            "Review the server's pages",
            'Sync v2: conflict resolution',
            'Why the pool test flakes',
          ].join(', '),
        );
      },
    );

    testWidgets('when the app starts, '
        'then each row says its agent, where it runs and how it stands.', (
      tester,
    ) async {
      await showBringInPage(tester, backend);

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
        [
          'Claude · herdr, terminal 4 · idle',
          'Codex · Orca, worktree review-pages · open',
          'Claude · Orca, worktree sync-v2 · busy',
          'Claude · a terminal, in a clone · idle',
        ].join(' | '),
      );
    });

    testWidgets(
      'when the app starts, '
      "then its foot says 27 more under their repositories, with Not now and Bring in all 4.",
      (tester) async {
        await showBringInPage(tester, backend);

        expect(
          (
            line: find
                .descendant(
                  of: bringInShown,
                  matching: find.text('27 more under their repositories'),
                )
                .evaluate()
                .length,
            notNow: bringInButton('Not now').evaluate().length,
            all: bringInButton('Bring in all 4').evaluate().length,
          ),
          (line: 1, notNow: 1, all: 1),
        );
      },
    );

    testWidgets(
      'when the app starts, '
      "then beside the list it says they stay Claude's and Codex's, plain sessions, nothing global changed.",
      (tester) async {
        await showBringInPage(tester, backend);

        expect(
          (
            head: find.text("STILL CLAUDE'S AND CODEX'S").evaluate().length,
            plain: find
                .textContaining('Plain sessions', findRichText: true)
                .evaluate()
                .isNotEmpty,
            global: find
                .textContaining('Nothing global changes', findRichText: true)
                .evaluate()
                .isNotEmpty,
          ),
          (head: 1, plain: true, global: true),
        );
      },
    );

    testWidgets(
      'when the app starts, '
      'then the rail says no chats yet, the agents brought in showing there.',
      (tester) async {
        await showBringInPage(tester, backend);

        expect(
          find.descendant(
            of: find.byType(Rail),
            matching: find.text(
              'No chats yet. The agents you bring in show here, each with '
              'the name and face you gave it.',
            ),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets('when you click Not now, '
        'then Bring in leaves the chat area.', (tester) async {
      await showBringInPage(tester, backend);

      await tester.tap(bringInButton('Not now'));
      await letBringInCome(tester);

      expect(bringInShown, findsNothing);
    });

    testWidgets(
      'when you click Bring in on Design pages, '
      'then the server is asked to bring design-pages in with no name of yours, its chat to follow its title.',
      (tester) async {
        await showBringInPage(tester, backend);

        await bringInRow(tester, 'Design pages');

        expect(
          backend.bringIns.map((each) => '$each').join(', '),
          '(design-pages, null, null)',
        );
      },
    );

    testWidgets('when you click Bring in on Design pages, '
        'then its row says it stops in herdr before it comes in.', (
      tester,
    ) async {
      await showBringInPage(tester, backend);

      await bringInRow(tester, 'Design pages');

      expect(
        inFoundRow(
          'Design pages',
          find.text('Stopping in herdr, then coming in'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('when you click Bring in on Design pages, '
        'then the heading reads Coming in, and Not now reads Done.', (
      tester,
    ) async {
      await showBringInPage(tester, backend);

      await bringInRow(tester, 'Design pages');

      expect(
        (
          heading: heading('Coming in').evaluate().length,
          done: bringInButton('Done').evaluate().length,
          notNow: bringInButton('Not now').evaluate().length,
        ),
        (heading: 1, done: 1, notNow: 0),
      );
    });

    testWidgets(
      'when you click Bring in on Design pages and it comes in, '
      'then its row says it is in, as chat 1, having stopped in herdr once idle.',
      (tester) async {
        await showBringInPage(tester, backend);
        await bringInRow(tester, 'Design pages');

        backend.comeIn(const ChatId(1));
        await letBringInCome(tester);

        expect(
          (
            said: inFoundRow(
              'Design pages',
              find.text('✓ Brought in, chat 1'),
            ).evaluate().length,
            line: foundLineOf(tester, 'Design pages'),
          ),
          (
            said: 1,
            line:
                'Claude · came in from herdr, terminal 4 · stopped there once '
                'idle, resumed here',
          ),
        );
      },
    );

    testWidgets('when you click Bring in on Sync v2, '
        'then its row says it is busy in Orca, in after its turn.', (
      tester,
    ) async {
      await showBringInPage(tester, backend);

      await bringInRow(tester, 'Sync v2: conflict resolution');

      expect(
        inFoundRow(
          'Sync v2: conflict resolution',
          find.text('Busy in Orca: comes in after its turn'),
        ),
        findsOneWidget,
      );
    });

    testWidgets("when you click Bring in on Review the server's pages, "
        'then its row says to close it in Orca and it comes in.', (
      tester,
    ) async {
      await showBringInPage(tester, backend);

      await bringInRow(tester, "Review the server's pages");

      expect(
        inFoundRow(
          "Review the server's pages",
          find.text('Close it in Orca and it comes in'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('when you click Bring in on Sync v2, '
        "then how it is coming ends where the other rows' Bring in ends.", (
      tester,
    ) async {
      await showBringInPage(tester, backend);

      await bringInRow(tester, 'Sync v2: conflict resolution');

      expect(
        tester
            .getRect(
              inFoundRow(
                'Sync v2: conflict resolution',
                find.text('Busy in Orca: comes in after its turn'),
              ),
            )
            .right,
        moreOrLessEquals(tester.getRect(bringInButton('Bring in').first).right),
      );
    });

    testWidgets(
      'when you click Bring in on Sync v2, '
      "then its chat's row in the rail says it is busy in Orca, in after its turn.",
      (tester) async {
        await showBringInPage(tester, backend);

        await bringInRow(tester, 'Sync v2: conflict resolution');

        expect(
          find.descendant(
            of: railRowOf('Sync v2: conflict resolution'),
            matching: find.text('Busy in Orca: comes in after its turn'),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets('when you click Bring in on Design pages and it comes in, '
        "then its chat's row in the rail says it came in from herdr.", (
      tester,
    ) async {
      await showBringInPage(tester, backend);
      await bringInRow(tester, 'Design pages');

      backend.comeIn(const ChatId(1));
      await letBringInCome(tester);

      expect(
        find.descendant(
          of: railRowOf('Design pages'),
          matching: find.text('Came in from herdr'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('when the app starts, '
        'then Bring in all 4 stands on the ink with round ends, as Send.', (
      tester,
    ) async {
      await showBringInPage(tester, backend);

      final all = bringInButton('Bring in all 4');
      expect(faceOf(tester, all), inkFace(paletteOf(tester, all)));
    });

    testWidgets('when you click Bring in all 4, '
        'then the server is asked to bring in each of the four.', (
      tester,
    ) async {
      await showBringInPage(tester, backend);

      await tester.tap(bringInButton('Bring in all 4'));
      await letBringInCome(tester);

      expect(backend.bringIns.map((each) => each.$1).toSet(), {
        'design-pages',
        'review-pages',
        'sync-v2',
        'pool-test',
      });
    });

    testWidgets('when you name Design pages Design and click its Bring in, '
        'then the server is asked to bring it in named Design.', (
      tester,
    ) async {
      await showBringInPage(tester, backend);

      await tester.tap(inFoundRow('Design pages', find.text('Design pages')));
      await tester.pump();
      await tester.enterText(
        inFoundRow('Design pages', find.byType(TextField)),
        'Design',
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      await bringInRow(tester, 'Design pages');

      expect(
        backend.bringIns.map((each) => '$each').join(', '),
        '(design-pages, Design, null)',
      );
    });

    testWidgets(
      'when you click Design pages, press Enter with nothing typed and click its Bring in, '
      'then the server is asked to bring it in with no name of yours, its chat to follow its title (L726).',
      (tester) async {
        await showBringInPage(tester, backend);

        await tester.tap(inFoundRow('Design pages', find.text('Design pages')));
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();
        await bringInRow(tester, 'Design pages');

        expect(
          backend.bringIns.map((each) => '$each').join(', '),
          '(design-pages, null, null)',
        );
      },
    );

    testWidgets(
      'when you click Design pages, type Design and click its Bring in with the field still open, '
      'then the server is asked to bring it in named Design (L726).',
      (tester) async {
        await showBringInPage(tester, backend);

        await tester.tap(inFoundRow('Design pages', find.text('Design pages')));
        await tester.pump();
        await tester.enterText(
          inFoundRow('Design pages', find.byType(TextField)),
          'Design',
        );
        await bringInRow(tester, 'Design pages');

        expect(
          backend.bringIns.map((each) => '$each').join(', '),
          '(design-pages, Design, null)',
        );
      },
    );

    testWidgets('when you click Design pages, type Design and press Escape, '
        'then its name stays Design pages.', (tester) async {
      await showBringInPage(tester, backend);

      await tester.tap(inFoundRow('Design pages', find.text('Design pages')));
      await tester.pump();
      await tester.enterText(
        inFoundRow('Design pages', find.byType(TextField)),
        'Design',
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();

      expect(
        (
          fields: inFoundRow(
            'Design pages',
            find.byType(TextField),
          ).evaluate().length,
          name: inFoundRow(
            'Design pages',
            find.text('Design pages'),
          ).evaluate().length,
        ),
        (fields: 0, name: 1),
      );
    });

    testWidgets('when you click Design pages, type Design and click away, '
        'then its name is Design.', (tester) async {
      await showBringInPage(tester, backend);

      await tester.tap(inFoundRow('Design pages', find.text('Design pages')));
      await tester.pump();
      await tester.enterText(
        inFoundRow('Design pages', find.byType(TextField)),
        'Design',
      );
      await tester.tap(heading('Your running agents'));
      await tester.pump();

      expect(
        (
          fields: inFoundRow(
            'Design pages',
            find.byType(TextField),
          ).evaluate().length,
          name: inFoundRow(
            'Design pages',
            find.text('Design'),
          ).evaluate().length,
        ),
        (fields: 0, name: 1),
      );
    });

    testWidgets(
      'when you name Design pages Design, empty its name again and click its Bring in, '
      'then the server is asked to bring it in with no name of yours.',
      (tester) async {
        await showBringInPage(tester, backend);
        await tester.tap(inFoundRow('Design pages', find.text('Design pages')));
        await tester.pump();
        await tester.enterText(
          inFoundRow('Design pages', find.byType(TextField)),
          'Design',
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();

        await tester.tap(inFoundRow('Design pages', find.text('Design')));
        await tester.pump();
        await tester.enterText(
          inFoundRow('Design pages', find.byType(TextField)),
          '',
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();
        await bringInRow(tester, 'Design pages');

        expect(
          backend.bringIns.map((each) => '$each').join(', '),
          '(design-pages, null, null)',
        );
      },
    );

    testWidgets(
      'when you click Bring in on Sync v2 and it comes in after its turn, '
      'then its row says it came in from Orca, resumed here after its turn.',
      (tester) async {
        await showBringInPage(tester, backend);
        await bringInRow(tester, 'Sync v2: conflict resolution');

        backend.comeIn(const ChatId(1));
        await letBringInCome(tester);

        expect(
          foundLineOf(tester, 'Sync v2: conflict resolution'),
          'Claude · came in from Orca, worktree sync-v2 · resumed here after '
          'its turn',
        );
      },
    );

    testWidgets(
      "when you click Bring in on Design pages and drop Review the server's pages onto it, "
      "then the server is asked to bring Review the server's pages in at once, as chat 1's member.",
      (tester) async {
        await showBringInPage(tester, backend);
        await bringInRow(tester, 'Design pages');

        await dragRowOnto(tester, "Review the server's pages", 'Design pages');
        await letBringInCome(tester);

        expect(
          backend.bringIns.map((each) => '$each').join(', '),
          '(design-pages, null, null), '
          '(review-pages, null, 1)',
        );
      },
    );

    testWidgets(
      "when you click kestrel's 5 more, "
      "then kestrel's five not running show under its running ones, each saying when it was last written.",
      (tester) async {
        await showBringInPage(tester, backend);

        await tester.tap(find.text('5 more'));
        await letBringInCome(tester);

        expect(
          (
            rows: foundRows(tester).take(7).join(', '),
            line: foundLineOf(tester, "kestrel's session 2"),
          ),
          (
            rows: [
              'Design pages',
              "Review the server's pages",
              "kestrel's session 1",
              "kestrel's session 2",
              "kestrel's session 3",
              "kestrel's session 4",
              "kestrel's session 5",
            ].join(', '),
            line: 'Claude · 2 days ago',
          ),
        );
      },
    );

    testWidgets(
      "when you drop Review the server's pages onto Design pages, "
      "then it stands under Design pages as its member, with no Bring in of its own.",
      (tester) async {
        await showBringInPage(tester, backend);

        await dragRowOnto(tester, "Review the server's pages", 'Design pages');
        await letBringInCome(tester);

        expect(
          (
            rows: foundRows(tester).take(2).join(', '),
            line: foundLineOf(tester, "Review the server's pages"),
            bringIns: inFoundRow(
              "Review the server's pages",
              find.text('Bring in'),
            ).evaluate().length,
          ),
          (
            rows: "Design pages, ↳ Review the server's pages",
            line: 'Codex · its member · open in Orca, worktree review-pages',
            bringIns: 0,
          ),
        );
      },
    );

    testWidgets(
      "when you drop Review the server's pages onto Design pages and click Design pages' Bring in, "
      "then the server is asked to bring Design pages in, and after it Review the server's pages as chat 1's member.",
      (tester) async {
        await showBringInPage(tester, backend);
        await dragRowOnto(tester, "Review the server's pages", 'Design pages');
        await letBringInCome(tester);

        await bringInRow(tester, 'Design pages');

        expect(
          backend.bringIns.map((each) => '$each').join(', '),
          '(design-pages, null, null), '
          '(review-pages, null, 1)',
        );
      },
    );

    testWidgets(
      "when you drop Review the server's pages onto Design pages and drag it back out onto the heading, "
      'then it stands alone again, with its own Bring in.',
      (tester) async {
        await showBringInPage(tester, backend);
        await dragRowOnto(tester, "Review the server's pages", 'Design pages');
        await letBringInCome(tester);

        await dragRowTo(
          tester,
          "Review the server's pages",
          tester.getCenter(heading('Your running agents')),
        );
        await letBringInCome(tester);

        expect(
          (
            rows: foundRows(tester).take(2).join(', '),
            bringIns: inFoundRow(
              "Review the server's pages",
              find.text('Bring in'),
            ).evaluate().length,
          ),
          (rows: "Design pages, Review the server's pages", bringIns: 1),
        );
      },
    );

    testWidgets(
      "when you drop Sync v2, pebble_sync's, onto Design pages, kestrel's, "
      'then it stays alone under pebble_sync.',
      (tester) async {
        await showBringInPage(tester, backend);

        await dragRowOnto(
          tester,
          'Sync v2: conflict resolution',
          'Design pages',
        );
        await letBringInCome(tester);

        expect(
          foundRows(tester).join(', '),
          [
            'Design pages',
            "Review the server's pages",
            'Sync v2: conflict resolution',
            'Why the pool test flakes',
          ].join(', '),
        );
      },
    );
  });

  testWidgets('Given a first start, Design pages brought in, '
      'when its chat ends before it comes in, with no status 20 s after launch, '
      'then its row says so, and not that it is in.', (tester) async {
    final backend = BringInPage.backend();
    await showBringInPage(tester, backend);
    await bringInRow(tester, 'Design pages');

    backend.chats = [
      for (final chat in backend.chats)
        chat.copyWith(
          comingIn: null,
          state: AgentState.stopped,
          stop: AgentStop.noStatus,
        ),
    ];
    await letBringInCome(tester);

    expect(
      (
        said: inFoundRow(
          'Design pages',
          find.text("It wasn't ready within 20 s"),
        ).evaluate().length,
        isIn: inFoundRow(
          'Design pages',
          find.text('✓ Brought in, chat 1'),
        ).evaluate().length,
      ),
      (said: 1, isIn: 0),
    );
  });

  group(
    'Given a first start, Design pages in as chat 1, and the server refusing every Bring in from then on,',
    () {
      late FakeBackend backend;

      setUp(() => backend = BringInPage.backend());

      testWidgets(
        "when you drop Review the server's pages onto Design pages, the server takes requests again and you click Bring in all 3, "
        "then the server is asked again to bring Review the server's pages in, as chat 1's member.",
        (tester) async {
          await showBringInPage(tester, backend);
          await bringInRow(tester, 'Design pages');
          backend.comeIn(const ChatId(1));
          await letBringInCome(tester);
          backend.bringInRefusal = const Refused('chat 1 is pausing');

          await dragRowOnto(
            tester,
            "Review the server's pages",
            'Design pages',
          );
          await letBringInCome(tester);
          backend.bringInRefusal = null;
          await tester.tap(bringInButton('Bring in all 3'));
          await letBringInCome(tester);

          expect(
            backend.bringIns
                .where((each) => each.$1 == 'review-pages')
                .map((each) => '$each')
                .join(', '),
            '(review-pages, null, 1), '
            '(review-pages, null, 1)',
          );
        },
      );

      testWidgets(
        "when you drop Review the server's pages onto Design pages, "
        'then its row says why it was refused, with a Bring in of its own again (L697).',
        (tester) async {
          await showBringInPage(tester, backend);
          await bringInRow(tester, 'Design pages');
          backend.comeIn(const ChatId(1));
          await letBringInCome(tester);
          backend.bringInRefusal = const Refused('chat 1 is pausing');

          await dragRowOnto(
            tester,
            "Review the server's pages",
            'Design pages',
          );
          await letBringInCome(tester);

          expect(
            (
              why: inFoundRow(
                "Review the server's pages",
                find.text('chat 1 is pausing'),
              ).evaluate().length,
              bringIns: inFoundRow(
                "Review the server's pages",
                find.text('Bring in'),
              ).evaluate().length,
            ),
            (why: 1, bringIns: 1),
          );
        },
      );
    },
  );

  testWidgets('Given a first start in a desktop window 800 wide, '
      'when Bring in shows, '
      'then it draws with nothing overflowing, its aside left out.', (
    tester,
  ) async {
    setWindowSize(tester, const Size(800, 800));
    await pumpApp(tester, backend: BringInPage.backend(), frame: FakeFrame());
    await letBringInCome(tester);
    final overflow = tester.takeException();

    expect(
      (
        overflow: overflow == null,
        shown: bringInShown.evaluate().length,
        aside: find.text("STILL CLAUDE'S AND CODEX'S").evaluate().length,
      ),
      (overflow: true, shown: 1, aside: 0),
    );
  });

  testWidgets('Given a first start in a desktop window 960 wide, '
      "when you click Bring in on Review the server's pages, "
      'then its row says to close it in Orca, with nothing overflowing.', (
    tester,
  ) async {
    setWindowSize(tester, const Size(960, 800));
    await pumpApp(tester, backend: BringInPage.backend(), frame: FakeFrame());
    await letBringInCome(tester);

    await bringInRow(tester, "Review the server's pages");
    final overflow = tester.takeException();

    expect(
      (
        overflow: overflow == null,
        said: inFoundRow(
          "Review the server's pages",
          find.text('Close it in Orca and it comes in'),
        ).evaluate().length,
      ),
      (overflow: true, said: 1),
    );
  });

  testWidgets(
    "Given a first start, kestrel's sessions in a repository with no project yet, "
    'when the app starts, '
    "then Design pages' face is drawn in slate's greys.",
    (tester) async {
      await showBringInPage(
        tester,
        BringInPage.backend(
          found: [
            FoundRepository(
              name: 'kestrel',
              folder: '~/code/kestrel-fresh',
              agents: [BringInPage.designPages],
            ),
          ],
        ),
      );

      final face = tester.widget<Avatar>(
        inFoundRow('Design pages', find.byType(Avatar)),
      );
      expect(listEquals(face.colors, AvatarPalettes.slate), isTrue);
    },
  );

  testWidgets(
    "Given a first start, a session with no title running in kestrel's folder, "
    'when the app starts, '
    "then its row is named after its folder, kestrel.",
    (tester) async {
      await showBringInPage(
        tester,
        BringInPage.backend(
          found: [
            FoundRepository(
              name: 'kestrel',
              folder: '~/code/kestrel',
              projectId: Projects.kestrel.id,
              agents: [
                FoundAgent(
                  kind: AgentKind.claude,
                  session: 'untitled',
                  folder: '~/code/kestrel',
                  lastActivityAt: BringInPage.drawnAt,
                  state: FoundState.idle,
                  seed: 'u1',
                ),
              ],
            ),
          ],
        ),
      );

      expect(
        find.descendant(
          of: find.byType(FoundRow),
          matching: find.text('kestrel'),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets("Given chats at rest and page 17's sessions found, "
      'when the app starts, '
      'then Bring in stays closed.', (tester) async {
    await showBringInPage(tester, BringInPage.backend(chats: ChatState.atRest));

    expect(bringInShown, findsNothing);
  });

  testWidgets("Given a first start, no chat and no session running, "
      'when the app starts, '
      'then Bring in stays closed.', (tester) async {
    await showBringInPage(
      tester,
      BringInPage.backend(
        found: [
          FoundRepository(
            name: 'kestrel',
            folder: '~/code/kestrel',
            projectId: Projects.kestrel.id,
            agents: BringInPage.resting('kestrel', '~/code/kestrel', 2),
          ),
        ],
      ),
    );

    expect(bringInShown, findsNothing);
  });

  testWidgets(
    "Given a first start, no chat, and the server's last read finding no session, "
    "when the app starts and the read its look started finds page 17's sessions, "
    'then Bring in opens by itself with them.',
    (tester) async {
      final read = Completer<void>();
      final backend = BringInPage.backend(found: [])..foundRead = read.future;
      await showBringInPage(tester, backend);

      backend.found = BringInPage.found;
      read.complete();
      await letBringInCome(tester);

      expect(foundRows(tester).join(', '), running);
    },
  );

  testWidgets(
    "Given a first start, no chat, and the server's last read finding Design pages running, alone, "
    'when the app starts and the read its look started finds it stopped, '
    'then Bring in stays closed.',
    (tester) async {
      final read = Completer<void>();
      final backend = BringInPage.backend(
        found: [
          FoundRepository(
            name: BringInPage.kestrel.name,
            folder: BringInPage.kestrel.folder,
            projectId: BringInPage.kestrel.projectId,
            agents: [BringInPage.designPages],
          ),
        ],
      )..foundRead = read.future;
      await showBringInPage(tester, backend);

      backend.found = [
        FoundRepository(
          name: BringInPage.kestrel.name,
          folder: BringInPage.kestrel.folder,
          projectId: BringInPage.kestrel.projectId,
          agents: [
            FoundAgent(
              kind: AgentKind.claude,
              session: BringInPage.designPages.session,
              folder: BringInPage.designPages.folder,
              title: BringInPage.designPages.title,
              lastActivityAt: BringInPage.designPages.lastActivityAt,
              state: FoundState.notRunning,
              seed: BringInPage.designPages.seed,
            ),
          ],
        ),
      ];
      read.complete();
      await letBringInCome(tester);

      expect(bringInShown, findsNothing);
    },
  );

  testWidgets('Given a first start, no chat, and no session found, '
      "when the app starts, the read its look started ends finding none, and a later read finds page 17's sessions, "
      'then Bring in stays closed.', (tester) async {
    final read = Completer<void>();
    final backend = BringInPage.backend(found: [])..foundRead = read.future;
    await showBringInPage(tester, backend);

    read.complete();
    await letBringInCome(tester);
    backend.found = BringInPage.found;
    await letBringInCome(tester);

    expect(bringInShown, findsNothing);
  });

  testWidgets(
    "Given a first start, pebble_sync's Sync v2 running and one of its sessions not running in Orca's worktree radar, "
    "when you click pebble_sync's 1 more, "
    'then the one not running says Orca, worktree radar, and when it was last written.',
    (tester) async {
      await showBringInPage(
        tester,
        BringInPage.backend(
          found: [
            FoundRepository(
              name: Projects.pebbleSync.name,
              folder: Projects.pebbleSync.folder,
              projectId: Projects.pebbleSync.id,
              agents: [
                BringInPage.syncV2,
                FoundAgent(
                  kind: AgentKind.claude,
                  session: 'radar-layer',
                  folder: '~/orca/worktrees/radar',
                  via: FoundVia.worktree,
                  title: 'Draw the radar layer',
                  lastActivityAt: BringInPage.drawnAt.subtract(
                    const Duration(days: 2),
                  ),
                  state: FoundState.notRunning,
                  place: FoundPlace.orca,
                  placeName: 'radar',
                  seed: 'a7rd',
                ),
              ],
            ),
          ],
        ),
      );

      await tester.tap(find.text('1 more'));
      await letBringInCome(tester);

      expect(
        foundLineOf(tester, 'Draw the radar layer'),
        'Claude · Orca, worktree radar · 2 days ago',
      );
    },
  );

  group("Given chats at rest and page 17's sessions found,", () {
    late FakeBackend backend;

    setUp(() => backend = BringInPage.backend(chats: ChatState.atRest));

    testWidgets(
      'when you click Bring in beside +, '
      'then Bring in shows what the server finds now, headed Your running agents.',
      (tester) async {
        await showBringInPage(tester, backend);

        await tester.tap(railBringIn);
        await letBringInCome(tester);

        expect(
          (
            heading: heading('Your running agents').evaluate().length,
            looks: backend.foundLooks,
          ),
          (heading: 1, looks: 1),
        );
      },
    );

    testWidgets(
      'when you click Bring in beside + and click Retry fix in the rail, '
      'then Bring in leaves, and Retry fix shows.',
      (tester) async {
        await showBringInPage(tester, backend);
        await tester.tap(railBringIn);
        await letBringInCome(tester);

        await tester.tap(railRowOf('Retry fix'));
        await letBringInCome(tester);

        expect(
          (
            shown: bringInShown.evaluate().length,
            chat: inChatArea('Retry fix').evaluate().isNotEmpty,
          ),
          (shown: 0, chat: true),
        );
      },
    );
  });

  group('Given a first start, Bring in shown,', () {
    late FakeBackend backend;

    setUp(() => backend = BringInPage.backend());

    testWidgets(
      'when you click Bring in on Design pages and half a short motion passes, '
      'then its Bring in is fading out as how it is coming fades in.',
      (tester) async {
        await showBringInPage(tester, backend);

        await tester.tap(inFoundRow('Design pages', find.text('Bring in')));
        await tester.pump();
        await tester.pump();
        await tester.pump(midMotion);

        final button = opacityOf(
          tester,
          inFoundRow('Design pages', find.text('Bring in')),
        );
        final said = opacityOf(
          tester,
          inFoundRow(
            'Design pages',
            find.text('Stopping in herdr, then coming in'),
          ),
        );
        expect(
          (button: button > 0 && button < 1, said: said > 0 && said < 1),
          (button: true, said: true),
        );
      },
    );

    testWidgets(
      "when you click Bring in on Design pages and motion.md's limit passes, "
      'then how it is coming stands alone at its end.',
      (tester) async {
        await showBringInPage(tester, backend);

        await tester.tap(inFoundRow('Design pages', find.text('Bring in')));
        await tester.pump();
        await tester.pump();
        await tester.pump(motionLimit);
        await tester.pump();

        expect(
          (
            buttons: inFoundRow(
              'Design pages',
              find.text('Bring in'),
            ).evaluate().length,
            said: opacityOf(
              tester,
              inFoundRow(
                'Design pages',
                find.text('Stopping in herdr, then coming in'),
              ),
            ),
          ),
          (buttons: 0, said: 1.0),
        );
      },
    );

    testWidgets(
      "when you drop Design pages onto Review the server's pages and half a short motion passes, "
      "then Review the server's pages is gliding up into its place.",
      (tester) async {
        await showBringInPage(tester, backend);
        final before = topOf(tester, "Review the server's pages");

        await dragRowOnto(tester, 'Design pages', "Review the server's pages");
        await tester.pump(midMotion);
        final midway = topOf(tester, "Review the server's pages");
        await letBringInCome(tester);
        final after = topOf(tester, "Review the server's pages");

        expect(
          (moves: after < before, between: midway < before && midway > after),
          (moves: true, between: true),
        );
      },
    );

    testWidgets(
      "when you drop Design pages onto Review the server's pages and motion.md's limit passes, "
      "then Review the server's pages stands in its place, gliding no more.",
      (tester) async {
        await showBringInPage(tester, backend);
        final before = topOf(tester, "Review the server's pages");

        await dragRowOnto(tester, 'Design pages', "Review the server's pages");
        await tester.pump(motionLimit);
        await tester.pump();
        final atLimit = topOf(tester, "Review the server's pages");
        await letBringInCome(tester);
        final later = topOf(tester, "Review the server's pages");

        expect(
          (moved: atLimit < before, still: atLimit == later),
          (moved: true, still: true),
        );
      },
    );

    testWidgets(
      "when you click kestrel's 5 more and half a short motion passes, "
      'then pebble_sync is gliding down as they open in.',
      (tester) async {
        await showBringInPage(tester, backend);
        final before = topOf(tester, 'Sync v2: conflict resolution');

        await tester.tap(find.text('5 more'));
        await tester.pump();
        await tester.pump(midMotion);
        final midway = topOf(tester, 'Sync v2: conflict resolution');
        await letBringInCome(tester);
        final after = topOf(tester, 'Sync v2: conflict resolution');

        expect(
          (moves: after > before, between: midway > before && midway < after),
          (moves: true, between: true),
        );
      },
    );

    testWidgets("when you click kestrel's 5 more and motion.md's limit passes, "
        'then pebble_sync stands under them, gliding no more.', (tester) async {
      await showBringInPage(tester, backend);
      final before = topOf(tester, 'Sync v2: conflict resolution');

      await tester.tap(find.text('5 more'));
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pump();
      final atLimit = topOf(tester, 'Sync v2: conflict resolution');
      await letBringInCome(tester);
      final later = topOf(tester, 'Sync v2: conflict resolution');

      expect(
        (moved: atLimit > before, still: atLimit == later),
        (moved: true, still: true),
      );
    });

    testWidgets(
      "when you drop Review the server's pages onto Design pages and half a short motion passes, "
      "then its face is gliding in under Design pages.",
      (tester) async {
        await showBringInPage(tester, backend);
        final before = faceLeftOf(tester, "Review the server's pages");

        await dragRowOnto(tester, "Review the server's pages", 'Design pages');
        await tester.pump(midMotion);
        final midway = faceLeftOf(tester, "Review the server's pages");
        await letBringInCome(tester);
        final after = faceLeftOf(tester, "Review the server's pages");

        expect(
          (moves: after > before, between: midway > before && midway < after),
          (moves: true, between: true),
        );
      },
    );

    testWidgets(
      "when you drop Review the server's pages onto Design pages and motion.md's limit passes, "
      "then its face stands at its member's place, gliding no more.",
      (tester) async {
        await showBringInPage(tester, backend);
        final before = faceLeftOf(tester, "Review the server's pages");

        await dragRowOnto(tester, "Review the server's pages", 'Design pages');
        await tester.pump(motionLimit);
        await tester.pump();
        final atLimit = faceLeftOf(tester, "Review the server's pages");
        await letBringInCome(tester);
        final later = faceLeftOf(tester, "Review the server's pages");

        expect(
          (moved: atLimit > before, still: atLimit == later),
          (moved: true, still: true),
        );
      },
    );

    testWidgets(
      "when you click kestrel's 5 more twice and half a short motion passes, "
      "then kestrel's sessions are folding away where they stood.",
      (tester) async {
        await showBringInPage(tester, backend);
        await tester.tap(find.text('5 more'));
        await letBringInCome(tester);

        await tester.tap(find.text('5 more'));
        await tester.pump();
        await tester.pump(midMotion);
        final shown = shownOf(tester, "kestrel's session 1");

        expect(shown > 0 && shown < 1, isTrue);
      },
    );

    testWidgets(
      "when you click kestrel's 5 more twice and motion.md's limit passes, "
      "then kestrel's sessions are gone, the running ones staying.",
      (tester) async {
        await showBringInPage(tester, backend);
        await tester.tap(find.text('5 more'));
        await letBringInCome(tester);

        await tester.tap(find.text('5 more'));
        await tester.pump();
        await tester.pump(motionLimit);
        await tester.pump();

        expect(foundRows(tester).join(', '), running);
      },
    );

    testWidgets(
      'when a newer read finds Fix the flaky test, started since in kestrel, idle in a terminal of yours, '
      'then its row shows last under kestrel, with no second look (L616).',
      (tester) async {
        await showBringInPage(tester, backend);

        backend.found = [
          FoundRepository(
            name: BringInPage.kestrel.name,
            folder: BringInPage.kestrel.folder,
            projectId: BringInPage.kestrel.projectId,
            agents: [BringInPage.flakyTest, ...BringInPage.kestrel.agents],
          ),
          BringInPage.pebbleSync,
          BringInPage.basalt,
        ];
        await letBringInCome(tester);

        expect(
          (rows: foundRows(tester).join(', '), looks: backend.foundLooks),
          (
            rows: [
              'Design pages',
              "Review the server's pages",
              'Fix the flaky test',
              'Sync v2: conflict resolution',
              'Why the pool test flakes',
            ].join(', '),
            looks: 1,
          ),
        );
      },
    );

    testWidgets(
      'when a newer read finds Fix the flaky test, started since in kestrel, and half a short motion passes, '
      "then its row is opening in at kestrel's end as Sync v2 glides down.",
      (tester) async {
        await showBringInPage(tester, backend);
        final before = topOf(tester, 'Sync v2: conflict resolution');

        backend.found = [
          FoundRepository(
            name: BringInPage.kestrel.name,
            folder: BringInPage.kestrel.folder,
            projectId: BringInPage.kestrel.projectId,
            agents: [BringInPage.flakyTest, ...BringInPage.kestrel.agents],
          ),
          BringInPage.pebbleSync,
          BringInPage.basalt,
        ];
        await tester.pump();
        await tester.pump();
        await tester.pump(midMotion);
        final opening = shownOf(tester, 'Fix the flaky test');
        final midway = topOf(tester, 'Sync v2: conflict resolution');
        await letBringInCome(tester);
        final after = topOf(tester, 'Sync v2: conflict resolution');

        expect(
          (
            opening: opening > 0 && opening < 1,
            between: midway > before && midway < after,
          ),
          (opening: true, between: true),
        );
      },
    );

    testWidgets(
      'when you click Bring in on Design pages and a newer read leaves it, as it is coming in, '
      'then its row stays at its place, saying how it is coming.',
      (tester) async {
        await showBringInPage(tester, backend);

        await bringInRow(tester, 'Design pages');
        backend.found = BringInPage.found;
        await letBringInCome(tester);

        expect(
          (
            rows: foundRows(tester).join(', '),
            said: inFoundRow(
              'Design pages',
              find.text('Stopping in herdr, then coming in'),
            ).evaluate().length,
          ),
          (rows: running, said: 1),
        );
      },
    );
  });

  group('Given reduced motion and a first start, Bring in shown,', () {
    late FakeBackend backend;

    setUp(() => backend = BringInPage.backend());

    testWidgets(
      "when you drop Review the server's pages onto Design pages and a frame passes, "
      "then its face stands at its member's place at once.",
      (tester) async {
        setReducedMotion(tester);
        await showBringInPage(tester, backend);
        final before = faceLeftOf(tester, "Review the server's pages");

        await dragRowOnto(tester, "Review the server's pages", 'Design pages');
        await tester.pump();
        final atOnce = faceLeftOf(tester, "Review the server's pages");
        await letBringInCome(tester);
        final later = faceLeftOf(tester, "Review the server's pages");

        expect(
          (moved: atOnce > before, still: atOnce == later),
          (moved: true, still: true),
        );
      },
    );

    testWidgets("when you click kestrel's 5 more twice and a frame passes, "
        "then kestrel's sessions are gone at once.", (tester) async {
      setReducedMotion(tester);
      await showBringInPage(tester, backend);
      await tester.tap(find.text('5 more'));
      await letBringInCome(tester);

      await tester.tap(find.text('5 more'));
      await tester.pump();
      await tester.pump();

      expect(foundRows(tester).join(', '), running);
    });

    testWidgets('when you click Bring in on Design pages and a frame passes, '
        'then how it is coming stands alone at its end at once.', (
      tester,
    ) async {
      setReducedMotion(tester);
      await showBringInPage(tester, backend);

      await tester.tap(inFoundRow('Design pages', find.text('Bring in')));
      await tester.pump();
      await tester.pump();
      await tester.pump();

      expect(
        (
          buttons: inFoundRow(
            'Design pages',
            find.text('Bring in'),
          ).evaluate().length,
          said: opacityOf(
            tester,
            inFoundRow(
              'Design pages',
              find.text('Stopping in herdr, then coming in'),
            ),
          ),
        ),
        (buttons: 0, said: 1.0),
      );
    });

    testWidgets(
      "when you drop Design pages onto Review the server's pages and a frame passes, "
      "then Review the server's pages stands in its place at once.",
      (tester) async {
        setReducedMotion(tester);
        await showBringInPage(tester, backend);
        final before = topOf(tester, "Review the server's pages");

        await dragRowOnto(tester, 'Design pages', "Review the server's pages");
        await tester.pump();
        final atOnce = topOf(tester, "Review the server's pages");
        await letBringInCome(tester);
        final later = topOf(tester, "Review the server's pages");

        expect(
          (moved: atOnce < before, still: atOnce == later),
          (moved: true, still: true),
        );
      },
    );

    testWidgets("when you click kestrel's 5 more and a frame passes, "
        'then pebble_sync stands under them at once.', (tester) async {
      setReducedMotion(tester);
      await showBringInPage(tester, backend);
      final before = topOf(tester, 'Sync v2: conflict resolution');

      await tester.tap(find.text('5 more'));
      await tester.pump();
      await tester.pump();
      final atOnce = topOf(tester, 'Sync v2: conflict resolution');
      await letBringInCome(tester);
      final later = topOf(tester, 'Sync v2: conflict resolution');

      expect(
        (moved: atOnce > before, still: atOnce == later),
        (moved: true, still: true),
      );
    });

    testWidgets(
      'when a newer read finds Fix the flaky test, started since in kestrel, and a frame passes, '
      'then its row stands whole at its place at once.',
      (tester) async {
        setReducedMotion(tester);
        await showBringInPage(tester, backend);

        backend.found = [
          FoundRepository(
            name: BringInPage.kestrel.name,
            folder: BringInPage.kestrel.folder,
            projectId: BringInPage.kestrel.projectId,
            agents: [BringInPage.flakyTest, ...BringInPage.kestrel.agents],
          ),
          BringInPage.pebbleSync,
          BringInPage.basalt,
        ];
        await tester.pump();
        await tester.pump();

        expect(shownOf(tester, 'Fix the flaky test'), 1);
      },
    );
  });

  testWidgets(
    'Given a first start, Design pages brought in, and Bring in left with Done, '
    'when you click Bring in beside +, '
    'then Design pages is no longer listed.',
    (tester) async {
      final backend = BringInPage.backend();
      await showBringInPage(tester, backend);
      await bringInRow(tester, 'Design pages');
      await tester.tap(bringInButton('Done'));
      await letBringInCome(tester);

      await tester.tap(railBringIn);
      await letBringInCome(tester);

      expect(
        foundRows(tester).join(', '),
        "Review the server's pages, Sync v2: conflict resolution, "
        'Why the pool test flakes',
      );
    },
  );

  testWidgets(
    "Given chats at rest, page 17's sessions found, and the server's first read of them slow, "
    'when you click Bring in beside + and a minute passes, '
    "then it reads Looking for your agents… and not that it couldn't look.",
    (tester) async {
      final firstRead = Completer<void>();
      final backend = BringInPage.backend(chats: ChatState.atRest)
        ..foundWait.add(firstRead.future);
      await showBringInPage(tester, backend);

      await tester.tap(railBringIn);
      await tester.pump();
      await tester.pump(const Duration(minutes: 1));

      expect(
        (
          reading: find.text('Looking for your agents…').evaluate().length,
          failed: find.text("Couldn't look for your agents").evaluate().length,
        ),
        (reading: 1, failed: 0),
      );
    },
  );

  testWidgets(
    "Given chats at rest, page 17's sessions found, and the server's first read of them slow, "
    'when you click Bring in beside +, a minute passes and the first read then ends, '
    "then it lists page 17's running sessions.",
    (tester) async {
      final firstRead = Completer<void>();
      final backend = BringInPage.backend(chats: ChatState.atRest)
        ..foundWait.add(firstRead.future);
      await showBringInPage(tester, backend);

      await tester.tap(railBringIn);
      await tester.pump();
      await tester.pump(const Duration(minutes: 1));
      firstRead.complete();
      await letBringInCome(tester);

      expect(foundRows(tester).join(', '), running);
    },
  );

  group(
    "Given Bring in with two repositories found, kestrel's Design pages and Review the server's pages, and pebble_sync's Sync v2, none at rest,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = BringInPage.backend(found: BringInPage.twoRepositories),
      );

      testWidgets(
        'when the app starts, '
        "then its Find stands first in its list, over kestrel's heading (doors/p1 A).",
        (tester) async {
          await showBringInPage(tester, backend);

          expect(
            tester.getRect(findIn(bringInShown)).bottom,
            lessThanOrEqualTo(tester.getRect(heading('kestrel')).top),
          );
        },
      );

      testWidgets(
        'when pebble_sync is typed in its Find, '
        "then its list holds pebble_sync's Sync v2 alone, kestrel's heading gone (doors/p1 A).",
        (tester) async {
          await showBringInPage(tester, backend);

          await typeInFind(tester, bringInShown, 'pebble_sync');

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
        await showBringInPage(tester, backend);

        await typeInFind(tester, bringInShown, 'pebble_sync');

        expect(foundSaid(tester, bringInShown), '1 found');
      });

      testWidgets(
        'when server is typed in its Find, '
        "then its list holds kestrel's Review the server's pages alone, under kestrel's heading.",
        (tester) async {
          await showBringInPage(tester, backend);

          await typeInFind(tester, bringInShown, 'server');

          expect(
            (
              rows: foundRows(tester).join(', '),
              kestrel: heading('kestrel').evaluate().length,
            ),
            (rows: "Review the server's pages", kestrel: 1),
          );
        },
      );
    },
  );

  group(
    "Given a first start, page 17's sessions found, kestrel's five at rest folded under its heading,",
    () {
      late FakeBackend backend;

      setUp(() => backend = BringInPage.backend());

      testWidgets(
        "when kestrel's session 2 is typed in its Find, "
        'then its list holds that session alone, unfolded under kestrel, as Find opens what it finds.',
        (tester) async {
          await showBringInPage(tester, backend);

          await typeInFind(tester, bringInShown, "kestrel's session 2");

          expect(foundRows(tester).join(', '), "kestrel's session 2");
        },
      );
    },
  );

  group(
    "Given Bring in with kestrel's Design pages, Review the server's pages and Fix the flaky test found, the last two dropped onto Design pages as its members,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = BringInPage.backend(
          found: [
            FoundRepository(
              name: BringInPage.kestrel.name,
              folder: BringInPage.kestrel.folder,
              projectId: BringInPage.kestrel.projectId,
              agents: [
                BringInPage.designPages,
                BringInPage.reviewPages,
                BringInPage.flakyTest,
              ],
            ),
          ],
        ),
      );

      testWidgets(
        'when server is typed in its Find, '
        "then its list holds Review the server's pages under Design pages, its team's other member gone, as a chat list's Find keeps a team (L391).",
        (tester) async {
          await showBringInPage(tester, backend);
          await dragRowOnto(
            tester,
            "Review the server's pages",
            'Design pages',
          );
          await settle(tester);
          await dragRowOnto(tester, 'Fix the flaky test', 'Design pages');
          await settle(tester);

          await typeInFind(tester, bringInShown, 'server');

          expect(foundRows(tester), [
            'Design pages',
            "↳ Review the server's pages",
          ]);
        },
      );

      testWidgets('when server is typed in its Find, '
          "then its Find says 1 found, Design pages over it aside.", (
        tester,
      ) async {
        await showBringInPage(tester, backend);
        await dragRowOnto(tester, "Review the server's pages", 'Design pages');
        await settle(tester);
        await dragRowOnto(tester, 'Fix the flaky test', 'Design pages');
        await settle(tester);

        await typeInFind(tester, bringInShown, 'server');

        expect(foundSaid(tester, bringInShown), '1 found');
      });
    },
  );
}
