import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:url_launcher/url_launcher.dart' show LaunchMode;

import '../backend/backend.dart';
import '../model/chat.dart' show Chat;
import '../model/page.dart' show AgentPage;
import '../model/project.dart';
import '../model/pull_request.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/avatar.dart';
import '../widgets/beam.dart' show AvatarPalettes;
import '../widgets/buttons.dart';
import '../widgets/escape_order.dart';
import '../widgets/giving_head.dart';
import '../widgets/glyph.dart';
import '../widgets/middle_cut.dart' show lineWidthOf, spanWidthOf;
import '../widgets/whole_pixels.dart' show PixelBorder;
import 'ask_agent.dart' show FirstNoteOn, StartIssueButton;
import 'decision_view.dart' show BackButtonGhost;
import 'decisions_state.dart' show PageList, PageNoteShows, PageShows;
import 'issue_glance.dart';
import 'message_text.dart' show gitHubTitleSpans, launchLinkProvider;
import 'on_its_way.dart';
import 'open_chat.dart' show openChatIdProvider;
import 'page_pane.dart' show IssuePageTools, IssueThreads;
import 'pages_state.dart' show agentPageProvider, openedIssuePagesProvider;
import 'rail_state.dart' show ProjectPage;
import 'review_conversation.dart' show conversationWidth;
import 'time.dart';
import 'window_bar.dart';

// An issue opened (A432; github.md, *An issue, opened*; design page 106's
// `#issue`): it takes its list's place in its project's view, as a PR's
// Conversation reads, with the review's box at its foot, and ‹ goes back
// to where it was opened from, as it was.

/// The issue a project's view shows in its list's place: its [number], the
/// view it was opened from, [from], which ‹ goes back to, and the pull
/// request whose issue's badge opened it, [pull], none from a list.
@immutable
final class IssueOpened {
  const IssueOpened({required this.number, required this.from, this.pull});

  final int number;
  final ProjectPage from;
  final PullRequest? pull;
}

/// The issue project [ProjectId]'s view shows in its list's place, while
/// one is open there: kept while the app runs, as the view it stands in.
final issueOpenedProvider =
    NotifierProvider.family<IssueOpenedShown, IssueOpened?, ProjectId>(
      IssueOpenedShown.new,
    );

/// Opens an issue in its list's place, and goes back.
class IssueOpenedShown extends Notifier<IssueOpened?> {
  IssueOpenedShown(this.project);

  final ProjectId project;

  /// The repository the project reads, as it was last built for.
  String? _of;

  /// As the project reads another repository, whose issue of that number is
  /// another, it goes back to the view it was opened from (A493).
  @override
  IssueOpened? build() {
    final was = _of;
    final now = _of = ref.watch(projectGitHubProvider(project));
    return was == now ? stateOrNull : null;
  }

  /// Opens issue [number] in the place of view [from]'s list, [pull] the
  /// pull request whose badge opened it.
  void open(int number, {required ProjectPage from, PullRequest? pull}) =>
      state = IssueOpened(number: number, from: from, pull: pull);

  /// ‹: back to the view it was opened from, as it was.
  void back() => state = null;
}

/// Project [project]'s issue [opened], in its list's place (design page
/// 106's `#issue`): its head, then its head's card, the pull request that
/// closes it, its post and comments as a Conversation, and your reply
/// waiting for Post ([IssueTalk]), then the review's box at its foot
/// ([IssueBox]). It opens at its top the first time, then at the first
/// words new to you, and moves your place on as what it says shows, with
/// you in front ([Backend.seenIssue]; L562). Escape, with no box's caret to leave first, goes
/// back ([EscapeOrder]).
class IssueView extends HookConsumerWidget {
  const IssueView({super.key, required this.project, required this.opened});

  final Project project;
  final IssueOpened opened;

  /// How far in from its sides what it reads stands (`.io-c`).
  static const side = 28.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final number = opened.number;
    final key = (project.id, number);
    final read = ref.watch(issueReadProvider(key));
    final issue = read.value;
    // Each card's date, and its head's, takes its year on New Year's Day,
    // as a PR's Conversation's do.
    final now = useTime(
      ref.watch(clockProvider),
      (now) => DateTime(now.year + 1),
    );
    final edits = useIssueReplyEdits(ref, project.id, number);
    final back = ref.read(issueOpenedProvider(project.id).notifier).back;
    // Its page, made as it's first opened (S591), held by the chat the
    // issue names, as that moves; none until it opens, or where the server
    // can't open it.
    final pageOpened = useState<AgentPage?>(null);
    useEffect(() {
      var gone = false;
      unawaited(
        ref
            .read(backendProvider)
            .openIssue(project.id, number)
            .then((page) {
              if (!gone) pageOpened.value = page;
            })
            .catchError((Object error, StackTrace stack) {
              // One the server refuses has no threads, the issue read as
              // it is: a project with no repository, an issue its copy
              // doesn't hold (S591).
              if (error is Refused) return;
              FlutterError.reportError(
                FlutterErrorDetails(
                  exception: error,
                  stack: stack,
                  library: 'ruddr',
                  context: ErrorDescription("while opening an issue's page"),
                ),
              );
            }),
      );
      return () => gone = true;
    }, [project.id, number]);
    final opening = switch ((pageOpened.value, issue)) {
      (final page?, final issue?) => page.heldBy(issue.chat),
      (final page, _) => page,
    };
    final openedPages = ref.read(openedIssuePagesProvider.notifier);
    useEffect(() {
      if (opening != null) {
        // As it builds, a page's readers find it ([agentPageProvider]).
        Future.microtask(() => openedPages.put(opening));
      }
      return null;
    }, [opening]);
    // Its row as the server tells it since, for how its notes go.
    final page = opening == null
        ? null
        : ref.watch(agentPageProvider(opening.id)) ?? opening;
    // Its threads: the margin open, which of them it shows, and Note, which
    // notes the next paragraph you click.
    final threadsOpen = useState(false);
    final threadShows = useState<PageShows>(const PageList());
    final noting = useState(false);
    // Your first note, while no chat holds the page, asks who answers in
    // Start's sheet, which opens under Start in its head at each ask, and
    // is the issue's own again once it closed.
    final asksWho = useState<Object?>(null);
    final first = useState<FirstNoteOn?>(null);
    void firstNote(FirstNoteOn note) {
      first.value = note;
      asksWho.value = Object();
    }

    // A chat on the issue takes Start's place, its sheet with it before it
    // says it closed: Start, back as that's undone, is the issue's own.
    useEffect(() {
      if (issue?.chat != null) {
        first.value = null;
        asksWho.value = null;
      }
      return null;
    }, [issue?.chat]);
    void showThreads(PageShows to) {
      threadShows.value = to;
      threadsOpen.value = true;
    }

    useEffect(
      () => EscapeOrder.join(() {
        back();
        return true;
      }),
      [back],
    );
    // Its title goes to the bar once its head's card scrolled past, as you
    // scroll and as it's first laid out, opened further down; a head not
    // built stands too far up to be.
    final headline = useMemoized(GlobalKey.new);
    final titleGone = useState(false);
    bool titleFollows(int depth, ScrollMetrics metrics) {
      if (depth != 0) return false;
      final gone = switch (headline.currentContext?.size?.height) {
        final height? => metrics.pixels > height,
        null => metrics.pixels > 0,
      };
      if (gone != titleGone.value) titleGone.value = gone;
      return false;
    }

    // Where it opens, from your place as its read first came: at its top
    // the first time, then at the first words new to you, or at its foot
    // with none, where they will come.
    final opens = useRef<({IssueComment? at, bool foot})?>(null);
    if (issue != null) {
      opens.value ??= switch ((issue.seenUpTo, issue.firstNew)) {
        (null, _) => (at: null, foot: false),
        (_, final first?) => (at: first, foot: false),
        (_, null) => (at: null, foot: true),
      };
    }
    // The latest of what it says you've seen here, by its place in it.
    final seen = useRef<int>(-1);
    void shows(IssueGlance issue, IssueComment said) {
      final at = issue.said.indexOf(said);
      final from = issue.said.indexWhere((each) => each.id == issue.seenUpTo);
      if (at <= seen.value || at <= from) return;
      seen.value = at;
      unawaited(
        ref
            .read(backendProvider)
            .seenIssue(project.id, number, said.id)
            .catchError((Object error, StackTrace stack) {
              FlutterError.reportError(
                FlutterErrorDetails(
                  exception: error,
                  stack: stack,
                  library: 'ruddr',
                  context: ErrorDescription('while keeping your place'),
                ),
              );
            }),
      );
    }

    final wait = issue != null
        ? null
        : waitOf(
            read,
            reading: 'Reading #$number',
            failed: "Couldn't read #$number",
            again: () => ref.invalidate(issueReadProvider(key)),
          );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        IssueBar(
          project: project,
          number: number,
          issue: issue,
          from: opened.from,
          titled: titleGone.value,
          onBack: back,
          start: switch (issue) {
            null => null,
            IssueGlance(:final chat?) => switch (ref.watch(
              chatsProvider.select(
                (chats) =>
                    chats.value?.where((each) => each.id == chat).firstOrNull,
              ),
            )) {
              final Chat chat => IssueChatButton(chat: chat),
              null => null,
            },
            final issue => StartIssueButton(
              project: project.id,
              number: number,
              title: issue.title,
              openOn: asksWho.value,
              first: first.value,
              onGone: () => first.value = null,
            ),
          },
          tools: IssuePageTools(
            page: page,
            open: threadsOpen.value,
            onList: () => threadsOpen.value = !threadsOpen.value,
            noting: noting.value,
            onNoting: () => noting.value = !noting.value,
          ),
        ),
        Expanded(
          child: IssueThreads(
            project: project.id,
            issue: issue,
            page: page,
            open: threadsOpen.value,
            onClose: () => threadsOpen.value = false,
            shows: threadShows.value,
            onShows: showThreads,
            noting: noting.value,
            onNoted: () => noting.value = false,
            onFirstNote: firstNote,
            talk: (wordsOf) => WaitsFor(
              wait: wait,
              builder: (context) =>
                  NotificationListener<ScrollMetricsNotification>(
                    onNotification: (laid) =>
                        titleFollows(laid.depth, laid.metrics),
                    child: NotificationListener<ScrollUpdateNotification>(
                      onNotification: (scrolled) =>
                          titleFollows(scrolled.depth, scrolled.metrics),
                      child: IssueTalk(
                        wordsOf: page == null ? null : wordsOf,
                        project: project.id,
                        issue: issue!,
                        now: now,
                        onEdit: edits.edit,
                        width: conversationWidth,
                        padding: const EdgeInsets.fromLTRB(side, 2, side, 20),
                        shown: (said) => shows(issue, said),
                        opensAt: opens.value?.at,
                        opensAtFoot: opens.value?.foot ?? false,
                        top: [
                          KeyedSubtree(
                            key: const ValueKey('head'),
                            child: IssueHeadline(
                              key: headline,
                              number: number,
                              issue: issue,
                              now: now,
                              padding: const EdgeInsets.only(top: 18),
                            ),
                          ),
                          if (opened.pull case final pull?)
                            KeyedSubtree(
                              key: const ValueKey('closed by'),
                              child: IssueClosedBy(
                                pull: pull,
                                margin: EdgeInsets.zero,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
            ),
            foot: Padding(
              padding: const EdgeInsets.fromLTRB(side, 8, side, 16),
              child: Align(
                alignment: AlignmentDirectional.topStart,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: conversationWidth,
                  ),
                  child: IssueBox(
                    project: project.id,
                    number: number,
                    issue: issue,
                    edits: edits,
                    page: page,
                    onFirstNote: firstNote,
                    onNoted: (note) => showThreads(PageNoteShows(note)),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The chat that works on an issue, in its head in Start's place, by its
/// face and name, a click opening it (design page 106's `.sbtn`).
class IssueChatButton extends ConsumerWidget {
  const IssueChatButton({super.key, required this.chat});

  final Chat chat;

  /// How wide it stands at most, its name cut there.
  static const width = 200.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: width),
    child: Button(
      label: chat.name,
      face: Avatar(
        seed: chat.avatarSeed,
        colors: AvatarPalettes.of(chat.palette),
        size: 16,
      ),
      look: ButtonLook.edged,
      small: true,
      cuts: true,
      onPressed: () => ref.read(openChatIdProvider.notifier).open(chat.id),
    ),
  );
}

/// An issue's head in its list's place (design page 106's `.chat-h`), as
/// tall as its project's view's: ‹, back to where it was opened from; then
/// Issues and its repository, or, once its head's card scrolled past,
/// [titled], its title and number; then GitHub's door.
class IssueBar extends ConsumerWidget {
  const IssueBar({
    super.key,
    required this.project,
    required this.number,
    required this.issue,
    required this.from,
    required this.titled,
    required this.onBack,
    this.start,
    this.tools,
  });

  final Project project;
  final int number;
  final IssueGlance? issue;
  final ProjectPage from;
  final bool titled;
  final VoidCallback onBack;

  /// Start, or once a chat works on the issue, its face and name, before
  /// GitHub's door (design page 106's `#issue` head; A429).
  final Widget? start;

  /// Its page's tools, after GitHub's door: the notes' switch, Threads and
  /// Note ([IssuePageTools]).
  final Widget? tools;

  /// How tall it is, as its project's view's head.
  static const height = 49.0;

  /// How much of its name stands before its page's tools fold.
  static const nameLeast = 160.0;

  /// The room between its name and what comes after it.
  static const _gap = 8.0;

  /// What its ‹ says, back to [from].
  static String backLabelOf(ProjectPage from) => 'Back to ${from.label}';

  /// What it names while its title shows in its card.
  static const issuesLabel = 'Issues';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final issue = this.issue;
    final url = issue?.url ?? '';
    final strong = TextStyle(
      fontSize: FontSizes.l,
      fontWeight: FontWeight.w600,
      color: palette.ink,
    );
    final muted = TextStyle(fontSize: FontSizes.s, color: palette.ink3);
    // Its title as its card draws it, its code as code (L583).
    final (name, after) = switch ((titled, issue)) {
      (true, final issue?) => (
        TextSpan(
          children: gitHubTitleSpans(
            issue.title,
            palette: palette,
            fontSize: FontSizes.l,
          ),
        ),
        '#$number',
      ),
      _ => (const TextSpan(text: issuesLabel), project.gitHub ?? project.name),
    };
    double widthOf(String words, TextStyle style) =>
        lineWidthOf(context, words, style: style).ceilToDouble();
    final nameWidth = spanWidthOf(context, name, style: strong).ceilToDouble();
    final afterWidth = _gap + widthOf(after, muted);
    // Its number stays beside its title, cut short; its repository goes
    // before Issues does.
    final stays = titled && issue != null ? afterWidth : 0.0;
    return WindowDrag(
      child: Container(
        height: height,
        padding: const EdgeInsetsDirectional.only(start: 12, end: 20),
        decoration: BoxDecoration(
          border: PixelBorder.of(
            context,
            bottom: BorderSide(color: palette.line),
          ),
        ),
        child: WindowRow(
          children: [
            BackButtonGhost(label: backLabelOf(from), onPressed: onBack),
            const SizedBox(width: 6),
            // Short of room, its name is cut first, down to [nameLeast],
            // then its page's tools fold into ⋯, as a page's do.
            Expanded(
              child: GivingHead(
                name: (
                  whole: math.min(nameWidth, nameLeast) + stays,
                  least: widthOf('…', strong) + stays,
                ),
                heading: nameWidth + afterWidth,
                beside: (whole: 0, least: 0),
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        flex: stays > 0 ? 1 : 0,
                        child: Text.rich(
                          name,
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.ellipsis,
                          style: strong,
                        ),
                      ),
                      Flexible(
                        flex: stays > 0 ? 0 : 1,
                        child: Padding(
                          padding: const EdgeInsetsDirectional.only(
                            start: _gap,
                          ),
                          child: Text(
                            after,
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.ellipsis,
                            style: muted,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox.shrink(),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (start case final start?) ...[
                        // Whole, whatever the tools fold.
                        IntrinsicWidth(child: start),
                        const SizedBox(width: 8),
                      ],
                      IconButtonGhost(
                        glyph: Glyphs.external,
                        label: IssueGlanceOver.gitHubLabel,
                        onPressed: url.isEmpty
                            ? null
                            : () => unawaited(
                                ref.read(launchLinkProvider)(
                                  Uri.parse(url),
                                  mode: LaunchMode.externalApplication,
                                ),
                              ),
                      ),
                      if (tools case final tools?) ...[
                        const SizedBox(width: 4),
                        Flexible(child: tools),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
