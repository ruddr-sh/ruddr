import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:url_launcher/url_launcher.dart' show LaunchMode;

import '../backend/backend.dart';
import '../model/project.dart';
import '../model/pull_request.dart';
import '../model/review.dart' show ReviewBox;
import '../model/shortcuts.dart' show MessageChip;
import '../model/thread.dart' show YourImage;
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/escape_order.dart';
import '../widgets/github_face.dart';
import '../widgets/glance.dart';
import '../widgets/follows_foot.dart';
import '../widgets/glide_list.dart';
import '../widgets/glyph.dart';
import '../widgets/in_view.dart';
import '../widgets/popover.dart';
import 'composer.dart';
import 'decision_text.dart';
import 'decisions_state.dart' show agentNameProvider;
import 'issue_view.dart' show issueOpenedProvider;
import 'kept_follow.dart';
import 'message_text.dart' show gitHubTitleSpans, launchLinkProvider;
import 'on_its_way.dart';
import 'on_show.dart' show OnShow;
import 'page_pane.dart'
    show BoxPreview, CardFoot, NewNoteCard, PreviewToggle, boxPreviewsProvider;
import 'rail_state.dart' show ProjectPage;
import 'review_post.dart' show PostReviewSheet, PostSheet, postedAsLabel;
import 'review_code.dart' show kindColourOf;
import 'review_conversation.dart'
    show DraftedBy, OnTalkLine, ReviewConversation, TalkCard, WaitsCard;
import 'time.dart';

// An issue a pull request closes, at a glance (A397; github-prs/p4 A;
// github.md, *Pull requests, Collaborators*; design page 98's `.glance`):
// a click on its badge or its card opens it over the lane, which dims
// behind it, as live.md's Glance opens a link; its post and comments are a
// thread of the app's, and its box writes your reply, which waits as a
// draft until Post sends it through Post's sheet.

/// What project [ProjectId]'s issues last told, for the window's life,
/// which a glance opens on ([KeptFollow]): those of repository [String],
/// as another one the project reads has other issues by the same numbers
/// (S673).
final issuesKeptProvider =
    Provider.family<Map<(ProjectId, int), IssueGlance>, String?>((_, _) => {});

/// Issue [int] of project [ProjectId], as the server tells it, read while
/// its glance shows (github.md, *Reads and refresh*), what it last told
/// standing from its first frame.
final issueReadProvider = NotifierProvider.autoDispose
    .family<IssueFollow, AsyncValue<IssueGlance>, (ProjectId, int)>(
      IssueFollow.new,
    );

/// Follows an issue while its glance reads it, from what it last told
/// ([issuesKeptProvider]), as a project's pull requests are followed.
class IssueFollow extends KeptFollow<(ProjectId, int), IssueGlance> {
  IssueFollow(super.key);

  @override
  Map<(ProjectId, int), IssueGlance> get kept =>
      ref.read(issuesKeptProvider(ref.read(projectGitHubProvider(key.$1))));

  /// Opened again as the project reads another repository, whose issue of
  /// that number it is then (S673).
  @override
  Stream<IssueGlance> follow() {
    ref.watch(projectGitHubProvider(key.$1));
    return ref.watch(backendProvider).watchIssue(key.$1, key.$2);
  }
}

/// The issue a project's PRs or Issues view shows at a glance: its number,
/// the pull request whose badge or card opened it, or the first of those
/// that close it the PRs' list holds, from its row in the Issues view
/// (A400), where that was clicked, whether the Issues view opened it,
/// and whether it's folding away.
@immutable
final class IssueAtGlance {
  const IssueAtGlance({
    required this.issue,
    required this.pull,
    this.at,
    this.fromIssues = false,
    this.leaves = false,
  });

  final int issue;

  /// The pull request that closes it, which stands under its head; null
  /// for none known.
  final PullRequest? pull;

  /// Where it was asked, in the window; null for where it wasn't told.
  final Offset? at;

  /// Whether a row of the Issues view opened it, which alone shows it, and
  /// whose going takes it with it; else the PRs' view's.
  final bool fromIssues;

  /// Whether it folds away, ✕, Esc or a click outside having closed it.
  final bool leaves;

  /// It as it folds away.
  IssueAtGlance get leaving => IssueAtGlance(
    issue: issue,
    pull: pull,
    at: at,
    fromIssues: fromIssues,
    leaves: true,
  );
}

/// The issue project [ProjectId]'s PRs view shows at a glance, while it
/// shows one.
final issueGlanceProvider = NotifierProvider.autoDispose
    .family<IssueGlanceShown, IssueAtGlance?, ProjectId>(IssueGlanceShown.new);

/// Opens an issue at a glance over its project's lane, and closes it.
class IssueGlanceShown extends Notifier<IssueAtGlance?> {
  IssueGlanceShown(this.project);

  final ProjectId project;

  /// The repository the project reads, as it was last built for.
  String? _of;

  /// One the Issues view opened folds away as the project reads another
  /// repository, whose row it was no longer there (A493); one over the PRs
  /// stays.
  @override
  IssueAtGlance? build() {
    final was = _of;
    final now = _of = ref.watch(projectGitHubProvider(project));
    final shown = stateOrNull;
    return was != now && (shown?.fromIssues ?? false) ? shown!.leaving : shown;
  }

  /// Opens [issue], which [pull] closes, grown from [at], over the Issues
  /// view where it's [fromIssues], else over the PRs'.
  void open(
    int issue,
    PullRequest? pull, {
    Offset? at,
    bool fromIssues = false,
  }) => state = IssueAtGlance(
    issue: issue,
    pull: pull,
    at: at,
    fromIssues: fromIssues,
  );

  /// The Issues view went: a glance it opened goes with it, at once.
  void dropFromIssues() {
    if (ref.mounted && (state?.fromIssues ?? false)) state = null;
  }

  /// Folds it away, as ✕, Esc and a click outside do.
  void close() {
    final shown = state;
    if (shown == null || shown.leaves) return;
    state = shown.leaving;
  }

  /// It has folded away whole.
  void left() {
    if (state?.leaves ?? false) state = null;
  }

  /// It goes at once, with nothing moving, ⤢ having given its issue the
  /// lane's place: the lane, kept out of sight meanwhile, comes back
  /// without it.
  void gone() => state = null;
}

/// The project whose lane [child] is, which an issue's badge opens its
/// glance in ([IssueGlanceOver]).
class IssueGlanceScope extends InheritedWidget {
  const IssueGlanceScope({
    super.key,
    required this.project,
    required super.child,
  });

  final ProjectId project;

  /// The project of the lane [context] is in; none outside one.
  static ProjectId? of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<IssueGlanceScope>()?.project;

  @override
  bool updateShouldNotify(IssueGlanceScope oldWidget) =>
      project != oldWidget.project;
}

/// The issue at a glance over project [project]'s lane, while one is open
/// there ([issueGlanceProvider]; page 98's `.glance` and `.gl-side`): the
/// lane under it dimmed, and the issue in a box over it, its side beside
/// it, grown from where it was asked and folding back there as ✕, Esc or a
/// click outside close it, at Motion.medium, as live.md's Glance does
/// ([GlanceFrame]). Post's sheet, which its box opens, stands in it: a
/// click on the sheet closes the sheet alone.
class IssueGlanceOver extends ConsumerStatefulWidget {
  const IssueGlanceOver({
    super.key,
    required this.project,
    this.fromIssues = false,
  });

  final ProjectId project;

  /// Whether it stands over the Issues view, which shows the glances its
  /// rows open alone; else over the PRs' lanes, which show theirs.
  final bool fromIssues;

  /// What it is, to a screen reader.
  static const label = 'The issue at a glance';

  /// Its side's buttons' words, and tips.
  static const closeLabel = 'Close';
  static const placeLabel = 'Open the issue';
  static const gitHubLabel = 'Open on GitHub';

  /// How wide its box is at the most, and how far it stands in from the
  /// lane's start and top, its foot and its end (page 98's `.glance`).
  static const width = 604.0;
  static const inset = EdgeInsetsDirectional.fromSTEB(28, 12, 12, 12);

  /// The room between its box and its side.
  static const sideGap = 8.0;

  @override
  ConsumerState<IssueGlanceOver> createState() => _IssueGlanceOverState();
}

class _IssueGlanceOverState extends ConsumerState<IssueGlanceOver>
    with SingleTickerProviderStateMixin {
  /// How far it has grown from where it was asked.
  late final _grows = AnimationController(vsync: this);
  late final _grown = Motion.curved(_grows);

  /// The issue it shows, kept as it leaves.
  IssueAtGlance? _shown;

  /// Where it was asked, in its stage; null for where it wasn't told.
  Offset? _from;

  /// Its place in [EscapeOrder] while it's open; null for none.
  VoidCallback? _leaveEscapes;

  /// What taps on it count in, Post's sheet's among them.
  final _taps = Object();

  final _stage = GlobalKey();
  var _started = false;

  IssueGlanceShown get _glance =>
      ref.read(issueGlanceProvider(widget.project).notifier);

  @override
  void initState() {
    super.initState();
    ref
      ..listenManual(
        issueGlanceProvider(widget.project),
        (_, next) => _follow(next),
      )
      // Given the lane's place by ⤢, it leaves Escape to the issue, and
      // goes as ‹ brings the lane back.
      ..listenManual(issueOpenedProvider(widget.project), (was, next) {
        if (next != null) {
          _leaveEscapes?.call();
          _leaveEscapes = null;
        } else if (was != null) {
          _glance.gone();
        }
      });
  }

  /// ⤢: the issue at a glance, [shown], takes its list's place, opened,
  /// the Issues view's or the PRs' lanes', as it stands over either: from
  /// the Issues view with no PR, as a click on its row opens it.
  void _inPlace(IssueAtGlance shown) => ref
      .read(issueOpenedProvider(widget.project).notifier)
      .open(
        shown.issue,
        from: shown.fromIssues ? ProjectPage.issues : ProjectPage.pullRequests,
        pull: shown.fromIssues ? null : shown.pull,
      );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _grows.duration = Motion.of(context).medium;
    if (!_started) {
      _started = true;
      _follow(ref.read(issueGlanceProvider(widget.project)), building: true);
    }
  }

  /// Follows the issue open, [next]: it grows in as one opens, folds away
  /// as it leaves, and goes once it has.
  void _follow(IssueAtGlance? asked, {bool building = false}) {
    // Another view's glance isn't this one's to show.
    final next = asked?.fromIssues == widget.fromIssues ? asked : null;
    final was = _shown;
    void put(void Function() change) =>
        building || !mounted ? change() : setState(change);
    if (next == null) {
      if (was == null) return;
      _leaveEscapes?.call();
      _leaveEscapes = null;
      put(() => _shown = null);
      return;
    }
    if (was == null || was.leaves && !next.leaves || was.issue != next.issue) {
      _from = _placeOf(next.at);
      _grows.value = 0;
      unawaited(_grows.forward());
      _leaveEscapes?.call();
      _leaveEscapes = EscapeOrder.join(_escape);
    }
    put(() => _shown = next);
    if (!next.leaves || (was?.leaves ?? false)) return;
    _leaveEscapes?.call();
    _leaveEscapes = null;
    unawaited(
      _grows.reverse().then((_) {
        if (mounted && identical(_shown, next)) _glance.left();
      }),
    );
  }

  /// Where [at] stands in its stage, for it to grow from there; null for
  /// where it wasn't told.
  Offset? _placeOf(Offset? at) {
    final stage = _stage.currentContext?.findRenderObject();
    if (at != null && stage is RenderBox && stage.hasSize) {
      return stage.globalToLocal(at);
    }
    return null;
  }

  bool _escape() {
    if (_shown?.leaves ?? true) return false;
    _glance.close();
    return true;
  }

  @override
  void dispose() {
    _leaveEscapes?.call();
    _grown.dispose();
    _grows.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shown = _shown;
    if (shown == null) return SizedBox.expand(key: _stage);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    // Built once for each issue shown, so that its motion lays them out
    // anew at each frame and builds neither.
    final view = GlanceBox(
      child: IssueGlanceView(
        project: widget.project,
        number: shown.issue,
        pull: shown.pull,
      ),
    );
    final sideView = _GlanceSide(
      project: widget.project,
      number: shown.issue,
      onClose: _glance.close,
      onInPlace: shown.leaves ? null : () => _inPlace(shown),
    );
    return AnimatedBuilder(
      key: _stage,
      animation: _grown,
      builder: (context, _) => LayoutBuilder(
        builder: (context, room) {
          final inset = IssueGlanceOver.inset.resolve(
            Directionality.of(context),
          );
          final space = inset.deflateRect(Offset.zero & room.biggest);
          final side = _GlanceSide.measure;
          final width = (space.width - IssueGlanceOver.sideGap - side.width)
              .clamp(0.0, IssueGlanceOver.width);
          final box = Rect.fromLTWH(
            rtl ? space.right - width : space.left,
            space.top,
            width,
            space.height,
          );
          final beside = Rect.fromLTWH(
            rtl
                ? box.left - IssueGlanceOver.sideGap - side.width
                : box.right + IssueGlanceOver.sideGap,
            box.top,
            side.width,
            side.height,
          );
          final whole = box.expandToInclude(beside);
          return GlanceFrame(
            rect: whole,
            grown: _grown.value,
            from: _from,
            closing: shown.leaves,
            leaving: shown.leaves,
            onClose: _glance.close,
            label: IssueGlanceOver.label,
            tapGroup: _taps,
            child: PopoversWithin(
              group: _taps,
              child: Stack(
                children: [
                  Positioned.fromRect(
                    rect: box.shift(-whole.topLeft),
                    child: view,
                  ),
                  Positioned.fromRect(
                    rect: beside.shift(-whole.topLeft),
                    child: sideView,
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// A glance's side (page 98's `.gl-side`; page 106's `.gl-s`): ✕, as Esc
/// and a click outside do, then ⤢, [onInPlace], which gives the issue the
/// lane's place, opened (A432), then GitHub's door, which opens the issue
/// on GitHub once its read came.
class _GlanceSide extends ConsumerWidget {
  const _GlanceSide({
    required this.project,
    required this.number,
    required this.onClose,
    required this.onInPlace,
  });

  final ProjectId project;
  final int number;
  final VoidCallback onClose;
  final VoidCallback? onInPlace;

  /// Its room, as page 106's `.gl-s` draws it: buttons of 30 on 4 of
  /// padding, 4 apart.
  static const measure = Size(38, 106);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final url = ref.watch(
      issueReadProvider((project, number)).select((read) => read.value?.url),
    );
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(Radii.card),
        boxShadow: [
          ...palette.shadow2,
          BoxShadow(color: palette.line, spreadRadius: 1),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 4,
        children: [
          IconButtonGhost(
            glyph: Glyphs.x,
            label: IssueGlanceOver.closeLabel,
            onPressed: onClose,
          ),
          IconButtonGhost(
            glyph: Glyphs.expand,
            label: IssueGlanceOver.placeLabel,
            onPressed: onInPlace,
          ),
          IconButtonGhost(
            glyph: Glyphs.external,
            label: IssueGlanceOver.gitHubLabel,
            onPressed: url == null || url.isEmpty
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
    );
  }
}

/// Issue [number] of project [project] at a glance (page 98's `.glance`;
/// page 106's `glance`): its head, its glyph, title, number, whether it's
/// open, who opened it when, its comments and its labels; then the pull
/// request that closes it, [pull]; its post and comments as a PR's
/// Conversation draws its items, and your reply waiting for Post under
/// them, on the card your review waits on ([IssueTalk]); and the review's
/// box, On “the issue”, whose Comment keeps your words as that reply,
/// beside Post reply, which opens Post's sheet ([IssueBox]). Until its
/// read first comes, the wait's face stands in its thread's place
/// ([WaitsFor]).
class IssueGlanceView extends HookConsumerWidget {
  const IssueGlanceView({
    super.key,
    required this.project,
    required this.number,
    required this.pull,
  });

  final ProjectId project;
  final int number;
  final PullRequest? pull;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final read = ref.watch(issueReadProvider((project, number)));
    final issue = read.value;
    // Each card's date, and its head's, takes its year on New Year's Day,
    // as a PR's Conversation's do.
    final now = useTime(
      ref.watch(clockProvider),
      (now) => DateTime(now.year + 1),
    );
    final edits = useIssueReplyEdits(ref, project, number);
    final wait = issue != null
        ? null
        : waitOf(
            read,
            reading: 'Reading #$number',
            failed: "Couldn't read #$number",
            again: () => ref.invalidate(issueReadProvider((project, number))),
          );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        IssueHeadline(number: number, issue: issue, now: now),
        if (pull case final pull?) IssueClosedBy(pull: pull),
        Container(height: 1, color: palette.line),
        Expanded(
          child: WaitsFor(
            wait: wait,
            builder: (context) => IssueTalk(
              project: project,
              issue: issue!,
              now: now,
              onEdit: edits.edit,
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 6),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
          child: IssueBox(
            project: project,
            number: number,
            issue: issue,
            edits: edits,
          ),
        ),
      ],
    );
  }
}

/// The key the box of project [project]'s issue [number] keeps its words
/// by, among the message boxes' words: with the [repository] it reads, as
/// another one's issue of that number has its own (S673).
Object issueReplyBoxOf(ProjectId project, String? repository, int number) =>
    ('issue reply', project, repository, number);

/// [count] comments, as an issue's card and its glance say them.
String commentsLabel(int count) => switch (count) {
  0 => 'no comments',
  1 => '1 comment',
  _ => '$count comments',
};

/// An issue's head (page 98's `.gl-h`; page 106's `.io-h`), at a glance and
/// opened: the issue's glyph, green while it's
/// open, its title, then its number, whether it's open, who opened it and
/// when, its comments and its labels; its number alone until its read
/// comes.
class IssueHeadline extends StatelessWidget {
  const IssueHeadline({
    super.key,
    required this.number,
    required this.issue,
    required this.now,
    this.padding = const EdgeInsets.fromLTRB(18, 16, 18, 10),
  });

  final int number;
  final IssueGlance? issue;
  final DateTime now;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final issue = this.issue;
    return Padding(
      padding: padding,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 10,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Glyph(
              Glyphs.issue,
              size: 16,
              color: issue?.open ?? true ? palette.positive : palette.ink3,
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: [
                if (issue != null)
                  Text.rich(
                    TextSpan(
                      children: gitHubTitleSpans(
                        issue.title,
                        palette: palette,
                        fontSize: FontSizes.l,
                      ),
                    ),
                    style: TextStyle(
                      fontSize: FontSizes.l,
                      fontWeight: FontWeight.w600,
                      color: palette.ink,
                    ),
                  ),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: '#$number',
                            style: TextStyle(
                              fontFamily: Fonts.mono,
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: palette.ink2,
                            ),
                          ),
                          if (issue != null)
                            TextSpan(
                              text: [
                                '',
                                issue.open ? 'open' : 'closed',
                                '${issue.post.login} opened it on '
                                    '${dayLabel(issue.post.at, now)}',
                                commentsLabel(issue.comments.length),
                              ].join(' · '),
                            ),
                        ],
                      ),
                      style: TextStyle(
                        fontSize: FontSizes.s,
                        color: palette.ink3,
                      ),
                    ),
                    for (final label in issue?.labels ?? const <String>[])
                      IssueLabel(label),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The pull request that closes the issue, under its head (page 98's
/// `.gl-by`; page 106's `.io-by`): its glyph, Closed by, its number, then its title and its
/// author, which give way first.
class IssueClosedBy extends StatelessWidget {
  const IssueClosedBy({
    super.key,
    required this.pull,
    this.margin = const EdgeInsets.fromLTRB(18, 0, 18, 12),
  });

  final PullRequest pull;
  final EdgeInsets margin;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Container(
      margin: margin,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: ControlDecoration(color: palette.surface),
      child: Row(
        spacing: 6,
        children: [
          Glyph(Glyphs.pullRequest, size: 13, color: palette.positive),
          Text.rich(
            TextSpan(
              children: [
                const TextSpan(text: 'Closed by '),
                TextSpan(
                  text: '#${pull.number}',
                  style: TextStyle(
                    fontFamily: Fonts.mono,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: palette.ink,
                  ),
                ),
              ],
            ),
            maxLines: 1,
            style: TextStyle(fontSize: FontSizes.s, color: palette.ink2),
          ),
          Flexible(
            child: Text.rich(
              TextSpan(
                children: [
                  ...gitHubTitleSpans(
                    pull.title,
                    palette: palette,
                    fontSize: FontSizes.s,
                  ),
                  TextSpan(text: ' · ${pull.author}'),
                ],
              ),
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: FontSizes.s, color: palette.ink3),
            ),
          ),
        ],
      ),
    );
  }
}

/// An issue's post and comments, oldest first, as a PR's Conversation draws
/// its items (design page 106's `.cv`; A432): each a card beside its
/// author's face, who wrote it, opened it or commented, and when, their
/// standing in the repository tagged, over its words, all on one line
/// ([TalkCard], [OnTalkLine]); then your reply waiting for Post, where
/// GitHub will show it ([IssueReplyCard]). What stands at its [top]
/// scrolls with them, as the issue opened's head does. At its foot, what
/// comes in at its end, your reply as you keep it and a comment as it
/// lands, keeps the view on the foot as it opens in, as every thread's
/// does ([FollowsFoot]); scrolled up, the view stays where you are. It
/// opens at its top, at [opensAt], one of what the issue says, or at its
/// foot, [opensAtFoot].
class IssueTalk extends StatelessWidget {
  const IssueTalk({
    super.key,
    required this.project,
    required this.issue,
    required this.now,
    required this.onEdit,
    this.top = const [],
    this.padding,
    this.width,
    this.shown,
    this.opensAt,
    this.opensAtFoot = false,
  });

  final ProjectId project;
  final IssueGlance issue;
  final DateTime now;
  final VoidCallback onEdit;
  final List<Widget> top;
  final EdgeInsetsGeometry? padding;

  /// How wide each of its items stands at the most, at its start; as wide
  /// as its room for null.
  final double? width;

  /// Told each of what the issue says once half of it, or as much as the
  /// view holds, has shown ([InView]) with you in front ([_SeenInView]);
  /// none for null.
  final ValueChanged<IssueComment>? shown;

  /// The post or comment whose card's top stands at the view's top as it
  /// first lays out; none for its top, or its foot.
  final IssueComment? opensAt;

  /// Whether it opens at its foot, its last words in sight.
  final bool opensAtFoot;

  /// What a card says its author did.
  static const openedLabel = 'opened it';
  static const commentedLabel = 'commented';

  @override
  Widget build(BuildContext context) {
    final reply = issue.reply;
    final said = issue.said;
    final shown = this.shown;
    final width = this.width;
    // Each at most as wide as [width], at its start.
    Widget part(Widget child) => width == null
        ? child
        : Align(
            alignment: AlignmentDirectional.topStart,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: width),
              child: child,
            ),
          );
    Widget seen(IssueComment comment, Widget child) => shown == null
        ? child
        : _SeenInView(onSeen: () => shown(comment), child: child);
    Widget card(int at, IssueComment comment) => KeyedSubtree(
      // Its post and its comments are each GitHub's own, numbered apart.
      key: ValueKey(issueSaidKeyOf(issue, comment)),
      child: seen(
        comment,
        part(
          OnTalkLine(
            line: OnTalkLine.lineAt(at, said.length),
            child: TalkCard(
              face: GitHubFace(login: comment.login, url: comment.avatarUrl),
              who: comment.login,
              did: [
                at == 0 ? openedLabel : commentedLabel,
                dayLabel(comment.at, now),
              ].join(' · '),
              tag: switch (comment.tag) {
                final tag? => tag[0].toUpperCase() + tag.substring(1),
                null => null,
              },
              body: DecisionText(comment.body.trim()),
              blank: comment.body.trim().isEmpty,
            ),
          ),
        ),
      ),
    );
    final entries = [
      for (final each in top)
        KeyedSubtree(key: each.key ?? ValueKey(each), child: part(each)),
      for (final (at, comment) in said.indexed) card(at, comment),
      if (reply != null)
        KeyedSubtree(
          key: const ValueKey('reply'),
          child: part(
            IssueReplyCard(
              project: project,
              issue: issue,
              reply: reply,
              onEdit: onEdit,
            ),
          ),
        ),
    ];
    // Laid out as they scroll into view, as every long list is: an issue
    // can hold many comments.
    return FollowsFoot.slivers(
      entries: entries.length,
      calls: {
        for (final comment in issue.comments) issueSaidKeyOf(issue, comment),
      },
      padding: padding,
      opensAtFoot: opensAtFoot,
      slivers: [
        GlideList(
          gap: ReviewConversation.gap,
          opensAt: switch (opensAt) {
            final comment? => ValueKey(issueSaidKeyOf(issue, comment)),
            null => null,
          },
          children: entries,
        ),
      ],
    );
  }
}

/// [child], telling [onSeen] once half of it, or as much as the view holds,
/// has shown while it's seen, on show with you in front ([OnShow.seenOf];
/// A450): what comes while you're away is told as you come back to it, by
/// where it stands then (L562). Once told, it looks no more (L572). Only
/// this builds again as either turns, never [child].
class _SeenInView extends StatefulWidget {
  const _SeenInView({required this.onSeen, required this.child});

  final VoidCallback onSeen;
  final Widget child;

  @override
  State<_SeenInView> createState() => _SeenInViewState();
}

class _SeenInViewState extends State<_SeenInView> {
  /// Whether it told [_SeenInView.onSeen].
  var _seen = false;

  @override
  Widget build(BuildContext context) => InView(
    reads: !_seen && OnShow.seenOf(context),
    onRead: (share) {
      if (!share.half) return;
      setState(() => _seen = true);
      widget.onSeen();
    },
    child: widget.child,
  );
}

/// What [comment], [issue]'s post or one of its comments, is known by among
/// its Conversation's items, by which of the two it is: GitHub numbers the
/// two apart, so a comment may carry its post's number.
Object issueSaidKeyOf(IssueGlance issue, IssueComment comment) =>
    identical(comment, issue.post)
    ? ('post', comment.id)
    : ('comment', comment.id);

/// Your reply to [issue] waiting for Post, where GitHub will show it, on the
/// card your review waits on (design page 106's `.ry`; github.md, *An
/// issue, opened*): Draft, Your reply, and drafted by its agent, with its
/// face, while its agent's words stand ([DraftedBy]; n33); its pencil,
/// [onEdit], which puts its words in the box to change them, and Delete,
/// which puts it away; its words; and Post reply, which opens Post's sheet.
class IssueReplyCard extends ConsumerWidget {
  const IssueReplyCard({
    super.key,
    required this.project,
    required this.issue,
    required this.reply,
    required this.onEdit,
  });

  final ProjectId project;
  final IssueGlance issue;
  final IssueReply reply;
  final VoidCallback onEdit;

  /// Its title, and what its trash says.
  static const title = 'Your reply';
  static const deleteLabel = 'Delete';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final by = reply.byChat;
    return WaitsCard(
      title: title,
      drafted: true,
      whose: switch (by) {
        final by? => DraftedBy(
          chat: by,
          agent: ref.watch(agentNameProvider(by)),
        ),
        null => null,
      },
      onEdit: onEdit,
      onDelete: () => unawaited(
        _reported(
          ref.read(backendProvider).discardIssueReply(project, issue.number),
          'while deleting your reply',
        ),
      ),
      deleteLabel: deleteLabel,
      body: DecisionText(reply.words),
      foot: [PostReplyButton(project: project, number: issue.number)],
    );
  }
}

/// A label of an issue's, or its author's standing, as a pill with no
/// ground of its own (page 98's `.lab` and `.mem`): its words, as wide as
/// they are.
class IssueLabel extends StatelessWidget {
  const IssueLabel(this.words, {super.key});

  final String words;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Container(
      height: 16,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: ControlDecoration(border: Border.all(color: palette.line2)),
      // As wide as its words.
      child: Center(
        widthFactor: 1,
        child: Text(
          words,
          maxLines: 1,
          style: TextStyle(fontSize: 10.5, height: 1, color: palette.ink3),
        ),
      ),
    );
  }
}

/// Post reply (design page 106's `.ry-b` and `.rx-b`): in ink, as Post
/// review is. It opens Post's sheet for your reply over the window
/// ([PostReplySheet]): on the card the reply waits on, for that reply; in
/// the box, once [keep] has kept the box's words as your reply, through
/// the box's one send, and only while they're [written].
class PostReplyButton extends StatelessWidget {
  const PostReplyButton({
    super.key,
    required this.project,
    required this.number,
    this.keep,
    this.written = true,
  });

  final ProjectId project;
  final int number;

  /// Keeps what the box holds as your reply, as its send does
  /// ([BoxTools.send]), and then calls what it's given, once the reply is
  /// kept; none for the reply that waits.
  final void Function(VoidCallback kept)? keep;
  final bool written;

  /// Its words, and its sheet's button's.
  static const label = 'Post reply';

  @override
  Widget build(BuildContext context) => Popover(
    sheetWidth: PostReplySheet.width,
    anchor: (context, toggle) => Button(
      label: label,
      look: ButtonLook.ink,
      small: true,
      onPressed: !written
          ? null
          : switch (keep) {
              null => toggle,
              final keep => () => keep(() {
                if (context.mounted) toggle();
              }),
            },
    ),
    panel: (context, close) =>
        PostReplySheet(project: project, number: number, close: close),
  );
}

/// Where your edit of an issue's reply stands (design page 106's `.ry-e`;
/// S591's wire): [edit], the reply card's pencil, puts the reply's words in
/// the issue's box, on Comment, keeping the reply as it stood then
/// ([issueReplyEditedProvider]), and asks the box to take the keys,
/// [typeIn].
typedef IssueReplyEdits = ({VoidCallback edit, Object? typeIn});

/// The edits of project [project]'s issue [number]'s reply, for its view
/// and its box.
IssueReplyEdits useIssueReplyEdits(
  WidgetRef ref,
  ProjectId project,
  int number,
) {
  final typeIn = useState<({Object box, Object ask})?>(null);
  final repository = ref.watch(projectGitHubProvider(project));
  final box = issueReplyBoxOf(project, repository, number);
  return (
    edit: () {
      final reply = ref.read(issueReadProvider((project, number))).value?.reply;
      ref.read(composerDraftsProvider.notifier).write(box, reply?.words ?? '');
      ref.read(issueReplyEditedProvider.notifier).began(box, reply);
      typeIn.value = (box: box, ask: Object());
    },
    // An ask for one repository's box is none for another's.
    typeIn: typeIn.value?.box == box ? typeIn.value : null,
  );
}

/// The reply each issue's box holds your edit of, as it stood as your edit
/// began, by the box ([issueReplyBoxOf]), as its words are kept
/// ([composerDraftsProvider]): so that the box says its agent changed it
/// since, in the glance and in the issue opened alike, until its words are
/// kept or cancelled.
final issueReplyEditedProvider =
    NotifierProvider<IssueReplyEdited, Map<Object, IssueReply>>(
      IssueReplyEdited.new,
    );

class IssueReplyEdited extends Notifier<Map<Object, IssueReply>> {
  @override
  Map<Object, IssueReply> build() => const {};

  /// Your edit of [reply] began in [box]; none for no reply.
  void began(Object box, IssueReply? reply) => state = reply == null
      ? ({...state}..remove(box))
      : {...state, box: reply};

  /// [box]'s edit ended, its words kept or cancelled.
  void ended(Object box) {
    if (state.containsKey(box)) state = {...state}..remove(box);
  }
}

/// An issue's box at its foot, the review's (design page 106's `.rx`; n16,
/// n26; github.md, *An issue, opened*): a new note's card ([NewNoteCard]),
/// its head On “the issue”, with the eye, which shows your words as
/// GitHub will ([PreviewToggle]); then the one message box, on Comment, in
/// GitHub's colour, writing your reply on GitHub, its foot at rest. It
/// holds Cancel, which empties it, and Post reply, which keeps your words
/// as your reply through the box's one send and opens Post's sheet; Enter
/// keeps them alone, the reply waiting on its card. While it holds your
/// edit of a reply its agent changed since, it says so, and your words
/// stay ([issueReplyEditedProvider]).
class IssueBox extends HookConsumerWidget {
  const IssueBox({
    super.key,
    required this.project,
    required this.number,
    required this.issue,
    required this.edits,
  });

  final ProjectId project;
  final int number;
  final IssueGlance? issue;
  final IssueReplyEdits edits;

  /// What it notes on, as its head says it, and what it says while empty.
  static const onLabel = 'the issue';
  static const hint = 'Write a comment for GitHub';

  /// What it says while it holds your edit of a reply its agent changed
  /// since.
  static String changedLabel(String agent) =>
      '$agent changed the draft. Yours stays here until you post it.';

  /// What its Cancel says.
  static const cancelLabel = 'Cancel';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final repository = ref.watch(projectGitHubProvider(project));
    final box = issueReplyBoxOf(project, repository, number);
    final focus = useFocusNode();
    final refusal = useState<({Object box, String reason})?>(null);
    final words = ref.watch(
      composerDraftsProvider.select((all) => all[box] ?? ''),
    );
    final previewing = ref.watch(
      boxPreviewsProvider.select((all) => all.contains(box)),
    );
    final backend = ref.read(backendProvider);
    // Your words kept as your reply, the edit of it they held ended: the
    // window's, read before the save, so that it ends as the save does
    // with the box gone too, as once you went back while it was on its
    // way.
    Future<void> reply(
      String text,
      List<YourImage> images,
      List<MessageChip> chips,
    ) async {
      final edited = ref.read(issueReplyEditedProvider.notifier);
      final previews = ref.read(boxPreviewsProvider.notifier);
      await backend.replyToIssue(project, number, text);
      edited.ended(box);
      previews.done(box);
      if (context.mounted) refusal.value = null;
    }

    // The reply its agent changed since your edit began, while the box
    // still holds your words.
    final from = ref.watch(issueReplyEditedProvider.select((all) => all[box]));
    final now = issue?.reply;
    final changedBy = switch ((from, now)) {
      (final from?, final now?)
          when words.trim().isNotEmpty &&
              now.byChat != null &&
              (now.words != from.words || now.at != from.at) =>
        now.byChat,
      _ => null,
    };
    return NewNoteCard(
      // Another repository's issue has a box of its own: the field holds
      // its words from when it's built.
      key: ValueKey(box),
      page: null,
      draft: box,
      chat: issue?.chat,
      going: null,
      agent: null,
      element: onLabel,
      name: null,
      focus: focus,
      refusal: refusal.value?.box == box ? refusal.value?.reason : null,
      ready: () => true,
      onSend: reply,
      onNotSent: (reason) {
        if (context.mounted) refusal.value = (box: box, reason: reason);
      },
      onClose: focus.unfocus,
      hint: hint,
      edge: kindColourOf(ReviewBox.comment, palette),
      actions: [PreviewToggle(box: box)],
      preview: previewing ? BoxPreview(box: box) : null,
      says: switch (changedBy) {
        final chat? => changedLabel(ref.watch(agentNameProvider(chat))),
        null => null,
      },
      // GitHub takes a comment's words alone (S516).
      takesImages: false,
      typeIn: edits.typeIn,
      foot: (tools) => CardFoot(
        tools: tools,
        // GitHub takes a comment's words alone (S516).
        pictures: false,
        buttons: [
          Button(
            label: cancelLabel,
            look: ButtonLook.ghost,
            small: true,
            onPressed: () {
              ref.read(composerDraftsProvider.notifier).write(box, '');
              ref.read(boxPreviewsProvider.notifier).done(box);
              ref.read(issueReplyEditedProvider.notifier).ended(box);
              focus.unfocus();
            },
          ),
          PostReplyButton(
            project: project,
            number: number,
            keep: (kept) => tools.send((text, images, chips) async {
              await reply(text, images, chips);
              kept();
            }),
            written: tools.written,
          ),
        ],
      ),
    );
  }
}

/// Post's sheet for your reply to project [project]'s issue [number]
/// (github.md, *Post shows what leaves*: "Its sheet lists what it sends, in
/// order, who it's sent as and who GitHub notifies"), as Post review's
/// opens ([PostSheet]): read again as it opens, who it's sent as, to which
/// repository, and whom GitHub notifies; then the reply's words, as its
/// thread draws them; Cancel and Post reply, which sends it once
/// ([Backend.postIssueReply]) and closes it once GitHub has it. One
/// refused, or lost on its way, stays open, saying why in GitHub's words,
/// and reads the sheet again.
class PostReplySheet extends ConsumerWidget {
  const PostReplySheet({
    super.key,
    required this.project,
    required this.number,
    required this.close,
  });

  final ProjectId project;
  final int number;
  final VoidCallback close;

  /// How wide it is over the window, as Post review's.
  static const width = PostReviewSheet.width;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final backend = ref.read(backendProvider);
    return PostSheet<IssuePostSheet>(
      width: width,
      glyph: Glyphs.issue,
      titleOf: (_) => 'Post your reply to #$number',
      postLabel: PostReplyButton.label,
      read: () => backend.issuePostSheet(project, number),
      // It sends the one reply its sheet read.
      sends: (_) => true,
      countOf: (_) => 1,
      post: (sheet) =>
          backend.postIssueReply(project, number, words: sheet.words),
      close: close,
      body: (sheet) => [
        Text(
          postedAsLabel(sheet.login, sheet.repository, sheet.notifies),
          style: TextStyle(fontSize: FontSizes.s, color: palette.ink3),
        ),
        Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: palette.line)),
          ),
          child: DefaultTextStyle.merge(
            style: TextStyle(
              fontSize: FontSizes.s,
              height: 1.45,
              color: palette.ink,
            ),
            child: DecisionText(sheet.words),
          ),
        ),
      ],
    );
  }
}

/// [done], reported once it fails, [what] naming what failed.
Future<void> _reported(Future<void> done, String what) => done.catchError(
  (Object error, StackTrace stack) => _report(error, stack, what),
);

/// Reports [error], [what] naming what failed.
void _report(Object error, StackTrace stack, String what) =>
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stack,
        library: 'ruddr',
        context: ErrorDescription(what),
      ),
    );
