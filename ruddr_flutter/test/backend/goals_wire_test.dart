import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/wire.dart';
import 'package:ruddr_flutter/src/model/agents.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/chat_model.dart';
import 'package:ruddr_flutter/src/model/goals.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

import '../support/fake_api.dart';
import 'server_backend_test.dart' show backendOver, heard;

// A chat's goal and loop, and the thread's lines of them, as the server
// tells them (S531, A368): what this app doesn't know of them, from a
// later server, is left out, and a server before S531 tells none.

/// [goal]'s fields, as a test compares them.
Object? goalFields(ChatGoal? goal) => switch (goal) {
  null => null,
  final goal => {
    'objective': goal.objective,
    'state': goal.state,
    'checks': goal.checks,
    'reason': goal.reason,
    'pausedBy': goal.pausedBy,
    'workedMs': goal.workedMs,
    'tokens': goal.tokens,
    'actions': goal.actions,
  },
};

/// [loop]'s fields, as a test compares them.
Object? loopFields(ChatLoop? loop) => switch (loop) {
  null => null,
  final loop => {
    'prompt': loop.prompt,
    'since': loop.since,
    'everySeconds': loop.everySeconds,
    'nextAt': loop.nextAt,
  },
};

/// [line]'s fields, as a test compares them.
Object? lineFields(GoalLine? line) => switch (line) {
  null => null,
  final line => {
    'step': line.step,
    'loop': line.loop,
    'by': line.by,
    'everySeconds': line.everySeconds,
  },
};

void main() {
  test(
    "Given Search's model from the server, "
    'when the server tells its goal, checked twice and not met, Clear and an action this app doesn\'t know its actions, and its loop every 5 minutes, '
    "then the models' stream tells Search's goal with Clear alone, and its loop.",
    () async {
      final api = FakeApi()..pages[(2, null)] = wire.ChatPage(items: []);
      final changes = heard(backendOver(api).watchModels());
      await pumpEventQueue();

      api.modelStreams.last.add(
        wire.ChatModelEvent(
          kind: wire.ChatModelEventKind.goal,
          chatId: 2,
          goal: wire.ChatGoal(
            objective: 'Capture B in dark',
            state: wire.ChatGoalState.checking,
            checks: 2,
            reason: "B in dark isn't captured",
            actions: [wire.GoalAction.clear, wire.GoalAction.unknown],
          ),
          loop: wire.ChatLoop(
            prompt: 'Check the build',
            since: DateTime.utc(2026, 11, 6, 14, 30),
            everySeconds: 300,
            nextAt: DateTime.utc(2026, 11, 6, 14, 40),
          ),
        ),
      );
      await pumpEventQueue();

      final told = changes.whereType<ChatGoalChanged>().single;
      expect(
        [told.chat, goalFields(told.goal), loopFields(told.loop)],
        [
          const ChatId(2),
          {
            'objective': 'Capture B in dark',
            'state': GoalState.checking,
            'checks': 2,
            'reason': "B in dark isn't captured",
            'pausedBy': null,
            'workedMs': null,
            'tokens': null,
            'actions': [GoalAction.clear],
          },
          {
            'prompt': 'Check the build',
            'since': DateTime.utc(2026, 11, 6, 14, 30),
            'everySeconds': 300,
            'nextAt': DateTime.utc(2026, 11, 6, 14, 40),
          },
        ],
      );
    },
  );

  test("Given Search's model from the server, "
      'when the server tells its goal and its loop gone, '
      "then the models' stream tells Search with neither.", () async {
    final api = FakeApi()..pages[(2, null)] = wire.ChatPage(items: []);
    final changes = heard(backendOver(api).watchModels());
    await pumpEventQueue();

    api.modelStreams.last.add(
      wire.ChatModelEvent(kind: wire.ChatModelEventKind.goal, chatId: 2),
    );
    await pumpEventQueue();

    final told = changes.whereType<ChatGoalChanged>().single;
    expect((told.chat, told.goal, told.loop), (const ChatId(2), null, null));
  });

  test('Given a goal from a later server, in a state this app doesn\'t know, '
      'when the app reads it, '
      'then it holds the goal\'s words with no state.', () {
    final goal = chatGoalOf(
      wire.ChatGoal(objective: 'Ship', state: wire.ChatGoalState.unknown),
    );

    expect((goal?.objective, goal?.state), ('Ship', null));
  });

  test(
    'Given Grok\'s goal from the server, paused by Grok itself, Resume its action, '
    'when the app reads it, '
    'then it holds it paused by its program, with Resume.',
    () {
      final goal = chatGoalOf(
        wire.ChatGoal(
          objective: 'Ship',
          state: wire.ChatGoalState.paused,
          pausedBy: wire.GoalActor.program,
          actions: [wire.GoalAction.resume],
        ),
      );

      expect(
        [goal?.state, goal?.pausedBy, goal?.actions],
        [
          GoalState.paused,
          GoalActor.program,
          [GoalAction.resume],
        ],
      );
    },
  );

  test('Given Codex\'s goal from the server, blocked, '
      'when the app reads it, '
      'then it holds it blocked.', () {
    final goal = chatGoalOf(
      wire.ChatGoal(objective: 'Ship', state: wire.ChatGoalState.blocked),
    );

    expect(goal?.state, GoalState.blocked);
  });

  test(
    'Given Codex\'s goal from the server, 12,508 tokens in on a budget of 4,000, '
    'when the app reads it, '
    'then it holds it over its budget, with both.',
    () {
      final goal = chatGoalOf(
        wire.ChatGoal(
          objective: 'Ship',
          state: wire.ChatGoalState.overBudget,
          tokens: 12508,
          budget: 4000,
        ),
      );

      expect(
        (goal?.state, goal?.tokens, goal?.budget),
        (GoalState.overBudget, 12508, 4000),
      );
    },
  );

  test('Given your message from the server that set a loop every 5 minutes, '
      'when the app reads it, '
      'then it holds your message, its loop every 5 minutes.', () {
    final item = itemOf(
      wire.ChatItem(
        id: 'loop',
        kind: wire.ChatItemKind.userText,
        at: DateTime.utc(2026, 11, 6, 14, 30),
        text: 'Check the build',
        queued: false,
        held: false,
        running: false,
        truncated: false,
        goalLine: wire.GoalLine(
          step: wire.GoalStep.started,
          loop: true,
          everySeconds: 300,
        ),
      ),
    );

    expect(lineFields((item as YourMessage?)?.goal), {
      'step': GoalStep.started,
      'loop': true,
      'by': null,
      'everySeconds': 300,
    });
  });

  test(
    'Given Ruddr\'s notice from the server that set a loop "Watch the deploy" again on a resume, '
    'when the app reads it, '
    'then it holds a notice, never your message, with the loop\'s words and its set-again line (S532).',
    () {
      final item = itemOf(
        wire.ChatItem(
          id: 'set-again',
          kind: wire.ChatItemKind.notice,
          at: DateTime.utc(2026, 11, 6, 14, 30),
          text: 'Watch the deploy',
          queued: false,
          held: false,
          running: false,
          truncated: false,
          goalLine: wire.GoalLine(step: wire.GoalStep.setAgain, loop: true),
        ),
      );

      expect(
        [(item as Notice?)?.text, lineFields(item?.goal)],
        [
          'Watch the deploy',
          {
            'step': GoalStep.setAgain,
            'loop': true,
            'by': null,
            'everySeconds': null,
          },
        ],
      );
    },
  );

  test(
    'Given the line from the server of a goal the strip\'s Clear cleared, sent as clear-1, '
    'when the app reads it, '
    'then it holds a goal\'s clear by you, sent as clear-1.',
    () {
      final item = itemOf(
        wire.ChatItem(
          id: 'clear',
          kind: wire.ChatItemKind.notice,
          at: DateTime.utc(2026, 12, 26, 14, 30),
          text: 'Goal cleared',
          queued: false,
          held: false,
          running: false,
          truncated: false,
          goalLine: wire.GoalLine(
            step: wire.GoalStep.cleared,
            loop: false,
            by: wire.GoalActor.you,
          ),
          sendId: 'clear-1',
        ),
      );

      expect(
        switch (item) {
          Notice(:final goal, :final sendId) => (goal?.step, goal?.by, sendId),
          _ => null,
        },
        (GoalStep.cleared, GoalActor.you, 'clear-1'),
      );
    },
  );

  test(
    'Given a notice from a later server, "Loop skipped · Watch the deploy", a loop\'s step this app doesn\'t know, '
    'when the app reads it, '
    'then it holds the notice\'s words as they came, a loop\'s line of a step the app doesn\'t know.',
    () {
      final item = itemOf(
        wire.ChatItem(
          id: 'later',
          kind: wire.ChatItemKind.notice,
          at: DateTime.utc(2026, 11, 6, 14, 30),
          text: 'Loop skipped · Watch the deploy',
          queued: false,
          held: false,
          running: false,
          truncated: false,
          goalLine: wire.GoalLine(step: wire.GoalStep.unknown, loop: true),
        ),
      );

      expect(
        [(item as Notice?)?.text, lineFields(item?.goal)],
        [
          'Loop skipped · Watch the deploy',
          {
            'step': GoalStep.other,
            'loop': true,
            'by': null,
            'everySeconds': null,
          },
        ],
      );
    },
  );

  test('Given an agent the server says keeps goals and loops, '
      'when the app reads what it can do, '
      'then it holds goals and loops.', () {
    expect(
      [agentCanOf(wire.AgentCan.goals), agentCanOf(wire.AgentCan.loops)],
      [AgentCan.goals, AgentCan.loops],
    );
  });
}
