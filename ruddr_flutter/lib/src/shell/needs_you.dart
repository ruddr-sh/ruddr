import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/decision.dart';
import '../model/page.dart';
import '../theme/palette.dart';
import '../theme/sizes.dart';
import '../theme/tokens.dart';
import '../theme/motion.dart';
import '../widgets/buttons.dart';
import '../widgets/floating.dart';
import '../widgets/glide_column.dart';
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
import 'decisions_state.dart';
import 'message_text.dart';
import 'news.dart';
import 'open_item.dart';
import 'pages_state.dart';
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

  /// The entry its row stands for and opens: what waited longest, or of
  /// what goes on without you, the newest; null for a stop or an Allow?.
  NeedEntry? get lead => entries.isEmpty
      ? null
      : notBlocking
      ? entries.last
      : entries.first;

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
}

/// One of a chat's rows' entries: a decision, or a page with its
/// [questions], however many, as one (decisions.md, *Questions as decisions
/// on the page*).
@immutable
class NeedEntry {
  const NeedEntry.decision(ListedDecision this.decision)
    : page = null,
      questions = const [];

  const NeedEntry.page(AgentPage this.page, this.questions) : decision = null;

  final ListedDecision? decision;
  final AgentPage? page;

  /// The page's questions it stands for, in the order they were opened.
  final List<ListedDecision> questions;

  /// The decisions it holds: its own, or its page's questions.
  List<Decision> get decisions => switch (decision) {
    final listed? => [listed.decision],
    null => [for (final listed in questions) listed.decision],
  };

  /// When it was asked, when that is known: a page's, its first question.
  DateTime? get since => decisions
      .map((decision) => decision.openedAt)
      .nonNulls
      .fold(
        null,
        (DateTime? first, at) =>
            first == null || at.isBefore(first) ? at : first,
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
/// once, as the page.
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
/// questions count once, as the page.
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
/// those on a page of theirs as one entry, the page's. One you answered, or
/// wrote to, waits on its agent, out of both lists, until it replies
/// (design page 2's round 2).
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
          ))
            page == null
                ? NeedEntry.decision(questions.single)
                : NeedEntry.page(page, questions),
        ], oldestFirst),
        notBlocking: state == DecisionState.notBlocking,
      ),
  ];
}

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

/// What a chat's row of Needs you says under the chat (round 2, rlist 1, 8
/// and 9; A67b's answer 3): its one decision's question, as a Decision or a
/// Check, its page's name and how many of its questions wait, or for more,
/// Decisions and the oldest's.
String needsWords(Need need) => '${needsKind(need)} · ${_needsWhat(need)}';

/// What the lead of a chat's row of Needs you is ([needsWords]): its page's
/// name and how many of its questions wait, or its decision's question.
String _needsWhat(Need need) => switch (need.lead!) {
  NeedEntry(:final page?, :final questions) =>
    '${page.topicLabel}, ${questions.length} '
        '${questions.length == 1 ? 'question' : 'questions'}',
  NeedEntry(:final decision?) => decision.question,
  _ => '',
};

/// The kind of what a chat's row of Needs you says under the chat
/// ([needsWords]): Decision, Check, Page or Decisions.
String needsKind(Need need) => switch (need.entries) {
  [NeedEntry(page: _?)] => 'Page',
  [
    NeedEntry(
      decision: ListedDecision(decision: Decision(kind: DecisionKind.check)),
    ),
  ] =>
    'Check',
  [_] => 'Decision',
  _ => 'Decisions',
};

/// What a chat's row of Not blocking says its agent goes on with (round 2,
/// rlist 3; A67b's answer 4): the options its decisions go on with, each
/// once, then its checks, as `Goes on with A and B, and a check`, or its
/// checks alone, as `2 checks`.
String goesOnWords(Need need) {
  final decisions = [for (final entry in need.entries) ...entry.decisions];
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

/// Needs you, what waits on you, then Not blocking, the decisions agents go
/// on without, set off from the chats below by a line (the decisions page's
/// rail). Each heading shows while its part lists anything. A row that goes
/// folds away while the rows below glide up, one that comes opens in at its
/// place, and a decision moving from one part to the other glides there
/// (motion.md, *Needs you and Not blocking*); a heading opens and folds as a
/// row does. The rows scroll under Needs you's heading when they take more
/// room than it has, Not blocking's heading with them.
class NeedsYou extends StatelessWidget {
  const NeedsYou({super.key, required this.needs, this.notBlocking = const []});

  final List<Need> needs;
  final List<Need> notBlocking;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final sizes = Sizes.of(context);
    // The room between the list's parts (app.css's `.rail`).
    final gap = SizedBox(height: sizes.rowsGap);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GlideColumn(
          children: [
            if (needs.isNotEmpty)
              Column(
                key: const ValueKey('needs you'),
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [const SectionLabel('Needs you'), gap],
              ),
          ],
        ),
        Flexible(
          // The page draws no scrollbar, for calm.
          child: ScrollConfiguration(
            behavior: ScrollConfiguration.of(
              context,
            ).copyWith(scrollbars: false),
            child: GlideScrollView(
              child: GlideColumn(
                gap: sizes.rowsGap,
                children: [
                  for (final need in needs)
                    NeedRow(key: ValueKey(need.id), need: need),
                  if (notBlocking.isNotEmpty)
                    const SectionLabel(
                      'Not blocking',
                      key: ValueKey('not blocking'),
                    ),
                  for (final need in notBlocking)
                    NeedRow(key: ValueKey(need.id), need: need),
                ],
              ),
            ),
          ),
        ),
        gap,
        PixelLine(margin: sizes.divider, color: palette.line),
        gap,
      ],
    );
  }
}

/// A row of Needs you or Not blocking (app.css's `.lrow`). An Allow?'s or a
/// stop's: the asking agent's avatar, what it asks to run or why it
/// stopped, how long it has waited, and what it is in which chat, a
/// member's coordinator's, which the list shows; under them, a member's says
/// why it reaches you, as it came: its coordinator's note, or the server's
/// reason ([Need.forward]). A chat's decisions' (round 2 of design page 2,
/// rlist 1, 3, 8 to 10): the chat's avatar, its name with its project muted,
/// how long its oldest has waited, or of Not blocking's, its newest, what
/// they are ([needsWords], [goesOnWords]) and how many, a page counted once,
/// and a dot on its avatar once its agent changed that count, until you
/// rest on the row or open it ([needDotsProvider]).
///
/// Tapping it opens the agent's chat, a member's in place, where its card
/// answers it; a chat's decisions' opens the oldest beside it, or Not
/// blocking's newest, in the side panel, a page at its first open question
/// (decisions-app.md, A36's answer 8), and on the phone, the decision
/// itself, not its chat, on its own screen (A39's answers), a page full
/// screen. An Allow?'s or a stop's closes a decision that covers the chat
/// ([openItem]). On the desktop, resting on a row of Needs you's shows what
/// waits there in a card beside it ([NeedCard]).
class NeedRow extends HookConsumerWidget {
  const NeedRow({super.key, required this.need, this.onOpen});

  final Need need;

  /// Tells that it opened its item, as for what it is in to close, as
  /// Pause all's list of what blocks it does (the shell page, pausewait).
  final VoidCallback? onOpen;

  /// From the row's right edge to its card: the rail's room beside its
  /// rows, its line and the gap past it (round2.html's `.hq`).
  static const cardGap = 8.0 + 1 + 8;

  /// How long the pointer rests on a row before its card shows and its dot
  /// goes.
  static const rest = Duration(milliseconds: 300);

  /// How long its card stays once the pointer leaves the row or the card,
  /// for it to cross the gap between them.
  static const leave = Duration(milliseconds: 120);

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
    final decides = need.entries.isNotEmpty;
    final row = (chat: chat.id, notBlocking: need.notBlocking);
    final dotted =
        decides &&
        ref.watch(needDotsProvider.select((dots) => dots.contains(row)));
    // The card beside it, of what waits in a chat, on the desktop.
    final carded =
        decides && !need.notBlocking && shows != DecisionShows.ownScreen;
    // It grows from the row as it shows, and folds back there as it goes
    // (motion.md's sheets, menus and popovers).
    final motion = Motion.of(context);
    final portal = useMemoized(OverlayPortalController.new);
    final growth = useAnimationController(duration: motion.short);
    growth.duration = motion.short;
    final growing = useMemoized(() => Motion.curved(growth), [growth]);
    useEffect(() {
      void ended(AnimationStatus status) {
        if (status.isDismissed && portal.isShowing) portal.hide();
      }

      growth.addStatusListener(ended);
      return () => growth.removeStatusListener(ended);
    }, [growth]);
    final carding = useListenableSelector(
      growth,
      () => growth.status.isForwardOrCompleted,
    );
    void showCard() {
      if (!carded) return;
      portal.show();
      unawaited(growth.forward());
    }

    void hideCard() {
      if (!portal.isShowing) return;
      unawaited(growth.reverse());
      // A reverse that takes no time doesn't report it ended.
      if (growth.isDismissed) portal.hide();
    }

    final resting = useRef<Timer?>(null);
    final leaving = useRef<Timer?>(null);
    useEffect(
      () => () {
        resting.value?.cancel();
        leaving.value?.cancel();
      },
      const [],
    );
    void stay() => leaving.value?.cancel();
    void go() {
      leaving.value?.cancel();
      leaving.value = Timer(leave, () {
        if (context.mounted) hideCard();
      });
    }

    void enter() {
      hovered.value = true;
      stay();
      resting.value?.cancel();
      resting.value = Timer(rest, () {
        if (!context.mounted) return;
        if (decides) ref.read(needDotsProvider.notifier).seen(row);
        showCard();
      });
    }

    void exit() {
      hovered.value = false;
      resting.value?.cancel();
      if (portal.isShowing) go();
    }

    final approval = need.approval;
    final muted = TextStyle(color: palette.ink3);
    // A decision's question ends the line under the chat, as its bubble
    // reads it (A69).
    final question = switch (need.lead) {
      NeedEntry(page: null, :final decision?) when !need.notBlocking =>
        decision.question,
      _ => null,
    };
    final (what, under) = switch ((approval, need.lead)) {
      (_, _?) => (
        chat.name,
        need.notBlocking ? goesOnWords(need) : needsWords(need),
      ),
      (null, _) => (
        stopReason(chat.stop ?? AgentStop.error, chat.kind),
        'Stopped · $listed',
      ),
      (Approval(kind: ApprovalKind.dialog, :final summary), _) => (
        summary,
        "Allow?, at Claude's dialog · $listed",
      ),
      (Approval(:final summary), _) => (summary, 'Allow? · $listed'),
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
      if (decides) ref.read(needDotsProvider.notifier).seen(row);
      hideCard();
      switch (need.lead) {
        case final lead?:
          openEntry(ref, lead, shows);
        case null:
          openItem(ref, chat.id, shows: shows);
      }
      onOpen?.call();
    }

    final project = decides && chat.project.isNotEmpty;
    final rowWidget = TouchTarget(
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => enter(),
        onExit: (_) => exit(),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: open,
          child: StateFade(
            on: hovered.value || carding,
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
                  need: dotted,
                  ring: rowRing(context, ground: hovered.value || carding),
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
                            child: project
                                ? Text.rich(
                                    TextSpan(
                                      text: '$what ',
                                      style: whatStyle,
                                      children: [
                                        TextSpan(
                                          text: '· ${chat.project}',
                                          style: muted.copyWith(
                                            fontWeight: FontWeight.w400,
                                          ),
                                        ),
                                      ],
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  )
                                : Text(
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
                              child: question == null
                                  ? Text(
                                      under,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: muted.copyWith(
                                        fontSize: sizes.rowText,
                                      ),
                                    )
                                  : MessageLine(
                                      question,
                                      lead: '${needsKind(need)} · ',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: muted.copyWith(
                                        fontSize: sizes.rowText,
                                      ),
                                    ),
                            ),
                          ),
                          if (decides)
                            Padding(
                              padding: EdgeInsets.only(
                                left: sizes.rowSpacing,
                                top: 1,
                              ),
                              child: Align(
                                alignment: Alignment.centerRight,
                                child: NeedCount(need.entries.length),
                              ),
                            )
                          else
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
    if (!carded) return rowWidget;
    // Beside the row, past the rail's edge, level with its top as far as
    // the window lets it, and no taller than the window.
    return Floating(
      controller: portal,
      place: const FloatBeside(gap: cardGap),
      growth: growing,
      floating: (context) => MouseRegion(
        onEnter: (_) => stay(),
        onExit: (_) => go(),
        child: NeedCard(
          need: need,
          onOpen: (entry) {
            hideCard();
            openEntry(ref, entry, shows);
          },
        ),
      ),
      child: rowWidget,
    );
  }
}

/// Opens [entry] of a chat's row, as [shows] says the window shows
/// decisions: its decision, or its page at its first open question in page
/// order, in its chat ([openItem]).
void openEntry(WidgetRef ref, NeedEntry entry, DecisionShows shows) {
  final decisions = entry.decisions;
  final id = switch (entry.page) {
    final page? => questionsInPageOrder(
      decisions,
      ref.read(pageReadingProvider(page.id)),
    ).first.id,
    null => decisions.first.id,
  };
  openItem(ref, decisions.first.chat, decision: id, shows: shows);
}

/// How many entries a chat's row holds (round 2's `.cnt`): a count in a
/// ring.
class NeedCount extends StatelessWidget {
  const NeedCount(this.count, {super.key});

  final int count;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Container(
      constraints: const BoxConstraints(minWidth: 18),
      height: 18,
      padding: const EdgeInsets.symmetric(horizontal: 5),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(9),
        border: PixelBorder.allOf(context, color: palette.line2),
      ),
      child: Text(
        '$count',
        style: TextStyle(
          fontSize: 11,
          height: 1,
          fontWeight: FontWeight.w600,
          color: palette.ink2,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

/// What waits on you in a chat, beside its row of Needs you as you rest on
/// it (round 2 of design page 2, rlist 2 and 8; `.hq`): the chat and how
/// many, then each entry, the newest first, its age after its words: a
/// decision's code and question, or a page's name, how many of its
/// questions wait and Open page. A click on one opens it in its chat's panel, a page at its first
/// open question ([onOpen]).
class NeedCard extends HookConsumerWidget {
  const NeedCard({super.key, required this.need, required this.onOpen});

  final Need need;
  final ValueChanged<NeedEntry> onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final count = need.entries.length;
    final waits = '$count ${count == 1 ? 'waits' : 'wait'} on you';
    return Container(
      width: 400,
      padding: const EdgeInsets.all(6),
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
          spacing: 1,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                spacing: 8,
                children: [
                  // A long name gives way, the count kept whole.
                  Flexible(
                    child: Text(
                      need.chat.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: palette.ink,
                      ),
                    ),
                  ),
                  Text(
                    [
                      if (need.chat.project.isNotEmpty) need.chat.project,
                      waits,
                    ].join(' · '),
                    maxLines: 1,
                    softWrap: false,
                    style: TextStyle(color: palette.ink3),
                  ),
                ],
              ),
            ),
            // Past the window's height, what waits scrolls under the
            // heading, with no scrollbar, as Needs you's rows do.
            Flexible(
              child: ScrollConfiguration(
                behavior: ScrollConfiguration.of(
                  context,
                ).copyWith(scrollbars: false),
                child: GlideScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 1,
                    children: [
                      for (final entry in _newestFirstEntries(need.entries))
                        _CardEntry(entry: entry, onOpen: () => onOpen(entry)),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// An entry of a chat's card (`.hq-r`): a decision's code and question, or
/// a page's glyph, name and how many of its questions wait, then its age,
/// and a page's Open page at the row's end.
class _CardEntry extends HookConsumerWidget {
  const _CardEntry({required this.entry, required this.onOpen});

  final NeedEntry entry;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final hovered = useState(false);
    final since = entry.since;
    final now = useTime(
      ref.watch(clockProvider),
      (now) => since == null ? null : waitLabelChanges(since, now),
    );
    final page = entry.page;
    final decision = entry.decision;
    final questions = entry.questions.length;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => hovered.value = true,
      onExit: (_) => hovered.value = false,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onOpen,
        child: StateFade(
          on: hovered.value,
          builder: (context, t, row) => Container(
            height: 30,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              color: palette.hover.withValues(alpha: palette.hover.a * t),
              borderRadius: BorderRadius.circular(Radii.control),
            ),
            child: row,
          ),
          child: Row(
            spacing: 8,
            children: [
              SizedBox(
                width: 34,
                child: page != null
                    ? Center(
                        child: Glyph(Glyphs.web, size: 14, color: palette.ink3),
                      )
                    : Text(
                        decision!.decision.codeLabel,
                        maxLines: 1,
                        softWrap: false,
                        style: TextStyle(
                          fontFamily: Fonts.mono,
                          fontSize: 12,
                          height: 1,
                          fontWeight: FontWeight.w600,
                          color: palette.ink,
                        ),
                      ),
              ),
              // The age follows the words, which give way before it, and
              // the row's right edge holds its action alone, so that every
              // Open page ends at the same edge (L77).
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: page != null
                          ? Text.rich(
                              TextSpan(
                                text: page.topicLabel,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w500,
                                ),
                                children: [
                                  TextSpan(
                                    text:
                                        ' · $questions '
                                        '${questions == 1 ? 'question' : 'questions'}',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w400,
                                      color: palette.ink3,
                                    ),
                                  ),
                                ],
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            )
                          : MessageLine(
                              decision!.question,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                    ),
                    if (since != null)
                      Text(
                        ' · ${waitLabel(since, now)}',
                        maxLines: 1,
                        softWrap: false,
                        style: TextStyle(
                          color: palette.ink3,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                  ],
                ),
              ),
              if (page != null)
                Button(label: 'Open page', small: true, onPressed: onOpen),
            ],
          ),
        ),
      ),
    );
  }
}
