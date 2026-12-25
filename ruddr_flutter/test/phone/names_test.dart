import 'package:flutter_test/flutter_test.dart';

import '../support/nameless.dart';
import '../support/semantics.dart';
import 'large_text_test.dart';

// The phone's screens to a screen reader (L635): whatever can be pressed on
// them says what it is ([nameless]).

void main() {
  readsSemantics();

  group('Given the phone,', () {
    testWidgets('when Home shows, '
        'then nothing that can be pressed there is nameless.', (tester) async {
      await showHomeWalked(tester);

      expect(nameless(tester), isEmpty);
    });

    testWidgets("when Home's Focus shows, "
        'then nothing that can be pressed there is nameless.', (tester) async {
      await showFocus(tester);

      expect(nameless(tester), isEmpty);
    });

    testWidgets("when Home's filter opens, "
        'then nothing that can be pressed there is nameless.', (tester) async {
      await showFilter(tester);

      expect(nameless(tester), isEmpty);
    });

    testWidgets('when a project shows on Home, '
        'then nothing that can be pressed there is nameless.', (tester) async {
      await showProject(tester);

      expect(nameless(tester), isEmpty);
    });

    testWidgets("when a project's Overview opens, "
        'then nothing that can be pressed there is nameless.', (tester) async {
      await showOverview(tester);

      expect(nameless(tester), isEmpty);
    });

    testWidgets("when a project's Files open, "
        'then nothing that can be pressed there is nameless.', (tester) async {
      await showFiles(tester);

      expect(nameless(tester), isEmpty);
    });

    testWidgets("when Machine's sheet opens, "
        'then nothing that can be pressed there is nameless.', (tester) async {
      await showMachine(tester);

      expect(nameless(tester), isEmpty);
    });

    testWidgets("when Send feedback's form opens, "
        'then nothing that can be pressed there is nameless.', (tester) async {
      await showFeedback(tester);

      expect(nameless(tester), isEmpty);
    });

    testWidgets('when a new chat opens, '
        'then nothing that can be pressed there is nameless.', (tester) async {
      await showNewChat(tester);

      expect(nameless(tester), isEmpty);
    });

    testWidgets('when a chat with a team and every door opens, '
        'then nothing that can be pressed there is nameless.', (tester) async {
      await showWalkedChat(tester);

      expect(nameless(tester), isEmpty);
    });

    testWidgets("when a chat's menu opens, "
        'then nothing that can be pressed there is nameless.', (tester) async {
      await showChatMenu(tester);

      expect(nameless(tester), isEmpty);
    });

    testWidgets("when a chat's agent's card opens, "
        'then nothing that can be pressed there is nameless.', (tester) async {
      await showAgentCard(tester);

      expect(nameless(tester), isEmpty);
    });

    testWidgets("when a chat's threads open, "
        'then nothing that can be pressed there is nameless.', (tester) async {
      await showThreads(tester);

      expect(nameless(tester), isEmpty);
    });

    testWidgets("when a chat's Decisions open, "
        'then nothing that can be pressed there is nameless.', (tester) async {
      await showDecisions(tester);

      expect(nameless(tester), isEmpty);
    });

    testWidgets("when a chat's Pages open, "
        'then nothing that can be pressed there is nameless.', (tester) async {
      await showPages(tester);

      expect(nameless(tester), isEmpty);
    });

    testWidgets('when a decision opens on its question, '
        'then nothing that can be pressed there is nameless.', (tester) async {
      await showQuestion(tester);

      expect(nameless(tester), isEmpty);
    });

    testWidgets("when a decision's first option shows, "
        'then nothing that can be pressed there is nameless.', (tester) async {
      await showOption(tester);

      expect(nameless(tester), isEmpty);
    });

    testWidgets('when your answer to a decision is written, '
        'then nothing that can be pressed there is nameless.', (tester) async {
      await showAnswer(tester);

      expect(nameless(tester), isEmpty);
    });

    testWidgets('when a page opens at its question, '
        'then nothing that can be pressed there is nameless.', (tester) async {
      await showPageQuestion(tester);

      expect(nameless(tester), isEmpty);
    });

    testWidgets('when a page opens with its notes, '
        'then nothing that can be pressed there is nameless.', (tester) async {
      await showPageThreads(tester);

      expect(nameless(tester), isEmpty);
    });

    testWidgets('when a review opens on its list, '
        'then nothing that can be pressed there is nameless.', (tester) async {
      await showReview(tester);

      expect(nameless(tester), isEmpty);
    });

    testWidgets("when a review's code opens, "
        'then nothing that can be pressed there is nameless.', (tester) async {
      await showReviewCode(tester);

      expect(nameless(tester), isEmpty);
    });

    testWidgets("when a review's thread opens over its code, "
        'then nothing that can be pressed there is nameless.', (tester) async {
      await showReviewThread(tester);

      expect(nameless(tester), isEmpty);
    });

    testWidgets("when a review's tests show, "
        'then nothing that can be pressed there is nameless.', (tester) async {
      await showReviewTests(tester);

      expect(nameless(tester), isEmpty);
    });

    testWidgets("when an agent's screen opens, "
        'then nothing that can be pressed there is nameless.', (tester) async {
      await showAgentsScreen(tester);

      expect(nameless(tester), isEmpty);
    });

    testWidgets('when Roles and teams opens, '
        'then nothing that can be pressed there is nameless.', (tester) async {
      await showRolesAndTeams(tester);

      expect(nameless(tester), isEmpty);
    });

    testWidgets('when a role opens, '
        'then nothing that can be pressed there is nameless.', (tester) async {
      await showRole(tester);

      expect(nameless(tester), isEmpty);
    });
  });
}
