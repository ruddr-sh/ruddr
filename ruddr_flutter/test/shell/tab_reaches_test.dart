import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/live_terminal.dart' show ChatTerminal;
import 'package:ruddr_flutter/src/shell/composer.dart' show Composer;
import 'package:ruddr_flutter/src/shell/live_line.dart' show LiveLine;
import 'package:ruddr_flutter/src/shell/screen_view.dart' show KeyedTerminal;
import 'package:ruddr_flutter/src/shell/team.dart' show StripRow;
import 'package:ruddr_flutter/src/shell/thread_view.dart' show ThreadView;

import '../support/agents_page_fixtures.dart';
import '../support/app.dart';
import '../support/chat_menu.dart' show railRowOf, showAgentsPage;
import '../support/chat_terminals.dart';
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart';
import '../support/fixtures.dart';
import '../support/key_stops.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/state_page_fixtures.dart';
import 'composer_test.dart' show written;
import 'goal_box_test.dart' show openSearch;
import 'live_line_test.dart' show chatsWith, messages;
import 'staged_test.dart' show codex, efforts, searchStaging;
import 'team_units_test.dart' show openTeam, sevenForImplementer;

// Tab goes through every button of the desktop's window (navigation.md, *Tab
// reaches every button*; A681), as a screen reader hears them. Its rules are in
// ../widgets/key_stops_test.dart, the phone's in ../phone/tab_reaches_test.dart.

void main() {
  readsSemantics();

  testWidgets(
    'Given a chat open beside the rail, '
    'when Tab is pressed until it comes round, '
    'then it comes on every button a screen reader can press, but the rows of a list.',
    (tester) async {
      await showAgentsPage(
        tester,
        AgentsPage.backend(),
        chat: ChatState.designPages.id,
      );
      final pressable = pressableOutsideLists(tester);

      final reached = await tabRound(tester);

      expect(pressable, isNotEmpty);
      expect(missedOf(pressable, reached), isEmpty);
    },
  );

  testWidgets(
    'Given a decision open in the panel beside its chat, '
    'when Tab is pressed until it comes round, '
    'then it comes on every button a screen reader can press, but the rows of a list.',
    (tester) async {
      await showDecision(tester, DecisionsPage.backend(), DecisionsPage.p8.id);
      final pressable = pressableOutsideLists(tester);

      final reached = await tabRound(tester);

      expect(pressable, isNotEmpty);
      expect(missedOf(pressable, reached), isEmpty);
    },
  );

  testWidgets(
    'Given a review given the window, '
    'when Tab is pressed until it comes round, '
    'then it comes on every button a screen reader can press, but the rows of a list and the lines of code.',
    (tester) async {
      await startWithReview(tester, ReviewPage.backend());
      await openReviewExpanded(tester);
      final pressable = pressableOutsideLists(tester);

      final reached = await tabRound(tester);

      expect(pressable, isNotEmpty);
      expect(missedOf(pressable, reached), isEmpty);
    },
  );

  testWidgets(
    "Given a project's Overview open, "
    'when Tab is pressed until it comes round, '
    'then it comes on every button a screen reader can press, but the rows of a list.',
    (tester) async {
      await showAgentsPage(tester, AgentsPage.backend());
      await showProject(tester, Projects.kestrel.id);
      final pressable = pressableOutsideLists(tester);

      final reached = await tabRound(tester);

      expect(pressable, isNotEmpty);
      expect(missedOf(pressable, reached), isEmpty);
    },
  );

  testWidgets('Given a decision open in the panel beside its chat, '
      'when Tab is pressed until it comes round, '
      'then a screen reader hears the keyboard on all it came on.', (
    tester,
  ) async {
    await showDecision(tester, DecisionsPage.backend(), DecisionsPage.p8.id);

    expect(await unheardRound(tester), isEmpty);
  });

  testWidgets('Given a review given the window, '
      'when Tab is pressed until it comes round, '
      'then a screen reader hears the keyboard on all it came on.', (
    tester,
  ) async {
    await startWithReview(tester, ReviewPage.backend());
    await openReviewExpanded(tester);

    expect(await unheardRound(tester), isEmpty);
  });

  testWidgets("Given a project's Overview open, "
      'when Tab is pressed until it comes round, '
      'then a screen reader hears the keyboard on all it came on.', (
    tester,
  ) async {
    await showAgentsPage(tester, AgentsPage.backend());
    await showProject(tester, Projects.kestrel.id);

    expect(await unheardRound(tester), isEmpty);
  });

  testWidgets(
    "Given Sync v2's implementer with seven units, its strip open, "
    "when Tab comes on its row's +3, "
    'then a screen reader hears the keyboard on what it found there before, by its name and its press.',
    (tester) async {
      await openTeam(tester, StatePage.backend(state: sevenForImplementer));
      final more = find.descendant(
        of: find.widgetWithText(StripRow, 'implementer'),
        matching: find.text('+3'),
      );
      final (:node, name: _, pressed: _, keyed: _) = heardAt(tester, more);

      await tabToNamed(tester, '+3');

      expect(heardAt(tester, more), (
        node: node,
        name: '+3',
        pressed: true,
        keyed: true,
      ));
    },
  );

  group('Given Design pages open with forty messages, its box with the keys,', () {
    Future<void> show(WidgetTester tester) async {
      await showAgentsPage(
        tester,
        FakeBackend(
          chats: AgentsPage.chats,
          threads: {
            ...AgentsPage.threads,
            ChatState.designPages.id: messages(40),
          },
          clock: drawingClock(AgentsPage.drawnAt),
        ),
        chat: ChatState.designPages.id,
      );
      await tester.tap(
        find.descendant(
          of: find.byType(Composer),
          matching: find.byType(EditableText),
        ),
      );
      await waitOut(tester);
    }

    testWidgets(
      "when Shift+Tab goes back to its thread, "
      'then the keyboard is on its newest message, and ↑ goes to the one before.',
      (tester) async {
        await show(tester);
        await backToThread(tester);
        final newest = placeOfKeys(tester);

        await pressOn(tester, LogicalKeyboardKey.arrowUp);

        expect(isInThread(tester), isTrue);
        expect(placeOfKeys(tester).bottom, lessThanOrEqualTo(newest.top + 1));
      },
    );

    testWidgets('when Shift+Tab goes back to its thread and Home is pressed, '
        'then the keyboard is on its first message, in sight.', (tester) async {
      await show(tester);
      await backToThread(tester);

      await pressOn(tester, LogicalKeyboardKey.home);

      final thread = tester.getRect(find.byType(ThreadView));
      expect(isInThread(tester), isTrue);
      expect(isAt(tester, find.text('Message 1', findRichText: true)), isTrue);
      expect(thread.contains(placeOfKeys(tester).center), isTrue);
    });

    testWidgets(
      'when its thread is scrolled up out of sight of its newest message and Shift+Tab goes back to it, '
      'then the keyboard is on that newest message, in sight.',
      (tester) async {
        await show(tester);
        await backToThread(tester);
        final newest = FocusManager.instance.primaryFocus!.context!.widget.key;
        await pressOn(tester, LogicalKeyboardKey.home);
        final away = FocusManager.instance.primaryFocus!.context!.widget.key;
        await tab(tester);

        await tab(tester, back: true);

        final thread = tester.getRect(find.byType(ThreadView));
        expect(away, isNot(newest));
        expect(FocusManager.instance.primaryFocus!.context!.widget.key, newest);
        expect(thread.contains(placeOfKeys(tester).center), isTrue);
      },
    );

    testWidgets(
      "when its agent starts to work and Shift+Tab goes back to its thread, "
      'then the keyboard is on its newest message, over what says it works.',
      (tester) async {
        await pumpApp(
          tester,
          backend: FakeBackend(
            chats: chatsWith(
              ChatState.designPages.copyWith(
                status: 'Drawing the Projects view',
                since: DateTime(2026, 11, 6, 14, 30, 54),
              ),
            ),
            threads: {ChatState.designPages.id: messages(3)},
          ),
        );
        await showChat(tester, ChatState.designPages.id);
        await waitOut(tester);
        final works = tester.getRect(find.byType(LiveLine));

        await backToThread(tester);

        expect(placeOfKeys(tester).bottom, lessThanOrEqualTo(works.top + 1));
        expect(placeOfKeys(tester).overlaps(works), isFalse);
      },
    );

    testWidgets("when Enter is held on Triage's row in the rail, "
        'then its box has the keys, and what was written there stays unsent.', (
      tester,
    ) async {
      await show(tester);
      await tester.tap(railRowOf('Triage'));
      await waitOut(tester);
      await tester.enterText(
        find.descendant(
          of: find.byType(Composer),
          matching: find.byType(EditableText),
        ),
        'Not yet',
      );
      await tester.tap(railRowOf('Design pages'));
      await waitOut(tester);
      await tabTo(tester, railRowOf('Design pages'));
      await downTo(tester, railRowOf('Triage'));

      await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
      await waitOut(tester);
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
      await waitOut(tester);

      expect(written(tester), 'Not yet');
      expect(boxHasKeys(tester), isTrue);
    });
  });

  testWidgets('Given two messages staged in Search, its box empty, '
      'when a screen reader presses Staged, '
      'then the newest is back in the box.', (tester) async {
    await openSearch(tester, searchStaging([efforts, codex]));
    final before = written(tester);

    await doByName(tester, 'Staged: 2');
    await waitOut(tester);

    expect((before, written(tester)), ('', efforts));
  });

  testWidgets("Given a chat's terminal in the panel, "
      'when Tab comes on it and Enter is pressed, '
      'then what you type goes to it, a Tab too.', (tester) async {
    await startOnTerminals(
      tester,
      FakeBackend(chats: ChatState.chats)..addChatTerminal(
        ChatTerminal(
          address: 't-run',
          chat: ChatState.search.id,
          name: 'flutter run',
          startedAt: DateTime(2026, 12, 7, 13, 58),
        ),
      ),
      chat: ChatState.search.id,
    );
    await openTerminals(tester);
    await tabTo(tester, find.byType(KeyedTerminal));

    await pressOn(tester, LogicalKeyboardKey.enter);
    final inIt = terminalHasKeys(tester);
    await tab(tester);

    expect((inIt, terminalHasKeys(tester)), (true, true));
  });
}
