import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;
import 'package:ruddr_flutter/src/shell/draft_sync.dart' show draftPause;

import '../support/app.dart';
import '../support/begun.dart';
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart';
import '../support/fixtures.dart';
import '../support/goals.dart';
import '../support/handed_view.dart';
import '../support/issue_threads.dart';
import '../support/motion.dart' show motionLimit, settle;
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/semantics.dart';
import '../support/shortcuts.dart' show typeInComposer;
import '../support/thread_fixtures.dart';
import '../support/threads.dart';
import 'agent_card_test.dart' show openRoles, roleValueOf;
import 'begun_stays_test.dart' show newThreadHolds, ruleStands;
import 'composer_test.dart' show written;
import 'decision_foot_test.dart' show p8B, pinTo;
import 'new_chat_roles_test.dart' show choose, runsOn;
import 'goal_box_test.dart' show click, openSearch;
import 'not_sent_in_every_box_test.dart' show newThreadFields;
import 'page_pane_test.dart' show pageWords, ruleClicked;
import 'staged_test.dart' show pressCtrlS;
import 'start_new_chat_test.dart' show opensOn;
import 'up_one_level_test.dart' show pressEscape;

// What stands beside the words you've begun stays with them over a quit
// (A533): a new chat's picks, a decision's options and pin, and what a new
// note is on, unless you closed its card with Escape.

void main() {
  readsSemantics();

  group(
    'Given a new chat in Larch, Reviewer chosen on its card and no word in its box,',
    () {
      late FakeBackend backend;
      late FakeHandedView kept;
      late Device desktop;

      setUp(() {
        backend = FakeBackend(
          chats: ChatState.atRest,
          projects: Projects.all,
          roleFiles: FakeBackend.shippedRoles,
        );
        kept = FakeHandedView();
        desktop = Device();
      });

      Future<void> start(WidgetTester tester) =>
          startRuddr(tester, backend, kept: kept, overrides: desktop.start);

      /// Opens a new chat from Search, in Larch, and picks Reviewer, whose
      /// file names Codex.
      Future<void> pickReviewer(WidgetTester tester) async {
        await start(tester);
        await showChat(tester, ChatState.search.id);
        await tapPlus(tester);
        await tester.pump(motionLimit);
        await tester.pump();
        await openRoles(tester);
        await choose(tester, 'Reviewer');
      }

      testWidgets('when you quit Ruddr and open it again, '
          'then it opens on the new chat, on Reviewer and Codex, in Larch.', (
        tester,
      ) async {
        await pickReviewer(tester);

        await closeRuddr(tester);
        await start(tester);

        expect(
          (roleValueOf(tester), runsOn(tester), opensOn(tester).newChatIn),
          ('Reviewer', AgentKind.codex, 'Larch'),
        );
      });
    },
  );

  group(
    'Given Search, "Capture B in dark" in its box as a goal, both kept,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          chats: ChatState.atRest,
          projects: Projects.all,
          threads: {ChatState.search.id: ChatState.searchThread},
        );
      });

      Future<void> writeTheGoal(WidgetTester tester) async {
        await openSearch(tester, backend);
        await click(tester, goalButton);
        await click(tester, find.text('Set a goal'));
        await typeInComposer(tester, 'Capture B in dark');
        await tester.pump(draftPause);
        await settle(tester);
      }

      testWidgets(
        'when you take the goal off, quit Ruddr and open Search again, '
        'then its box holds the words as a message.',
        (tester) async {
          await writeTheGoal(tester);
          await click(tester, backToMessage);
          await tester.pump(draftPause);
          await settle(tester);

          await closeRuddr(tester);
          await openSearch(tester, backend);
          await settle(tester);

          expect(
            (written(tester), aimChip('Goal').evaluate().length),
            ('Capture B in dark', 0),
          );
        },
      );

      testWidgets(
        'when you take the goal off, stage the words and bring them back, '
        'then the box holds them as a message.',
        (tester) async {
          await writeTheGoal(tester);
          await click(tester, backToMessage);

          await pressCtrlS(tester);
          await settle(tester);
          await pressCtrlS(tester);
          await settle(tester);

          expect(
            (written(tester), aimChip('Goal').evaluate().length),
            ('Capture B in dark', 0),
          );
        },
      );
    },
  );

  group('Given P8 in the side panel,', () {
    late FakeBackend backend;
    late Device desktop;

    setUp(() {
      backend = DecisionsPage.backend();
      desktop = Device();
    });

    Future<void> showP8(WidgetTester tester) => showDecision(
      tester,
      backend,
      DecisionsPage.p8.id,
      overrides: desktop.start,
    );

    testWidgets(
      'when you pick B, write "Beside it.", quit Ruddr and open P8 again, '
      'then its foot offers Answer B, your words in its box.',
      (tester) async {
        await showP8(tester);
        await tester.tap(optionOf('B. $p8B'));
        await settle(tester);
        await type(tester, decisionWords, 'Beside it.');

        await closeRuddr(tester);
        await showP8(tester);

        expect(
          (
            footButton('Answer B').evaluate().length,
            heldIn(tester, decisionWords),
          ),
          (1, 'Beside it.'),
        );
      },
    );

    testWidgets(
      "when you pin a note to B, write \"Beside it.\", quit Ruddr and open P8 again, "
      'then its pin reads B.',
      (tester) async {
        await showP8(tester);
        await pinTo(tester, 'B · $p8B');
        await type(tester, decisionWords, 'Beside it.');

        await closeRuddr(tester);
        await showP8(tester);

        expect(wordsIn(tester, footPin), ['B']);
      },
    );
  });

  group(
    "Given a new note on the rule of Design pages' page, \"Too hard for real projects?\" written in it, its card closed with Escape,",
    () {
      late FakeBackend backend;
      late Device desktop;

      setUp(() {
        backend = PagesPage.backend();
        desktop = Device();
      });

      Future<FakePageWeb> openIt(WidgetTester tester) async {
        final web = FakePageWeb();
        await startWithPage(tester, backend, web, overrides: desktop.start);
        await openPageIn(tester);
        return web;
      }

      Future<void> writeAndEscape(WidgetTester tester) async {
        final web = await openIt(tester);
        web.shown.tell(ruleClicked());
        await letPageSettle(tester);
        await type(tester, pageWords, 'Too hard for real projects?');
        await pressEscape(tester);
        await letPageSettle(tester);
      }

      testWidgets('when you quit Ruddr and open the page again, '
          'then no new note is open on it.', (tester) async {
        await writeAndEscape(tester);

        await closeRuddr(tester);
        final web = await openIt(tester);
        ruleStands(web);
        await letPageSettle(tester);

        expect(pageWords, findsNothing);
      });

      testWidgets(
        'when you quit Ruddr, open the page again and click the rule for a new note, '
        'then its box holds the words.',
        (tester) async {
          await writeAndEscape(tester);

          await closeRuddr(tester);
          final web = await openIt(tester);
          web.shown.tell(ruleClicked());
          await letPageSettle(tester);

          expect(heldIn(tester, pageWords), 'Too hard for real projects?');
        },
      );
    },
  );

  testWidgets(
    "Given a new note on socket path is too long in quayside's comment on harbor's #6150, \"Which berth hits it?\" just typed in it, "
    'when you quit Ruddr and open the issue again, '
    'then its card is open on those words, holding yours.',
    (tester) async {
      final backend = backendOn();
      final desktop = Device();
      await openLocalDatabase(tester, backend, overrides: desktop.start);
      await noteOnWords(tester, 'socket path is too long');
      await type(tester, marginField, 'Which berth hits it?');

      await closeRuddr(tester);
      await openLocalDatabase(tester, backend, overrides: desktop.start);
      await settle(tester);

      expect(
        (heldIn(tester, marginField), marksInIssue(tester).length),
        ('Which berth hits it?', 1),
      );
    },
  );

  testWidgets(
    "Given Design pages' Threads on the phone, a new thread titled Round 5 with \"What waits for round 5?\" just typed in its box, "
    'when Android ends Ruddr and you open its Threads again, '
    'then the box holds the title and the words.',
    (tester) async {
      final backend = Threaded.backend();
      final phone = Device();
      await startThreadedPhone(tester, backend, overrides: phone.start);
      await goThrough(tester, PanelKind.threads);
      await settle(tester);
      await type(tester, newThreadFields.first, 'Round 5');
      await type(tester, newThreadFields.last, 'What waits for round 5?');

      await androidEndsRuddr(tester);
      await startThreadedPhone(tester, backend, overrides: phone.start);
      await goThrough(tester, PanelKind.threads);
      await settle(tester);

      expect(newThreadHolds(tester), ['Round 5', 'What waits for round 5?']);
    },
  );
}
