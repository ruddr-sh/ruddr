import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/issues.dart' show IssueTab;
import 'package:ruddr_flutter/src/shell/page_web.dart' show pageWebProvider;

import '../shell/copy_test.dart' show copyOf, copyShown;
import '../shell/keys_in_rows_test.dart' show answered, askedAndAnswered;
import '../shell/staged_test.dart'
    show codex, efforts, listed, searchStaging, stack;
import '../shell/team_lines_test.dart' show clipboardOf;
import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/issues.dart';
import '../support/key_stops.dart';
import '../support/links.dart' show OpenedLinks;
import '../support/menu_keys.dart' show keyboardOn, pressInMenu;
import '../support/pages.dart' show FakePageWeb;
import '../support/phone.dart' show setWindowSize;
import '../support/phone_issues.dart' show startOnIssuesPhone;
import '../support/pull_checks.dart';
import '../support/pull_requests.dart';
import '../support/reviews.dart' show openReviewOnPhone;
import '../support/semantics.dart';
import '../support/unposted.dart';
import 'tablet_test.dart' show startOnTablet, tablet;

// → goes in a list's row on a tablet with a keyboard (navigation.md, *Tab
// reaches every button*; A660, A690), as on the desktop: there a row's buttons
// are in its long press's menu, which → opens.

void main() {
  readsSemantics();

  group("Given harbor's PRs on a tablet, the keyboard on #5007's row,", () {
    Future<void> show(WidgetTester tester) async {
      await startOnHarborPhone(
        tester,
        HarborPulls.backend(HarborPulls.all),
        size: tablet,
      );
      await goToRow(tester, prRow(5007));
    }

    testWidgets('when → is pressed, '
        'then its menu opens, the keyboard on Ask an agent.', (tester) async {
      await show(tester);

      await pressInMenu(tester, LogicalKeyboardKey.arrowRight);

      expect(rowMenu, findsOneWidget);
      expect(keyboardOn(), 'Ask an agent');
    });

    testWidgets('when → is pressed, then ←, '
        'then its menu closes and the keyboard is on it again.', (
      tester,
    ) async {
      await show(tester);
      await pressOn(tester, LogicalKeyboardKey.arrowRight);

      await pressOn(tester, LogicalKeyboardKey.arrowLeft);
      await waitOut(tester);

      expect(rowMenu, findsNothing);
      expect(isOnWhole(tester, prRow(5007)), isTrue);
    });
  });

  testWidgets(
    "Given harbor's PRs on a tablet, the keyboard on #5690's row, which closes an issue, "
    'when → is pressed twice, '
    'then it goes to the issue, then opens its menu.',
    (tester) async {
      await startOnHarborPhone(
        tester,
        HarborPulls.backend(HarborPulls.all),
        size: tablet,
      );
      await goToRow(tester, prRow(5690));

      await pressOn(tester, LogicalKeyboardKey.arrowRight);
      final onIssue = isAt(tester, issueBadge(3410));
      await pressOn(tester, LogicalKeyboardKey.arrowRight);

      expect(onIssue, isTrue);
      expect(rowMenu, findsOneWidget);
    },
  );

  testWidgets(
    "Given harbor's issues on a tablet, Yours open, the keyboard on #6021's row, "
    'when → is pressed, '
    'then its menu opens, the keyboard on Start.',
    (tester) async {
      await startOnIssuesPhone(tester, HarborIssues.backend(), size: tablet);
      await showIssueTab(tester, IssueTab.yours);
      await waitOut(tester);
      await goToRow(tester, issueRow(6021));

      await pressInMenu(tester, LogicalKeyboardKey.arrowRight);

      expect(keyboardOn(), 'Start');
    },
  );

  testWidgets(
    "Given your review of #5007 under Unposted on a tablet, the keyboard on its row, "
    'when → is pressed, then ↓, '
    'then its menu opens on Post review… and goes to Delete.',
    (tester) async {
      await startOnHarborPhone(
        tester,
        HarborUnposted.backend(waits: HarborUnposted.reviews),
        size: tablet,
      );
      await chooseTab(tester, 'Unposted');
      await goToRow(tester, unpostedRow(5007));

      await pressInMenu(tester, LogicalKeyboardKey.arrowRight);
      final first = keyboardOn();
      await pressInMenu(tester, LogicalKeyboardKey.arrowDown);

      expect((first, keyboardOn()), ('Post review…', 'Delete'));
    },
  );

  testWidgets(
    "Given Search on a tablet, the keyboard on its agent's newest message, "
    'when → is pressed, then Enter, '
    'then its Copy shows, and its words are copied.',
    (tester) async {
      await startOnTablet(
        tester,
        FakeBackend(
          chats: ChatState.atRest,
          threads: {ChatState.search.id: askedAndAnswered()},
        ),
      );
      await showChat(tester, ChatState.search.id);
      await backToThread(tester);
      final copied = clipboardOf(tester);
      final shows = copyShown(tester, copyOf('of today.'));

      await pressOn(tester, LogicalKeyboardKey.arrowRight);
      await pressOn(tester, LogicalKeyboardKey.enter);

      expect(shows, 1);
      expect(copied, [answered]);
    },
  );

  testWidgets(
    "Given Search on a tablet, the keyboard on its agent's newest message, which has a link, "
    'when → is pressed three times, then Enter, '
    'then it goes to its Copy, Reply in thread and its link, which opens.',
    (tester) async {
      final web = FakePageWeb();
      setWindowSize(tester, tablet);
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: ChatState.atRest,
          threads: {ChatState.search.id: askedAndAnswered()},
        ),
        onPhone: true,
        overrides: [pageWebProvider.overrideWithValue(web)],
      );
      await showChat(tester, ChatState.search.id);
      await backToThread(tester);

      final reached = await rightBy(tester, 3);
      await pressOn(tester, LogicalKeyboardKey.enter);

      expect(reached, ['Copy', 'Reply in thread', 'the notes']);
      expect(web.shownSite.loads, [Uri.parse('https://harbor.example/notes')]);
    },
  );

  testWidgets(
    "Given your reviews of three PRs under Unposted on a tablet, #5007's row menu opened by →, "
    'when #5007 is posted on another device and ← closes the menu, '
    'then the keyboard is on the row in its place.',
    (tester) async {
      final backend = HarborUnposted.backend(waits: HarborUnposted.reviews);
      await startOnHarborPhone(tester, backend, size: tablet);
      await chooseTab(tester, 'Unposted');
      final next = unpostedListed(tester)[1];
      await goToRow(tester, unpostedRow(5007));
      await pressOn(tester, LogicalKeyboardKey.arrowRight);

      backend.tellUnposted(MadeUp.harbor.id, HarborUnposted.reviews.sublist(1));
      await waitOut(tester);
      final open = rowMenu.evaluate().length;
      await pressOn(tester, LogicalKeyboardKey.arrowLeft);
      await waitOut(tester);

      expect((open, rowMenu.evaluate().length), (1, 0));
      expect(unpostedRow(5007), findsNothing);
      expect(isOnWhole(tester, unpostedRow(next)), isTrue);
    },
  );

  testWidgets(
    'Given two messages staged in Search on a tablet, the keyboard on Staged, '
    'when → is pressed, then ↓, then → and Enter, '
    'then its sheet listed both, and the older alone is gone.',
    (tester) async {
      await startOnTablet(tester, searchStaging([efforts, codex]));
      await showChat(tester, ChatState.search.id);
      await tabTo(tester, stack);

      await pressOn(tester, LogicalKeyboardKey.arrowRight);
      final both = listed(tester).join(' · ');
      await pressOn(tester, LogicalKeyboardKey.arrowDown);
      await pressOn(tester, LogicalKeyboardKey.arrowRight);
      await pressOn(tester, LogicalKeyboardKey.enter);
      await waitOut(tester);

      expect(both, '$efforts · $codex');
      expect(listed(tester), [efforts]);
    },
  );

  testWidgets(
    "Given PR #212's checks on the phone, a keyboard attached and on the failed one's row, "
    'when → is pressed, then ↓ and Enter, '
    'then its menu opens on Ask an agent, and Open on GitHub under it opens it there.',
    (tester) async {
      final links = OpenedLinks();
      await openReviewOnPhone(
        tester,
        MadeChecks.backend(MadeChecks.drawn),
        overrides: [links.override],
      );
      await openChecks(tester);
      await goToRow(tester, checkLine(MadeChecks.failedName));

      await pressInMenu(tester, LogicalKeyboardKey.arrowRight);
      final first = keyboardOn();
      await pressInMenu(tester, LogicalKeyboardKey.arrowDown);
      final second = keyboardOn();
      await pressOn(tester, LogicalKeyboardKey.enter);
      await waitOut(tester);

      expect((first, second), ('Ask an agent', 'Open on GitHub'));
      expect(
        [for (final (link, _) in links.opened) '$link'],
        [MadeChecks.failedUrl],
      );
    },
  );
}
