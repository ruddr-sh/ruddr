import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/agents.dart';
import '../model/chat.dart';
import '../model/decision.dart';
import '../model/page.dart';
import '../theme/palette.dart';
import '../theme/sizes.dart';
import '../theme/tokens.dart';
import '../widgets/glyph.dart';
import '../widgets/line_box.dart';
import '../widgets/section_label.dart';
import '../widgets/state_fade.dart';
import '../widgets/touch_target.dart';
import '../widgets/wheel_glide.dart';
import '../widgets/whole_pixels.dart';
import 'attention.dart';
import 'chat_avatar.dart';
import 'chat_list.dart';
import 'chat_menu.dart' show chatActionsProvider;
import 'decisions_state.dart';
import 'message_text.dart';
import 'open_chat.dart';
import 'open_item.dart';
import 'page_card.dart' show openPageAt;
import 'pages_state.dart';
import 'project_work.dart' show workWaitsWords;
import 'rail_choices.dart';
import 'team.dart';
import 'time.dart';

/// What waits on you: an agent's stop, one of its Allow?s, or a chat's
/// decisions, those that wait on you or those its agent goes on without,
/// as one row (round 2 of design page 2, rlist 1 and 3).
@immutable
class Need {
  const Need(this.chat, [this.approval])
    : entries = const [],
      notBlocking = false;

  /// [chat]'s [entries], its decisions and pages that wait on you, or with
  /// [notBlocking] that its agent goes on without: one row however many.
  const Need.decisions(this.chat, this.entries, {this.notBlocking = false})
    : approval = null;

  /// The chat whose agent stopped or asks, or whose decisions they are: the
  /// one the list shows, a member's coordinator's.
  final Chat chat;

  /// The Allow? it is, or null for the agent's stop or a chat's decisions.
  final Approval? approval;

  /// A chat's decisions and pages, the oldest first; none for a stop or an
  /// Allow?.
  final List<NeedEntry> entries;

  /// Whether [entries] go on without you, as Not blocking lists them.
  final bool notBlocking;

  /// What it is known by while it lasts, which its row keeps: a chat's row
  /// stays as its count changes.
  String get id => switch (approval) {
    final approval? => 'ask:${approval.id}',
    null when entries.isNotEmpty =>
      '${notBlocking ? 'goes' : 'decisions'}:${chat.id.value}',
    null => 'stop:${chat.id.value}',
  };

  /// The entry its row stands for and opens: the newest, of what waits on
  /// you as of what goes on without you (the owner, 2026-11-30: "Recent ones
  /// can be blocking current work"; L280); null for a stop or an Allow?.
  NeedEntry? get lead => entries.lastOrNull;

  /// Since when it has waited on you, when that is known: a chat's, since
  /// its [lead] was asked, which a wait keeps.
  DateTime? get since => switch (lead) {
    final lead? => lead.since,
    null => approval?.requestedAt ?? chat.since,
  };

  /// Why a member's Allow? or stop reaches you, which its row says under the
  /// rest: its coordinator's note, or the server's reason ([Approval.forward],
  /// [Chat.stopForward]). Null for anything else.
  String? get forward => switch ((approval, entries)) {
    (final approval?, _) => approval.forward,
    (null, []) => chat.stopForward,
    _ => null,
  };

  /// The same chat as it stands, the same Allow? and the same entries: a
  /// changed Allow? comes with its chat changed.
  @override
  bool operator ==(Object other) =>
      other is Need &&
      identical(other.chat, chat) &&
      other.approval?.id == approval?.id &&
      other.notBlocking == notBlocking &&
      listEquals(other.entries, entries);

  @override
  int get hashCode =>
      Object.hash(chat.id, approval?.id, notBlocking, Object.hashAll(entries));
}

/// One of a chat's rows' entries: a decision, a page with its
/// [questions], however many, as one (decisions.md, *Questions as decisions
/// on the page*), or a review that waits on you, which goes on without you
/// (review.md, *A review that waits on you*; A188).
@immutable
class NeedEntry {
  const NeedEntry.decision(ListedDecision this.decision)
    : page = null,
      review = null,
      questions = const [];

  const NeedEntry.page(AgentPage this.page, this.questions)
    : decision = null,
      review = null;

  const NeedEntry.review(AgentPage this.review)
    : decision = null,
      page = null,
      questions = const [];

  final ListedDecision? decision;
  final AgentPage? page;

  /// The review's page, whose [AgentPage.waitsOnYou] says why it waits.
  final AgentPage? review;

  /// The page's questions it stands for, in the order they were opened.
  final List<ListedDecision> questions;

  /// The decisions it holds: its own, or its page's questions.
  List<Decision> get decisions => switch (decision) {
    final listed? => [listed.decision],
    null => [for (final listed in questions) listed.decision],
  };

  /// When it was asked, when that is known: a page's, its first question;
  /// a review's, since when it has waited on you.
  DateTime? get since => switch (review) {
    final review? => review.waitsOnYouSince,
    null =>
      decisions
          .map((decision) => decision.openedAt)
          .nonNulls
          .fold(
            null,
            (DateTime? first, at) =>
                first == null || at.isBefore(first) ? at : first,
          ),
  };

  /// What a row and its card show of [review]: which review it is, its
  /// chat, its title, and why and since when it waits; a change of
  /// anything else of its page changes no row.
  static Object? _shownOf(AgentPage? review) => switch (review) {
    final review? => (
      review.id,
      review.chat,
      review.titleLabel,
      review.waitsOnYou,
      review.waitsOnYouSince,
    ),
    null => null,
  };

  @override
  bool operator ==(Object other) =>
      other is NeedEntry &&
      other.decision == decision &&
      other.page?.id == page?.id &&
      _shownOf(other.review) == _shownOf(review) &&
      listEquals(other.questions, questions);

  @override
  int get hashCode => Object.hash(
    decision,
    page?.id,
    _shownOf(review),
    Object.hashAll(questions),
  );
}

/// What Needs you lists (shell.md, *Needs you is what blocks*; round 2 of
/// design page 2, rlist 1): each stopped agent, then each Allow?, then a
/// row for each chat with decisions waiting on you, each kind oldest first.
/// Claude's own dialog is an Allow?, which stands for the stop it caused. A
/// member's stop and Allow?s go to its coordinator first, and are listed
/// once they reach you; its decisions count in its coordinator's row. A
/// decision is listed as [decisions] have it, once its question is read,
/// and while [chats] have its chat. With [pages], a page's questions count
/// once, as the page, those asked in its topic among them ([pageOfTopic]).
List<Need> needsOf(
  List<Chat> chats, [
  List<ListedDecision> decisions = const [],
  List<AgentPage>? pages,
]) => [
  ..._sorted([
    for (final chat in chats)
      if (chat.stopReachesYou) Need(chat),
  ], _oldestFirst),
  ..._sorted([
    for (final chat in chats)
      for (final approval in chat.approvalsReachingYou) Need(chat, approval),
  ], _oldestFirst),
  ..._sorted(
    _chatNeeds(chats, decisions, DecisionState.waiting, pages),
    _oldestFirst,
  ),
];

/// What Not blocking lists (shell.md, *Needs you is what blocks*; round 2,
/// rlist 3): a row for each chat with decisions and checks its agent goes
/// on without, the chat with the newest first; with [pages], a page's
/// questions count once, as the page, those asked in its topic among them
/// ([pageOfTopic]), and each review that waits on you counts once on its
/// chat's row (review.md, *A review that waits on you*; A188).
List<Need> notBlockingOf(
  List<Chat> chats,
  List<ListedDecision> decisions, [
  List<AgentPage>? pages,
]) => _sorted(
  _chatNeeds(chats, decisions, DecisionState.notBlocking, pages),
  _newestFirst,
);

/// A row for each chat with [decisions] in [state] that wait on you, the
/// chat as [chats] list it, a member's its coordinator's; with [pages],
/// those of a page's topic as one entry, the page's (needs-you/p2 E, n17:
/// a page is its topic's). One you answered, or
/// wrote to, waits on its agent, out of both lists, until it replies
/// (design page 2's round 2). Not blocking's rows hold [pages]' reviews
/// that wait on you too, each one entry ([reviewsWaitingIn]).
List<Need> _chatNeeds(
  List<Chat> chats,
  List<ListedDecision> decisions,
  DecisionState state,
  List<AgentPage>? pages,
) {
  final byId = {for (final chat in chats) chat.id: chat};
  final rows = <ChatId, (Chat, List<ListedDecision>)>{};
  for (final listed in decisions) {
    if (listed.decision.state != state || !listed.decision.onYou) continue;
    final own = byId[listed.decision.chat];
    if (own == null) continue;
    final chat = listedChatOf(own, chats);
    rows.putIfAbsent(chat.id, () => (chat, [])).$2.add(listed);
  }
  final reviews = <ChatId, List<NeedEntry>>{};
  if (state == DecisionState.notBlocking) {
    for (final review in reviewsWaitingIn(pages ?? const [])) {
      final own = byId[review.chat];
      if (own == null) continue;
      final chat = listedChatOf(own, chats);
      rows.putIfAbsent(chat.id, () => (chat, []));
      (reviews[chat.id] ??= []).add(NeedEntry.review(review));
    }
  }
  int oldestFirst(NeedEntry a, NeedEntry b) => switch ((a.since, b.since)) {
    (final a?, final b?) => a.compareTo(b),
    (null, null) => 0,
    (null, _) => 1,
    (_, null) => -1,
  };
  return [
    for (final (chat, listed) in rows.values)
      Need.decisions(
        chat,
        _sortedEntries([
          for (final (page, questions) in byPage(
            listed,
            (each) => each.decision,
            pages,
            pageOf: pageOfTopic,
          ))
            page == null
                ? NeedEntry.decision(questions.single)
                : NeedEntry.page(page, questions),
          ...?reviews[chat.id],
        ], oldestFirst),
        notBlocking: state == DecisionState.notBlocking,
      ),
  ];
}

/// The reviews of [pages] that wait on you (review.md, *A review that
/// waits on you*; A188): those whose answers or ask wait for you, as the
/// server says ([AgentPage.waitsOnYou]), but one its agent dropped.
List<AgentPage> reviewsWaitingIn(List<AgentPage> pages) => [
  for (final page in pages)
    if (page.review && !page.dropped && page.waitsOnYou != null) page,
];

/// A chat's [entries] the newest first, as its card lists them, one whose
/// time isn't known after those whose is (the owner, 2026-11-14: "Sort
/// "Needs you" hover panel from recent to older").
List<NeedEntry> _newestFirstEntries(List<NeedEntry> entries) => _sortedEntries(
  entries,
  (a, b) => switch ((a.since, b.since)) {
    (final a?, final b?) => b.compareTo(a),
    (null, null) => 0,
    (null, _) => 1,
    (_, null) => -1,
  },
);

/// [entries] in [order], those it puts level keeping theirs.
List<NeedEntry> _sortedEntries(
  List<NeedEntry> entries,
  int Function(NeedEntry, NeedEntry) order,
) {
  final indexed = entries.indexed.toList()
    ..sort((a, b) {
      final ordered = order(a.$2, b.$2);
      return ordered != 0 ? ordered : a.$1.compareTo(b.$1);
    });
  return [for (final (_, entry) in indexed) entry];
}

/// The older first, and one whose time isn't known after those whose is.
int _oldestFirst(Need a, Need b) => switch ((a.since, b.since)) {
  (final a?, final b?) => a.compareTo(b),
  (null, null) => 0,
  (null, _) => 1,
  (_, null) => -1,
};

/// The newer first, and one whose time isn't known after those whose is.
int _newestFirst(Need a, Need b) => switch ((a.since, b.since)) {
  (final a?, final b?) => b.compareTo(a),
  (null, null) => 0,
  (null, _) => 1,
  (_, null) => -1,
};

/// [needs] in [order], those it puts level keeping theirs: a sort of Dart's
/// own may swap them.
List<Need> _sorted(List<Need> needs, int Function(Need, Need) order) {
  final indexed = needs.indexed.toList()
    ..sort((a, b) {
      final ordered = order(a.$2, b.$2);
      return ordered != 0 ? ordered : a.$1.compareTo(b.$1);
    });
  return [for (final (_, need) in indexed) need];
}

/// What a chat's row says of [entry] when it is the oldest thing that
/// needs you there (needs-you/p2 E): its kind, then its question, or its
/// page's name and how many of its questions wait, as `Decision · Which
/// bar?` or `Page · Design pages, 2 questions`. A question alone on its page
/// stands as it is, as `Page · Which bar?`.
String entryWords(NeedEntry entry) =>
    '${entryKind(entry)} · ${entryWhat(entry)}';

/// What [entry] is, as its row's line names it first ([entryWords]): its
/// page's question or questions, a check, or a decision.
String entryKind(NeedEntry entry) => switch (entry) {
  NeedEntry(page: _?) => 'Page',
  NeedEntry(
    decision: ListedDecision(decision: Decision(kind: DecisionKind.check)),
  ) =>
    'Check',
  _ => 'Decision',
};

/// What [entry] asks, after its kind ([entryWords]): its question, its page's
/// one question, or its page's name and how many of its questions wait.
String entryWhat(NeedEntry entry) => switch (entry) {
  NeedEntry(page: _?, questions: [final one]) => one.question,
  NeedEntry(:final page?, :final questions) =>
    '${page.topicLabel}, ${questions.length} questions',
  NeedEntry(:final decision?) => decision.question,
  _ => '',
};

/// The question [entry]'s line ends in, as its bubble reads it (A69): its
/// own, or its page's one question; null for a page's several.
String? entryQuestion(NeedEntry entry) => switch (entry) {
  NeedEntry(page: _?, questions: [final one]) => one.question,
  NeedEntry(page: _?) => null,
  NeedEntry(:final decision?) => decision.question,
  _ => null,
};

/// What [entries], a chat's decisions and checks its agent goes on without,
/// say it goes on with, as its row reads under Not blocking (round 2, rlist
/// 3; A67b's answer 4): the options its decisions go on with, each once,
/// then its checks, as `Goes on with A and B, and a check`, or its checks
/// alone, as `2 checks`.
String goesOnWordsOf(List<NeedEntry> entries) {
  final decisions = [for (final entry in entries) ...entry.decisions];
  final options = {
    for (final decision in decisions)
      if (decision.kind != DecisionKind.check) ?decision.goesOnWith,
  }.toList();
  final checks = decisions
      .where((decision) => decision.kind == DecisionKind.check)
      .length;
  final checked = checks == 1 ? 'a check' : '$checks checks';
  final goes = switch (options) {
    [] => null,
    [final one] => 'Goes on with $one',
    [...final rest, final last] => 'Goes on with ${rest.join(', ')} and $last',
  };
  return switch ((goes, checks)) {
    (null, 0) => 'Goes on without you',
    (null, _) => checked[0].toUpperCase() + checked.substring(1),
    (final goes?, 0) => goes,
    (final goes?, _) => '$goes, and $checked',
  };
}

/// Why [review] waits on you, as its row in Code's Work says it
/// ([workWaitsWords]): its agent asks you to check its work, or answered
/// your note.
String reviewWaitsWords(AgentPage review) => switch (review.waitsOnYou) {
  final waits? => workWaitsWords(waits),
  null => '',
};

/// What waits on you on one chat's row (shell.md, *What waits rides on its
/// chat's row, and Focus gathers it*; needs-you/p2 E): what needs you, as
/// its gold count says, and what its agent goes on without, as its ring
/// does. A team's row holds its members' too.
@immutable
class ChatWaits {
  const ChatWaits({
    this.asks = const [],
    this.needs = const [],
    this.notBlocking = const [],
  });

  /// The stops and Allow?s of its team that reach you, in shell.md's order:
  /// each stop, then each Allow?, each kind the oldest first ([needsOf]).
  final List<Need> asks;

  /// Its decisions waiting on you, a page's questions as one, the oldest
  /// first.
  final List<NeedEntry> needs;

  /// Its decisions and checks its agent goes on without, a page's
  /// questions as one, the oldest first.
  final List<NeedEntry> notBlocking;

  static const none = ChatWaits();

  /// How many things need you, its gold count.
  int get gold => asks.length + needs.length;

  /// How many go on without you, its ring.
  int get ring => notBlocking.length;

  bool get isEmpty => gold == 0 && ring == 0;

  /// The newest thing that needs you, which its line names (the owner,
  /// 2026-11-30: "Recent ones can be blocking current work"; L280): a stop
  /// or an Allow? ([Need]), or a decision or a page's questions
  /// ([NeedEntry]); one whose time isn't known after those whose is, and of
  /// two as new, the first in shell.md's order. Null while nothing needs
  /// you.
  Object? get lead {
    Object? newest;
    DateTime? at;
    for (final (each, since) in [
      for (final ask in asks) (ask, ask.since),
      if (needs.lastOrNull case final entry?) (entry, entry.since),
    ]) {
      if (newest == null ||
          (since != null && (at == null || since.isAfter(at)))) {
        (newest, at) = (each, since);
      }
    }
    return newest;
  }

  /// The first thing that needs you in shell.md's order, as Needs you
  /// listed it: a stop, else an Allow?, else the oldest decision; null while
  /// nothing needs you.
  Object? get first => asks.firstOrNull ?? needs.firstOrNull;

  /// Since when [first] has waited, when that is known.
  DateTime? get firstSince => switch (first) {
    final Need need => need.since,
    final NeedEntry entry => entry.since,
    _ => null,
  };

  /// Since when [lead] has waited, when that is known.
  DateTime? get since => switch (lead) {
    final Need need => need.since,
    final NeedEntry entry => entry.since,
    _ => null,
  };

  /// Since when the newest of [notBlocking] was asked, as Not blocking's
  /// row says it, when that is known.
  DateTime? get notBlockingSince => notBlocking
      .map((entry) => entry.since)
      .nonNulls
      .fold(
        null,
        (DateTime? newest, at) =>
            newest == null || at.isAfter(newest) ? at : newest,
      );

  @override
  bool operator ==(Object other) =>
      other is ChatWaits &&
      listEquals(other.asks, asks) &&
      listEquals(other.needs, needs) &&
      listEquals(other.notBlocking, notBlocking);

  @override
  int get hashCode => Object.hash(
    Object.hashAll(asks),
    Object.hashAll(needs),
    Object.hashAll(notBlocking),
  );
}

/// What waits on you on each chat's row, by the chat the list shows, a
/// member's its coordinator's ([ChatWaits]): what [needsOf] and
/// [notBlockingOf] list, of [chats], [decisions] and [pages].
Map<ChatId, ChatWaits> waitsByChat(
  List<Chat> chats,
  List<ListedDecision> decisions,
  List<AgentPage>? pages,
) {
  final asks = <ChatId, List<Need>>{};
  final needs = <ChatId, List<NeedEntry>>{};
  for (final need in needsOf(chats, decisions, pages)) {
    final row = listedChatOf(need.chat, chats).id;
    if (need.entries.isEmpty) {
      (asks[row] ??= []).add(need);
    } else {
      needs[row] = need.entries;
    }
  }
  final notBlocking = {
    for (final need in notBlockingOf(chats, decisions, pages))
      need.chat.id: need.entries,
  };
  return {
    for (final id in {...asks.keys, ...needs.keys, ...notBlocking.keys})
      id: ChatWaits(
        asks: asks[id] ?? const [],
        needs: needs[id] ?? const [],
        notBlocking: notBlocking[id] ?? const [],
      ),
  };
}

/// What waits on you on each chat's row as the window has it now
/// ([waitsByChat]): its counts, its line and its card.
final chatWaitsProvider = Provider<Map<ChatId, ChatWaits>>(
  (ref) => waitsByChat(
    ref.watch(chatsProvider).value ?? const <Chat>[],
    ref.watch(listedDecisionsProvider),
    ref.watch(agentPagesProvider).value ?? const <AgentPage>[],
  ),
);

/// [focusCount] of the chats Chats lists, those the projects' filter hides
/// left out, as Focus's tab shows it.
final focusCountProvider = Provider<int>((ref) {
  final choices = ref.watch(railChoicesProvider);
  return focusCount([
    for (final chat in ref.watch(chatsProvider).value ?? const <Chat>[])
      if (choices.shows(chat)) chat,
  ], ref.watch(chatWaitsProvider));
});

/// How many things need you in Focus, its lens's gold count
/// (needs-you/p2 E, n15): the gold counts of the rows of [chats], those the
/// list shows, as [waits] has them, but the archived, which Focus doesn't
/// show.
int focusCount(List<Chat> chats, Map<ChatId, ChatWaits> waits) => [
  for (final chat in chats)
    if (!chat.archived) waits[chat.id]?.gold ?? 0,
].fold(0, (sum, gold) => sum + gold);

/// What a chat's row, [row], says of [need], a stop or an Allow? of its
/// team that needs you (needs-you/p2 E): `Stopped · ` and why, or
/// `Allow? · ` and what it asks to run, a member's with its name first, as
/// `Allow? · reviewer: git push`. Its agent is [agent], by its descriptor's
/// name.
String askWords(Need need, Chat row, AgentDescriptor agent) {
  final member = need.chat.id == row.id
      ? ''
      : '${teamNameOf(need.chat, row)}: ';
  return switch (need.approval) {
    final approval? => 'Allow? · $member${approval.summary}',
    null => 'Stopped · $member${stopReasonOf(need.chat, agent)}',
  };
}

/// An agent's stop or one of its Allow?s, in Pause all's list of what
/// blocks it (app.css's `.lrow`; the shell page, pausewait): the asking
/// agent's avatar, what it asks to run or why it stopped, how long it has
/// waited, and what it is in which chat, a member's coordinator's, which
/// the list shows; under them, a member's says why it reaches you, as it
/// came: its coordinator's note, or the server's reason ([Need.forward]).
///
/// Tapping it opens the agent's chat, a member's in place, where its card
/// answers it, closing a decision that covers the chat ([openItem]).
class NeedRow extends HookConsumerWidget {
  const NeedRow({super.key, required this.need, this.onOpen});

  final Need need;

  /// Tells that it opened its item, as for what it is in to close, as
  /// Pause all's list of what blocks it does (the shell page, pausewait).
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final sizes = Sizes.of(context);
    final ground = rowGround(context);
    final hovered = useState(false);
    final chat = need.chat;
    final listed = ref.watch(
      chatsProvider.select(
        (chats) => listedChatOf(chat, chats.value ?? const []).name,
      ),
    );
    final since = need.since;
    final now = useTime(
      ref.watch(clockProvider),
      (now) => since == null ? null : waitLabelChanges(since, now),
    );
    final shows = DecisionShows.of(context, ref);
    final approval = need.approval;
    final muted = TextStyle(color: palette.ink3);
    final agent = ref.watch(agentProvider(chat.kind));
    final (what, under) = switch (approval) {
      null => (stopReasonOf(chat, agent), 'Stopped · $listed'),
      Approval(kind: ApprovalKind.dialog, :final summary) => (
        summary,
        "Allow?, at ${agent.name}'s dialog · $listed",
      ),
      Approval(:final summary) => (summary, 'Allow? · $listed'),
    };
    // What an Allow? asks to run is code, a size down on the phone too
    // (app.css's `.ln.mono`).
    final whatSize = approval == null ? sizes.rowName : FontSizes.s;
    final whatStyle = TextStyle(
      fontFamily: approval == null ? null : Fonts.mono,
      fontSize: whatSize,
      fontWeight: FontWeight.w500,
    );
    void open() {
      openItem(ref, chat.id, shows: shows);
      onOpen?.call();
    }

    return TouchTarget(
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => hovered.value = true,
        onExit: (_) => hovered.value = false,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: open,
          child: StateFade(
            on: hovered.value,
            builder: (context, t, row) => Container(
              padding: sizes.rowPadding,
              decoration: BoxDecoration(
                color: ground.withValues(alpha: ground.a * t),
                borderRadius: BorderRadius.circular(sizes.rowRadius),
              ),
              child: row,
            ),
            child: Row(
              children: [
                ChatAvatar(
                  chat: chat,
                  size: sizes.avatar,
                  dot: false,
                  ring: rowRing(context, ground: hovered.value),
                ),
                SizedBox(width: sizes.rowSpacing),
                Expanded(
                  child: Table(
                    columnWidths: const {
                      0: FlexColumnWidth(),
                      1: IntrinsicColumnWidth(),
                    },
                    defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                    children: [
                      TableRow(
                        children: [
                          LineBox(
                            fontSize: whatSize,
                            child: Text(
                              what,
                              style: whatStyle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Padding(
                            padding: EdgeInsets.only(left: sizes.rowSpacing),
                            child: Text(
                              since == null ? '' : waitLabel(since, now),
                              maxLines: 1,
                              softWrap: false,
                              style: muted.copyWith(
                                fontSize: FontSizes.xs,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      TableRow(
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 1),
                            child: LineBox(
                              fontSize: sizes.rowText,
                              child: Text(
                                under,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: muted.copyWith(fontSize: sizes.rowText),
                              ),
                            ),
                          ),
                          const SizedBox.shrink(),
                        ],
                      ),
                      if (need.forward case final forward?)
                        TableRow(
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(top: 1),
                              child: LineBox(
                                fontSize: sizes.rowText,
                                child: MessageLine(
                                  forward,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: muted.copyWith(
                                    fontSize: sizes.rowText,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox.shrink(),
                          ],
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// What waits on you in a chat, beside its row as you rest on it
/// (needs-you/p2 E, the page's `.qpop`; L77): the chat, and how many need
/// you and how many don't block, then Needs you, its stops and Allow?s
/// first, then its questions, the newest first, then Not blocking's. A
/// page's questions stand under it (n17): the page's line with how many and
/// Open page, then its questions in page order; a question alone on its page
/// stands as it is. A click on one opens it in its chat ([onOpen] tells it).
class NeedCard extends HookConsumerWidget {
  const NeedCard({
    super.key,
    required this.chat,
    required this.waits,
    required this.onOpen,
  });

  /// The row's chat, a member's coordinator's.
  final Chat chat;

  final ChatWaits waits;

  /// Tells that one of its entries opened.
  final VoidCallback onOpen;

  /// How wide it is (the page's `.qpop`).
  static const width = 360.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final shows = DecisionShows.of(context, ref);
    final agent = ref.watch(agentProvider(chat.kind));
    final counts = [
      if (waits.gold > 0)
        '${waits.gold} ${waits.gold == 1 ? 'needs' : 'need'} you',
      if (waits.ring > 0) '${waits.ring} not blocking',
    ].join(' · ');
    void opened(void Function() open) {
      onOpen();
      open();
    }

    List<Widget> entries(List<NeedEntry> entries) => [
      for (final entry in _newestFirstEntries(entries))
        if (entry case NeedEntry(
          :final page?,
          :final questions,
        ) when questions.length > 1) ...[
          _CardPage(
            page: page,
            count: questions.length,
            // The page, in its own chat's panel, which it takes you to
            // (shell.md, *Each chat has its own panel*), at the first of
            // them it holds, as the page's card in the chat opens it; a
            // question asked in its topic but not pinned on it isn't on
            // the page.
            onOpen: () => opened(() {
              ref
                  .read(openChatIdProvider.notifier)
                  .open(page.chat, fromRail: true);
              openPageAt(ref, page, [
                for (final listed in questions)
                  if (listed.decision.onPage) listed.decision,
              ]);
            }),
          ),
          for (final question in questionsInPageOrder([
            for (final listed in questions) listed.decision,
          ], ref.watch(pageReadingProvider(page.id))))
            _CardQuestion(
              decision: questions.firstWhere(
                (listed) => listed.decision.id == question.id,
              ),
              under: true,
              onOpen: () => opened(
                () => openItem(
                  ref,
                  question.chat,
                  decision: question.id,
                  shows: shows,
                ),
              ),
            ),
        ] else if (entry.review case final review?)
          _CardReview(
            review: review,
            onOpen: () => opened(() => openReviewWaiting(ref, review)),
          )
        else if (entry.decision ?? entry.questions.single case final listed)
          _CardQuestion(
            decision: listed,
            onOpen: () => opened(
              () => openItem(
                ref,
                listed.decision.chat,
                decision: listed.decision.id,
                shows: shows,
              ),
            ),
          ),
    ];

    return Container(
      width: width,
      padding: const EdgeInsets.fromLTRB(8, 10, 8, 8),
      decoration: BoxDecoration(
        color: palette.page,
        borderRadius: BorderRadius.circular(Radii.float),
        boxShadow: Shadows.float(Theme.of(context).brightness),
      ),
      child: DefaultTextStyle.merge(
        style: TextStyle(fontSize: FontSizes.s, color: palette.ink),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                spacing: 8,
                children: [
                  // A long name gives way, the counts kept whole.
                  Flexible(
                    child: Text(
                      chat.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  Text(
                    counts,
                    maxLines: 1,
                    softWrap: false,
                    style: TextStyle(
                      fontSize: FontSizes.xs,
                      color: palette.ink3,
                    ),
                  ),
                ],
              ),
            ),
            // Past the window's height, what waits scrolls under the
            // heading, with no scrollbar.
            Flexible(
              child: GlideScrollView(
                bars: BarsAt.head,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 2,
                  children: [
                    if (waits.gold > 0) ...[
                      const _CardLabel('Needs you'),
                      for (final need in waits.asks)
                        _CardAsk(
                          need: need,
                          row: chat,
                          agent: need.chat.id == chat.id
                              ? agent
                              : ref.watch(agentProvider(need.chat.kind)),
                          onOpen: () => opened(
                            () => openItem(ref, need.chat.id, shows: shows),
                          ),
                        ),
                      ...entries(waits.needs),
                    ],
                    if (waits.ring > 0) ...[
                      const _CardLabel('Not blocking'),
                      ...entries(waits.notBlocking),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A part's label in a chat's card (the page's `.qpop .lbl`).
class _CardLabel extends StatelessWidget {
  const _CardLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) =>
      SectionLabel(text, padding: const EdgeInsets.fromLTRB(8, 8, 8, 2));
}

/// A row of a chat's card that opens what it stands for (the page's
/// `.qrow`): on the hover's ground under the pointer, and [under] a page,
/// set in under its line, a line at its start.
class _CardRow extends HookWidget {
  const _CardRow({
    required this.onOpen,
    required this.child,
    this.under = false,
    this.padding = const EdgeInsets.fromLTRB(10, 7, 8, 7),
  });

  final VoidCallback onOpen;
  final Widget child;
  final bool under;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final hovered = useState(false);
    final radius = under
        ? const BorderRadius.horizontal(right: Radius.circular(Radii.control))
        : BorderRadius.circular(Radii.control);
    return Padding(
      padding: EdgeInsets.only(left: under ? 18 : 0),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => hovered.value = true,
        onExit: (_) => hovered.value = false,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onOpen,
          child: StateFade(
            on: hovered.value,
            builder: (context, t, row) => Container(
              padding: padding,
              decoration: BoxDecoration(
                color: palette.hoverRaised.withValues(
                  alpha: palette.hoverRaised.a * t,
                ),
                borderRadius: radius,
                border: under
                    ? PixelBorder.of(
                        context,
                        left: BorderSide(color: palette.line2, width: 2),
                      )
                    : null,
              ),
              child: row,
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// A question's or a stop's two lines in a chat's card: [what] and its
/// age, [since], then [under], muted.
class _CardLines extends HookConsumerWidget {
  const _CardLines({
    required this.what,
    required this.since,
    required this.under,
  });

  final Widget what;
  final DateTime? since;
  final Widget under;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final since = this.since;
    final now = useTime(
      ref.watch(clockProvider),
      (now) => since == null ? null : waitLabelChanges(since, now),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 2,
      children: [
        Row(
          spacing: 8,
          children: [
            Expanded(child: what),
            if (since != null)
              Text(
                waitLabel(since, now),
                maxLines: 1,
                softWrap: false,
                style: TextStyle(
                  fontSize: FontSizes.xs,
                  color: palette.ink3,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
          ],
        ),
        DefaultTextStyle.merge(
          style: TextStyle(color: palette.ink3),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          child: under,
        ),
      ],
    );
  }
}

/// A question in a chat's card (the page's `.qrow`): its question and its
/// age, then its kind's dot and its code, as `cli/p1 · several` or
/// `agents/c1 · a check`; [under] its page, set in under the page's line.
class _CardQuestion extends StatelessWidget {
  const _CardQuestion({
    required this.decision,
    required this.onOpen,
    this.under = false,
  });

  final ListedDecision decision;
  final VoidCallback onOpen;
  final bool under;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final kind = decision.decision.kind;
    final check = kind == DecisionKind.check;
    final code = switch (kind) {
      DecisionKind.several => '${decision.decision.path} · several',
      DecisionKind.check => '${decision.decision.path} · a check',
      DecisionKind.one => decision.decision.path,
    };
    return _CardRow(
      under: under,
      onOpen: onOpen,
      child: _CardLines(
        since: decision.decision.openedAt,
        what: MessageLine(
          decision.question,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w500),
        ),
        under: Row(
          spacing: 6,
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: check ? palette.kind1 : palette.kind2,
                shape: BoxShape.circle,
              ),
            ),
            Flexible(
              child: Text(
                code,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: FontSizes.s, color: palette.ink3),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A review that waits on you in a chat's card, under Not blocking, as a
/// question stands there (review.md, *A review that waits on you*; A188):
/// why it waits, as Code's Work says it, and since when, then that it is a
/// review and its title, as `Review · measure-tokens`.
class _CardReview extends StatelessWidget {
  const _CardReview({required this.review, required this.onOpen});

  final AgentPage review;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final what = reviewWaitsWords(review);
    return _CardRow(
      onOpen: onOpen,
      child: _CardLines(
        since: review.waitsOnYouSince,
        what: Text(
          what.isEmpty ? what : what[0].toUpperCase() + what.substring(1),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w500),
        ),
        under: Text(
          'Review · ${review.titleLabel}',
          style: const TextStyle(fontSize: FontSizes.s),
        ),
      ),
    );
  }
}

/// Opens [review], which waits on you, where its chat's Code door holds it
/// (A156; review.md, *A review that waits on you*): its chat, a member's in
/// place, then the review beside it, as Review its work in the chat's menu
/// opens it.
void openReviewWaiting(WidgetRef ref, AgentPage review) {
  ref.read(openChatIdProvider.notifier).open(review.chat, fromRail: true);
  ref
      .read(chatActionsProvider)
      .reviewWork(review.chat, page: review.id, expand: false);
}

/// A stop or an Allow? in a chat's card, before its questions: why it
/// stopped or what it asks to run, and its age, then what it is, a
/// member's with its name, as its row's line says it ([askWords]), and
/// under it why a member's reaches you, as it came: its coordinator's note,
/// or the server's reason ([Need.forward]).
class _CardAsk extends StatelessWidget {
  const _CardAsk({
    required this.need,
    required this.row,
    required this.agent,
    required this.onOpen,
  });

  final Need need;
  final Chat row;
  final AgentDescriptor agent;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final approval = need.approval;
    final member = need.chat.id == row.id
        ? ''
        : ' · ${teamNameOf(need.chat, row)}';
    return _CardRow(
      onOpen: onOpen,
      child: _CardLines(
        since: need.since,
        what: Text(
          approval?.summary ?? stopReasonOf(need.chat, agent),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontFamily: approval == null ? null : Fonts.mono,
            fontWeight: FontWeight.w500,
          ),
        ),
        under: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 2,
          children: [
            Text(
              '${approval == null ? 'Stopped' : 'Allow?'}$member',
              style: const TextStyle(fontSize: FontSizes.s),
            ),
            if (need.forward case final forward?)
              MessageLine(
                forward,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: FontSizes.s),
              ),
          ],
        ),
      ),
    );
  }
}

/// A page's line in a chat's card, over its questions (the page's
/// `.pgrow`; n17): its glyph, its name, how many of its questions wait, and
/// Open page at its end, which opens it at its first open question.
class _CardPage extends StatelessWidget {
  const _CardPage({
    required this.page,
    required this.count,
    required this.onOpen,
  });

  final AgentPage page;
  final int count;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return _CardRow(
      onOpen: onOpen,
      padding: const EdgeInsets.fromLTRB(10, 7, 8, 3),
      child: Row(
        spacing: 8,
        children: [
          Glyph(Glyphs.web, size: 14, color: palette.ink3),
          // Its name takes what room Open page leaves, its count after it.
          Expanded(
            child: Row(
              spacing: 8,
              children: [
                Flexible(
                  child: Text(
                    page.topicLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                Text(
                  '$count questions',
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(fontSize: FontSizes.xs, color: palette.ink3),
                ),
              ],
            ),
          ),
          Text(
            'Open page',
            maxLines: 1,
            softWrap: false,
            style: TextStyle(
              fontSize: FontSizes.xs,
              color: palette.ink2,
              decoration: TextDecoration.underline,
              decorationColor: palette.line2,
            ),
          ),
        ],
      ),
    );
  }
}
