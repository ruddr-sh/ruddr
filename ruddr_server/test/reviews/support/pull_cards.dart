import 'dart:convert';

import 'package:ruddr_server/src/generated/protocol.dart';

import '../../chats/support/model_world.dart' show ModelStream;
import '../../github/support/harbor_pulls.dart';
import '../../hc/support/waits.dart';
import '../../team/support/team_support.dart';
import 'mooring_review.dart' show mooringUrl;

/// The review of harbor's PR #11 as its card in a chat and its row in Work say
/// how the PR stands (S1022), opened with `ruddr review open` in [chat], whose
/// project is another than harbor's, with no repository on GitHub.
final class PullCards {
  PullCards._(this.harbor, this.chat, this.pageId);

  /// What's asked of GitHub for [harbor]'s PR #11, with no review of it opened
  /// here: it has no [chat] nor [pageId].
  PullCards.of(this.harbor);

  /// Opens it in a new chat, "desk", of [harbor]'s server, its code in.
  static Future<PullCards> open(HarborPulls harbor) async {
    final world = harbor.world;
    final chat = await world.coordinatorOf('desk');
    await world.reviews.openFor(chat.token, mooringUrl);
    final pageId = (await world.pageRowsOf(chat)).single.id!;
    final cards = PullCards._(harbor, chat, pageId);
    await cards.says((card) => card.size != null, what: 'its code in');
    return cards;
  }

  final HarborPulls harbor;
  late final Teammate chat;
  late final int pageId;

  /// Its review's topic.
  static const topic = 'pr-harbor-11';

  /// A device shows its chat, or stops showing it with [shown] false, as the
  /// app tells it.
  Future<void> shows({bool shown = true}) =>
      harbor.world.chats.list.seen(chat.chatId, shows: shown, device: 1);

  /// Its card as a chat's model holds it now.
  Future<ChatReview> card() async =>
      (await harbor.world.reviews.cardOf(pageId))!;

  /// Waits until its card says what [asked] does.
  Future<void> says(
    bool Function(ChatReview card) asked, {
    required String what,
  }) => until(
    () async => switch (await harbor.world.reviews.cardOf(pageId)) {
      final card? => asked(card),
      null => false,
    },
    what: what,
  );

  /// The questions the reviews' cards asked GitHub, in order, each by the PRs it
  /// asked how they stand: the issues that one closes, which ride them (S1027), are
  /// no card's.
  List<List<int>> get questions => [
    for (final question in harbor.github.questions('PullCards'))
      if ([
            for (final match in RegExp(
              r'pullRequest\(number: (\d+)\) \{ \.\.\.(?:card|timed)\b',
            ).allMatches(question.body))
              int.parse(match[1]!),
          ]
          case final pulls when pulls.isNotEmpty)
        pulls,
  ];

  /// Those of them that asked whose move a PR is.
  int get timelinesAsked => [
    for (final question in harbor.github.questions('PullCards'))
      if (question.body.contains('timelineItems')) question,
  ].length;

  /// Waits until the cards asked GitHub [count] times more.
  Future<void> asked(int count) async {
    final had = questions.length;
    await until(
      () => questions.length >= had + count,
      what: '$count more of the cards\' questions',
    );
  }

  /// How many times its review read the PR, as it does each minute whatever a
  /// device shows.
  int get minutes => harbor.github.callsTo('${HarborPulls.api}/pulls/11');

  /// Waits until its review read the PR [count] times more.
  Future<void> minutesPass(int count) async {
    final had = minutes;
    await until(
      () => minutes >= had + count,
      what: '$count more reads of the PR',
    );
  }

  /// Each card of it that [stream] told once its chat was in, past its first
  /// [past] events, in order.
  List<ChatReview> cardsMoved(ModelStream stream, {required int past}) => [
    for (final event in stream.events.skip(past))
      if (event.pageMove case ChatPageMove(
        pageId: final id,
        :final review?,
      ) when id == pageId)
        review,
  ];

  /// Each row of it that [work], a project's work, told, past its first [past]
  /// events, in order.
  List<WorkRow> rowsMoved(List<WorkEvent> work, {required int past}) => [
    for (final event in work.skip(past))
      if (event.row case final row? when row.pageId == pageId) row,
  ];
}

/// How [pull] stands, in a line: its state; its checks, as `1 of 2 checks done,
/// 0 failed`, or that they aren't known; and whose move it is, `yours` where it
/// is, and `approved` where it says so.
String standsLine(ReviewPull? pull) => switch (pull) {
  null => 'no pull request',
  ReviewPull(:final state, :final checks, :final runningChecks) => [
    state.name,
    if (checks == null)
      'checks not known'
    else
      '${checks - runningChecks!} of $checks checks done, '
          '${pull.failedChecks} failed'
          '${pull.failingCheck == null ? '' : ', ${pull.failingCheck} first'}',
    pull.move ?? 'move not known',
    if (pull.onYou) 'yours',
    if (pull.approved) 'approved',
  ].join(' · '),
};

/// [value] as the wire carries it.
Object? onWire(Object? value) => jsonDecode(jsonEncode(value));
