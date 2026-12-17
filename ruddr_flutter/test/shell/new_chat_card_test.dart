import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show AgentKind;
import 'package:ruddr_flutter/src/shell/agent_card.dart' show RunsOnCard;
import 'package:ruddr_flutter/src/shell/chat_area.dart'
    show ChatArea, NewChatProjectChip;
import 'package:ruddr_flutter/src/shell/new_chat_face.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/widgets/fold.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart'
    show MenuItem, SheetSizes;

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/shortcuts.dart' show ShortcutsPage, typeInComposer;
import '../support/system.dart';
import '../phone/sideways_test.dart' show setSideways;
import 'agent_card_models_test.dart'
    show
        claudeBeyondItsTabs,
        modelMenu,
        modelSearch,
        searchModels,
        typeInSearch;
import 'agent_card_test.dart' show agentAvatar;
import 'new_chat_runs_on_test.dart' show inNewCard, openNewChat;
import 'new_chat_test.dart' show SlowStarts, pumpUntilFound;

// A new chat's card stands in its chat area from the start, with no click
// (picker.md, *A new chat*; the owner, 2026-12-07: "On a new chat, the
// model/effort/role dialog should be always visible below, inside the chat
// area, with no need for a second click"; design page 70, section 1;
// A262): under its head, its left edge on its avatar's on the desktop, 16
// from the phone's sides as its project chip's row is, with no title, its
// rows RunsOnCard.apart apart; until your first message starts its agent,
// and then it folds away as the thread takes its place.

/// Where the new chat's card stands.
Rect cardRect(WidgetTester tester) => tester.getRect(
  find.descendant(of: newChatCard, matching: find.byType(RunsOnCard)),
);

/// The fold the new chat's card stands in, which takes it away.
Finder get cardFold =>
    find.ancestor(of: newChatCard, matching: find.byType(Fold)).first;

/// How far apart the tops of the new chat's card's [labels] stand, each
/// from the one before it.
List<double> apartIn(WidgetTester tester, List<String> labels) => [
  for (var at = 1; at < labels.length; at++)
    tester.getRect(inNewCard(labels[at])).top -
        tester.getRect(inNewCard(labels[at - 1])).top,
];

/// Opus 4.8, or what else reads [model], in what drops down under the
/// card's search.
Finder foundModel(String model) => find.descendant(
  of: modelMenu,
  matching: find.widgetWithText(MenuItem, model),
);

/// Turns the phone sideways, opens a new chat on [backend], and turns its
/// card's Model tabs into their search with ⋯.
Future<void> searchSideways(WidgetTester tester, FakeBackend backend) async {
  setSideways(tester);
  await pumpApp(tester, backend: backend);
  await chooseNewChat(tester);
  await settle(tester);
  await searchModels(tester);
}

void main() {
  group('Given Search open on the desktop, and a new chat opened from it,', () {
    late FakeBackend backend;

    setUp(() => backend = FakeBackend(chats: ChatState.atRest));

    testWidgets(
      'when it opens, '
      'then its card stands in its chat area under its head, its left edge on its avatar\'s.',
      (tester) async {
        await openNewChat(tester, backend);

        final card = cardRect(tester);
        final face = tester.getRect(
          find.descendant(
            of: find.byType(ChatArea),
            matching: find.byType(NewChatFace),
          ),
        );
        expect(
          (
            under: card.top > face.bottom,
            aligned: (card.left - face.left).abs() < 0.5,
          ),
          (under: true, aligned: true),
        );
      },
    );

    testWidgets('when it opens, '
        'then its card holds no title, its head naming the chat.', (
      tester,
    ) async {
      await openNewChat(tester, backend);

      expect(
        (
          rows: inNewCard('Agent').evaluate().length,
          title: inNewCard('New chat').evaluate().length,
          head: inChatArea('New chat').evaluate().length,
        ),
        (rows: 1, title: 0, head: 1),
      );
    });

    testWidgets(
      'when it opens, '
      "then its card's rows stand its rows' distance apart, Role to Agent, Agent to Model and Model to Effort.",
      (tester) async {
        await openNewChat(tester, backend);

        expect(apartIn(tester, ['Role', 'Agent', 'Model', 'Effort']), [
          moreOrLessEquals(RunsOnCard.apart),
          moreOrLessEquals(RunsOnCard.apart),
          moreOrLessEquals(RunsOnCard.apart),
        ]);
      },
    );

    testWidgets('when its first message is sent, its agent starting at once, '
        'then midway its card folds between its height and none.', (
      tester,
    ) async {
      await openNewChat(tester, backend);
      final whole = tester.getSize(cardFold).height;

      await sendFromComposer(tester, 'Next: the empty state for Search.');
      await tester.pump();
      await tester.pump(midMotion);

      final folding = tester.getSize(cardFold).height;
      expect(
        (
          started: backend.launched.length,
          folding: folding > 0 && folding < whole,
        ),
        (started: 1, folding: true),
      );
    });

    testWidgets(
      'when its first message is sent, '
      "then its card gives its place to the thread, its agent's avatar in its head.",
      (tester) async {
        await openNewChat(tester, backend);

        await sendFromComposer(tester, 'Next: the empty state for Search.');
        await pumpUntilFound(tester, agentAvatar);
        await settle(tester);

        expect(
          (
            cards: newChatCard.evaluate().length,
            thread: find.byType(ThreadView).evaluate().length,
          ),
          (cards: 0, thread: 1),
        );
      },
    );
  });

  group(
    'Given Search open on the desktop, and a new chat opened from it, its agent starting slowly,',
    () {
      late SlowStarts backend;

      setUp(() => backend = SlowStarts(chats: ChatState.atRest));

      testWidgets('when its first message is sent, '
          'then midway its card folds between its height and none.', (
        tester,
      ) async {
        await openNewChat(tester, backend);
        final whole = tester.getSize(cardFold).height;

        await sendFromComposer(tester, 'Next: the empty state for Search.');
        await tester.pump();
        await tester.pump(midMotion);

        expect(tester.getSize(cardFold).height, inExclusiveRange(0, whole));
      });

      testWidgets('when its first message is sent, '
          "then its card is gone within motion.md's limit.", (tester) async {
        await openNewChat(tester, backend);

        await sendFromComposer(tester, 'Next: the empty state for Search.');
        await tester.pump();
        final moved = await settle(tester);

        expect(
          (cards: newChatCard.evaluate().length, within: moved <= motionLimit),
          (cards: 0, within: true),
        );
      });
    },
  );

  testWidgets(
    "Given Search open on the desktop, and a new chat opened from it, its box keeping Claude's /model for the agent's card, "
    'when /model is written in its box and sent, '
    'then no agent starts, its box empties, and its card still stands.',
    (tester) async {
      final backend = FakeBackend(chats: ChatState.atRest)
        ..shortcutsFor = {AgentKind.claude: ShortcutsPage.claudeLists};
      await openNewChat(tester, backend);
      await typeInComposer(tester, '/model');

      await ctrlEnter(tester);
      await settle(tester);

      expect(
        (
          launched: backend.launched.length,
          box: tester.widget<EditableText>(composerField).controller.text,
          cards: newChatCard.evaluate().length,
        ),
        (launched: 0, box: '', cards: 1),
      );
    },
  );

  testWidgets(
    "Given Search open on the desktop, and a new chat opened from it, Claude's models reaching beyond its tabs, "
    'when ⋯ is clicked in its card, '
    'then its Model row is a search with the cursor in it, as its box held the cursor before.',
    (tester) async {
      await openNewChat(
        tester,
        FakeBackend(chats: ChatState.atRest)
          ..models = const [claudeBeyondItsTabs],
      );
      final boxHadIt = tester
          .widget<EditableText>(composerField)
          .focusNode
          .hasFocus;

      await searchModels(tester);

      expect(
        (
          box: boxHadIt,
          search: tester
              .widget<EditableText>(
                find.descendant(
                  of: modelSearch,
                  matching: find.byType(EditableText),
                ),
              )
              .focusNode
              .hasFocus,
        ),
        (box: true, search: true),
      );
    },
  );

  testWidgets(
    'Given reduced motion, Search open on the desktop, and a new chat opened from it, its agent starting slowly, '
    'when its first message is sent, '
    'then the next frame shows no card.',
    (tester) async {
      setReducedMotion(tester);
      await openNewChat(tester, SlowStarts(chats: ChatState.atRest));

      await sendFromComposer(tester, 'Next: the empty state for Search.');
      await tester.pump();

      expect(newChatCard, findsNothing);
    },
  );

  group('Given Home on the phone,', () {
    testWidgets(
      'when New chat is chosen, '
      "then its card stands in its chat area, 16 from the screen's sides as its project chip is.",
      (tester) async {
        setPhoneDrawingSize(tester);
        await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));

        await chooseNewChat(tester);
        await settle(tester);

        final card = cardRect(tester);
        final chip = tester.getRect(find.byType(NewChatProjectChip));
        final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
        expect(
          (
            left: (card.left - chip.left).abs() < 0.01,
            right: (screen.width - card.right - chip.left).abs() < 0.01,
          ),
          (left: true, right: true),
        );
      },
    );

    testWidgets('when New chat is chosen, '
        "then its card's rows are named at the phone sheet's size.", (
      tester,
    ) async {
      setPhoneDrawingSize(tester);
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));

      await chooseNewChat(tester);
      await settle(tester);

      expect(
        tester.widget<Text>(inNewCard('Agent')).style?.fontSize,
        SheetSizes.words,
      );
    });
  });

  testWidgets('Given a new chat on the phone, '
      'when its first message is sent, its agent starting at once, '
      'then midway its card folds between its height and none.', (
    tester,
  ) async {
    setPhoneDrawingSize(tester);
    final backend = FakeBackend(chats: ChatState.atRest);
    await pumpApp(tester, backend: backend);
    await chooseNewChat(tester);
    await settle(tester);
    final whole = tester.getSize(cardFold).height;

    await sendFromComposer(tester, 'Next: the empty state for Search.');
    await tester.pump();
    await tester.pump(midMotion);

    final folding = tester.getSize(cardFold).height;
    expect(
      (
        started: backend.launched.length,
        folding: folding > 0 && folding < whole,
      ),
      (started: 1, folding: true),
    );
  });

  group(
    'Given a new chat on a phone held sideways, its models searched from ⋯ in its card,',
    () {
      late FakeBackend backend;

      setUp(
        () =>
            backend = FakeBackend(chats: ChatState.atRest)
              ..models = const [claudeBeyondItsTabs],
      );

      testWidgets('when the keyboard comes up 200 px tall, '
          'then its search and Opus 4.8 found in it both take a touch.', (
        tester,
      ) async {
        await searchSideways(tester, backend);

        await raiseKeyboard(tester, 200);
        await settle(tester);
        await typeInSearch(tester, 'Opus 4.8');

        expect(
          (
            search: modelSearch.hitTestable().evaluate().length,
            found: foundModel('Opus 4.8').hitTestable().evaluate().length,
          ),
          (search: 1, found: 1),
        );
      });
    },
  );

  testWidgets(
    'Given a new chat on a phone held sideways, its models searched from ⋯ in its card with the keyboard up 200 px tall, '
    'when Opus 4.8 is picked from its search, the keyboard going down as the search goes, '
    'then its box comes back.',
    (tester) async {
      await searchSideways(
        tester,
        FakeBackend(chats: ChatState.atRest)
          ..models = const [claudeBeyondItsTabs],
      );
      await raiseKeyboard(tester, 200);
      await settle(tester);
      await typeInSearch(tester, 'Opus 4.8');

      await tester.tap(foundModel('Opus 4.8'));
      await lowerKeyboard(tester, 200);
      await settle(tester);

      expect(composerField.hitTestable(), findsOneWidget);
    },
  );

  testWidgets(
    'Given a new chat on the phone, its models searched from ⋯ in its card, '
    'when the keyboard comes up, '
    'then its box folds out of sight while its search takes a touch.',
    (tester) async {
      setPhoneDrawingSize(tester);
      final backend = FakeBackend(chats: ChatState.atRest)
        ..models = const [claudeBeyondItsTabs];
      await pumpApp(tester, backend: backend);
      await chooseNewChat(tester);
      await settle(tester);
      await searchModels(tester);

      await raiseKeyboard(tester, 320);
      await settle(tester);

      expect(
        (
          box: composerField.evaluate().length,
          search: modelSearch.hitTestable().evaluate().length,
        ),
        (box: 0, search: 1),
      );
    },
  );

  testWidgets(
    'Given a new chat on the phone, the keyboard up over half the screen, '
    'when its card is dragged up, '
    "then the hint that your first message starts its agent comes into sight from under the box.",
    (tester) async {
      setPhoneDrawingSize(tester);
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await chooseNewChat(tester);
      await settle(tester);
      await raiseKeyboard(
        tester,
        tester.view.physicalSize.height / tester.view.devicePixelRatio / 2,
      );
      await settle(tester);
      final hint = find.text("Your first message starts this chat's agent.");
      final before = hint.hitTestable().evaluate().length;

      await tester.drag(
        find.descendant(of: newChatCard, matching: find.text('Agent')),
        const Offset(0, -400),
      );
      await settle(tester);

      expect(
        (before: before, after: hint.hitTestable().evaluate().length),
        (before: 0, after: 1),
      );
    },
  );
}
