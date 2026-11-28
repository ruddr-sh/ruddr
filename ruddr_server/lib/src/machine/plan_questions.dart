import 'dart:async';
import 'dart:math';

import '../decisions/decision_service.dart';
import '../generated/protocol.dart';
import '../serial.dart';
import 'subscriptions.dart';
import 'usage_reading.dart';

/// A change of a subscription's allowance its readings show (S222;
/// [planChangeOf]): [why], in words, and the plan its figures point to,
/// none where they point to none.
typedef PlanChange = ({String why, SubscriptionPlan? pick});

/// The plans a subscription can be on, in the order its question lists
/// them: [SubscriptionPlan.unknown] is a newer side's, never one of them.
const plans = [
  SubscriptionPlan.pro,
  SubscriptionPlan.max,
  SubscriptionPlan.ultra,
];

/// How much each plan's week weighs, as Pro's (subscriptions.md, Providers:
/// the owner's plans page): the pick's scale.
const _weights = {
  SubscriptionPlan.pro: 1.0,
  SubscriptionPlan.max: 5.0,
  SubscriptionPlan.ultra: 10.0,
};

/// The change of allowance [after], a subscription's newer reading, shows
/// against [before], the newest one known before it, on [plan], its plan
/// as kept (S222; subscriptions.md, A subscription's plan); null for none,
/// as for an [after] no newer than [before]:
///
/// - its 5 hours going: Ultra, the one plan with none, is picked;
/// - its 5 hours appearing: the plan with 5 hours nearest [plan]'s week
///   times how far its use fell, as below, is picked;
/// - its week's left rising by more than a point with the same reset: the
///   plan whose week is nearest [plan]'s times how far its use fell, as
///   fivefold from Pro is Max, is picked.
///
/// None is picked for no [plan], or a week whose use can't be compared.
PlanChange? planChangeOf(
  UsageReading before,
  UsageReading after,
  SubscriptionPlan? plan,
) {
  if (!after.at.isAfter(before.at)) return null;
  UsageWindow? of(UsageReading reading, UsageWindowKind kind) =>
      reading.windows.where((window) => window.kind == kind).firstOrNull;
  final hoursBefore = of(before, UsageWindowKind.fiveHours);
  final hoursAfter = of(after, UsageWindowKind.fiveHours);
  final weekBefore = of(before, UsageWindowKind.week);
  final weekAfter = of(after, UsageWindowKind.week);
  final usedBefore = weekBefore?.usedPercent;
  final usedAfter = weekAfter?.usedPercent;
  final resetBefore = weekBefore?.resetsAt;
  final resetAfter = weekAfter?.resetsAt;
  final sameWeek =
      resetBefore != null &&
      resetAfter != null &&
      resetBefore.isAtSameMomentAs(resetAfter);
  // How many times its week's room grew, from its use with one reset.
  final grew = sameWeek && usedBefore != null && usedAfter != null
      ? (usedAfter > 0 ? usedBefore / usedAfter : null)
      : null;
  final weight = _weights[plan];
  SubscriptionPlan? nearest(Iterable<SubscriptionPlan> among) {
    if (weight == null || grew == null) return null;
    final aimed = log(weight * grew);
    SubscriptionPlan? best;
    for (final each in among) {
      final distance = (log(_weights[each]!) - aimed).abs();
      if (best == null || distance < (log(_weights[best]!) - aimed).abs()) {
        best = each;
      }
    }
    return best;
  }

  if (hoursBefore != null && hoursAfter == null) {
    return (
      why: 'its 5 hours went, as on Ultra, which has none',
      pick: SubscriptionPlan.ultra,
    );
  }
  if (hoursBefore == null && hoursAfter != null) {
    return (
      why: 'it has 5 hours now, which Ultra has none of',
      pick: nearest([SubscriptionPlan.pro, SubscriptionPlan.max]),
    );
  }
  if (sameWeek &&
      usedBefore != null &&
      usedAfter != null &&
      usedBefore - usedAfter > 1) {
    return (
      why: 'its week shows more room than before with the same reset',
      pick: nearest(plans),
    );
  }
  return null;
}

/// The server's own question of each subscription's plan, other than Main's,
/// which its login names (S222; subscriptions.md, A subscription's plan;
/// the coordinator's answer to S222's ask):
///
/// - one whose plan is unset, as one added before S222 or with none at Add,
///   is asked once, with nothing picked, at the first reading a chat's
///   status line gives of it;
/// - one is asked again when a reading shows its allowance changed
///   ([planChangeOf]), the plan its figures point to first, marked
///   `{rec}`;
/// - once per change: the reading's time is kept on its row
///   ([ClaudeSubscription.planAskedAt]), so a restart never asks it again,
///   and none is asked while its question is open;
/// - as a decision of the server's own, in Needs you, in the chat whose
///   status line read it, or its coordinator's ([askIn]), as the login's
///   check is (AutoResume): Pro, Max and Ultra;
/// - your answer sets its plan, and a plan set on its row meanwhile
///   ([setPlan]) withdraws the question.
///
/// It takes the readings from its making on, and acts on them once
/// [start]ed, after the chats and the decisions are read.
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
  }

  final Subscriptions subscriptions;
  final DecisionService decisions;

  /// The chat a question about chat [chatId]'s reading opens in: its
  /// coordinator's for a member, else its own.
  final int Function(int chatId) askIn;

  final void Function(String message) _log;
  final _serial = Serial();
  final _started = Completer<void>();
  late final StreamSubscription<SubscriptionRead> _reads;
  StreamSubscription<ServerAnswer>? _answers;

  /// The topic its questions open in.
  static const topic = 'plan';

  /// Why the plan is asked, as the owner put it (providers page, n9).
  static const _why =
      'The plan information is used to calculate the combined weekly limits. '
      'It does not alter the functioning of the app and can be updated on '
      'its row at any time.';

  /// Acts on the readings taken so far, and on each later one, and hears
  /// your answers.
  void start() {
    _answers ??= decisions.serverAnswers.listen(
      (answer) => unawaited(_serial.run(() => _answered(answer))),
    );
    if (!_started.isCompleted) _started.complete();
  }

  Future<void> close() async {
    await _reads.cancel();
    await _answers?.cancel();
  }

  /// Sets subscription [id]'s plan to [plan], as its row does: the question
  /// open on it, if any, is withdrawn, as no longer needed.
  ///
  /// Throws [AgentException] `notFound` for no such subscription kept.
  Future<void> setPlan(int id, SubscriptionPlan plan) async {
    final open = await subscriptions.setPlan(id, plan);
    if (open != null) {
      await decisions.withdrawServerDecision(
        open,
        'Its plan was set on its row: ${_title(plan)}.',
      );
    }
  }

  Future<void> _onRead(SubscriptionRead read) async {
    await _started.future;
    final row = subscriptions.byId(read.subscriptionId);
    final chatId = read.chatId;
    if (row == null || chatId == null || row.planQuestionId != null) return;
    final asked = row.planAskedAt;
    final at = read.reading.at;
    if (asked != null && !at.isAfter(asked)) return;
    final PlanChange? change;
    if (row.plan == null) {
      // Unset: asked once, with nothing picked.
      if (asked != null) return;
      change = null;
    } else {
      final before = read.before;
      change = before == null
          ? null
          : planChangeOf(before, read.reading, row.plan);
      if (change == null) return;
    }
    int? question;
    try {
      question = await decisions.openServerDecision(
        askIn(chatId),
        topic: topic,
        kind: DecisionKind.one,
        markdown: _markdownOf(row.name, change),
      );
    } on Object catch (error) {
      _log('could not ask ${row.name}\'s plan: $error');
    }
    await subscriptions.asked(row.id!, at: at, questionId: question);
  }

  Future<void> _answered(ServerAnswer answer) async {
    final row = subscriptions.all
        .where((each) => each.planQuestionId == answer.id)
        .firstOrNull;
    if (row == null || answer.options.length != 1) return;
    final title = answer.options.single.trim().toLowerCase();
    final plan = plans.where((each) => each.name == title);
    if (plan.isEmpty) return;
    await subscriptions.setPlan(row.id!, plan.single);
  }

  /// The question of [name]'s plan: unset with no [change], else what
  /// changed, the plan picked first.
  static String _markdownOf(String name, PlanChange? change) {
    final pick = change?.pick;
    final options = [
      ?pick,
      ...plans.where((each) => each != pick),
    ];
    return [
      if (change == null) ...[
        '# What plan is $name on?',
        '$name\'s plan isn\'t set. $_why',
      ] else ...[
        '# What plan is $name on now?',
        '$name\'s allowance changed: ${change.why}. $_why',
      ],
      '',
      for (final (index, each) in options.indexed) ...[
        '## ${String.fromCharCode(65 + index)}. ${_title(each)}'
            '${each == pick ? ' {rec}' : ''}',
        '',
      ],
    ].join('\n');
  }

  static String _title(SubscriptionPlan plan) => switch (plan) {
    SubscriptionPlan.pro => 'Pro',
    SubscriptionPlan.max => 'Max',
    SubscriptionPlan.ultra => 'Ultra',
    SubscriptionPlan.unknown => 'Unknown',
  };
}
