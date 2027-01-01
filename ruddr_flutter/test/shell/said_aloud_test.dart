import 'dart:async';

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/machine.dart' show Machine;
import 'package:ruddr_flutter/src/shell/issue_glance.dart' show IssueGlanceOver;
import 'package:ruddr_flutter/src/shell/side_widths.dart';

import '../support/agents_page_fixtures.dart';
import '../support/app.dart';
import '../support/bring_in.dart' show BringInPage, showBringInPage;
import '../support/card_comes.dart' show openDesignPages;
import '../support/chat_menu.dart';
import '../support/decision_fixtures.dart';
import '../support/fixtures.dart';
import '../support/issue_threads.dart'
    show backendOn, glanceLocalDatabase, sendNoteInGlance;
import '../support/keys.dart' show pressKey;
import '../support/machine.dart';
import '../support/motion.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/pair_phone.dart';
import '../support/project_terminals.dart' show waitOutMotion;
import '../support/pull_asks.dart' show HarborAsk;
import '../support/pull_requests.dart' show startOnHarbor;
import '../support/retry_fix.dart' show openRetryFix;
import '../support/review_fixtures.dart';
import '../support/review_steps.dart';
import '../support/reviews.dart';
import '../support/said_aloud.dart' show announced, onWindows;
import '../support/semantics.dart';
import '../support/templates.dart';
import 'bring_in_test.dart' show bringInRow;
import 'decision_press_test.dart' show cardDone, showObservacoes;
import 'new_team_start_test.dart' show start;
import 'not_sent_test.dart' show StillStarting, sendAndOpenIn;
import 'warm_chat_test.dart' show previewOf, rowOf;

// Each place of the app that a screen reader says aloud as it changes (A775), by what
// Windows announces of it: what asks something of you, or refuses it, at once. How and
// when it's said is test/widgets/said_aloud_test's.

void main() {
  readsSemantics();

  testWidgets('Given Retry fix open on Windows, '
      'when its agent asks for permission, '
      'then Allow? is announced, at once.', (tester) async {
    final before = ChatState.retryFix.copyWith(approvals: const []);
    final backend = FakeBackend(
      chats: [before],
      threads: {before.id: FailedState.thread},
    );
    await showDesktop(tester, backend);
    await showChat(tester, before.id);
    announced(tester);

    await changeChat(tester, backend, before.id, (_) => FailedState.asking);
    await settle(tester);

    expect(announced(tester), [(words: 'Allow?', atOnce: true)]);
  }, variant: onWindows);

  group(
    'Given Search open on Windows beside Retry fix, whose agent asks for permission,',
    () {
      Future<TestGesture> openSearch(WidgetTester tester) async {
        await showDesktop(
          tester,
          FakeBackend(
            chats: [FailedState.asking, ChatState.search],
            threads: {ChatState.retryFix.id: FailedState.thread},
          ),
        );
        await showChat(tester, ChatState.search.id);
        final mouse = await mouseIn(tester);
        announced(tester);
        return mouse;
      }

      testWidgets(
        "when Ctrl is held and the pointer rests on Retry fix's row until its preview shows, "
        'then nothing is announced.',
        (tester) async {
          final mouse = await openSearch(tester);

          await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
          await previewOf(tester, mouse, ChatState.retryFix.id);

          expect(announced(tester), isEmpty);
        },
        variant: onWindows,
      );

      testWidgets(
        "when Ctrl is held and the pointer rests on Retry fix's row until its preview shows and clicks it, "
        'then Allow? is announced once, at once.',
        (tester) async {
          final mouse = await openSearch(tester);

          await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
          await previewOf(tester, mouse, ChatState.retryFix.id);
          await mouse.down(tester.getCenter(rowOf(ChatState.retryFix.id)));
          await mouse.up();
          await settle(tester);

          expect(announced(tester), [(words: 'Allow?', atOnce: true)]);
        },
        variant: onWindows,
      );
    },
  );

  testWidgets('Given Design pages with decision P8 waiting on you, on Windows, '
      'when its chat is opened, '
      "then the decision's topic and its code are announced, at once.", (
    tester,
  ) async {
    await openDesignPages(
      tester,
      DecisionsPage.backend(
        threads: {
          DecisionsPage.designPages.id: [DecisionsPage.p8Card],
        },
      ),
    );

    final said = announced(tester).single;
    expect(said.words, startsWith('topic: Shell'));
    expect(said.atOnce, isTrue);
  }, variant: onWindows);

  testWidgets("Given Observações's screen check's card in its chat on Windows, "
      'when its Done is clicked and the server refuses it, '
      'then why it was not sent is announced, at once.', (tester) async {
    final backend = DecisionsPage.backend(
      threads: {
        ChatState.observacoes.id: [DecisionsPage.screenCheckCard],
      },
    )..refusals[DecisionsPage.screenCheck.id] = 'C1 is settled already';
    await showObservacoes(tester, backend);
    announced(tester);

    await tester.tap(cardDone);
    await settle(tester);

    expect(announced(tester), [
      (words: 'Not sent · C1 is settled already', atOnce: true),
    ]);
  }, variant: onWindows);

  testWidgets('Given Retry fix open on Windows with its agent still starting, '
      'when the server refuses Both widths, please., '
      'then why it was not sent is announced, at once.', (tester) async {
    await openRetryFix(tester, StillStarting());
    announced(tester);

    await sendAndOpenIn(tester, 'Both widths, please.');

    expect(announced(tester), [
      (words: 'Not sent · Still starting… nothing was typed.', atOnce: true),
    ]);
  }, variant: onWindows);

  testWidgets(
    "Given Build team's sheet on Windows, its app-reviewer's name open, "
    "when it is given another's name and Enter pressed, "
    'then why it stays is announced, at once.',
    (tester) async {
      await showAgentsPage(
        tester,
        TemplatesPage.backend(),
        chat: ChatState.designPages.id,
      );
      await openNewTeam(tester, 'Build team');
      await tester.tap(inTeamRow('app-reviewer', find.text('app-reviewer')));
      await tester.pump();
      await tester.enterText(
        inTeamSheet(find.byType(EditableText)),
        'server-reviewer',
      );
      announced(tester);

      await pressKey(tester, LogicalKeyboardKey.enter);
      await settle(tester);

      expect(announced(tester), [
        (words: 'The team has an agent by that name', atOnce: true),
      ]);
    },
    variant: onWindows,
  );

  testWidgets("Given Small team's sheet on Windows, "
      'when Start the team is clicked and the server refuses it, '
      "then the server's why is announced, at once.", (tester) async {
    const refused = Refused("there's no role implementer");
    final answer = Completer<void>();
    final backend = TemplatesPage.backend()
      ..machine = const Machine(vm: 'WSL')
      ..teamStartHeld = answer.future;
    await showAgentsPage(tester, backend, chat: ChatState.designPages.id);
    await openNewTeam(tester, 'Small team');
    await start(tester);
    announced(tester);

    answer.completeError(refused);
    await deliver(tester);
    await settle(tester);

    expect(tester.takeException(), same(refused));
    expect(announced(tester), [
      (
        words: "Couldn't start the team · there's no role implementer",
        atOnce: true,
      ),
    ]);
  }, variant: onWindows);

  testWidgets("Given Bring in on Windows, page 17's four sessions running, "
      'when you bring Design pages in and the server refuses it, '
      'then why is announced, at once.', (tester) async {
    final backend = BringInPage.backend()
      ..bringInRefusal = const Refused('no folder at ~/code/kestrel');
    await showBringInPage(tester, backend);
    announced(tester);

    await bringInRow(tester, 'Design pages');

    expect(announced(tester), [
      (words: 'no folder at ~/code/kestrel', atOnce: true),
    ]);
  }, variant: onWindows);

  testWidgets('Given a PC on Windows with no network your phone can reach, '
      'when Pair a phone is opened, '
      'then why there is no code is announced, at once.', (tester) async {
    final clock = drawingClock(DateTime(2026, 12, 13, 14, 30));
    await startPairing(
      tester,
      FakeBackend(
        chats: [ChatState.search],
        clock: clock,
        machine: const Machine(host: 'Studio-PC', name: 'Studio-PC'),
      ),
      clock: clock,
      network: TableNetwork(
        [(address: '10.8.0.2', interface: 30)],
        tells: {30: tunnelAdapter, 12: wifiCard},
        routed: 30,
      ),
    );
    announced(tester);

    await openPairPhone(tester);
    await settle(tester);

    expect(announced(tester), [
      (
        words:
            "This PC isn't on a network your phone can reach. Connect it to your "
            'Wi-Fi.',
        atOnce: true,
      ),
    ]);
  }, variant: onWindows);

  testWidgets(
    "Given harbor's #6150 at a glance on Windows, Release notes on it, "
    'when Say it needs a test of its own. is sent from its box as a note, '
    "then where it went is announced, after what's being read.",
    (tester) async {
      await glanceLocalDatabase(
        tester,
        backendOn(chat: HarborAsk.releaseNotes.id),
      );
      announced(tester);

      await sendNoteInGlance(tester, 'Say it needs a test of its own.');

      expect(announced(tester), [
        (
          words: IssueGlanceOver.noteWith(HarborAsk.releaseNotes.name),
          atOnce: false,
        ),
      ]);
    },
    variant: onWindows,
  );

  testWidgets(
    "Given the review of picker.dart open on Windows, its pill on the first of its two changes, "
    "when the pill's › is clicked, "
    "then the change you come to is announced, after what's being read.",
    (tester) async {
      await startWithReview(tester, ReviewPage.backend());
      await openReviewOnFile(tester, 'picker.dart');
      announced(tester);

      await tester.tap(inReviewPill(find.bySemanticsLabel('Next change')));
      await letPageSettle(tester);

      expect(announced(tester), [(words: '2 of 2', atOnce: false)]);
    },
    variant: onWindows,
  );

  testWidgets("Given harbor's PR #5602 open on Windows while its files come, "
      'when they are in and its packages wait for your word, '
      "then that is announced last, after what's being read.", (tester) async {
    final review = ComingReview();
    await startOnHarbor(
      tester,
      review.backend,
      window: const Size(1920, 1000),
      frame: FakeFrame(sideWidths: const SideWidths(panel: besidePanel)),
    );
    await openComing(tester);
    announced(tester);

    review
      ..comes()
      ..tells(coming: packagesWait);
    await waitOutMotion(tester);

    final said = announced(tester).last;
    expect(said.words, endsWith('Code navigation is off'));
    expect(said.atOnce, isFalse);
  }, variant: onWindows);
}
