import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/issues.dart' show IssueTab;
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart' show pageWebProvider;
import 'package:ruddr_flutter/src/shell/review_post.dart' show PostReviewSheet;
import 'package:ruddr_flutter/src/shell/staged_tab.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart' show MenuPanel;
import 'package:url_launcher/url_launcher.dart' show LaunchMode;

import '../support/agents_page_fixtures.dart';
import '../support/app.dart';
import '../support/captures.dart' show setDesktopDrawingSize;
import '../support/chat_menu.dart' show railRowOf, showAgentsPage;
import '../support/fixtures.dart';
import '../support/issues.dart';
import '../support/key_stops.dart';
import '../support/links.dart';
import '../support/menu_keys.dart' show keyboardOn, pressInMenu;
import '../support/motion.dart' show settle;
import '../support/pages.dart' show FakePageWeb;
import '../support/pull_requests.dart';
import '../support/semantics.dart';
import '../support/state_strip.dart' show restMouseOn;
import '../support/unposted.dart';
import 'copy_test.dart' show copyOf, copyShown;
import 'goal_box_test.dart' show openSearch;
import 'staged_test.dart' show codex, efforts, listed, searchStaging, stack;
import 'team_lines_test.dart' show clipboardOf;

// → goes in a list's row, through its own buttons and links, and ← back
// (navigation.md, *Tab reaches every button*; A690), on the desktop: a
// message, a PR, an issue, an unposted draft and a staged message. The rule
// itself is in ../widgets/key_stops_test.dart, a tablet's rows in
// ../phone/keys_in_rows_test.dart.

/// Your question in Search, and its agent's answer, with a link.
const asked = 'Where are the notes?';
const answered = 'In [the notes](https://harbor.example/notes) of today.';

List<ThreadItem> askedAndAnswered() => [
  YourMessage(id: 'asked', at: DateTime(2026, 11, 6, 14, 28), text: asked),
  AgentMessage(
    id: 'answered',
    messageId: 'answer',
    at: DateTime(2026, 11, 6, 14, 29),
    text: answered,
  ),
];

void main() {
  readsSemantics();

  group(
    "Given Search's newest message, its agent's with one link, and the keyboard on it,",
    () {
      late FakePageWeb web;

      setUp(() => web = FakePageWeb());

      Future<void> show(WidgetTester tester) async {
        setDesktopDrawingSize(tester);
        await pumpApp(
          tester,
          backend: FakeBackend(
            chats: ChatState.atRest,
            threads: {ChatState.search.id: askedAndAnswered()},
          ),
          frame: FakeFrame(),
          overrides: [pageWebProvider.overrideWithValue(web)],
        );
        await showChat(tester, ChatState.search.id);
        await backToThread(tester);
      }

      testWidgets('when nothing else is pressed, '
          "then its Copy shows, and your message's doesn't.", (tester) async {
        await show(tester);

        expect(
          (
            copyShown(tester, copyOf('of today.')),
            copyShown(tester, copyOf(asked)),
          ),
          (1.0, 0.0),
        );
      });

      testWidgets('when → is pressed three times, '
          'then it goes to its Copy, Reply in thread and its link.', (
        tester,
      ) async {
        await show(tester);

        final reached = await rightBy(tester, 3);

        expect(reached, ['Copy', 'Reply in thread', 'the notes']);
      });

      testWidgets('when → is pressed, then Enter, '
          'then its words are copied.', (tester) async {
        await show(tester);
        final copied = clipboardOf(tester);

        await pressOn(tester, LogicalKeyboardKey.arrowRight);
        await pressOn(tester, LogicalKeyboardKey.enter);

        expect(copied, [answered]);
      });

      testWidgets(
        'when Enter is pressed, '
        'then its link opens in the side panel, the one thing it holds of itself.',
        (tester) async {
          await show(tester);

          await pressOn(tester, LogicalKeyboardKey.enter);

          expect(web.shownSite.loads, [
            Uri.parse('https://harbor.example/notes'),
          ]);
        },
      );

      testWidgets(
        'when → is pressed, then ←, then ↑, '
        "then the keyboard is on your message, whose Copy shows in place of its own.",
        (tester) async {
          await show(tester);

          await pressOn(tester, LogicalKeyboardKey.arrowRight);
          await pressOn(tester, LogicalKeyboardKey.arrowLeft);
          await pressOn(tester, LogicalKeyboardKey.arrowUp);

          expect(isInThread(tester), isTrue);
          expect(
            (
              copyShown(tester, copyOf('of today.')),
              copyShown(tester, copyOf(asked)),
            ),
            (0.0, 1.0),
          );
        },
      );
    },
  );

  testWidgets("Given harbor's PRs, the keyboard on #5690's row, "
      'when → is pressed until it comes on the issue it closes, '
      'then it went through Ask an agent, Pin, Ignore and Open on GitHub.', (
    tester,
  ) async {
    await startOnHarbor(tester, HarborPulls.backend(HarborPulls.all));
    await goToRow(tester, prRow(5690));

    final acts = await rightBy(tester, 4);
    await pressOn(tester, LogicalKeyboardKey.arrowRight);

    expect(acts, ['Ask an agent', 'Pin', 'Ignore', 'Open on GitHub']);
    expect(isAt(tester, issueBadge(3410)), isTrue);
  });

  testWidgets("Given harbor's PRs, the keyboard on #5690's row, "
      'when Enter is pressed on the issue it closes, '
      "then that opens at a glance, and not the PR's review.", (tester) async {
    await startOnHarbor(tester, HarborPulls.backend(HarborPulls.all));
    await goToRow(tester, prRow(5690));
    await rightBy(tester, 5);

    await pressOn(tester, LogicalKeyboardKey.enter);
    await waitOut(tester);

    expect(issueGlance, findsOneWidget);
  });

  testWidgets("Given harbor's issues, Yours open, the keyboard on #6021's row, "
      'when → is pressed twice, then Enter, '
      'then it went by Start, and #6021 opens on GitHub.', (tester) async {
    final links = OpenedLinks();
    await startOnIssues(
      tester,
      HarborIssues.backend(),
      overrides: [links.override],
    );
    await showIssueTab(tester, IssueTab.yours);
    await waitOut(tester);
    await goToRow(tester, issueRow(6021));

    final acts = await rightBy(tester, 2);
    await pressOn(tester, LogicalKeyboardKey.enter);

    expect(acts, ['Start', 'Open on GitHub']);
    expect(links.opened, [
      (
        Uri.parse('https://github.com/harbor-dev/harbor/issues/6021'),
        LaunchMode.externalApplication,
      ),
    ]);
  });

  group(
    "Given your reviews of #5007 and two more under Unposted, the keyboard on #5007's row,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = HarborUnposted.backend(waits: HarborUnposted.reviews),
      );

      Future<void> show(WidgetTester tester) async {
        await startOnHarbor(tester, backend);
        await chooseTab(tester, 'Unposted');
        await goToRow(tester, unpostedRow(5007));
      }

      testWidgets('when → is pressed twice, '
          'then it goes to Post review… and Delete.', (tester) async {
        await show(tester);

        expect(await rightBy(tester, 2), ['Post review…', 'Delete']);
      });

      testWidgets('when its Post review… opens its sheet and Escape closes it, '
          'then the keyboard is on Post review… again.', (tester) async {
        await show(tester);
        await pressOn(tester, LogicalKeyboardKey.arrowRight);

        await pressOn(tester, LogicalKeyboardKey.enter);
        final sheets = find.byType(PostReviewSheet).evaluate().length;
        await pressOn(tester, LogicalKeyboardKey.escape);

        expect(
          (
            sheets,
            find.byType(PostReviewSheet).evaluate().length,
            keysOn(tester),
          ),
          (1, 0, 'Post review…'),
        );
      });

      testWidgets('when its Delete is pressed, '
          'then its row goes, and the keyboard is on the one in its place.', (
        tester,
      ) async {
        await show(tester);
        final next = unpostedListed(tester)[1];
        await rightBy(tester, 2);

        await pressOn(tester, LogicalKeyboardKey.enter);
        await waitOut(tester);

        expect(unpostedRow(5007), findsNothing);
        expect(isOnWhole(tester, unpostedRow(next)), isTrue);
      });

      testWidgets(
        "when the keyboard is on the last row's Delete, two newer come over them and ↓ is pressed, "
        'then the keyboard stays on that row.',
        (tester) async {
          await show(tester);
          final last = unpostedListed(tester).last;
          await goToRow(tester, unpostedRow(last));
          final [on] = await rightBy(tester, 1);

          backend.tellUnposted(MadeUp.harbor.id, [
            ...HarborUnposted.newer,
            ...HarborUnposted.reviews,
          ]);
          await settle(tester);
          final listed = unpostedListed(tester);
          await pressOn(tester, LogicalKeyboardKey.arrowDown);

          expect((on, listed.first, listed.last), ('Delete', 6201, last));
          expect(isAt(tester, unpostedRow(last)), isTrue);
        },
      );
    },
  );

  testWidgets(
    "Given Design pages open, the keyboard on Triage's row in the rail, "
    'when → is pressed, then ←, '
    'then its menu opens, then closes, the keyboard on the row still.',
    (tester) async {
      await showAgentsPage(
        tester,
        AgentsPage.backend(),
        chat: ChatState.designPages.id,
      );
      await goToRow(tester, railRowOf('Triage'));

      await pressOn(tester, LogicalKeyboardKey.arrowRight);
      final open = find.byType(MenuPanel).evaluate().length;
      await pressOn(tester, LogicalKeyboardKey.arrowLeft);

      expect((open, find.byType(MenuPanel).evaluate().length), (1, 0));
      expect(isOnWhole(tester, railRowOf('Triage')), isTrue);
    },
  );

  group('Given two messages staged in Search, the keyboard on Staged,', () {
    Future<void> show(WidgetTester tester) async {
      await openSearch(tester, searchStaging([efforts, codex]));
      await tabTo(tester, stack);
    }

    testWidgets('when → is pressed, '
        'then both are listed, the keyboard on the newest.', (tester) async {
      await show(tester);

      await pressInMenu(tester, LogicalKeyboardKey.arrowRight);

      expect(listed(tester), [efforts, codex]);
      expect(keyboardOn(), efforts);
    });

    testWidgets(
      'when the mouse rests on it until its list shows, and → is pressed, '
      'then a screen reader hears the keyboard on the newest.',
      (tester) async {
        await show(tester);
        await restMouseOn(tester, stack);
        final rested = listed(tester);
        final unopened = keyboardOn();

        await pressInMenu(tester, LogicalKeyboardKey.arrowRight);

        expect(rested, [efforts, codex]);
        expect((unopened, keyboardOn()), ('Staged: 2', efforts));
      },
    );

    testWidgets('when → is pressed, then ←, '
        'then the list closes and the keyboard is on Staged again.', (
      tester,
    ) async {
      await show(tester);
      await pressInMenu(tester, LogicalKeyboardKey.arrowRight);

      await pressInMenu(tester, LogicalKeyboardKey.arrowLeft);

      expect(find.byType(StagedList), findsNothing);
      expect(isAt(tester, stack), isTrue);
    });

    testWidgets('when → is pressed, then ↓, then → and Enter, '
        'then it was on Discard it, and the older alone is gone.', (
      tester,
    ) async {
      await show(tester);
      await pressInMenu(tester, LogicalKeyboardKey.arrowRight);
      await pressInMenu(tester, LogicalKeyboardKey.arrowDown);

      await pressInMenu(tester, LogicalKeyboardKey.arrowRight);
      final on = keyboardOn();
      await pressInMenu(tester, LogicalKeyboardKey.enter);

      expect(on, 'Discard it');
      expect(listed(tester), [efforts]);
    });
  });
}
