import 'dart:async';

import '../agents/agent_programs.dart' show tokenAgent;
import '../decisions/decision_service.dart';
import '../generated/protocol.dart';
import '../serial.dart';
import 'subscriptions.dart';
import 'usage_reading.dart';

/// The plans a subscription can be on, in the order its question lists
/// them: [SubscriptionPlan.unknown] is a newer side's, never one of them.
const plans = [
  SubscriptionPlan.pro,
  SubscriptionPlan.max,
  SubscriptionPlan.ultra,
];

/// The server's own question of each subscription's plan, other than Main's,
/// which its login names (S222; subscriptions.md, A subscription's plan;
/// the coordinator's answer to S222's ask):
///
/// - one whose plan is unset, as one added before S222 or with none at Add,
///   is asked once, with nothing picked, at the first reading a chat's
///   status line gives of it; the reading's time is kept on its row
///   ([AgentSubscription.planAskedAt]), so a restart never asks it again;
/// - no reading asks a set one (S245, subscriptions/p3 A): neither a week
///   that shows more room with the same reset nor 5 hours that come or
///   go, since an idle chat's older status line and an idle subscription
///   read that way on any plan. A change of plan is yours to set on its
///   row;
/// - as a decision of the server's own, in Needs you, in the chat whose
///   status line read it, or its coordinator's ([askIn]), as the login's
///   check is (AutoResume): Pro, Max and Ultra;
/// - your answer sets its plan, as it does to a question a change asked
///   before S245, still open, and a plan set on its row meanwhile
///   ([setPlan]) withdraws the question;
/// - your note on its question, settled or withdrawn, reopens it, as any
///   decision's does (A383), and your answer then sets its plan again. A
///   server from before A383 let a question go from its row once answered,
///   or once its row set the plan; as it [start]s, each such question goes
///   back to its row ([_relink]).
///
/// It takes the readings and your answers from its making on, and acts on them
/// once [start]ed, after the chats and the decisions are read: an answer you
/// give while the server starts is told once (S991).
final class PlanQuestions {
  PlanQuestions({
    required this.subscriptions,
    required this.decisions,
    required Stream<SubscriptionRead> reads,
    required this.askIn,
    void Function(String message)? log,
  }) : _log = log ?? ((_) {}) {
    _reads = reads.listen(
      (read) => unawaited(_serial.run(() => _onRead(read))),
    );
    _answers = decisions.serverAnswers.listen(
      (answer) => unawaited(
        _started.future.then((_) => _serial.run(() => _answered(answer))),
      ),
    );
  }

  final Subscriptions subscriptions;
  final DecisionService decisions;

  /// The chat a question about chat [chatId]'s reading opens in: its
  /// coordinator's for a member, else its own.
  final int Function(int chatId) askIn;

  final void Function(String message) _log;
  final _serial = Serial('plan questions');
  final _started = Completer<void>();
  late final StreamSubscription<SubscriptionRead> _reads;
  late final StreamSubscription<ServerAnswer> _answers;

  /// The topic its questions open in.
  static const topic = 'plan';

  /// Why the plan is asked, as the owner put it (providers page, n9).
  static const _why =
      'The plan information is used to calculate the combined weekly limits. '
      'It does not alter the functioning of the app and can be updated on '
      'its row at any time.';

  /// Acts on the readings and your answers taken so far, and on each later
  /// one.
  void start() {
    if (_started.isCompleted) return;
    // Ahead of any answer heard.
    unawaited(_serial.run(_relink));
    _started.complete();
  }

  Future<void> close() async {
    await _reads.cancel();
    await _answers.cancel();
  }

  /// Sets subscription [id]'s plan to [plan], as its row does: its
  /// question, while it's open, is withdrawn, as no longer needed.
  ///
  /// Throws [AgentException] `notFound` for no such subscription kept.
  Future<void> setPlan(int id, SubscriptionPlan plan) async {
    final question = await subscriptions.setPlan(id, plan);
    if (question != null) {
      await decisions.withdrawServerDecision(
        question,
        'Its plan was set on its row: ${_title(plan)}.',
      );
    }
  }

  Future<void> _onRead(SubscriptionRead read) async {
    await _started.future;
    // The plans asked are those of the subscriptions added with a token.
    final row = subscriptions.ofAgent(tokenAgent, read.subscriptionId);
    final chatId = read.chatId;
    if (row == null || chatId == null || row.planQuestionId != null) return;
    // Unset and never asked: asked once, with nothing picked.
    if (row.plan != null || row.planAskedAt != null) return;
    int? question;
    try {
      question = await decisions.openServerDecision(
        askIn(chatId),
        topic: topic,
        kind: DecisionKind.one,
        markdown: _markdownOf(row.name),
      );
    } on Object catch (error) {
      _log('could not ask ${row.name}\'s plan: $error');
    }
    await subscriptions.asked(
      row.id!,
      at: read.reading.at,
      questionId: question,
    );
  }

  /// Links each subscription with no plan question kept to the one the
  /// server asked of it, as a server from before A383 let it go once your
  /// answer or its row set the plan: the server's own decision of [topic]
  /// whose question is the one it wrote for the subscription's name, "What
  /// plan is Second on?", or "What plan is Second on now?" as a change asked
  /// it before S245, opened after the subscription was added (the
  /// coordinator's ruling on A383's round 3): one opened before it, or
  /// with no time kept, is a removed one's of the name it's added again
  /// under, or can't be told from one. Linked only where exactly one is
  /// its, and none other's; one renamed since, or matched twice, stays as
  /// it is.
  Future<void> _relink() async {
    final rows = subscriptions.of(tokenAgent);
    if (rows.every((row) => row.planQuestionId != null)) return;
    final asked = await decisions.serverDecisionsOf(topic);
    final kept = {for (final row in rows) ?row.planQuestionId};
    for (final row in rows) {
      if (row.planQuestionId != null) continue;
      final questions = {
        'What plan is ${row.name} on?',
        'What plan is ${row.name} on now?',
      };
      final its = [
        for (final decision in asked)
          if (questions.contains(decision.question) &&
              (decision.openedAt?.isAfter(row.addedAt) ?? false) &&
              !kept.contains(decision.id))
            decision.id,
      ];
      if (its.length != 1) continue;
      await subscriptions.linkQuestion(row.id!, its.single);
      kept.add(its.single);
    }
  }

  Future<void> _answered(ServerAnswer answer) async {
    final row = subscriptions
        .of(tokenAgent)
        .where((each) => each.planQuestionId == answer.id)
        .firstOrNull;
    if (row == null || answer.options.length != 1) return;
    final title = answer.options.single.trim().toLowerCase();
    final plan = plans.where((each) => each.name == title);
    if (plan.isEmpty) return;
    await subscriptions.setPlan(row.id!, plan.single);
  }

  /// The question of [name]'s unset plan, nothing picked.
  static String _markdownOf(String name) => [
    '# What plan is $name on?',
    '$name\'s plan isn\'t set. $_why',
    '',
    for (final (index, each) in plans.indexed) ...[
      '## ${String.fromCharCode(65 + index)}. ${_title(each)}',
      '',
    ],
  ].join('\n');

  static String _title(SubscriptionPlan plan) => switch (plan) {
    SubscriptionPlan.pro => 'Pro',
    SubscriptionPlan.max => 'Max',
    SubscriptionPlan.ultra => 'Ultra',
    SubscriptionPlan.unknown => 'Unknown',
  };
}
