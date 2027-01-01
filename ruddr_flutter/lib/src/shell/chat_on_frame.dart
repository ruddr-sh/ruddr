import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart' show chatsProvider, projectGitHubProvider;
import '../model/chat.dart' show ChatId;
import '../model/chat_on.dart';
import '../model/pull_standing.dart' show PullState, ReviewPull;
import '../model/review.dart' show ReviewGroup;
import '../model/work.dart' show issueNamed;
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/glide_column.dart';
import '../widgets/key_stops.dart' show NoKeyStop;
import '../widgets/popover.dart';
import '../widgets/whole_pixels.dart' show PixelLine;
import 'chat_on.dart';
import 'decision_view.dart' show DecisionPill, DecisionStands;
import 'decisions_state.dart'
    show PanelKind, agentNameProvider, sidePanelProvider;
import 'message_text.dart' show gitHubTitleSpans;
import 'open_chat.dart' show openChatIdProvider;
import 'pages_state.dart' show agentPageProvider;
import 'project_prs.dart' show checksOf;
import 'project_work.dart' show CodeShows, workWaitsWords;
import 'rest_card.dart';
import 'review_pull_says.dart' show PullMovePill;
import 'work_mark.dart';

// What a chat is on, under its Code door as you rest on it (A801; review.md,
// *The door says how its chat's pull request goes*; beside-chat/p1 D; design page
// 161, *D · On the Code door*): Code's own list of it, in short.

/// Chat [chat]'s Code door, drawn by [door], with what the chat is on under it
/// as the pointer or the keyboard rests there, by the one rule of what a hover
/// opens ([Popover.hover]): none for a chat on nothing, nor while Code stands open
/// at this very list, its Work, with no review or file over it. It goes as a press
/// or a key opens or closes Code, and as another chat opens.
///
/// [door] is given what puts it away, and whether it [lists] now, in place of the
/// door's tip. [onMore] opens Code at its Work, the list this is in short.
class ChatOnRest extends HookConsumerWidget {
  const ChatOnRest({
    super.key,
    required this.chat,
    required this.onMore,
    required this.door,
  });

  final ChatId chat;
  final VoidCallback onMore;
  final Widget Function(VoidCallback away, {required bool lists}) door;

  /// How far past the door's end it stands (page 161's `.cdz .bsp`).
  static const _past = 72.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asks = useMemoized(PopoverAsks.new);
    useEffect(() => asks.dispose, const []);
    final lists = useState(false);
    // Whether Code shows, and whether at this very list.
    final code = sidePanelProvider.select((panel) {
      final shows = panel.open && panel.shows == PanelKind.code;
      return (
        shows: shows,
        listed:
            shows &&
            panel.code.shows == CodeShows.work &&
            panel.namedShown == null &&
            panel.codeShown == chat,
      );
    });
    ref
      ..listen(code, (_, _) => asks.close())
      ..listen(openChatIdProvider, (_, _) => asks.close());
    return Popover(
      hover: true,
      hoversByKeys: true,
      opensOnRest: () =>
          !ref.read(code).listed &&
          !(ref.read(chatOnProvider(chat)).value?.isEmpty ?? true),
      toEnd: true,
      outdent: _past,
      asks: asks,
      onOpen: (open) => lists.value = open,
      anchor: (context, _) => door(asks.close, lists: lists.value),
      // Its rows are the pointer's: Tab goes on from the door, and Code has the
      // same for the keys.
      panel: (_, close) => NoKeyStop(
        child: ChatOnFrame(
          chat: chat,
          close: close,
          onPull: (pull) {
            close();
            openPullOn(context, ref, chat, pull);
          },
          onIssue: (issue) {
            close();
            openIssueOn(context, ref, issue);
          },
          onMore: () {
            close();
            onMore();
          },
        ),
      ),
    );
  }
}

/// What names number [number] of [repository] in chat [chat]: `#490`, and
/// `harbor_docs#73` for one of another repository than its project's, as any is in
/// a chat in no project.
String namedOn(WidgetRef ref, ChatId chat, String repository, int number) {
  final project = ref.watch(
    chatsProvider.select(
      (chats) =>
          chats.value?.where((each) => each.id == chat).firstOrNull?.projectId,
    ),
  );
  if (project == null) return issueNamed(number, repository: repository);
  final own = ref.watch(projectGitHubProvider(project));
  return issueNamed(
    number,
    repository: own == null || own.toLowerCase() == repository.toLowerCase()
        ? null
        : repository,
  );
}

/// How [pull] stands, in a line of words with no pill (page 161's `.bs-s`): a
/// draft's checks, whose move an open one is, else its checks; its state alone
/// once it's over.
String pullSaysOf(ReviewPull pull) {
  final checks = switch (pull.checks) {
    final checks? when checks.checks > 0 => checksOf(checks).said,
    _ => null,
  };
  return switch (pull.state) {
    PullState.draft => [pull.state.label, ?checks].join(' · '),
    PullState.open => pull.move ?? checks ?? pull.state.label,
    PullState.merged || PullState.closed => pull.state.label,
  };
}

/// How [issue] stands, in a word or two: which agent is on it, else that it was
/// opened in the chat, else its state; null while nobody read it.
String? _issueSaysOf(WidgetRef ref, ChatIssue issue) {
  if (issue.ended) return 'Closed';
  final on = switch (issue.onIt) {
    final on? => ref.watch(agentNameProvider(on)),
    null => null,
  };
  return switch (on) {
    final on? => 'with $on',
    null when issue.openedHere => 'opened here',
    null when issue.open != null => 'Open',
    null => null,
  };
}

/// What a screen reader hears of the first of what chat [chat] is on, as its list
/// has it, after its Code door's name: `#490: Draft · 31 of 48 checks done`, or
/// `Issue #497: opened here`; null for a chat on nothing.
String? firstOnSaid(WidgetRef ref, ChatId chat) {
  final first = ref.watch(
    chatOnProvider(chat).select((on) => on.value?.first ?? (null, null)),
  );
  return switch (first) {
    (final pull?, _) => [
      namedOn(ref, chat, pull.repository, pull.number),
      if (pull.pull case final stands?) pullSaysOf(stands),
    ].join(': '),
    (null, final issue?) => [
      'Issue ${namedOn(ref, chat, issue.repository, issue.number)}',
      ?_issueSaysOf(ref, issue),
    ].join(': '),
    (null, null) => null,
  };
}

/// What chat [chat] is on (page 161's `.bs.a`): its pull requests, what waits on
/// you first, each with the issues it closes hanging from it; under Open issues,
/// those none of them closes; then what's over, a quiet line each. Past
/// [_most] of them, the rest is a number, which opens Code by [onMore]. A click
/// on one opens it, by [onPull] or [onIssue].
///
/// One that comes or goes meanwhile opens or folds away in its place, and with
/// the last it [close]s, whole.
class ChatOnFrame extends HookConsumerWidget {
  const ChatOnFrame({
    super.key,
    required this.chat,
    required this.close,
    required this.onPull,
    required this.onIssue,
    required this.onMore,
  });

  final ChatId chat;
  final VoidCallback close;
  final ValueChanged<ChatPull> onPull;
  final ValueChanged<ChatIssue> onIssue;
  final VoidCallback onMore;

  /// How wide it is.
  static const width = 316.0;

  /// The most it lists, each with what hangs from it.
  static const _most = 5;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(chatOnProvider(chat)).value ?? ChatOn.nothing;
    final listed = useRef(now);
    if (!now.isEmpty) listed.value = now;
    useEffect(() {
      if (now.isEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (context.mounted) close();
        });
      }
      return null;
    }, [now.isEmpty]);

    final on = listed.value;
    final all = [
      for (final pull in on.pullsGoingOn)
        _PullRow(
          key: ValueKey(('pull', pull.repository, pull.number)),
          chat: chat,
          pull: pull,
          onOpen: () => onPull(pull),
          onIssue: onIssue,
        ),
      for (final issue in on.issuesOpen)
        _IssueRow(
          key: ValueKey(('issue', issue.repository, issue.number)),
          chat: chat,
          issue: issue,
          onOpen: () => onIssue(issue),
        ),
      for (final pull in on.pullsOver)
        _OverRow(
          key: ValueKey(('pull over', pull.repository, pull.number)),
          isA: WorkIs.pull(pull.pull?.state),
          says: 'Pull request, ${pull.pull?.state.label ?? 'over'}',
          title: _titleOf(pull.repository, pull.number, pull.title),
          onOpen: () => onPull(pull),
        ),
      for (final issue in on.issuesOver)
        _OverRow(
          key: ValueKey(('issue over', issue.repository, issue.number)),
          isA: const WorkIs.issue(open: false),
          says: 'Issue, closed',
          title: _titleOf(issue.repository, issue.number, issue.title),
          onOpen: () => onIssue(issue),
        ),
    ];
    final shown = all.take(_most).toList();
    final more = all.length - shown.length;
    return RestCard(
      across: width,
      child: GlideColumn(
        gap: RestCard.gap,
        children: [
          for (final (index, row) in shown.indexed) ...[
            // A line between two that go on, and before each kind that follows.
            if (index > 0 &&
                (row is _PullRow ||
                    row.runtimeType != shown[index - 1].runtimeType))
              PixelLine(
                key: ValueKey(('line', row.key)),
                margin: const EdgeInsets.symmetric(
                  horizontal: _rowIn,
                  vertical: 5,
                ),
                color: Palette.of(context).line,
              ),
            if (row is _IssueRow &&
                (index == 0 || shown[index - 1] is! _IssueRow))
              const _Heading(key: ValueKey('open issues'), 'Open issues'),
            row,
          ],
          if (more > 0)
            RestCardRow(
              key: const ValueKey('more'),
              onOpen: onMore,
              padding: EdgeInsets.fromLTRB(
                _rowIn + WorkMarkSize.inFrame.words,
                3,
                _rowIn,
                5,
              ),
              child: Text(
                '$more more',
                style: TextStyle(
                  fontSize: FontSizes.s,
                  color: Palette.of(context).ink3,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// How far in from a row's sides what it holds stands.
const _rowIn = 10.0;

/// What one says before anybody has read its title: its address, as `harbor#490`.
String _titleOf(String repository, int number, String? title) =>
    title ?? issueNamed(number, repository: repository);

class _Heading extends StatelessWidget {
  const _Heading(this.words, {super.key});

  final String words;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(_rowIn, 5, _rowIn, 1),
    child: Text(
      words,
      style: TextStyle(
        fontSize: 12,
        height: 18 / 12,
        fontWeight: FontWeight.w500,
        color: Palette.of(context).ink3,
      ),
    ),
  );
}

/// The line under a title: what names it, [named], then what it [says].
class _Under extends StatelessWidget {
  const _Under({required this.named, required this.says});

  final String named;
  final List<Widget> says;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: DefaultTextStyle.merge(
        style: TextStyle(fontSize: 12, height: 18 / 12, color: palette.ink3),
        child: Wrap(
          spacing: 6,
          runSpacing: 2,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              named,
              style: TextStyle(
                fontWeight: FontWeight.w500,
                color: palette.ink2,
              ),
            ),
            ...says,
          ],
        ),
      ),
    );
  }
}

/// A pull request that goes on: the face of the agent whose it is in the ring of
/// its checks, its title, whose move it is or how its checks go, and the issues
/// it closes, each a click of its own.
class _PullRow extends ConsumerWidget {
  const _PullRow({
    required super.key,
    required this.chat,
    required this.pull,
    required this.onOpen,
    required this.onIssue,
  });

  final ChatId chat;
  final ChatPull pull;
  final VoidCallback onOpen;
  final ValueChanged<ChatIssue> onIssue;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final stands = pull.pull;
    final checks = stands?.checks;
    final yours = stands != null && stands.yourMove ? stands.move : null;
    // Waiting on you with no move of yours on GitHub, as when its agent asks.
    final waits = yours == null && pull.waitsOnYou;
    final says = stands == null || waits ? yours : yours ?? pullSaysOf(stands);
    // What it waits on you for, as its row in Code says it.
    final waitsFor = switch (pull.page) {
      final page? when pull.waitsOnYou => ref.watch(
        agentPageProvider(page).select((page) => page?.waitsOnYou),
      ),
      _ => null,
    };
    final member = switch (pull.member) {
      final member? => ref.watch(agentNameProvider(member)),
      null => null,
    };
    // Its state and what its ring says, unless its words do.
    final state = stands?.state.label;
    final ring = switch (checks) {
      final checks? when checks.checks > 0 => checksOf(checks).said,
      _ => null,
    };
    return RestCardRow(
      onOpen: onOpen,
      padding: const EdgeInsets.all(_rowIn),
      child: MarkedRow(
        size: WorkMarkSize.inFrame,
        mark: WorkMark(
          face: pull.member ?? chat,
          checks: checks,
          isA: WorkIs.pull(stands?.state),
          size: WorkMarkSize.inFrame,
          says: [
            'Pull request',
            for (final each in [?state, ?ring])
              if (!(says?.contains(each) ?? false)) each,
          ].join(', '),
        ),
        words: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text.rich(
              TextSpan(
                children: gitHubTitleSpans(
                  _titleOf(pull.repository, pull.number, pull.title),
                  palette: palette,
                  fontSize: FontSizes.m,
                ),
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: FontSizes.m,
                height: 19 / FontSizes.m,
                fontWeight: FontWeight.w500,
                color: palette.ink,
              ),
            ),
            if (pull.title != null || waits || says != null)
              _Under(
                named: namedOn(ref, chat, pull.repository, pull.number),
                says: [
                  if (member != null) Text(member),
                  if (yours != null)
                    PullMovePill(pull: stands!, move: yours)
                  else if (waits)
                    DecisionPill(
                      words: ReviewGroup.waitingOnYou.label,
                      look: DecisionStands.waits,
                    )
                  else if (says != null)
                    Text(says),
                  if (waitsFor != null) Text(workWaitsWords(waitsFor)),
                ],
              ),
          ],
        ),
        under: [
          for (final issue in pull.issues)
            HangsUnder.issue(
              key: ValueKey((issue.repository, issue.number)),
              number: issue.number,
              repository: issue.repository == pull.repository
                  ? null
                  : issue.repository,
              title: issue.title,
              open: issue.open,
              wraps: true,
              onTap: () => onIssue(issue),
            ),
        ],
      ),
    );
  }
}

/// An open issue that none of its pull requests closes: which agent is on it, or
/// that it was opened here.
class _IssueRow extends ConsumerWidget {
  const _IssueRow({
    required super.key,
    required this.chat,
    required this.issue,
    required this.onOpen,
  });

  final ChatId chat;
  final ChatIssue issue;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final says = _issueSaysOf(ref, issue);
    return RestCardRow(
      onOpen: onOpen,
      padding: const EdgeInsets.fromLTRB(_rowIn, 6, _rowIn, 9),
      child: MarkedRow(
        size: WorkMarkSize.inFrame,
        mark: WorkMark(
          face: issue.onIt,
          isA: WorkIs.issue(open: issue.open),
          size: WorkMarkSize.inFrame,
          says: 'Issue',
        ),
        words: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text.rich(
              TextSpan(
                children: gitHubTitleSpans(
                  _titleOf(issue.repository, issue.number, issue.title),
                  palette: palette,
                  fontSize: 13,
                ),
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                height: 19 / 13,
                color: palette.ink,
              ),
            ),
            if (issue.title != null || says != null)
              _Under(
                named: namedOn(ref, chat, issue.repository, issue.number),
                says: [if (says != null) Text(says)],
              ),
          ],
        ),
      ),
    );
  }
}

/// One that's over, a pull request merged or closed, or an issue closed: what it
/// is, in its state's colour, and its [title], quiet, on a line.
class _OverRow extends StatelessWidget {
  const _OverRow({
    required super.key,
    required this.isA,
    required this.says,
    required this.title,
    required this.onOpen,
  });

  final WorkIs isA;
  final String says;
  final String title;
  final VoidCallback onOpen;

  static const _line = 20.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    const size = WorkMarkSize.inFrame;
    return RestCardRow(
      onOpen: onOpen,
      padding: const EdgeInsets.symmetric(horizontal: _rowIn, vertical: 3),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Padding(
            padding: EdgeInsets.only(left: size.words),
            child: Text.rich(
              TextSpan(
                children: gitHubTitleSpans(
                  title,
                  palette: palette,
                  fontSize: 13,
                ),
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                height: _line / 13,
                color: palette.ink3,
              ),
            ),
          ),
          // Taller than its line, as its mark stands alone; and last, so that a
          // screen reader hears the row by its words first, as [MarkedRow]'s.
          Positioned(
            left: 0,
            top: (_line - size.across) / 2,
            height: size.across,
            child: WorkMark(face: null, isA: isA, size: size, says: says),
          ),
        ],
      ),
    );
  }
}
