import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;
import 'package:ruddr_flutter/src/shell/rail_state.dart' show ProjectPage;

import '../support/app.dart';
import '../support/chat_filter.dart' show openFilter;
import '../support/chat_menu.dart';
import '../support/decision_fixtures.dart';
import '../support/files_fixtures.dart';
import '../support/fixtures.dart';
import '../support/keys.dart';
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart';
import '../support/nameless.dart';
import '../support/pages.dart';
import '../support/project_terminals.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/sign_in.dart' show clickAndSettle, theR;
import '../support/templates.dart';
import '../support/work_fixtures.dart';
import 'agent_card_test.dart' show openCard;
import 'window_keys_test.dart' show openDesignPages, withAllDoors;

// The desktop's window to a screen reader (L635): whatever can be pressed in
// it says what it is ([nameless]).

/// Opens Search in the desktop's window, among the list's chats.
Future<void> openSearch(WidgetTester tester) async {
  await showDesktop(
    tester,
    FakeBackend(
      machine: MachineDrawn.pc,
      chats: ChatState.chats,
      threads: {ChatState.search.id: ChatState.searchThread},
    )..screens[ChatState.retryFix.id] = FailedState.screen,
  );
  openChat(tester, ChatState.search.id);
  await settle(tester);
}

/// Opens a new chat, as Ctrl+N does.
Future<void> openNewChat(WidgetTester tester) async {
  await pressKey(tester, LogicalKeyboardKey.keyN, ctrl: true);
  await settle(tester);
}

void main() {
  readsSemantics();

  group("Given the desktop's window,", () {
    testWidgets('when Chats show, Search open, '
        'then nothing that can be pressed there is nameless.', (tester) async {
      await openSearch(tester);

      expect(nameless(tester), isEmpty);
    });

    testWidgets('when Focus is clicked, '
        'then nothing that can be pressed there is nameless.', (tester) async {
      await openSearch(tester);
      await clickAndSettle(tester, find.text('Focus'));

      expect(nameless(tester), isEmpty);
    });

    testWidgets('when the filter opens, '
        'then nothing that can be pressed there is nameless.', (tester) async {
      await openSearch(tester);
      await openFilter(tester);

      expect(nameless(tester), isEmpty);
    });

    testWidgets("when a chat's menu opens, "
        'then nothing that can be pressed there is nameless.', (tester) async {
      await openSearch(tester);
      await clickAndSettle(tester, headerMenu);

      expect(nameless(tester), isEmpty);
    });

    testWidgets("when the R's menu opens, "
        'then nothing that can be pressed there is nameless.', (tester) async {
      await openSearch(tester);
      await clickAndSettle(tester, theR);

      expect(nameless(tester), isEmpty);
    });

    testWidgets("when Keys' sheet opens, "
        'then nothing that can be pressed there is nameless.', (tester) async {
      await openSearch(tester);
      await pressKey(tester, LogicalKeyboardKey.slash, ctrl: true);
      await settle(tester);

      expect(nameless(tester), isEmpty);
    });

    testWidgets('when Machine opens, '
        'then nothing that can be pressed there is nameless.', (tester) async {
      await openSearch(tester);
      await clickAndSettle(tester, find.bySemanticsLabel(RegExp('^CPU')));

      expect(nameless(tester), isEmpty);
    });

    testWidgets('when Providers opens, '
        'then nothing that can be pressed there is nameless.', (tester) async {
      await openSearch(tester);
      await clickAndSettle(tester, find.bySemanticsLabel(RegExp('^Claude: ')));

      expect(nameless(tester), isEmpty);
    });

    testWidgets("when a chat's agent's card opens, "
        'then nothing that can be pressed there is nameless.', (tester) async {
      await openSearch(tester);
      await openCard(tester);

      expect(nameless(tester), isEmpty);
    });

    testWidgets('when a new chat opens, '
        'then nothing that can be pressed there is nameless.', (tester) async {
      await openSearch(tester);
      await openNewChat(tester);

      expect(nameless(tester), isEmpty);
    });

    testWidgets('when Roles and teams opens from a new chat, '
        'then nothing that can be pressed there is nameless.', (tester) async {
      await openSearch(tester);
      await openNewChat(tester);
      await openRolesAndTeams(tester);

      expect(nameless(tester), isEmpty);
    });

    testWidgets('when the note dialog opens, '
        'then nothing that can be pressed there is nameless.', (tester) async {
      await openSearch(tester);
      await pressKey(tester, LogicalKeyboardKey.keyN, ctrl: true, shift: true);
      await settle(tester);

      expect(nameless(tester), isEmpty);
    });

    testWidgets("when an agent's terminal opens, "
        'then nothing that can be pressed there is nameless.', (tester) async {
      await openSearch(tester);
      openChat(tester, ChatState.retryFix.id);
      await settle(tester);
      await pressKey(tester, LogicalKeyboardKey.backquote, ctrl: true);
      await deliver(tester);
      await settle(tester);

      expect(nameless(tester), isEmpty);
    });

    testWidgets("when a chat's Pages open beside it, "
        'then nothing that can be pressed there is nameless.', (tester) async {
      await openDesignPages(tester, withAllDoors());
      await goThrough(tester, PanelKind.pages);

      expect(nameless(tester), isEmpty);
    });

    testWidgets("when a chat's Decisions open beside it, "
        'then nothing that can be pressed there is nameless.', (tester) async {
      await openDesignPages(tester, withAllDoors());
      await goThrough(tester, PanelKind.decisions);

      expect(nameless(tester), isEmpty);
    });

    testWidgets("when a chat's Threads open beside it, "
        'then nothing that can be pressed there is nameless.', (tester) async {
      await openDesignPages(tester, withAllDoors());
      await goThrough(tester, PanelKind.threads);

      expect(nameless(tester), isEmpty);
    });

    testWidgets('when a page opens beside its chat, '
        'then nothing that can be pressed there is nameless.', (tester) async {
      await openDesignPages(tester, withAllDoors());
      await openPageIn(tester);

      expect(nameless(tester), isEmpty);
    });

    testWidgets('when a decision opens beside its chat, '
        'then nothing that can be pressed there is nameless.', (tester) async {
      final backend = DecisionsPage.backend();
      await openDesignPages(tester, backend);
      openChat(tester, DecisionsPage.designPages.id);
      await settle(tester);
      openDecision(tester, backend.decisions.first.id);
      await settle(tester);

      expect(nameless(tester), isEmpty);
    });

    testWidgets('when a review opens beside its chat, '
        'then nothing that can be pressed there is nameless.', (tester) async {
      await startWithReview(tester, ReviewPage.backend(), frame: FakeFrame());
      await openReviewDocked(tester);

      expect(nameless(tester), isEmpty);
    });

    testWidgets("when a review's code opens, "
        'then nothing that can be pressed there is nameless.', (tester) async {
      await startWithReview(tester, ReviewPage.backend(), frame: FakeFrame());
      await openReviewOnFile(tester, 'picker.dart');

      expect(nameless(tester), isEmpty);
    });

    testWidgets("when a project's Overview shows, "
        'then nothing that can be pressed there is nameless.', (tester) async {
      await startOnFieldNotebook(
        tester,
        FieldNotebookTerminals.backend([FieldNotebookTerminals.bash]),
        page: ProjectPage.overview,
      );

      expect(nameless(tester), isEmpty);
    });

    testWidgets("when a project's Decisions show, "
        'then nothing that can be pressed there is nameless.', (tester) async {
      await startOnFieldNotebook(
        tester,
        FieldNotebookTerminals.backend([FieldNotebookTerminals.bash]),
        page: ProjectPage.decisions,
      );

      expect(nameless(tester), isEmpty);
    });

    testWidgets("when a project's Pages show, "
        'then nothing that can be pressed there is nameless.', (tester) async {
      await startOnFieldNotebook(
        tester,
        FieldNotebookTerminals.backend([FieldNotebookTerminals.bash]),
        page: ProjectPage.pages,
      );

      expect(nameless(tester), isEmpty);
    });

    testWidgets("when a project's Terminals show, "
        'then nothing that can be pressed there is nameless.', (tester) async {
      await startOnFieldNotebook(
        tester,
        FieldNotebookTerminals.backend([FieldNotebookTerminals.bash]),
        page: ProjectPage.terminals,
      );

      expect(nameless(tester), isEmpty);
    });

    testWidgets("when a project's Files show, "
        'then nothing that can be pressed there is nameless.', (tester) async {
      await showFilesOn(tester, CodeWork.backend(), FakePageWeb());

      expect(nameless(tester), isEmpty);
    });
  });
}
