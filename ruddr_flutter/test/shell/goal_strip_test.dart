import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/goals.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/goals.dart';
import '../support/motion.dart';
import '../support/phone.dart';

// The strip of a chat's goal or loop on its box's head (A368; goals.md,
// *It stands on the box's head*; design page 96, rules 3 and 8, and *Each
// agent's, as it stands*): its words, where it stands, and its actions at
// its end, each typing its agent's own command.

/// Search's goal, as Claude and Grok write it.
const _words =
    'Capture B with no search history, at both widths, in light and dark';

/// Opens Search on the desktop, its goal [goal] and its loop [loop].
Future<FakeBackend> openSearchWith(
  WidgetTester tester, {
  ChatGoal? goal,
  ChatLoop? loop,
}) async {
  final backend = searchWith(const [])
    ..setGoal(ChatState.search.id, goal: goal, loop: loop);
  setDesktopDrawingSize(tester);
  await pumpApp(
    tester,
    backend: backend,
    frame: FakeFrame(),
    clock: drawingClock(goalAt(14, 36)),
  );
  await deliver(tester);
  await showChat(tester, ChatState.search.id);
  return backend;
}

/// Where [label], a button of the strip's, ends, and where the strip does.
({double button, double strip}) endsOf(WidgetTester tester, String label) => (
  button: tester
      .getRect(
        find.ancestor(of: stripAction(label), matching: find.byType(Button)),
      )
      .right,
  strip: tester.getRect(goalStrip).right,
);

void main() {
  testWidgets("Given Search's goal as Claude sets it, before its first check, "
      'when Search opens, '
      'then its strip reads the goal and Set, with Clear.', (tester) async {
    await openSearchWith(
      tester,
      goal: const ChatGoal(
        objective: _words,
        state: GoalState.unchecked,
        actions: [GoalAction.clear],
      ),
    );

    expect(stripSays(tester), '$_words · Set Clear');
  });

  testWidgets("Given Search's goal as Claude checked it twice, not met, "
      'when Search opens, '
      'then its strip reads "Checked twice, not met", with Clear.', (
    tester,
  ) async {
    await openSearchWith(
      tester,
      goal: const ChatGoal(
        objective: _words,
        state: GoalState.checking,
        checks: 2,
        actions: [GoalAction.clear],
      ),
    );

    expect(stripSays(tester), '$_words · Checked twice, not met Clear');
  });

  testWidgets(
    "Given Search's goal as Claude holds it after a resume, waiting for your message, "
    'when Search opens, '
    'then its strip reads "Waits for your message", with Clear.',
    (tester) async {
      await openSearchWith(
        tester,
        goal: const ChatGoal(
          objective: _words,
          state: GoalState.waiting,
          actions: [GoalAction.clear],
        ),
      );

      expect(stripSays(tester), '$_words · Waits for your message Clear');
    },
  );

  testWidgets(
    "Given Search's goal as Grok works toward it, 3 minutes and 41,000 tokens in, "
    'when Search opens, '
    'then its strip reads "Working, 3 min · 41k tokens", with Pause.',
    (tester) async {
      await openSearchWith(
        tester,
        goal: const ChatGoal(
          objective: _words,
          state: GoalState.working,
          workedMs: 3 * 60 * 1000,
          tokens: 41000,
          actions: [GoalAction.pause],
        ),
      );

      expect(stripSays(tester), '$_words · Working, 3 min · 41k tokens Pause');
    },
  );

  testWidgets(
    "Given Search's goal as Grok works toward it, 1,240 tokens in, "
    'when Search opens, '
    'then its strip reads "Working · 1.2k tokens", as past its budget it would (L700).',
    (tester) async {
      await openSearchWith(
        tester,
        goal: const ChatGoal(
          objective: _words,
          state: GoalState.working,
          tokens: 1240,
        ),
      );

      expect(stripSays(tester), '$_words · Working · 1.2k tokens');
    },
  );

  testWidgets("Given Search's goal as Grok works toward it, one token in, "
      'when Search opens, '
      'then its strip reads "Working · 1 token" (L700).', (tester) async {
    await openSearchWith(
      tester,
      goal: const ChatGoal(
        objective: _words,
        state: GoalState.working,
        tokens: 1,
      ),
    );

    expect(stripSays(tester), '$_words · Working · 1 token');
  });

  testWidgets("Given Search's goal as Grok holds it, paused by you, "
      'when Search opens, '
      'then its strip reads Paused, with Resume.', (tester) async {
    await openSearchWith(
      tester,
      goal: const ChatGoal(
        objective: _words,
        state: GoalState.paused,
        pausedBy: GoalActor.you,
        actions: [GoalAction.resume],
      ),
    );

    expect(stripSays(tester), '$_words · Paused Resume');
  });

  testWidgets(
    "Given Search's goal as Grok holds it, paused by Grok itself after rounds with no progress, "
    'when Search opens, '
    'then its strip reads Stalled, with Resume.',
    (tester) async {
      await openSearchWith(
        tester,
        goal: const ChatGoal(
          objective: _words,
          state: GoalState.paused,
          pausedBy: GoalActor.program,
          actions: [GoalAction.resume],
        ),
      );

      expect(stripSays(tester), '$_words · Stalled Resume');
    },
  );

  testWidgets("Given Search's goal as Codex holds it, its agent blocked, "
      'when Search opens, '
      'then its strip reads Stalled, with Resume and Clear.', (tester) async {
    await openSearchWith(
      tester,
      goal: const ChatGoal(
        objective: _words,
        state: GoalState.blocked,
        workedMs: 3 * 60 * 1000,
        tokens: 41000,
        actions: [GoalAction.resume, GoalAction.clear],
      ),
    );

    expect(stripSays(tester), '$_words · Stalled Resume Clear');
  });

  testWidgets(
    "Given Search's goal as Codex holds it, 12,508 tokens in on a budget of 4,000, "
    'when Search opens, '
    'then its strip reads "12.5k of 4k tokens", with Clear.',
    (tester) async {
      await openSearchWith(
        tester,
        goal: const ChatGoal(
          objective: _words,
          state: GoalState.overBudget,
          tokens: 12508,
          budget: 4000,
          actions: [GoalAction.clear],
        ),
      );

      expect(stripSays(tester), '$_words · 12.5k of 4k tokens Clear');
    },
  );

  testWidgets("Given Search's loop every 5 minutes, its next firing at 14:40, "
      'when Search opens, '
      'then its strip reads "Every 5 minutes, next at 14:40", with Stop.', (
    tester,
  ) async {
    await openSearchWith(
      tester,
      loop: ChatLoop(
        prompt: 'Check the nightly build and say what broke',
        since: goalAt(14, 30),
        everySeconds: 300,
        nextAt: goalAt(14, 40),
      ),
    );

    expect(
      stripSays(tester),
      'Check the nightly build and say what broke · Every 5 minutes, '
      'next at 14:40 Stop',
    );
  });

  testWidgets(
    "Given Search's loop at Claude's own pace, its next firing at 14:52, "
    'when Search opens, '
    'then its strip reads "When it sees fit, next at 14:52", with Stop.',
    (tester) async {
      await openSearchWith(
        tester,
        loop: ChatLoop(
          prompt: "Watch the deploy and tell me when it's live",
          since: goalAt(14, 30),
          nextAt: goalAt(14, 52),
        ),
      );

      expect(
        stripSays(tester),
        "Watch the deploy and tell me when it's live · When it sees fit, "
        'next at 14:52 Stop',
      );
    },
  );

  testWidgets(
    "Given Search's goal as Claude sets it, its strip's Clear at its end, "
    'when Claude checks it and it reads "Checked twice, not met", '
    "then Clear ends where it did, at the strip's end.",
    (tester) async {
      final backend = await openSearchWith(
        tester,
        goal: const ChatGoal(
          objective: 'Capture B',
          state: GoalState.unchecked,
          actions: [GoalAction.clear],
        ),
      );
      final before = endsOf(tester, 'Clear');

      backend.setGoal(
        ChatState.search.id,
        goal: const ChatGoal(
          objective: 'Capture B',
          state: GoalState.checking,
          checks: 2,
          actions: [GoalAction.clear],
        ),
      );
      await deliver(tester);
      final after = endsOf(tester, 'Clear');

      expect(after, before);
    },
  );

  group("Given Search's goal as Claude checks it, not met,", () {
    testWidgets("when its strip's Clear is clicked, "
        'then Claude is sent "/goal clear".', (tester) async {
      final backend = await openSearchWith(
        tester,
        goal: const ChatGoal(
          objective: _words,
          state: GoalState.checking,
          actions: [GoalAction.clear],
        ),
      );

      await tester.tap(stripAction('Clear'), kind: PointerDeviceKind.mouse);
      await settle(tester);

      expect(backend.sent, [(ChatState.search.id, '/goal clear')]);
    });

    testWidgets('when "Next: the dark captures" is written in its box, '
        "and its strip's Clear clicked, "
        'then the box still holds "Next: the dark captures".', (tester) async {
      await openSearchWith(
        tester,
        goal: const ChatGoal(
          objective: _words,
          state: GoalState.checking,
          actions: [GoalAction.clear],
        ),
      );

      await writeInComposer(tester, 'Next: the dark captures');
      await tester.tap(stripAction('Clear'), kind: PointerDeviceKind.mouse);
      await settle(tester);

      expect(
        tester.widget<EditableText>(composerField).controller.text,
        'Next: the dark captures',
      );
    });

    testWidgets('when the goal is cleared, '
        'then its strip folds away over the change, '
        'and goes.', (tester) async {
      final backend = await openSearchWith(
        tester,
        goal: const ChatGoal(
          objective: _words,
          state: GoalState.checking,
          actions: [GoalAction.clear],
        ),
      );

      backend.setGoal(ChatState.search.id);
      await deliver(tester);
      final moved = moving(tester);
      final took = await settle(tester);

      expect(
        (moved, took <= motionLimit, goalStrip.evaluate().length),
        (true, true, 0),
      );
    });
  });

  testWidgets("Given Search's goal as Grok works toward it, "
      "when its strip's Pause is clicked, "
      'then Grok is sent "/goal pause".', (tester) async {
    final backend = await openSearchWith(
      tester,
      goal: const ChatGoal(
        objective: _words,
        state: GoalState.working,
        actions: [GoalAction.pause],
      ),
    );

    await tester.tap(stripAction('Pause'), kind: PointerDeviceKind.mouse);
    await settle(tester);

    expect(backend.sent, [(ChatState.search.id, '/goal pause')]);
  });

  testWidgets("Given Search's goal as Grok holds it, paused, "
      "when its strip's Resume is clicked, "
      'then Grok is sent "/goal resume".', (tester) async {
    final backend = await openSearchWith(
      tester,
      goal: const ChatGoal(
        objective: _words,
        state: GoalState.paused,
        pausedBy: GoalActor.you,
        actions: [GoalAction.resume],
      ),
    );

    await tester.tap(stripAction('Resume'), kind: PointerDeviceKind.mouse);
    await settle(tester);

    expect(backend.sent, [(ChatState.search.id, '/goal resume')]);
  });

  testWidgets("Given Search's loop every 5 minutes, "
      "when its strip's Stop is clicked, "
      'then Claude is asked in words that name the loop, sent as its stop under a send\'s id of its own, which the server needs to mark it so, '
      'and nothing as a message.', (tester) async {
    final backend = await openSearchWith(
      tester,
      loop: ChatLoop(
        prompt: 'Check the nightly build and say what broke',
        since: goalAt(14, 30),
        everySeconds: 300,
      ),
    );

    await tester.tap(stripAction('Stop'), kind: PointerDeviceKind.mouse);
    await settle(tester);

    expect(
      [backend.loopStops, backend.sent],
      [
        [
          (
            ChatState.search.id,
            'Stop the loop "Check the nightly build and say what broke".',
          ),
        ],
        isEmpty,
      ],
    );
  });

  testWidgets('Given Search with neither a goal nor a loop, '
      'when Claude sets a goal, '
      'then its strip opens in on the box over the change, '
      'and stands.', (tester) async {
    final backend = await openSearchWith(tester);

    backend.setGoal(
      ChatState.search.id,
      goal: const ChatGoal(
        objective: _words,
        state: GoalState.unchecked,
        actions: [GoalAction.clear],
      ),
    );
    await deliver(tester);
    final moved = moving(tester);
    final took = await settle(tester);

    expect(
      (moved, took <= motionLimit, goalStrip.evaluate().length),
      (true, true, 1),
    );
  });

  testWidgets(
    "Given Search's goal as Claude checked it twice, not met, on the phone, "
    'when Search opens, '
    'then its strip stands on its box, reading "Checked twice, not met", with Clear.',
    (tester) async {
      setPhoneDrawingSize(tester);
      await pumpApp(
        tester,
        backend: searchWith(const [])
          ..setGoal(
            ChatState.search.id,
            goal: const ChatGoal(
              objective: _words,
              state: GoalState.checking,
              checks: 2,
              actions: [GoalAction.clear],
            ),
          ),
        clock: drawingClock(goalAt(14, 36)),
      );
      await deliver(tester);
      await showChat(tester, ChatState.search.id);

      expect(stripSays(tester), '$_words · Checked twice, not met Clear');
    },
  );

  testWidgets(
    "Given Search's goal as Claude checked it twice, not met, on a phone 360 points wide, its text at 200 %, "
    'when Search opens, '
    'then its strip reads "Checked twice, not met" whole, under its words and over what you write.',
    (tester) async {
      setWindowSize(tester, narrowPhone);
      setTextScale(tester, largestText);
      await pumpApp(
        tester,
        backend: searchWith(const [])
          ..setGoal(
            ChatState.search.id,
            goal: const ChatGoal(
              objective: _words,
              state: GoalState.checking,
              checks: 2,
              actions: [GoalAction.clear],
            ),
          ),
        clock: drawingClock(goalAt(14, 36)),
      );
      await deliver(tester);
      await showChat(tester, ChatState.search.id);

      Finder reads(String words) => find.descendant(
        of: goalStrip,
        matching: find.text(words, findRichText: true),
      );
      final stands = reads('Checked twice, not met').last;
      expect(
        (
          cut: tester.renderObject<RenderParagraph>(stands).didExceedMaxLines,
          under:
              tester.getRect(stands).top >=
              tester.getRect(reads(_words).last).bottom,
          over:
              tester.getRect(stands).bottom <=
              tester.getRect(find.byType(EditableText)).top,
        ),
        (cut: false, under: true, over: true),
      );
    },
  );
}
