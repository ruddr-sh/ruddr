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
import '../widgets/glide_column.dart';
import '../widgets/line_box.dart';
import '../widgets/state_fade.dart';
import '../widgets/touch_target.dart';
import '../widgets/whole_pixels.dart';
import 'attention.dart';
import 'chat_avatar.dart';
import 'chat_list.dart';
import 'decisions_state.dart';
import 'open_item.dart';
import 'pages_state.dart';
import 'team.dart';
import 'time.dart';

/// What waits on you: an agent's stop, one of its Allow?s, a decision of
/// its, waiting for your answer or not blocking it, or a page of its with
/// questions of one or the other.
@immutable
class Need {
  const Need(this.chat, [this.approval])
    : decision = null,
      page = null,
      questions = const [];

  /// [listed], a decision of [chat]'s agent.
  const Need.decision(this.chat, ListedDecision listed)
    : decision = listed,
      approval = null,
      page = null,
      questions = const [];

  /// [page], with [questions], its questions that wait alike, of [chat]'s
  /// agent: one row however many (decisions.md, *Questions as decisions on
  /// the page*).
  const Need.page(this.chat, AgentPage this.page, this.questions)
    : decision = null,
      approval = null;

  final Chat chat;

  /// The Allow? it is, or null for the agent's stop, a decision or a page.
  final Approval? approval;

  /// The decision it is, or null for the agent's stop, an Allow? or a page.
  final ListedDecision? decision;

  /// The page it is, or null for anything else.
  final AgentPage? page;

  /// The page's questions it stands for, in the order they were opened.
  final List<ListedDecision> questions;

  /// What it is known by while it lasts, which its row keeps.
  String get id => switch ((approval, decision, page)) {
    (final approval?, _, _) => 'ask:${approval.id}',
    (_, final listed?, _) => 'decision:${listed.decision.id.value}',
    (_, _, final page?) =>
      'page:${page.id.value}:${questions.first.decision.state.name}',
    _ => 'stop:${chat.id.value}',
  };

  /// Since when it has waited on you, when that is known: a decision's,
  /// since its agent opened it, which a wait keeps; a page's, since its
  /// first question was opened.
  DateTime? get since => switch ((decision, page)) {
    (final listed?, _) => listed.decision.openedAt,
    (_, _?) =>
      questions
          .map((listed) => listed.decision.openedAt)
          .nonNulls
          .fold(
            null,
            (DateTime? first, at) =>
                first == null || at.isBefore(first) ? at : first,
          ),
    _ => approval?.requestedAt ?? chat.since,
  };

  /// Why a member's Allow? or stop reaches you, which its row says under the
  /// rest: its coordinator's note, or the server's reason ([Approval.forward],
  /// [Chat.stopForward]). Null for anything else.
  String? get forward => switch ((approval, decision, page)) {
    (final approval?, _, _) => approval.forward,
    (_, _?, _) || (_, _, _?) => null,
    _ => chat.stopForward,
  };
}

/// What Needs you lists (shell.md, *Needs you is what blocks*): each stopped
/// agent, then each Allow?, then each decision its agent waits for, each
/// kind oldest first. Claude's own dialog is an Allow?, which stands for the
/// stop it caused. A member's stop and Allow?s go to its coordinator first,
/// and are listed once they reach you. A decision is listed as [decisions]
/// have it, once its question is read, and while [chats] have its chat. With
/// [pages], as on the desktop, a page's questions are one row, the page's.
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
    _decisionNeeds(chats, decisions, DecisionState.waiting, pages),
    _oldestFirst,
  ),
];

/// What Not blocking lists (shell.md, *Needs you is what blocks*): each
/// decision and check its agent goes on without, the newest first; with
/// [pages], a page's questions as one row, the page's.
List<Need> notBlockingOf(
  List<Chat> chats,
  List<ListedDecision> decisions, [
  List<AgentPage>? pages,
]) => _sorted(
  _decisionNeeds(chats, decisions, DecisionState.notBlocking, pages),
  _newestFirst,
);

/// [decisions] in [state] that wait on you, each with its chat as [chats]
/// have it; with [pages], those on a page of theirs as one, the page's. One
/// you answered, or wrote to, waits on its agent, out of both lists, until
/// it replies (design page 2's round 2).
List<Need> _decisionNeeds(
  List<Chat> chats,
  List<ListedDecision> decisions,
  DecisionState state,
  List<AgentPage>? pages,
) {
  final byId = {for (final chat in chats) chat.id: chat};
  final needs = <Need>[];
  final onPages = <PageId, (AgentPage, Chat, List<ListedDecision>)>{};
  for (final listed in decisions) {
    if (listed.decision.state != state || !listed.decision.onYou) continue;
    final chat = byId[listed.decision.chat];
    if (chat == null) continue;
    final page = pages == null ? null : pageOfQuestion(pages, listed.decision);
    if (page == null) {
      needs.add(Need.decision(chat, listed));
    } else {
      onPages.putIfAbsent(page.id, () => (page, chat, [])).$3.add(listed);
    }
  }
  return [
    ...needs,
    for (final (page, chat, questions) in onPages.values)
      Need.page(chat, page, questions),
  ];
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
                children: [const _Heading('Needs you'), gap],
              ),
          ],
        ),
        Flexible(
          // The page draws no scrollbar, for calm.
          child: ScrollConfiguration(
            behavior: ScrollConfiguration.of(
              context,
            ).copyWith(scrollbars: false),
            child: SingleChildScrollView(
              child: GlideColumn(
                gap: sizes.rowsGap,
                children: [
                  for (final need in needs)
                    NeedRow(key: ValueKey(need.id), need: need),
                  if (notBlocking.isNotEmpty)
                    const _Heading(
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

/// A heading of Needs you's (app.css's `.sec`).
class _Heading extends StatelessWidget {
  const _Heading(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: Sizes.of(context).section,
    child: Text(
      text.toUpperCase(),
      style: TextStyle(
        fontSize: FontSizes.xs,
        fontWeight: FontWeight.w600,
        height: 1.3,
        letterSpacing: .08 * FontSizes.xs,
        color: Palette.of(context).ink3,
      ),
    ),
  );
}

/// A row of Needs you or Not blocking (app.css's `.lrow`): the asking
/// agent's avatar, what it asks to run, why it stopped or the decision's
/// question, how long it has waited, and what it is in which chat: a
/// member's, its coordinator's, which the list shows, and the option its
/// agent goes on with meanwhile. Under them, a member's Allow? or stop says
/// why it reaches you, as it came: its coordinator's note, or the server's
/// reason ([Need.forward]). Tapping it opens the agent's chat, a
/// member's in place, where its card answers it; a decision's opens the
/// decision beside it too, in the side panel (decisions-app.md, A36's
/// answer 8), and on the phone, the decision itself, not its chat, on its
/// own screen (A39's answers). An Allow?'s or a stop's closes a decision
/// that covers the chat ([openItem]).
class NeedRow extends HookConsumerWidget {
  const NeedRow({super.key, required this.need});

  final Need need;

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
    final approval = need.approval;
    final decision = need.decision?.decision;
    final page = need.page;
    final (what, kind) = switch ((approval, need.decision)) {
      _ when page != null => (
        page.topicLabel,
        'Page · ${need.questions.length} '
            '${need.questions.length == 1 ? 'question' : 'questions'}',
      ),
      (_, final listed?) => (
        listed.question,
        switch (listed.decision.kind) {
          DecisionKind.check => 'Check',
          DecisionKind.one || DecisionKind.several => 'Decision',
        },
      ),
      (null, _) => (
        stopReason(chat.stop ?? AgentStop.error, chat.kind),
        'Stopped',
      ),
      (Approval(kind: ApprovalKind.dialog, :final summary), _) => (
        summary,
        "Allow?, at Claude's dialog",
      ),
      (Approval(:final summary), _) => (summary, 'Allow?'),
    };
    final goesOn = switch (decision) {
      Decision(state: DecisionState.notBlocking, :final goesOnWith?) =>
        ' goes on with $goesOnWith',
      _ => '',
    };
    final muted = TextStyle(color: palette.ink3);
    // What an Allow? asks to run is code, a size down on the phone too
    // (app.css's `.ln.mono`).
    final whatSize = approval == null ? sizes.rowName : FontSizes.s;
    final shows = DecisionShows.of(context, ref);
    return TouchTarget(
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => hovered.value = true,
        onExit: (_) => hovered.value = false,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => openItem(
            ref,
            chat.id,
            decision: switch (page) {
              // A page's opens it at its first question, in page order.
              final page? => questionsInPageOrder([
                for (final listed in need.questions) listed.decision,
              ], ref.read(pageReadingProvider(page.id))).first.id,
              null => decision?.id,
            },
            shows: shows,
          ),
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
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: approval == null
                                    ? null
                                    : Fonts.mono,
                                fontSize: whatSize,
                                fontWeight: FontWeight.w500,
                              ),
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
                                '$kind · $listed$goesOn',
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
                                child: Text(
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
