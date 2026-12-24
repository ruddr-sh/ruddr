import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:url_launcher/url_launcher.dart' show LaunchMode;

import '../backend/backend.dart';
import '../model/project.dart';
import '../model/pull_request.dart';
import '../model/thread.dart' show AgentMessage, Bubble;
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
import '../widgets/popover.dart';
import 'composer.dart';
import 'decision_text.dart';
import 'kept_follow.dart';
import 'message_text.dart' show launchLinkProvider;
import 'on_its_way.dart';
import 'page_pane.dart' show PendingReplyNote;
import 'review_post.dart' show PostReviewSheet, PostSheet, postedAsLabel;
import 'thread_view.dart' show ThreadNote;
import 'time.dart';

// An issue a pull request closes, at a glance (A397; github-prs/p4 A;
// github.md, *Pull requests, Collaborators*; design page 98's `.glance`):
// a click on its badge or its card opens it over the lane, which dims
// behind it, as live.md's Glance opens a link; its post and comments are a
// thread of the app's, and its box writes your reply, which waits as a
// draft until Post sends it through Post's sheet.

/// What project [ProjectId]'s issues last told, for the window's life,
/// which a glance opens on ([KeptFollow]).
final issuesKeptProvider = Provider<Map<(ProjectId, int), IssueGlance>>(
  (_) => {},
);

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
  Map<(ProjectId, int), IssueGlance> get kept => ref.read(issuesKeptProvider);

  @override
  Stream<IssueGlance> follow() =>
      ref.watch(backendProvider).watchIssue(key.$1, key.$2);
}

/// The issue a project's PRs view shows at a glance: its number, the pull
/// request whose badge or card opened it, where that was clicked, and
/// whether it's folding away.
@immutable
final class IssueAtGlance {
  const IssueAtGlance({
    required this.issue,
    required this.pull,
    this.at,
    this.leaves = false,
  });

  final int issue;
  final PullRequest pull;

  /// Where it was asked, in the window; null for where it wasn't told.
  final Offset? at;

  /// Whether it folds away, ✕, Esc or a click outside having closed it.
  final bool leaves;
}

/// The issue project [ProjectId]'s PRs view shows at a glance, while it
/// shows one.
final issueGlanceProvider = NotifierProvider.autoDispose
    .family<IssueGlanceShown, IssueAtGlance?, ProjectId>(IssueGlanceShown.new);

/// Opens an issue at a glance over its project's lane, and closes it.
class IssueGlanceShown extends Notifier<IssueAtGlance?> {
  IssueGlanceShown(this.project);

  final ProjectId project;

  @override
  IssueAtGlance? build() => null;

  /// Opens [issue], which [pull] closes, grown from [at].
  void open(int issue, PullRequest pull, {Offset? at}) =>
      state = IssueAtGlance(issue: issue, pull: pull, at: at);

  /// Folds it away, as ✕, Esc and a click outside do.
  void close() {
    final shown = state;
    if (shown == null || shown.leaves) return;
    state = IssueAtGlance(
      issue: shown.issue,
      pull: shown.pull,
      at: shown.at,
      leaves: true,
    );
  }

  /// It has folded away whole.
  void left() {
    if (state?.leaves ?? false) state = null;
  }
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
  const IssueGlanceOver({super.key, required this.project});

  final ProjectId project;

  /// What it is, to a screen reader.
  static const label = 'The issue at a glance';

  /// Its side's buttons' words, and tips.
  static const closeLabel = 'Close';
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
    ref.listenManual(
      issueGlanceProvider(widget.project),
      (_, next) => _follow(next),
    );
  }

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
  void _follow(IssueAtGlance? next, {bool building = false}) {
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

/// A glance's side (page 98's `.gl-side`): ✕, as Esc and a click outside
/// do, then GitHub's door, which opens the issue on GitHub once its read
/// came. ⤢, to the project's Issues view, comes with that view.
class _GlanceSide extends ConsumerWidget {
  const _GlanceSide({
    required this.project,
    required this.number,
    required this.onClose,
  });

  final ProjectId project;
  final int number;
  final VoidCallback onClose;

  /// Its room, as page 98's `.gl-side` draws it: two buttons of 30 on 4 of
  /// padding, 4 apart.
  static const measure = Size(38, 72);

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

/// Issue [number] of project [project] at a glance (page 98's `.glance`):
/// its head, its glyph, title, number, whether it's open, who opened it
/// when, its comments and its labels; then the pull request that closes
/// it, [pull]; its post and comments as a thread of the app's, each by its
/// author's face and login, their standing in the repository tagged, and
/// their words drawn as a message's, Markdown and code included
/// ([ThreadNote]); your reply waiting for Post under them, Pending, with
/// Edit and Delete ([PendingReplyNote]); and its box, the one message box,
/// whose Send keeps your words as that reply, beside Post reply, which
/// opens Post's sheet. Until its read first comes, the wait's face stands
/// in its thread's place ([WaitsFor]).
class IssueGlanceView extends HookConsumerWidget {
  const IssueGlanceView({
    super.key,
    required this.project,
    required this.number,
    required this.pull,
  });

  final ProjectId project;
  final int number;
  final PullRequest pull;

  /// What its box says while it's empty, as page 98's `.gl-box` draws it.
  static const hint = 'Reply on GitHub. It waits in Drafts until Post.';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final read = ref.watch(issueReadProvider((project, number)));
    final issue = read.value;
    // Each stamp of its thread moves on as a message's does: today's time
    // to Yesterday at midnight, and a date takes its year on New Year's
    // Day, the head's with them.
    final now = useTime(
      ref.watch(clockProvider),
      (now) => switch (issue) {
        final issue? => stampLabelsChange([
          issue.post.at,
          for (final comment in issue.comments) comment.at,
          ?issue.reply?.at,
        ], now),
        null => null,
      },
    );
    final box = issueReplyBoxOf(project, number);
    // Asks its box to take the keys, as Edit does.
    final typeIn = useState<Object?>(null);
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
        _Head(number: number, issue: issue, now: now),
        _ClosedBy(pull: pull),
        Container(height: 1, color: palette.line),
        Expanded(
          child: WaitsFor(
            wait: wait,
            builder: (context) => _Thread(
              issue: issue!,
              now: now,
              onEdit: () {
                ref
                    .read(composerDraftsProvider.notifier)
                    .write(box, issue.reply?.words ?? '');
                typeIn.value = Object();
              },
              onDelete: () => unawaited(
                _reported(
                  ref.read(backendProvider).discardIssueReply(project, number),
                  'while deleting your reply',
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            spacing: 8,
            children: [
              Expanded(
                child: MessageBox(
                  draft: box,
                  hint: hint,
                  look: BoxLook.card,
                  // GitHub takes a comment's words alone (S516).
                  takesImages: false,
                  chips: false,
                  send: BoxSend.whileWritten,
                  growsUp: false,
                  typeIn: typeIn.value,
                  onSend: (text, images, chips) => ref
                      .read(backendProvider)
                      .replyToIssue(project, number, text),
                ),
              ),
              PostReplyButton(
                project: project,
                number: number,
                waits: issue?.reply != null,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The key the box of project [project]'s issue [number] keeps its words
/// by, among the message boxes' words.
Object issueReplyBoxOf(ProjectId project, int number) =>
    ('issue reply', project, number);

/// [count] comments, as an issue's card and its glance say them.
String commentsLabel(int count) => switch (count) {
  0 => 'no comments',
  1 => '1 comment',
  _ => '$count comments',
};

/// A glance's head (page 98's `.gl-h`): the issue's glyph, green while it's
/// open, its title, then its number, whether it's open, who opened it and
/// when, its comments and its labels; its number alone until its read
/// comes.
class _Head extends StatelessWidget {
  const _Head({required this.number, required this.issue, required this.now});

  final int number;
  final IssueGlance? issue;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final issue = this.issue;
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 10),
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
                  Text(
                    issue.title,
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

/// The pull request that closes the issue, under the glance's head (page
/// 98's `.gl-by`): its glyph, Closed by, its number, then its title and its
/// author, which give way first.
class _ClosedBy extends StatelessWidget {
  const _ClosedBy({required this.pull});

  final PullRequest pull;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Container(
      margin: const EdgeInsets.fromLTRB(18, 0, 18, 12),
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
            child: Text(
              '${pull.title} · ${pull.author}',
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

/// The issue's post and comments, oldest first, as a thread of the app's,
/// and your reply waiting for Post under them (page 98's `.gl-body`): at
/// its foot, what comes in at its end, your reply as you keep it and a
/// comment as it lands, keeps the view on the foot as it opens in, as
/// every thread's does ([FollowsFoot]); scrolled up, the view stays where
/// you are.
class _Thread extends StatelessWidget {
  const _Thread({
    required this.issue,
    required this.now,
    required this.onEdit,
    required this.onDelete,
  });

  final IssueGlance issue;
  final DateTime now;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  /// The room between its messages (page 98's `.gl-body`).
  static const gap = 16.0;

  @override
  Widget build(BuildContext context) {
    final reply = issue.reply;
    String nameOf(String login) => login == issue.login ? 'You' : login;
    Widget note(Object key, IssueComment comment) => KeyedSubtree(
      key: ValueKey(key),
      child: ThreadNote(
        chat: null,
        bubble: Bubble([
          AgentMessage(id: 'issue:$key', at: comment.at, text: comment.body),
        ]),
        face: null,
        avatar: GitHubFace(
          login: comment.login,
          url: comment.avatarUrl,
          size: 16,
        ),
        name: nameOf(comment.login),
        mark: switch (comment.tag) {
          final tag? => IssueLabel(tag),
          null => null,
        },
        now: now,
      ),
    );
    // Its post and its comments are each GitHub's own, numbered apart.
    final entries = [
      note(('post', issue.post.id), issue.post),
      for (final comment in issue.comments)
        note(('comment', comment.id), comment),
      if (reply != null)
        KeyedSubtree(
          key: const ValueKey('reply'),
          child: PendingReplyNote(
            id: 'issue-reply:${issue.number}',
            at: reply.at,
            words: reply.words,
            avatar: GitHubFace(login: issue.login, size: 16),
            name: 'You',
            now: now,
            onEdit: onEdit,
            onDelete: onDelete,
          ),
        ),
    ];
    // Laid out as they scroll into view, as every long list is: an issue
    // can hold many comments.
    return FollowsFoot.slivers(
      entries: entries.length,
      calls: {for (final comment in issue.comments) ('comment', comment.id)},
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 6),
      slivers: [GlideList(gap: gap, children: entries)],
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

/// Post reply, at the end of an issue's box at a glance: in ink, as Post
/// review is, counting the reply it sends, faded while none [waits]. It
/// opens Post's sheet for it over the window ([PostReplySheet]).
class PostReplyButton extends StatelessWidget {
  const PostReplyButton({
    super.key,
    required this.project,
    required this.number,
    required this.waits,
  });

  final ProjectId project;
  final int number;
  final bool waits;

  /// Its words, and its sheet's button's.
  static const label = 'Post reply';

  @override
  Widget build(BuildContext context) => Popover(
    sheetWidth: PostReplySheet.width,
    anchor: (context, toggle) => Button(
      label: label,
      look: ButtonLook.ink,
      small: true,
      count: waits ? 1 : null,
      onPressed: waits ? toggle : null,
    ),
    panel: (context, close) =>
        PostReplySheet(project: project, number: number, close: close),
  );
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
Future<void> _reported(Future<void> done, String what) =>
    done.catchError((Object error, StackTrace stack) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'ruddr',
          context: ErrorDescription(what),
        ),
      );
    });
