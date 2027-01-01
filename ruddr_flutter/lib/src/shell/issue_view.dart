import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:hooks_riverpod/misc.dart' show ProviderListenable;
import 'package:url_launcher/url_launcher.dart' show LaunchMode;

import '../backend/backend.dart';
import '../backend/keyed_reads.dart';
import '../backend/server_api.dart' show isUnreached;
import '../model/chat.dart' show ChatId;
import '../model/page.dart' show AgentPage;
import '../model/project.dart';
import '../model/pull_request.dart';
import '../phone/app_bar.dart' show ScreenHeadRule;
import '../phone/phone_page.dart' show PhoneRoute;
import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/sizes.dart';
import '../theme/tokens.dart';
import '../widgets/avatar.dart';
import '../widgets/beam.dart' show AvatarPalettes;
import '../widgets/buttons.dart';
import '../widgets/escape_order.dart';
import '../widgets/fold.dart';
import '../widgets/follows_foot.dart' show FootSpot;
import '../widgets/giving_head.dart';
import '../widgets/glide_list.dart' show GlideRows;
import '../widgets/glyph.dart';
import '../widgets/in_column.dart';
import '../widgets/middle_cut.dart' show lineWidthOf, spanWidthOf;
import '../widgets/reported.dart';
import '../widgets/toast.dart' show ToastsKeepClear;
import '../widgets/whole_pixels.dart' show PixelBorder;
import 'ask_agent.dart' show FirstNoteOn, StartIssueButton;
import 'chat_draws.dart' show drawnOf, useDrawn;
import 'chat_menu.dart' show chatActionsProvider;
import 'decision_view.dart' show BackButtonGhost;
import 'decisions_state.dart'
    show
        IssueHeld,
        PageList,
        PageNoteShows,
        PageShows,
        panelOwnerProvider,
        sidePanelProvider;
import 'issue_glance.dart';
import 'issue_phone.dart';
import 'mentions.dart' show MentionsFor;
import 'message_text.dart'
    show gitHubTitleSpans, launchLinkProvider, openWebPage;
import 'on_its_way.dart';
import 'open_chat.dart';
import 'page_pane.dart' show IssuePageTools, IssueThreads;
import 'pane_room.dart' show AcrossPane;
import 'pages_state.dart' show agentPageProvider, openedIssuePagesProvider;
import 'phone_line.dart';
import 'project_prs.dart' show pullClosingProvider, pullRequestsKeptProvider;
import 'rail_state.dart' show ProjectPage, RailState, railProvider;
import 'sent_once.dart' show askUntilAnswered;
import 'time.dart';
import 'trail.dart';
import 'window_bar.dart';

// An issue opened (A432; github.md, *An issue, opened*; design page 106's
// `#issue`): it takes its list's place in its project's view, as a PR's
// Conversation reads, with the review's box at its foot, and ‹ goes back
// to where it was opened from, as it was.

/// The issue a project's view shows in its list's place: its [number], the
/// view it was opened from, [from], which ‹ goes back to, and the pull
/// request whose badge opened it, [pull], which closes it; opened from
/// anywhere else, none, the one that closes it the PRs' list's
/// ([pullClosingProvider]; A473). Opened from a chat, as its answer on the
/// issue does, ‹ goes back to that chat instead, the rail as it was: its
/// [card] (A688, A751). Opened from the words of an issue that stood there, ‹
/// goes back to that one, [under], or, where that's another project's, to it in
/// its own view, by [words] (A770). Each is one opening of it, whose talk stands
/// where you left it as you come back to it ([stood]).
@immutable
final class IssueOpened {
  IssueOpened({
    required this.number,
    required this.from,
    this.pull,
    this.card,
    this.words,
    this.note,
    this.under,
    IssueStood? stood,
  }) : stood = stood ?? IssueStood();

  final int number;
  final ProjectPage from;
  final PullRequest? pull;
  final ({ChatId chat, RailState rail})? card;

  /// The issue of another project whose words it was opened from, which stands
  /// in its own view, the rail as it was; null for none.
  final ({ProjectId project, int number, RailState rail})? words;

  /// The note of yours it opens on, its thread open in the margin (A701,
  /// A751); none for its top or your place.
  final String? note;

  /// The issue that stood in its place as it was opened from an issue's words:
  /// that one, where it's of the same project; none for null.
  final IssueOpened? under;

  /// Where its talk stood as you last left it; the one it has where it stands
  /// already, as it opens again on a note.
  final IssueStood stood;
}

/// Where an opened issue's talk stands ([IssueOpened.stood]): at its foot, or
/// where you had scrolled to, by how tall its rows stood; and whether it has
/// [opened], so that it opens there from then on.
class IssueStood {
  final spot = FootSpot();
  final rows = GlideRows();
  var opened = false;
}

/// The issue that stands in its list's place in the project's view that [owner]'s
/// panel is beside ([issueOpenedProvider]), as [reads] reads it; null for none.
({ProjectId project, IssueOpened issue})? issueInPlace(
  T Function<T>(ProviderListenable<T> provider) reads,
  Object? owner,
) => switch (owner) {
  (final ProjectId project, final ProjectPage view) => switch (reads(
    issueOpenedProvider(project),
  )) {
    final issue? when issue.from == view => (project: project, issue: issue),
    _ => null,
  },
  _ => null,
};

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

  /// Opens issue [number] in the place of view [from]'s list, from the badge
  /// of [pull], which closes it, where one opened it, or from its [card] in
  /// a chat; on the thread of your [note] where one is given; from the words
  /// of the one [under] it, where that stands there, or of another project's,
  /// [words].
  void open(
    int number, {
    required ProjectPage from,
    PullRequest? pull,
    ({ChatId chat, RailState rail})? card,
    ({ProjectId project, int number, RailState rail})? words,
    String? note,
    IssueOpened? under,
    IssueStood? stood,
  }) => ref.opening(
    () => state = IssueOpened(
      number: number,
      from: from,
      pull: pull,
      card: card,
      words: words,
      note: note,
      under: under,
      stood: stood,
    ),
  );

  /// Shows [issue] again, as the phone's Back goes back to where it was open
  /// ([PhoneLine.back]).
  void backTo(IssueOpened issue) => state = issue;

  /// ‹: back to the view it was opened from, as it was, or to the issue under
  /// it.
  void back() => state = state?.under;

  /// The place it stands in goes, as the phone's Back goes past it: none
  /// stands there.
  void gone() => state = null;
}

/// The number of the issue of [repository], as `owner/name`, that [link]
/// is, on its page on GitHub or at one of its comments; null for any other
/// link.
int? issueNumberOf(Uri link, String repository) {
  if (link.host.toLowerCase() != 'github.com') return null;
  return switch (link.pathSegments) {
    [final owner, final name, 'issues', final number]
        when '$owner/$name'.toLowerCase() == repository.toLowerCase() =>
      int.tryParse(number),
    _ => null,
  };
}

/// Opens [link], clicked where you talk with a chat, as the issue it is, where
/// it's one of the chat's own project (A473; live.md), and says whether it did:
/// in a message, its agent's or yours, in its threads, or on a page of its,
/// [from]. On the desktop the issue stands beside the chat, in the side panel
/// (A753), and ‹ goes back to where the link was, a decision's words and a
/// page's threads among them. On the phone it's the issue's screen, the one its
/// project's Issues show, which Back goes past to where the link was (A521).
/// Any other link is a live page's, as one in a review's files, which
/// page_links.dart opens. One in words said on GitHub opens as
/// [openNumberLinked] says.
bool openIssueLinked(
  BuildContext context,
  WidgetRef ref,
  Uri link, {
  ChatId? from,
}) {
  final onPhone = FormFactor.of(context) == FormFactor.phone;
  final here = PlaceHere.of(context, ref);
  final owner = ref.read(panelOwnerProvider);
  // Beside the chat, so with none open there's nowhere for it.
  if (!onPhone && owner is! ChatId) return false;
  final chat =
      from ??
      switch (onPhone ? ref.read(phoneTopProvider).place : here) {
        (PlaceKind.chat || PlaceKind.threads, final ChatId chat) => chat,
        (PlaceKind.page || PlaceKind.decision, _) when !onPhone =>
          owner as ChatId,
        _ => null,
      };
  final of = ref
      .read(chatsProvider)
      .value
      ?.where((each) => each.id == chat)
      .firstOrNull
      ?.projectId;
  final project = ref
      .read(projectsProvider)
      .value
      ?.where((each) => each.id == of)
      .firstOrNull;
  if (project?.gitHub case final repository?) {
    final number = issueNumberOf(link, repository);
    if (number == null) return false;
    ref
        .read(sidePanelProvider.notifier)
        .openIssue(project!.id, number, from: here);
    return true;
  }
  return false;
}

/// Opens [link], clicked in words said on GitHub, in a pull request's review or
/// an issue's own (A770; github.md): an issue of a repository one of your
/// projects reads as that issue, in the place of what holds the words, ‹ going
/// back to it ([SidePanelNotifier.openIssue]), an open pull request of one as
/// its review, as from its row, and any other link as a live page's.
///
/// GitHub numbers the two as one, so a number no open pull request of the
/// project's has is asked of the server, which refuses one that's no issue.
/// The answer lands only while the words still stand, what stood beside them
/// too, for the last number clicked, and while what holds the words says it
/// [lands], as a review's page does.
Future<void> openNumberLinked(
  BuildContext context,
  WidgetRef ref,
  Uri link, {
  bool Function()? lands,
}) async {
  final read = ref.read(_numberReadsProvider).begin(#number);
  final project = switch (link.pathSegments) {
    [final owner, final name, 'issues', _] =>
      ref
          .read(projectsProvider)
          .value
          ?.where(
            (each) =>
                each.gitHub?.toLowerCase() == '$owner/$name'.toLowerCase(),
          )
          .firstOrNull,
    _ => null,
  };
  final number = project == null ? null : issueNumberOf(link, project.gitHub!);
  if (project == null || number == null) return openWebPage(context, ref, link);
  final here = PlaceHere.of(context, ref);
  // An issue's words that name it lead nowhere else.
  if (_stands(ref, here, project.id, number)) return;
  bool stays() => context.mounted && read.lands && (lands?.call() ?? true);
  final backend = ref.read(backendProvider);
  final chats = ref.read(chatActionsProvider);
  final kept = ref.read(pullRequestsKeptProvider)[project.id];
  if (kept?.rows.any((pull) => pull.number == number) ?? false) {
    return chats.reviewPull(project.id, number, from: here);
  }
  try {
    await backend.openIssue(project.id, number);
  } on Refused {
    if (!stays()) return;
    final open = await chats.pullIsOpen(project.id, number);
    if (!stays() || !context.mounted) return;
    return open
        ? chats.reviewPull(project.id, number, from: here)
        : openWebPage(context, ref, link);
  } on Object {
    // Out of reach: its own place says so, and tries again.
  }
  if (!stays()) return;
  ref
      .read(sidePanelProvider.notifier)
      .openIssue(project.id, number, from: here);
}

/// The reads of what a number in GitHub's words is, from its click until it
/// opens ([openNumberLinked]): the newest alone lands, while what the window
/// shows is what it showed as it was clicked.
final _numberReadsProvider = Provider((ref) {
  return KeyedReads<Object>((_) {
    final owner = ref.read(panelOwnerProvider);
    return (
      owner,
      ref.read(sidePanelProvider).placeShown,
      issueInPlace(ref.read, owner)?.issue.number,
    );
  });
});

/// Whether project [project]'s issue [number] is what stands [here], in the side
/// panel, on the phone, or in its list's place.
bool _stands(WidgetRef ref, Place here, ProjectId project, int number) {
  final owner = ref.read(panelOwnerProvider);
  final placed = issueInPlace(ref.read, owner);
  return here == (PlaceKind.issue, (project, number)) ||
      here == areaOf(owner) &&
          placed?.project == project &&
          placed?.issue.number == number;
}

/// What an issue's bar holds of the side panel, beside the chat (A752): the
/// place it was opened from, [backTo], which ‹ goes back to; and what ends it,
/// [ends], Expand or Collapse and ✕.
typedef IssueInPanel = ({Place backTo, List<Widget> ends});

/// Project [project]'s issue [opened], in its list's place (design page
/// 106's `#issue`): its head, then its head's card, the pull request that
/// closes it, its post and comments as a Conversation, and your reply
/// waiting for Post ([IssueTalk]), then the review's box at its foot
/// ([IssueBox]). It opens at its top the first time, then at the first
/// words new to you, and moves your place on as what it says shows, with
/// you in front ([Backend.seenIssue]; L562). Escape, with no box's caret to
/// leave first, goes back ([EscapeOrder]). A click on the pull request that closes it opens
/// its review (A473).
///
/// On the phone it's a screen of its own (github.md, *Issues on the phone*;
/// design page 120): the same, under its app bar ([IssuePhoneBar]) and over
/// its foot ([IssueFoot]), its threads in the pages' sheet over both, and
/// its number, in its head, GitHub's door.
///
/// In the side panel, beside a chat, it's the same ([panel]), but that its
/// chat, beside it, has no face in its bar, nor Start while one works on it.
class IssueView extends HookConsumerWidget {
  const IssueView({
    super.key,
    required this.project,
    required this.opened,
    this.onBack,
    this.held,
    this.panel,
  });

  final Project project;
  final IssueOpened opened;

  /// It as the side panel holds it, which keeps how its threads stand, beside
  /// its chat and in a window narrowed since to the phone's frame; null in its
  /// list's place, where it keeps them itself.
  final IssueHeld? held;

  /// Its bar's part of the side panel; null in its list's place and on the
  /// phone.
  final IssueInPanel? panel;

  /// Goes back to what opened it; to its list in its project's view for
  /// null.
  final VoidCallback? onBack;

  /// How far in from its sides what it reads stands on the phone (page
  /// 120's `.icv`).
  static const phoneSide = 14.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final number = opened.number;
    final key = (project.id, number);
    final read = ref.watch(issueReadProvider(key));
    final issue = read.value;
    final now = useTime(
      ref.watch(clockProvider),
      (now) => stampLabelsChange([
        for (final said in issue?.said ?? const <IssueComment>[]) said.at,
      ], now),
    );
    final editing = useIssueReplyEdit(ref, project.id, issue);
    // The chat it was opened from, for as long as it's there: a Start's Undo
    // deletes the one it made.
    final card = opened.card;
    final from =
        card != null && ref.watch(drawnOf(card.chat, (_) => true)) != null
        ? card
        : null;
    final back = useCallback(() {
      if (onBack case final goes?) return goes();
      ref.read(issueOpenedProvider(project.id).notifier).back();
      if (from case (:final chat, :final rail)) {
        ref.read(openChatIdProvider.notifier).open(chat);
        ref.read(railProvider.notifier).backTo(rail);
      } else if (opened.words case final words?) {
        ref.read(railProvider.notifier).backTo(words.rail);
      }
    }, [onBack, project.id, from, opened.words]);
    final phone = FormFactor.of(context) == FormFactor.phone;
    final pull = opened.pull ?? ref.watch(pullClosingProvider(key));
    // Its page, made as it's first opened (S591), held by the chat the
    // issue names, as that moves; none until it opens, which one the
    // connection took is asked again for once the server is back (A620), or
    // where the server can't open it.
    final pageOpened = useState<AgentPage?>(null);
    useEffect(() {
      final backend = ref.read(backendProvider);
      final reach = backend.reach;
      final closed = Completer<void>();
      unawaited(
        askUntilAnswered(
          reach,
          () async {
            final AgentPage page;
            try {
              page = await backend.openIssue(project.id, number);
            } on Refused {
              // One the server refuses has no threads, the issue read as it is:
              // a project with no repository, an issue its copy doesn't hold
              // (S591).
              return;
            } catch (error, stack) {
              if (!isUnreached(error)) {
                reportError(error, stack, "while opening an issue's page");
              }
              rethrow;
            }
            if (!closed.isCompleted) pageOpened.value = page;
          },
          ended: closed.future,
          again: () => true,
        ),
      );
      return closed.complete;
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
    // Its row as the server tells it since, for how its notes go, held by none
    // while the issue names none: a chat you archived is on it no more (S1020),
    // though its pages list the issue's until Start gives it to another.
    final row = opening == null
        ? null
        : ref.watch(agentPageProvider(opening.id)) ?? opening;
    final page = switch (issue) {
      IssueGlance(chat: null) => row?.heldBy(null),
      _ => row,
    };
    // Its threads: the margin open, which of them it shows, the note it
    // opens on first, and Note, which notes the next paragraph you click.
    // One the side panel holds has them stand as that keeps them.
    final own = useState((
      open: opened.note != null,
      shows: switch (opened.note) {
        final note? => PageNoteShows(note) as PageShows,
        null => const PageList(),
      },
    ));
    final held = this.held;
    final (open: threadsOpen, shows: threadShows) = held == null
        ? own.value
        : (open: held.threads, shows: held.shows);
    void standThreads(PageShows shows, {required bool open}) => held == null
        ? own.value = (open: open, shows: shows)
        : ref
              .read(sidePanelProvider.notifier)
              .showOnIssue(held, shows, threads: open);
    final noting = useState(false);
    // Whether the phone's sheet takes all the room the keyboard leaves, its
    // bar out of sight meanwhile.
    final sheetTakesAll = useValueNotifier(false);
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
    void showThreads(PageShows to) => standThreads(to, open: true);

    // The panel's own goes back from it there ([SidePanelNotifier.up]).
    final inPanel = panel != null;
    final besideChat = inPanel && ref.watch(panelOwnerProvider) is ChatId;
    // Opened again on a note while it stands, under its chat on the phone, it
    // goes to that one; Back to it leaves it as you left it. The side panel
    // says so itself of one it holds.
    final again = useState(opened);
    final opensAs = held == null ? again.value : opened;
    ref.listen(issueOpenedProvider(project.id), (_, now) {
      if (held != null || now == null || now.number != number) return;
      if (now == again.value) return;
      again.value = now;
      if (now.note case final note?) showThreads(PageNoteShows(note));
    });

    useEffect(
      () => inPanel
          ? null
          : EscapeOrder.join(() {
              if (!PhoneRoute.showsIn(context)) return false;
              back();
              return true;
            }),
      [back, inPanel],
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
    // with none, where they will come. Back from what its words opened, it
    // opens where you left it (A770).
    final stood = opened.stood;
    final cameBack = useMemoized(() => stood.opened ? opened : null, [stood]);
    final opens = useRef<({IssueComment? at, bool foot})?>(null);
    if (issue != null) {
      opens.value ??= switch ((issue.seenUpTo, issue.firstNew)) {
        _ when cameBack != null => (at: null, foot: stood.spot.atFoot),
        (null, _) => (at: null, foot: false),
        (_, final first?) => (at: first, foot: false),
        (_, null) => (at: null, foot: true),
      };
      stood.opened = true;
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
              reportError(error, stack, 'while keeping your place');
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
    final rows = stood.rows;
    void openGitHub() => unawaited(
      ref.read(launchLinkProvider)(
        Uri.parse(issue!.url),
        mode: LaunchMode.externalApplication,
      ),
    );

    // Nothing stays focused, nor its words marked, as a page's.
    void closeThreads() => standThreads(const PageList(), open: false);
    void toggleThreads() =>
        threadsOpen ? closeThreads() : standThreads(threadShows, open: true);
    void toggleNoting() {
      noting.value = !noting.value;
      // The phone's sheet leaves the words you're about to tap.
      if (phone && noting.value) closeThreads();
    }

    // Its boxes and its threads are for the chat that works on it, whichever
    // is open: an @ names that chat, then its team, first, `$` lists its
    // agent's skills and `#` its files, the project's while none does.
    final Widget body = Expanded(
      child: MentionsFor(
        chat: page?.chat ?? issue?.chat,
        note: true,
        project: project.id,
        child: IssueThreads(
          project: project.id,
          issue: issue,
          page: page,
          open: threadsOpen,
          escapes: !inPanel,
          onClose: closeThreads,
          shows: threadShows,
          onShows: showThreads,
          opensOn: switch (opensAs) {
            // Back at it, its talk stands where you left it, not at the note.
            IssueOpened(:final note?) && final by when by != cameBack => (
              note: note,
              by: by,
            ),
            _ => null,
          },
          noting: noting.value,
          onNoted: () => noting.value = false,
          onFirstNote: firstNote,
          goTo: (said) async {
            if (issue != null) await IssueTalk.goTo(rows, issue, said);
          },
          talk: (wordsOf, under) => WaitsFor(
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
                      rows: rows,
                      spot: stood.spot,
                      under: under,
                      // On the phone, as wide as its screen, or a tablet's
                      // column in its middle (A655, L724).
                      width: phone
                          ? Sizes.of(context).threadColumn
                          : IssueThreads.column,
                      padding: phone
                          ? const EdgeInsets.fromLTRB(
                              phoneSide,
                              0,
                              phoneSide,
                              12,
                            )
                          : IssueThreads.around,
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
                            // The gap over it is all the room it has under the
                            // desktop's bar (`.io-h`), and the talk's own room
                            // over each part on the phone.
                            padding: EdgeInsets.only(top: phone ? 2 : 0),
                            onGitHub: phone && issue.url.isNotEmpty
                                ? openGitHub
                                : null,
                          ),
                        ),
                        if (pull case final pull?)
                          KeyedSubtree(
                            key: const ValueKey('closed by'),
                            child: IssueClosedBy(
                              pull: pull,
                              margin: EdgeInsets.zero,
                              onOpen: () => ref
                                  .read(chatActionsProvider)
                                  .reviewPull(
                                    project.id,
                                    pull.number,
                                    from: (
                                      PlaceKind.issue,
                                      (project.id, number),
                                    ),
                                  ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
          ),
          takesAll: sheetTakesAll,
          // Not drawn while you edit your reply where it stands (L727). The
          // phone's is in line with the talk over it, on a tablet too.
          foot: editing
              ? const SizedBox(height: 12)
              : phone
              ? InColumn(
                  around: IssueFoot.side,
                  child: IssueFoot(
                    project: project.id,
                    number: number,
                    issue: issue,
                    page: page,
                    asksWho: asksWho.value,
                    first: first.value,
                    onAsked: () => first.value = null,
                    onFirstNote: firstNote,
                    onNoted: (note) => showThreads(PageNoteShows(note)),
                    onChat: ref.read(openChatIdProvider.notifier).open,
                  ),
                )
              : ToastsKeepClear(
                  child: IssueBox(
                    project: project.id,
                    number: number,
                    issue: issue,
                    page: page,
                    onFirstNote: firstNote,
                    onNoted: (note) => showThreads(PageNoteShows(note)),
                  ),
                ),
        ),
      ),
    );
    if (phone) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Out of sight while its sheet takes all the room the keyboard
          // leaves, kept as it was until it comes back, as a page's.
          ValueListenableBuilder(
            valueListenable: sheetTakesAll,
            builder: (context, all, bar) =>
                Fold(keeps: true, child: all ? null : bar),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                IssuePhoneBar(
                  project: project,
                  number: number,
                  issue: issue,
                  titled: titleGone.value,
                  page: page,
                  open: threadsOpen,
                  onList: toggleThreads,
                  noting: noting.value,
                  onNoting: toggleNoting,
                ),
                const ScreenHeadRule(),
              ],
            ),
          ),
          body,
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        IssueBar(
          project: project,
          number: number,
          issue: issue,
          backTo:
              panel?.backTo ??
              switch ((from, opened.words, opened.under)) {
                (final from?, _, _) => (PlaceKind.chat, from.chat),
                (_, final words?, _) => (
                  PlaceKind.issue,
                  (words.project, words.number),
                ),
                (_, _, final under?) => (
                  PlaceKind.issue,
                  (project.id, under.number),
                ),
                _ => (PlaceKind.view, (project, opened.from)),
              },
          titled: titleGone.value,
          onBack: back,
          start: switch (issue) {
            null => null,
            // Its chat is beside it, but in a project's view's panel, where a
            // review opened it (A770).
            IssueGlance(chat: _?) when besideChat => null,
            IssueGlance(:final chat?) => switch (ref.watch(
              drawnOf(chat, (_) => true),
            )) {
              _? => IssueChatButton(chat: chat),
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
            open: threadsOpen,
            onList: toggleThreads,
            noting: noting.value,
            onNoting: toggleNoting,
          ),
          ends: panel?.ends,
        ),
        body,
      ],
    );
  }
}

/// The chat that works on an issue, in its head in Start's place, by its
/// face and name, a click opening it (design page 106's `.sbtn`). It reads
/// them itself, so that no other news of the chat builds the issue (A547).
class IssueChatButton extends HookConsumerWidget {
  const IssueChatButton({super.key, required this.chat});

  final ChatId chat;

  /// How wide it stands at most, its name cut there.
  static const width = 200.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final draws = useDrawn(
      ref,
      drawnOf(
        chat,
        (chat) =>
            (name: chat.name, seed: chat.avatarSeed, palette: chat.palette),
      ),
    );
    if (draws == null) return const SizedBox.shrink();
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: width),
      child: Button(
        label: draws.name,
        face: Avatar(
          seed: draws.seed,
          colors: AvatarPalettes.of(draws.palette),
          size: 16,
        ),
        look: ButtonLook.edged,
        small: true,
        cuts: true,
        onPressed: () => ref.read(openChatIdProvider.notifier).open(chat),
      ),
    );
  }
}

/// An issue's head in its list's place (design page 106's `.chat-h`), as
/// tall as its project's view's: ‹, back to where it was opened from; then
/// Issues and its repository, or, once its head's card scrolled past,
/// [titled], its title and number; then GitHub's door. In the side panel
/// ([ends]) it names the issue all along: its number, and its title beside it
/// once its head's card scrolled past.
class IssueBar extends ConsumerWidget {
  const IssueBar({
    super.key,
    required this.project,
    required this.number,
    required this.issue,
    required this.backTo,
    required this.titled,
    required this.onBack,
    this.start,
    this.tools,
    this.ends,
  });

  final Project project;
  final int number;
  final IssueGlance? issue;

  /// Where ‹ goes back to, as its tip says.
  final Place backTo;
  final bool titled;
  final VoidCallback onBack;

  /// Start, or once a chat works on the issue, its face and name, before
  /// GitHub's door (design page 106's `#issue` head; A429).
  final Widget? start;

  /// Its page's tools, after GitHub's door: the notes' switch, Threads and
  /// Note ([IssuePageTools]).
  final Widget? tools;

  /// What ends it in the side panel, whose head it is then (A752): Expand or
  /// Collapse, and ✕. Null in its list's place.
  final List<Widget>? ends;

  /// How tall it is, as its project's view's head.
  static const height = 49.0;

  /// How much of its name stands before its page's tools fold.
  static const nameLeast = 160.0;

  /// The room between its name and what comes after it.
  static const _gap = 8.0;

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
    final title = issue == null
        ? null
        : TextSpan(
            children: gitHubTitleSpans(
              issue.title,
              palette: palette,
              fontSize: FontSizes.l,
            ),
          );
    double widthOf(String words, TextStyle style) =>
        lineWidthOf(context, words, style: style).ceilToDouble();
    double spanWidth(TextSpan words) =>
        spanWidthOf(context, words, style: strong).ceilToDouble();
    Text line(TextSpan words, TextStyle style) => Text.rich(
      words,
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      style: style,
    );
    // Its name, how wide that stands whole and at its least, and all it says.
    final ({double whole, double least}) name;
    final double heading;
    final Widget says;
    if (ends != null) {
      // Beside its chat it's named by its number, which stays where it stands
      // as its title comes in beside it, in the room the rest leaves.
      final width = widthOf('#$number', strong);
      name = (whole: width, least: width);
      heading = title == null ? width : width + _gap + spanWidth(title);
      says = CutRow(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('#$number', maxLines: 1, softWrap: false, style: strong),
          if (title != null)
            Flexible(
              child: Padding(
                padding: const EdgeInsetsDirectional.only(start: _gap),
                child: AnimatedOpacity(
                  opacity: titled ? 1 : 0,
                  duration: Motion.of(context).short,
                  curve: Motion.curve,
                  child: ExcludeSemantics(
                    excluding: !titled,
                    child: line(title, strong),
                  ),
                ),
              ),
            ),
        ],
      );
    } else {
      final (called, after) = switch ((titled, title)) {
        (true, final title?) => (title, '#$number'),
        _ => (
          const TextSpan(text: issuesLabel),
          project.gitHub ?? project.name,
        ),
      };
      final afterWidth = _gap + widthOf(after, muted);
      // Its number stays beside its title, cut short; its repository goes
      // before Issues does.
      final stays = titled && title != null ? afterWidth : 0.0;
      final width = spanWidth(called);
      name = (
        whole: math.min(width, nameLeast) + stays,
        least: widthOf('…', strong) + stays,
      );
      heading = width + afterWidth;
      says = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(flex: stays > 0 ? 1 : 0, child: line(called, strong)),
          Flexible(
            flex: stays > 0 ? 0 : 1,
            child: Padding(
              padding: const EdgeInsetsDirectional.only(start: _gap),
              child: line(TextSpan(text: after), muted),
            ),
          ),
        ],
      );
    }
    return WindowDrag(
      child: Container(
        height: height,
        decoration: BoxDecoration(
          // The panel's head's own ground.
          color: ends == null ? null : palette.surface,
          border: PixelBorder.of(
            context,
            bottom: BorderSide(color: palette.line),
          ),
        ),
        child: _BarRow(
          ends: ends,
          children: [
            BackButtonGhost(
              label: ref.watch(backToProvider(backTo)),
              onPressed: onBack,
            ),
            const SizedBox(width: 6),
            // Short of room, its name is cut first, down to [nameLeast],
            // then its page's tools fold into ⋯, as a page's do.
            Expanded(
              child: GivingHead(
                name: name,
                heading: heading,
                beside: (whole: 0, least: 0),
                children: [
                  says,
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

/// An issue's bar's row, [children]: before the window's buttons in its list's
/// place, or, with [ends] after them, the side panel's head's, laid out as that
/// is.
class _BarRow extends StatelessWidget {
  const _BarRow({required this.ends, required this.children});

  final List<Widget>? ends;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => switch (ends) {
    null => Padding(
      padding: const EdgeInsetsDirectional.only(start: 12, end: 20),
      child: WindowRow(children: children),
    ),
    final ends => AcrossPane(
      child: PanelRow(
        child: Padding(
          padding: const EdgeInsetsDirectional.only(start: 6, end: 8),
          child: CutRow(
            children: [...children, const SizedBox(width: 4), ...ends],
          ),
        ),
      ),
    ),
  };
}
