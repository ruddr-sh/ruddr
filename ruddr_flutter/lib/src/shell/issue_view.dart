import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:url_launcher/url_launcher.dart' show LaunchMode;

import '../backend/backend.dart';
import '../model/project.dart';
import '../model/pull_request.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/escape_order.dart';
import '../widgets/glyph.dart';
import '../widgets/whole_pixels.dart' show PixelBorder;
import 'decision_view.dart' show BackButtonGhost;
import 'issue_glance.dart';
import 'message_text.dart' show launchLinkProvider;
import 'on_its_way.dart';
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
        ),
        Expanded(
          child: WaitsFor(
            wait: wait,
            builder: (context) =>
                NotificationListener<ScrollMetricsNotification>(
                  onNotification: (laid) =>
                      titleFollows(laid.depth, laid.metrics),
                  child: NotificationListener<ScrollUpdateNotification>(
                    onNotification: (scrolled) =>
                        titleFollows(scrolled.depth, scrolled.metrics),
                    child: IssueTalk(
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
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(side, 8, side, 16),
          child: Align(
            alignment: AlignmentDirectional.topStart,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: conversationWidth),
              child: IssueBox(
                project: project.id,
                number: number,
                issue: issue,
                edits: edits,
              ),
            ),
          ),
        ),
      ],
    );
  }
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
  });

  final Project project;
  final int number;
  final IssueGlance? issue;
  final ProjectPage from;
  final bool titled;
  final VoidCallback onBack;

  /// How tall it is, as its project's view's head.
  static const height = 49.0;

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
    final (name, after) = switch ((titled, issue)) {
      (true, final issue?) => (issue.title, '#$number'),
      _ => (issuesLabel, project.gitHub ?? project.name),
    };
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
            // Its name takes the room up to the door, cut short only there,
            // what follows it after its words.
            Expanded(
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      name,
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                      style: strong,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(after, maxLines: 1, style: muted),
                ],
              ),
            ),
            const SizedBox(width: 8),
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
          ],
        ),
      ),
    );
  }
}
