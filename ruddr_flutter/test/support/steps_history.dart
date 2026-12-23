import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/on_its_way.dart' show FaceLeaves;
import 'package:ruddr_flutter/src/shell/thread_view.dart';

import 'fixtures.dart';
import 'kept_chats.dart' show FilledChats;
import 'threads.dart' show historyFaceAtTop;

// A chat's history in S598's shape (docs/probes/s598-history-by-sight.md),
// its counts only, every word made up: turns of yours, the agent taking
// 1,331 steps between your question and its answer.

/// How many steps the agent takes between your question and its answer,
/// as between two of the coordinator's messages (S598).
const stepsATurn = 1331;

/// Your question of turn [turn].
String questionOf(int turn) => 'Question $turn?';

/// The agent's answer in turn [turn].
String answerOf(int turn) => 'Answer $turn.';

/// What the agent's step [step] of turn [turn] says, a call of Bash.
String stepOf(int turn, int step) => 'Check $turn.$step';

/// [turns] turns, from turn 1, each your question, the agent's [steps]
/// calls of Bash, and its answer, a second apart, the last a minute before
/// the page's rows were drawn ([ChatState.drawnAt]); [card], made at its
/// time, a second after the answer of turn [cardAfter].
List<ThreadItem> stepsTurns(
  int turns, {
  int steps = stepsATurn,
  ThreadItem Function(DateTime at)? card,
  int? cardAfter,
}) {
  final start = ChatState.drawnAt.subtract(
    Duration(minutes: 1, seconds: turns * (steps + 3)),
  );
  DateTime at(int turn, int second) =>
      start.add(Duration(seconds: (turn - 1) * (steps + 3) + second));
  return [
    for (var turn = 1; turn <= turns; turn++) ...[
      YourMessage(id: 'ask-$turn', at: at(turn, 0), text: questionOf(turn)),
      for (var step = 1; step <= steps; step++)
        ToolCall(
          id: 'step-$turn-$step',
          at: at(turn, step),
          name: 'Bash',
          summary: stepOf(turn, step),
        ),
      AgentMessage(
        id: 'answer-$turn',
        at: at(turn, steps + 1),
        text: answerOf(turn),
      ),
      if (turn == cardAfter && card != null) card(at(turn, steps + 2)),
    ],
  ];
}

/// Gives [chat] on [backend] the history above its turn that fills a view,
/// as a server since S598 holds it in the chat's model (A170): the
/// [pieces] pieces above the turn, as a page by pieces cuts them.
void fillAboveTurn(FakeBackend backend, ChatId chat, {required int pieces}) {
  final turn = backend.turnOf(chat).before;
  if (turn == null) return;
  backend.fills[chat] = backend.piecesBefore(chat, int.parse(turn), pieces);
}

/// The open chat's thread's scroll.
ScrollPosition threadScrollIn(WidgetTester tester) => tester
    .state<ScrollableState>(
      find
          .descendant(
            of: find.byType(ThreadView),
            matching: find.byType(Scrollable),
          )
          .first,
    )
    .position;

/// The turns of the questions and answers the open chat's thread draws in
/// its view, whole or in part, as [stepsTurns] numbers them.
Set<int> turnsInSight(WidgetTester tester) {
  final view = tester.getRect(
    find
        .descendant(
          of: find.byType(ThreadView),
          matching: find.byType(Scrollable),
        )
        .first,
  );
  final said = RegExp(r'^(?:Question (\d+)\?|Answer (\d+)\.)$');
  return {
    for (final element
        in find
            .descendant(
              of: find.byType(ThreadView),
              matching: find.textContaining(said, findRichText: true),
            )
            .evaluate())
      if (element.renderObject case final RenderBox box
          when (box.localToGlobal(Offset.zero) & box.size).overlaps(view))
        if (said.firstMatch(switch (element.widget) {
              RichText(:final text) => text.toPlainText(),
              Text(:final data) => data ?? '',
              _ => '',
            })
            case final match?)
          int.parse(match.group(1) ?? match.group(2)!),
  };
}

/// Whether the open chat's agent's face stands at the top of its thread
/// for older history, or leaves from there.
({bool stands, bool leaves}) faceAtTop() => (
  stands: historyFaceAtTop.evaluate().isNotEmpty,
  leaves: find
      .descendant(
        of: find.byType(ThreadView),
        matching: find.byType(FaceLeaves),
      )
      .evaluate()
      .isNotEmpty,
);

/// [chat]'s thread on a server before S598, pages of fifty items: your
/// question, a run of [steps] of the agent's steps as turn 1's, and its
/// [messages] after them, its model holding the question, the whole run as
/// a rest, which it folds into its last line (A396), and the messages but
/// the last, its turn.
FilledChats foldedRunBefore(
  ChatId chat, {
  required int steps,
  required int messages,
}) {
  final at = ChatState.drawnAt.subtract(const Duration(minutes: 5));
  final thread = [
    YourMessage(id: 'ask', at: at, text: questionOf(1)),
    for (var step = 1; step <= steps; step++)
      ToolCall(
        id: 'step-1-$step',
        at: at.add(Duration(seconds: step)),
        runId: 'step-1-1',
        runAt: step - 1,
        name: 'Bash',
        summary: stepOf(1, step),
      ),
    for (var message = 1; message <= messages; message++)
      AgentMessage(
        id: 'answer-$message',
        at: at.add(Duration(seconds: steps + message)),
        text: 'Release note $message.',
      ),
  ];
  return FilledChats(
      chats: ChatState.atRest,
      threads: {chat: thread},
      turnSize: 1,
      pageSize: 50,
    )
    ..fills[chat] = ThreadPage(
      items: [
        thread.first,
        RunRest(
          id: 'rest:step-1-1',
          at: thread[1].at,
          count: steps,
          firstId: 'step-1-1',
          runId: 'step-1-1',
          runAt: 0,
          wholeAt: '${steps + 1}',
          lead: const PageLead(yours: true, turnEnded: false),
        ),
        ...thread.skip(steps + 1).take(messages - 1),
      ],
    );
}
