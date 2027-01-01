import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../phone/project_rename_test.dart' show renameUnderOverview;
import '../support/app.dart';
import '../support/chat_menu.dart' show showAgentsPage, showAgentsPageOnPhone;
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart';
import '../support/fixtures.dart';
import '../support/mention_fixtures.dart';
import '../support/mentions.dart';
import '../support/motion.dart';
import '../support/new_project_fixtures.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart';
import '../support/phone_decision.dart'
    show decisionField, showHome, swipeToOption, tapAndSettle;
import '../support/semantics.dart';
import '../support/shortcuts.dart';
import 'attach_refused_test.dart'
    show noDialog, openSearchOnThePhone, openSearchWith, pressClip;
import 'mention_picker_test.dart' show press, showDesignPages, writeAndSettle;
import 'page_margin_test.dart' show webWith;
import 'page_notes_test.dart' show noteTheRule;
import 'page_pane_test.dart' show pageWords;
import 'project_rename_test.dart' show clickInSheet, renameInHead;
import 'projects_rail_test.dart' show projectView, viewLink;

// A screen reader comes to what a box or a name's field floats over the window
// (A745), in every place that has one: the list it opens as you write, and why
// it didn't take a name or a picture. Each floats in the window's overlay, and
// is read only from the node of what it opened from.

/// What the server says as it refuses to rename pebble_sync.
const refusal = 'nothing moved: ~/code/sync_engine is there already';

/// How often a screen reader comes to the node [id] as it goes through the
/// window.
int timesReached(WidgetTester tester, int id) => tester.semantics
    .simulatedAccessibilityTraversal()
    .where((node) => node.id == id)
    .length;

/// How often a screen reader comes to [words] as it goes through the window.
int timesHeard(WidgetTester tester, String words) => tester.semantics
    .simulatedAccessibilityTraversal()
    .where((node) => node.label == words)
    .length;

void main() {
  readsSemantics();

  testWidgets(
    "Given Design pages open on the desktop, a screen reader standing on its composer's field, "
    'when Ask @app-r is written in it and Escape pressed, '
    'then the reader comes to that same field while the list is open, and once it has closed.',
    (tester) async {
      await showDesignPages(tester, MentionsPage.backend());
      final stood = tester.getSemantics(composerField).id;

      await writeAndSettle(tester, 'Ask @app-r');
      final open = (
        field: timesReached(tester, stood),
        list: mentionList.evaluate().length,
      );
      await press(tester, LogicalKeyboardKey.escape);
      final closed = (
        field: timesReached(tester, stood),
        list: mentionList.evaluate().length,
      );

      expect(open, (field: 1, list: 1));
      expect(closed, (field: 1, list: 0));
    },
  );

  testWidgets(
    'Given Design pages open on the desktop, '
    'when Ask @app-r is written in its composer and a screen reader goes through the window, '
    "then it comes to the list's rows, app-reviewer, Brief and Retry fix.",
    (tester) async {
      await showDesignPages(tester, MentionsPage.backend());

      await writeAndSettle(tester, 'Ask @app-r');
      final heard = namesHeard(tester);

      expect(heard, ['app-reviewer', 'Brief', 'Retry fix']);
    },
  );

  testWidgets(
    'Given Ruddr Coordinator open on the desktop, Claude Code listing compact, context, init, review and security-review as its commands, '
    'when / is written in its composer and a screen reader goes through the window, '
    "then it comes to the list's rows, those five.",
    (tester) async {
      await showCoordinator(tester, ShortcutsPage.backend());

      await typeInComposer(tester, '/');
      final heard = namesHeard(tester);

      expect(heard, [
        'compact',
        'context',
        'init',
        'review',
        'security-review',
      ]);
    },
  );

  testWidgets(
    "Given Ruddr Coordinator open on the desktop, four of ruddr's files with term in their paths, "
    'when Read #term is written in its composer and a screen reader goes through the window, '
    "then it comes to the list's rows, those four.",
    (tester) async {
      await showCoordinator(tester, ShortcutsPage.backend());

      await typeInComposer(tester, 'Read #term');
      final heard = namesHeard(tester);

      expect(heard, [
        'docs/features/terminal.md',
        'ruddr_flutter/lib/src/shell/live_terminal.dart',
        'ruddr_server/lib/src/agents/live_terminal.dart',
        'design/terminal/index.html',
      ]);
    },
  );

  testWidgets(
    'Given Design pages open on the phone, '
    'when Ask @app-r is written in its composer and a screen reader goes through the screen, '
    "then it comes to the list's rows, app-reviewer, Brief and Retry fix.",
    (tester) async {
      setPhoneDrawingSize(tester);
      await showDesignPages(tester, MentionsPage.backend());

      await writeAndSettle(tester, 'Ask @app-r');
      final heard = namesHeard(tester);

      expect(heard, ['app-reviewer', 'Brief', 'Retry fix']);
    },
  );

  testWidgets(
    "Given Design pages' P8 in the side panel on the desktop, its team app-implementer, app-reviewer and light-implementer, "
    'when @app-r is written in the field at its foot and a screen reader goes through the window, '
    "then it comes to the list's row, app-reviewer.",
    (tester) async {
      await showDecision(
        tester,
        FakeBackend(
          chats: [MentionsPage.designPages, ...MentionsPage.members],
          decisions: [DecisionsPage.p8],
          decisionViews: {DecisionsPage.p8.id: DecisionsPage.p8View},
        ),
        DecisionsPage.p8.id,
      );

      await writeInDecision(tester, '@app-r');
      await settle(tester);
      final heard = namesHeard(tester);

      expect(heard, ['app-reviewer']);
    },
  );

  testWidgets(
    "Given Design pages' P8 open from its project's Decisions on the phone, its team app-implementer, app-reviewer and light-implementer, "
    'when you swipe to A, write @app-r in its field and a screen reader goes through the screen, '
    "then it comes to the list's row, app-reviewer.",
    (tester) async {
      await showHome(
        tester,
        FakeBackend(
          chats: [MentionsPage.designPages, ...MentionsPage.members],
          decisions: [DecisionsPage.p8],
          decisionViews: {
            DecisionsPage.p8.id: DecisionsPage.p8View.copyWith(captures: []),
          },
        ),
      );
      await tapAndSettle(tester, viewLink('Projects'));
      await tapAndSettle(tester, projectView('Decisions'));
      await tapAndSettle(tester, find.text('P8'));

      await swipeToOption(tester, pages: 1);
      await tester.enterText(decisionField, '@app-r');
      await settle(tester);
      final heard = namesHeard(tester);

      expect(heard, ['app-reviewer']);
    },
  );

  testWidgets(
    'Given the decisions page beside Design pages, its team app-implementer, app-reviewer and light-implementer, '
    'when a note is written on its rule given the window, @app-r written in its box and a screen reader goes through the window, '
    "then it comes to the list's row, app-reviewer.",
    (tester) async {
      final web = webWith();
      await startWithPage(
        tester,
        PagesPage.backend(
          chats: [MentionsPage.designPages, ...MentionsPage.members],
        ),
        web,
      );
      await openPageExpanded(tester);
      await noteTheRule(tester, web);

      await tester.enterText(pageWords, '@app-r');
      await settle(tester);
      final heard = namesHeard(tester);

      expect(heard, ['app-reviewer']);
    },
  );

  testWidgets(
    "Given pebble_sync's Overview open on the desktop, the server refusing its rename, "
    'when it is renamed sync_engine through its sheet and a screen reader goes through the window, '
    "then it comes to the server's words under its name's field.",
    (tester) async {
      final backend = ProjectOfYourOwn.backend()..renameRefusals.add(refusal);
      await showAgentsPage(tester, backend);
      await showProject(tester, Projects.pebbleSync.id);

      await renameInHead(tester, 'sync_engine');
      await clickInSheet(tester, 'Rename');
      await settle(tester);

      expect(timesHeard(tester, refusal), 1);
    },
  );

  testWidgets(
    "Given pebble_sync's Overview open on the phone, the server refusing its rename, "
    'when it is renamed sync_engine through its sheet and a screen reader goes through the screen, '
    "then it comes to the server's words under its name's field.",
    (tester) async {
      final backend = ProjectOfYourOwn.backend()..renameRefusals.add(refusal);
      await showAgentsPageOnPhone(tester, backend);
      await showProject(tester, Projects.pebbleSync.id);
      await settle(tester);

      await renameUnderOverview(tester, 'sync_engine');
      await clickInSheet(tester, 'Rename');
      await settle(tester);

      expect(timesHeard(tester, refusal), 1);
    },
  );

  testWidgets(
    'Given Search open on the desktop, and a picker whose dialog does not open, '
    'when you click Attach an image and a screen reader goes through the window, '
    'then it comes to why.',
    (tester) async {
      await openSearchWith(tester, noDialog());

      await pressClip(tester, findGlyph(Glyphs.clip));

      expect(timesHeard(tester, "The image couldn't be attached"), 1);
    },
  );

  testWidgets(
    'Given Search open on the phone, and a picker whose dialog does not open, '
    'when you tap Attach an image and a screen reader goes through the screen, '
    'then it comes to why.',
    (tester) async {
      await openSearchOnThePhone(tester, noDialog());

      await pressClip(tester, findGlyph(Glyphs.clip));

      expect(timesHeard(tester, "The image couldn't be attached"), 1);
    },
  );
}
