import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/goals.dart';
import 'package:ruddr_flutter/src/phone/decision_screen.dart';
import 'package:ruddr_flutter/src/shell/chat_area.dart' show ChatBody;
import 'package:ruddr_flutter/src/shell/decision_view.dart' show DecisionPane;
import 'package:ruddr_flutter/src/theme/motion.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/goals.dart';
import '../support/motion.dart';
import '../support/phone_decision.dart' show decisionField, showPhoneDecision;
import '../support/phone_decision_fixtures.dart';
import 'chat_name_test.dart' show appBarName, nameField;
import 'sideways_room_test.dart' show caretAt, draftField, searchName, send;
import 'sideways_test.dart' show setKeyboard, setSideways, sideways;

// While you write, your words and their button come first (phone.md; A418):
// on a phone on its side, over a keyboard that leaves the box less than a
// line, what stands over it goes, its head whole, and is back as the keyboard
// goes (L647).

/// Opens Search on a phone on its side, its goal [goal].
Future<void> openSearchSideways(WidgetTester tester, {ChatGoal? goal}) async {
  setSideways(tester);
  final backend = searchWith(const []);
  if (goal != null) backend.setGoal(ChatState.search.id, goal: goal);
  await pumpApp(tester, backend: backend);
  openChat(tester, ChatState.search.id);
  await settle(tester);
}

/// Types [words] in Search's box, the keyboard [keyboard] px tall.
Future<void> writeOver(
  WidgetTester tester, {
  required double keyboard,
  required String words,
}) async {
  await tester.showKeyboard(draftField);
  setKeyboard(tester, keyboard);
  await settle(tester);
  await tester.enterText(draftField, words);
  await settle(tester);
}

void main() {
  testWidgets("Given Search's chat open on a phone on its side, "
      'when you write in its box over a keyboard 263 px tall, '
      'then its head is out of sight, whole.', (tester) async {
    await openSearchSideways(tester);

    await writeOver(tester, keyboard: 263, words: 'Try the wider one');

    expect(searchName.hitTestable(), findsNothing);
    expect(
      tester.getRect(find.byType(ChatBody)).top,
      moreOrLessEquals(tester.view.padding.top),
    );
  });

  testWidgets(
    "Given Search's head out of sight as you write over a keyboard 263 px tall on a phone on its side, "
    'when the keyboard goes, '
    'then its head is back where it was.',
    (tester) async {
      await openSearchSideways(tester);
      final before = tester.getRect(searchName);
      await writeOver(tester, keyboard: 263, words: 'Try the wider one');

      setKeyboard(tester, 0);
      await settle(tester);

      expect(searchName.hitTestable(), findsOneWidget);
      expect(tester.getRect(searchName), before);
    },
  );

  testWidgets("Given you in the box of Search's chat on a phone on its side, "
      'when a keyboard 263 px tall comes up, '
      'then its head slides up out of sight, a step each frame.', (
    tester,
  ) async {
    await openSearchSideways(tester);
    await tester.showKeyboard(draftField);

    setKeyboard(tester, 263);
    // The frame that finds the box short, and the one the head leaves in.
    await tester.pump();
    await tester.pump();
    final tops = await eachFrame(
      tester,
      Motion.full.medium * 2,
      () => tester.getRect(find.byType(ChatBody)).top,
    );

    expect(tops, stepsEachFrameTo(tester.view.padding.top));
  });

  testWidgets("Given Search's chat open on a phone on its side, "
      'when you rename it in its head over a keyboard 263 px tall, '
      'then the name you type stays in sight.', (tester) async {
    await openSearchSideways(tester);

    await tester.tap(appBarName('Search'));
    await tester.pump();
    setKeyboard(tester, 263);
    await settle(tester);
    await tester.enterText(nameField, 'Search empty state');
    await settle(tester);

    expect(nameField.hitTestable(), findsOneWidget);
  });

  testWidgets(
    "Given Search's chat with a goal on its box's head, open on a phone on its side, "
    'when you write in its box over a keyboard 300 px tall, '
    'then the line you write and Send stand whole in sight, over the keyboard.',
    (tester) async {
      await openSearchSideways(
        tester,
        goal: const ChatGoal(
          objective: 'Capture B at both widths',
          state: GoalState.unchecked,
          actions: [GoalAction.clear],
        ),
      );
      const words = 'Try the wider one';

      await writeOver(tester, keyboard: 300, words: words);

      final line = caretAt(tester, words.length);
      final field = tester.getRect(draftField);
      final top = tester.view.padding.top;
      expect(line.top, greaterThanOrEqualTo(top));
      expect(line.top, greaterThanOrEqualTo(field.top));
      expect(line.bottom, lessThanOrEqualTo(field.bottom));
      expect(tester.getRect(send).top, greaterThanOrEqualTo(line.bottom));
      expect(
        tester.getRect(send).bottom,
        lessThanOrEqualTo(sideways.height - 300),
      );
    },
  );

  testWidgets('Given P13 on its screen on a phone on its side, '
      'when a keyboard 300 px tall comes up for its note, '
      'then its head slides up out of sight, a step each frame.', (
    tester,
  ) async {
    await showPhoneDecision(
      tester,
      PhoneDecisionPage.backend(),
      PhoneDecisionPage.p13.id,
    );
    setSideways(tester);
    await settle(tester);
    await tester.showKeyboard(decisionField);

    setKeyboard(tester, 300);
    // The frame that finds the box short, and the one the head leaves in.
    await tester.pump();
    await tester.pump();
    final pane = find.descendant(
      of: find.byType(DecisionScreen),
      matching: find.byType(DecisionPane),
    );
    final tops = await eachFrame(
      tester,
      Motion.full.medium * 2,
      () => tester.getRect(pane).top,
    );

    expect(tops, stepsEachFrameTo(tester.view.padding.top));
  });
}
