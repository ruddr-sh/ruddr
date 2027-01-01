import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:ruddr_client/review_notes.dart' show reviewItselfPath;
import 'package:ruddr_client/server_lacks.dart' show ServerLacks;
import 'package:ruddr_client/waits_for_post.dart'
    show editsBeside, replyChangedSincePressed, wordsAloneOnGitHub;

import '../backend/backend.dart';
import '../model/box_draft.dart';
import '../model/chat.dart' show ChatDraft, ChatId;
import '../model/count_label.dart';
import '../model/page.dart' show AgentPage, PageId;
import '../model/picture.dart' show InGitHubWords;
import '../model/project.dart';
import '../model/pull_request.dart';
import '../model/review.dart' show ReviewBox;
import '../model/shortcuts.dart' show MessageChip, trimmedWithChips;
import '../model/thread.dart' show YourImage;
import '../model/unposted.dart' show UnpostedKind;
import '../model/work.dart' show issueNamed;
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/among_words.dart';
import '../widgets/buttons.dart';
import '../widgets/centred_column.dart';
import '../widgets/control.dart' show Control, ControlSays;
import '../widgets/escape_order.dart';
import '../widgets/github_face.dart';
import '../widgets/glance.dart';
import '../widgets/fold.dart';
import '../widgets/follows_foot.dart';
import '../widgets/glide_list.dart';
import '../widgets/glyph.dart';
import '../widgets/head_link.dart';
import '../widgets/in_view.dart';
import '../widgets/keys_ask.dart';
import '../widgets/pending_dim.dart';
import '../widgets/popover.dart';
import '../widgets/reported.dart';
import '../widgets/said_aloud.dart' show SaidAloud;
import '../widgets/shown_fade.dart';
import '../widgets/still_list.dart' show StillRow;
import 'ask_agent.dart' show AskSheet, FirstNoteOn, StartIssueSheet;
import 'composer.dart';
import 'composer_images.dart' show noImagesOnGitHub;
import 'decision_text.dart';
import 'draft_sync.dart';
import 'decisions_state.dart' show agentNameProvider;
import 'draft_in_place.dart';
import 'github_door.dart' show GitHubDoor;
import 'github_reach.dart' show GitHubOutOfReach;
import 'github_words.dart'
    show WordsForGitHub, gitHubReadsOtherwise, gitHubWordsProvider;
import 'issue_view.dart' show issueOpenedProvider;
import 'kept_boxes.dart';
import 'kept_follow.dart';
import 'kept_sends.dart' show keptSendsProvider;
import 'mentions.dart' show MentionsFor;
import 'message_fold.dart' show FoldsOf;
import 'message_text.dart' show SaidOnGitHub, gitHubTitleSpans, openOutside;
import 'notes_state.dart' show noteToastProvider;
import 'on_its_way.dart';
import 'on_show.dart' show OnShow;
import 'pages_state.dart' show pageEntryAnsweredBy, pageEntrySent;
import 'page_pane.dart'
    show
        BoxPreview,
        BoxSwitch,
        CardFoot,
        DraftCommentChip,
        IssueThreads,
        NewNoteCard,
        PreviewToggle,
        boxPreviewsProvider;
import 'project_prs.dart' show PullClosing, pullClosingProvider;
import 'rail_state.dart' show ProjectPage;
import 'review_post.dart'
    show GoesAs, PostFoot, PostInset, PostSheet, keptFaceOf, postedAsLabel;
import 'review_code.dart' show kindColourOf;
import 'review_conversation.dart'
    show DraftedBy, OnTalkLine, ReviewConversation, TalkCard, WaitsCard;
import 'send_to.dart';
import 'sent_once.dart' show goingProvider, serverAsNewProvider, unshownGoing;
import 'time.dart';

// An issue a pull request closes, at a glance (A397; github-prs/p4 A;
// github.md, *Pull requests, Collaborators*; design page 98's `.glance`):
// a click on its badge or its card opens it over the lane, which dims
// behind it, as live.md's Glance opens a link; its post and comments are a
// thread of the app's, and its box writes your reply, which Post reply posts at
// once, or which waits as a draft until then.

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

/// What each pull request's Conversation last told of its box, for the
/// window's life, by that box ([pullAnswersProvider]).
final _pullAnswersKeptProvider = Provider<Map<IssueReplyBox, IssueGlance>>(
  (_) => {},
);

/// What you wrote for the Conversation of a pull request, known by its box
/// ([PullTalk.box]), as the server keeps it (A784): your comment that waits for
/// Post, the box's draft and your login, by the issue's own read, since GitHub
/// numbers the two alike. What people said there is its review's.
final pullAnswersProvider = NotifierProvider.autoDispose
    .family<PullAnswers, AsyncValue<IssueGlance>, IssueReplyBox>(
      PullAnswers.new,
    );

/// Follows a pull request's box while its Conversation shows, as an issue is
/// followed ([IssueFollow]), but of its own repository, whichever its project
/// reads.
class PullAnswers extends KeptFollow<IssueReplyBox, IssueGlance> {
  PullAnswers(super.key);

  @override
  Map<IssueReplyBox, IssueGlance> get kept =>
      ref.read(_pullAnswersKeptProvider);

  @override
  Stream<IssueGlance> follow() => ref
      .watch(backendProvider)
      .watchIssue(key.project, key.number, repository: key.repository);
}

/// The issue of a project's at a glance: its number, the pull request whose
/// badge or card opened it, where that was clicked, what it stands over, and
/// whether it's folding away.
@immutable
final class IssueAtGlance {
  const IssueAtGlance({
    required this.issue,
    required this.pull,
    this.at,
    required this.over,
    this.leaves = false,
  });

  final int issue;

  /// The pull request whose badge or card opened it, which closes it; null
  /// from its row in the Issues view (A400), the one that closes it then
  /// the PRs' list's ([pullClosingProvider]).
  final PullRequest? pull;

  /// Where it was asked, in the window; null for where it wasn't told.
  final Offset? at;

  /// What it stands over, which alone shows it: the view of its project's
  /// whose row or badge opened it, its PRs or its Issues, whose going takes it
  /// with it, or the pane it was asked in ([GlancePane]; A808).
  final Object over;

  /// Whether it folds away, ✕, Esc or a click outside having closed it.
  final bool leaves;

  /// It as it folds away.
  IssueAtGlance get leaving =>
      IssueAtGlance(issue: issue, pull: pull, at: at, over: over, leaves: true);
}

/// The issue of project [ProjectId]'s at a glance, while one is.
final issueGlanceProvider = NotifierProvider.autoDispose
    .family<IssueGlanceShown, IssueAtGlance?, ProjectId>(IssueGlanceShown.new);

/// Opens an issue at a glance, and closes it.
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
    return was != now && shown?.over == ProjectPage.issues
        ? shown!.leaving
        : shown;
  }

  /// Opens [issue], from the badge or card of [pull] where one opened it,
  /// grown from [at], over [over] ([IssueAtGlance.over]).
  void open(int issue, PullRequest? pull, {Offset? at, required Object over}) =>
      state = IssueAtGlance(issue: issue, pull: pull, at: at, over: over);

  /// What it stood over, [over], went: it goes with it, at once.
  void goneFrom(Object over) {
    if (ref.mounted && state?.over == over) state = null;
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

/// The issue of project [project]'s at a glance over [over], while one is open
/// there ([issueGlanceProvider]; page 98's `.glance` and `.gl-side`): what's
/// under it dimmed, and the issue in a box over its middle, its side beside it
/// ([placeIn]; A805), grown from where it was asked and folding back there as
/// ✕, Esc or a click outside close it, at Motion.medium, as live.md's Glance
/// does ([GlanceFrame]). What opens from it stands in it, as Start's sheet does:
/// a click there closes neither.
class IssueGlanceOver extends ConsumerStatefulWidget {
  const IssueGlanceOver({
    super.key,
    required this.project,
    required this.over,
    this.onPlace,
  });

  final ProjectId project;

  /// What it stands over, whose own glances alone it shows
  /// ([IssueAtGlance.over]).
  final Object over;

  /// What ⤢ does: opens issue [number] on the thread of your [note], where one
  /// is given. Null gives it its list's place, over a view of its project's.
  final void Function(int number, {String? note})? onPlace;

  /// What it is, to a screen reader.
  static const label = 'The issue at a glance';

  /// Its side's buttons' words, and tips.
  static const closeLabel = 'Close';
  static const placeLabel = 'Open the issue';
  static const gitHubLabel = GitHubDoor.label;

  /// Where a note its box sent went, to [agent], and what opens it there.
  static String noteWith(String agent) => 'Your note is with $agent';
  static const openNoteLabel = 'Open';

  /// How wide its box is at the most, its talk's column then as wide as the
  /// opened issue's, so that ⤢ moves no word to another line (A805); and how far
  /// it stands in at the least from the lane's start and top, its foot and its
  /// end (page 98's `.glance`).
  static const width = IssueThreads.column + 2 * IssueGlanceView.side;
  static const inset = EdgeInsetsDirectional.fromSTEB(28, 12, 12, 12);

  /// The room between its box and its side.
  static const sideGap = 8.0;

  /// Where its box stands in a view [room] wide, by how far in from its start,
  /// and how wide it is there, its side [side] wide after it (A805): in the
  /// view's middle, moved only as far as its side needs, and narrower where the
  /// view can't hold both.
  static ({double start, double width}) placeIn(
    double room, {
    required double side,
  }) {
    final after = sideGap + side + inset.end;
    final wide = math.min(width, math.max(0.0, room - inset.start - after));
    final latest = math.max(inset.start, room - after - wide);
    return (start: math.min((room - wide) / 2, latest), width: wide);
  }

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

  /// What taps on it count in, those on what opens from it among them.
  final _taps = Object();

  final _stage = GlobalKey();
  var _started = false;

  /// Your first note on it, while no chat works on it, which its side's
  /// Start asks who answers ([StartIssueSheet.first]), and the ask that
  /// opens that; none once the sheet closed.
  FirstNoteOn? _first;
  Object? _asksWho;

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
  /// the Issues view's or the PRs' lanes', as it stands over either; on the
  /// thread of your [note] where Open, by the box that sent it, asks for it.
  void _inPlace(IssueAtGlance shown, {String? note}) {
    if (widget.onPlace case final onPlace?) {
      _glance.gone();
      return onPlace(shown.issue, note: note);
    }
    ref
        .read(issueOpenedProvider(widget.project).notifier)
        .open(
          shown.issue,
          from: shown.over as ProjectPage,
          pull: shown.pull,
          note: note,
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
  void _follow(IssueAtGlance? asked, {bool building = false}) {
    // Another's glance isn't this one's to show.
    final next = asked?.over == widget.over ? asked : null;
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
        onFirstNote: (note) => setState(() {
          _first = note;
          _asksWho = Object();
        }),
        onOpenNote: (note) {
          if (!shown.leaves) _inPlace(shown, note: note);
        },
      ),
    );
    // Its row's Start stands beside it while no chat works on the issue,
    // once its read came (A429).
    final starts = ref.watch(
      issueReadProvider((widget.project, shown.issue)).select(
        (read) => switch (read.value) {
          final issue? => issue.chat == null,
          null => false,
        },
      ),
    );
    // A chat on it takes its Start away, the first note its sheet asked for
    // with it: Start, back as that's undone, is the issue's own.
    if (!starts && _first != null) {
      _first = null;
      _asksWho = null;
    }
    final sideView = _GlanceSide(
      project: widget.project,
      number: shown.issue,
      onClose: _glance.close,
      onInPlace: shown.leaves ? null : () => _inPlace(shown),
      starts: starts,
      asksWho: _asksWho,
      first: _first,
      onAsked: () => setState(() => _first = null),
    );
    return AnimatedBuilder(
      key: _stage,
      animation: _grown,
      builder: (context, _) => LayoutBuilder(
        builder: (context, room) {
          const inset = IssueGlanceOver.inset;
          final side = _GlanceSide.measureOf(starts: starts);
          final (:start, :width) = IssueGlanceOver.placeIn(
            room.maxWidth,
            side: side.width,
          );
          final box = Rect.fromLTWH(
            rtl ? room.maxWidth - start - width : start,
            inset.top,
            width,
            math.max(0, room.maxHeight - inset.vertical),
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
/// lane's place, opened (A432), then ▷, its row's Start, while it [starts]
/// (A429), then GitHub's door, which opens the issue on GitHub once its
/// read came.
class _GlanceSide extends ConsumerWidget {
  const _GlanceSide({
    required this.project,
    required this.number,
    required this.onClose,
    required this.onInPlace,
    required this.starts,
    required this.asksWho,
    required this.first,
    required this.onAsked,
  });

  final ProjectId project;
  final int number;
  final VoidCallback onClose;
  final VoidCallback? onInPlace;
  final bool starts;

  /// What opens ▷'s sheet for your first note, [first], which it asks who
  /// answers; [onAsked] once it closed.
  final Object? asksWho;
  final FirstNoteOn? first;
  final VoidCallback onAsked;

  /// Its room, as page 106's `.gl-s` draws it: buttons of 30 on 4 of
  /// padding, 4 apart, ▷ among them while it [starts].
  static Size measureOf({required bool starts}) => Size(38, starts ? 140 : 106);

  /// What ▷ says.
  static const startLabel = 'Start';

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
          if (starts)
            Popover(
              needs: AskSheet.needs,
              openOn: asksWho,
              onGone: onAsked,
              anchor: (context, toggle) => IconButtonGhost(
                glyph: Glyphs.start,
                label: startLabel,
                onPressed: toggle,
              ),
              panel: (context, close) => StartIssueSheet(
                project: project,
                number: number,
                title:
                    ref
                        .read(issueReadProvider((project, number)))
                        .value
                        ?.title ??
                    '#$number',
                close: close,
                first: first,
              ),
            ),
          GitHubDoor(
            onPressed: url == null || url.isEmpty
                ? null
                : () => openOutside(ref, Uri.parse(url)),
          ),
        ],
      ),
    );
  }
}

/// Issue [number] of project [project] at a glance (page 98's `.glance`;
/// page 106's `glance`): its head, its glyph, title, number, whether it's
/// open, who opened it when, its comments and its labels; then the pull
/// request that closes it, [pull], or the PRs' list's
/// ([pullClosingProvider]); its post and comments as a PR's
/// Conversation draws its items, and your reply waiting for Post under
/// them, on the card your review waits on ([IssueTalk]); and the review's
/// box, On “the issue”, whose Comment posts your words, or keeps them as that
/// reply ([IssueBox]). It has no margin, so where the last note
/// its box sent went is told in a line under it, whose Open opens the issue on
/// its thread ([_NoteWith]). Until its read first comes, the wait's face
/// stands in its thread's place ([WaitsFor]).
class IssueGlanceView extends HookConsumerWidget {
  const IssueGlanceView({
    super.key,
    required this.project,
    required this.number,
    required this.pull,
    required this.onFirstNote,
    required this.onOpenNote,
  });

  final ProjectId project;
  final int number;
  final PullRequest? pull;

  /// Your first note from its box ([IssueBox.onFirstNote]).
  final ValueChanged<FirstNoteOn> onFirstNote;

  /// Opens the issue on the thread of a note its box sent.
  final ValueChanged<String> onOpenNote;

  /// The room at its talk's sides (page 98's `.glance`).
  static const side = 18.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final read = ref.watch(issueReadProvider((project, number)));
    final issue = read.value;
    final PullClosing? closing = switch (pull) {
      final pull? => (project: project, repository: null, pull: pull),
      null => ref.watch(pullClosingProvider((project, number))),
    };
    final now = useTime(
      ref.watch(clockProvider),
      (now) => stampLabelsChange([
        for (final said in issue?.said ?? const <IssueComment>[]) said.at,
      ], now),
    );
    final editing = useIssueReplyEdit(ref, project, issue);
    // Watched here, so that it stays while the box is away.
    final box = issueReplyBoxOf(
      project,
      ref.watch(projectGitHubProvider(project)),
      number,
    );
    final noteWith = switch ((
      ref.watch(issueNoteSentProvider(box)),
      issue?.chat,
    )) {
      (final note?, final chat?) => _NoteWith(
        chat: chat,
        onOpen: () => onOpenNote(note),
      ),
      _ => null,
    };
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
        if (closing != null) IssueClosedBy(closing: closing),
        Container(height: 1, color: palette.line),
        Expanded(
          child: WaitsFor(
            wait: wait,
            builder: (context) => IssueTalk(
              project: project,
              issue: issue!,
              now: now,
              padding: const EdgeInsets.fromLTRB(side, 14, side, 6),
            ),
          ),
        ),
        // Not drawn while you edit your reply where it stands (L727).
        if (editing)
          const SizedBox(height: 14)
        else
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
            // For the chat that works on it, as where it's opened.
            child: MentionsFor(
              chat: issue?.chat,
              note: true,
              project: project,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  IssueBox(
                    project: project,
                    number: number,
                    issue: issue,
                    onFirstNote: onFirstNote,
                    onNoting: ref
                        .read(issueNoteSentProvider(box).notifier)
                        .goes,
                  ),
                  // Opens in under the box, as why what came back to one
                  // didn't go does, and folds away.
                  Fold(child: noteWith),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// The last note an issue's box, [KeptBox], sent at a glance, once the server
/// has it, until you write in the box again (A701); null for none. It's the
/// glance's, which watches it: it stays while the box is away, as you edit
/// your reply where it waits, and goes with the glance.
final issueNoteSentProvider = NotifierProvider.autoDispose
    .family<IssueNoteSent, String?, KeptBox>(IssueNoteSent.new);

class IssueNoteSent extends Notifier<String?> {
  IssueNoteSent(this.box);

  final KeptBox box;

  /// How many times you began to write in it.
  var _begun = 0;

  @override
  String? build() {
    ref.listen(
      composerDraftsProvider.select((all) => (all[box] ?? '').isNotEmpty),
      (_, writes) {
        if (!writes) return;
        _begun++;
        state = null;
      },
    );
    return null;
  }

  /// A note goes from the box now: what takes it once the server has it, but
  /// not once you began another, erased since or not.
  ValueChanged<String> goes() {
    final begun = _begun;
    return (note) {
      if (ref.mounted && _begun == begun) state = note;
    };
  }
}

/// Where the note an issue's box sent at a glance went, under that box
/// (A701): "Your note is with ⟨chat⟩ · Open", a long name cut, Open whole.
class _NoteWith extends ConsumerWidget {
  const _NoteWith({required this.chat, required this.onOpen});

  final ChatId chat;

  /// Opens the issue on the note's thread.
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final went = IssueGlanceOver.noteWith(ref.watch(agentNameProvider(chat)));
    return Padding(
      padding: const EdgeInsets.only(top: 6, left: 4, right: 4),
      child: DefaultTextStyle.merge(
        style: TextStyle(
          fontSize: FontSizes.s,
          height: 1.35,
          color: palette.ink3,
        ),
        child: Row(
          children: [
            Flexible(
              child: SaidAloud(
                words: went,
                child: Text(
                  went,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
            const Text(' · '),
            HeadLink(
              label: IssueGlanceOver.openNoteLabel,
              onPressed: onOpen,
              child: Text(
                IssueGlanceOver.openNoteLabel,
                style: TextStyle(color: palette.ink),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The Conversation of a pull request, whose box is an issue's (A784; design
/// page 153): the [number] GitHub knows it by among its [repository]'s issues,
/// whichever its [project] reads; its review's [page], where a note from the
/// box goes on the review itself, as + Note's does (S206); and the [chat] whose
/// agent has that review, none while none does.
@immutable
final class PullTalk {
  const PullTalk({
    required this.project,
    required this.repository,
    required this.number,
    required this.page,
    this.chat,
  });

  final ProjectId project;
  final String repository;
  final int number;
  final PageId page;
  final ChatId? chat;

  /// The box its words are in.
  IssueReplyBox get box => IssueReplyBox(project, repository, number);

  @override
  bool operator ==(Object other) =>
      other is PullTalk &&
      other.project == project &&
      other.repository == repository &&
      other.number == number &&
      other.page == page &&
      other.chat == chat;

  @override
  int get hashCode => Object.hash(project, repository, number, page, chat);
}

/// The key the box of project [project]'s issue [number] keeps its words
/// by, among the message boxes' words, and on the server for every device:
/// with the [repository] it reads, as another one's issue of that number
/// has its own (S673).
IssueReplyBox issueReplyBoxOf(
  ProjectId project,
  String? repository,
  int number,
) => IssueReplyBox(project, repository, number);

/// An issue's box, whose words the server keeps with the side they're
/// written on (S591; github.md, *An issue, opened*): the words of its Note
/// never come up ready to post on another device.
@immutable
class IssueReplyBox extends KeptBox {
  const IssueReplyBox(this.project, this.repository, this.number);

  /// The one that stands at [box]; null for a box of any other kind.
  static IssueReplyBox? at(DraftPlace box) {
    if (!box.isIssue) return null;
    final named = box.key.substring(DraftPlace.issueKey.length);
    final colon = named.indexOf(':');
    final number = colon < 0 ? null : int.tryParse(named.substring(0, colon));
    if (number == null) return null;
    final repository = named.substring(colon + 1);
    return IssueReplyBox(
      ProjectId(box.id),
      repository.isEmpty ? null : repository,
      number,
    );
  }

  final ProjectId project;
  final String? repository;
  final int number;

  @override
  DraftPlace get place => DraftPlace.issue(project, number, repository);

  @override
  bool get goesUntold => true;

  /// Its repository's issue's, whichever the project reads by then.
  @override
  KeepsDraft keeper(Ref ref) {
    final backend = ref.read(backendProvider);
    final note = ref.read(issueBoxSideProvider(this)) == ReviewBox.note;
    return (draft, typed) => backend.setIssueDraft(
      project,
      number,
      draft.text,
      note: note,
      repository: repository,
      images: draft.images,
      chips: draft.chips,
      // Empty for none, which takes away what stood there.
      extra: draft.extra ?? '',
      typed: typed,
    );
  }

  @override
  void typed(Ref ref) {
    if ((ref.read(composerDraftsProvider)[this] ?? '').trim().isEmpty) return;
    ref.read(issueBoxSideProvider(this).notifier).typed();
  }

  @override
  void took(Ref ref) => ref.read(issueBoxSideProvider(this).notifier).reset();

  @override
  String? keptSide(Ref ref) => ref.read(issueBoxSideProvider(this))?.name;

  @override
  void tookKept(Ref ref, String? side) {
    if (ReviewBox.values.asNameMap()[side] case final side?) {
      ref.read(issueBoxSideProvider(this).notifier).choose(side);
    }
  }

  @override
  bool operator ==(Object other) =>
      other is IssueReplyBox &&
      other.project == project &&
      other.repository == repository &&
      other.number == number;

  @override
  int get hashCode => Object.hash(IssueReplyBox, project, repository, number);
}

/// [count] comments, as an issue's card and its glance say them.
String commentsLabel(int count) => switch (count) {
  0 => 'no comments',
  _ => countLabel(count, 'comment'),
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
    this.onGitHub,
  });

  /// What its number does, as GitHub's door, which it's drawn as then, as
  /// on the phone, whose bar has none (design page 120); none for a number
  /// alone.
  final VoidCallback? onGitHub;

  final int number;
  final IssueGlance? issue;
  final DateTime now;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final issue = this.issue;
    final onGitHub = this.onGitHub;
    final numbered = TextStyle(
      fontFamily: Fonts.mono,
      fontSize: 12,
      fontWeight: FontWeight.w500,
      color: palette.ink2,
    );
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
                          switch (onGitHub) {
                            final onGitHub? => AmongWords(
                              alignment: PlaceholderAlignment.baseline,
                              baseline: TextBaseline.alphabetic,
                              child: Control(
                                says: ControlSays.label,
                                label: GitHubDoor.label,
                                value: '#$number',
                                onTap: onGitHub,
                                child: Text.rich(
                                  TextSpan(
                                    children: [
                                      TextSpan(text: '#$number '),
                                      AmongWords(
                                        alignment: PlaceholderAlignment.middle,
                                        child: Glyph(
                                          Glyphs.external,
                                          size: 11,
                                          color: palette.ink3,
                                        ),
                                      ),
                                    ],
                                  ),
                                  style: numbered,
                                ),
                              ),
                            ),
                            null => TextSpan(text: '#$number', style: numbered),
                          },
                          if (issue != null)
                            TextSpan(
                              text: [
                                '',
                                issue.open ? 'open' : 'closed',
                                '${issue.isYou(issue.post.login) ? 'you' : issue.post.login} opened it on '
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
/// `.gl-by`; page 106's `.io-by`): its glyph, Closed by, its number, after its
/// repository where that's another than the issue's, as `harbor#5602` (A807), then
/// its title and its author, which give way first. A click on it opens its review,
/// [onOpen], in the issue opened (A473).
class IssueClosedBy extends StatelessWidget {
  const IssueClosedBy({
    super.key,
    required this.closing,
    this.margin = const EdgeInsets.fromLTRB(18, 0, 18, 12),
    this.onOpen,
  });

  final PullClosing closing;
  final EdgeInsets margin;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) => switch (onOpen) {
    final onOpen? => Padding(
      padding: margin,
      child: Control(
        onTap: onOpen,
        opaque: true,
        builder: (context, look, _) =>
            _card(Palette.of(context), hover: look.hover),
      ),
    ),
    null => Padding(padding: margin, child: _card(Palette.of(context))),
  };

  /// The card, [hover] of the way to its ground under the pointer.
  Widget _card(Palette palette, {double hover = 0}) {
    final PullClosing(:repository, :pull) = closing;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: ControlDecoration(
        color: Color.lerp(palette.surface, palette.hoverRaised, hover),
      ),
      child: Row(
        spacing: 6,
        children: [
          Glyph(Glyphs.pullRequest, size: 13, color: palette.positive),
          Text.rich(
            TextSpan(
              children: [
                const TextSpan(text: 'Closed by '),
                TextSpan(
                  text: issueNamed(pull.number, repository: repository),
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
/// scrolls with them, as the issue opened's head does. While GitHub is out of
/// reach, the line its list has over its rows stands over its post
/// ([GitHubOutOfReach]; L756). At its foot, what
/// comes in at its end, your reply as you keep it and a comment as it
/// lands, keeps the view on the foot as it opens in, as every thread's
/// does ([FollowsFoot]); scrolled up, the view stays where you are. It
/// opens at its top, at [opensAt], one of what the issue says, or at its
/// foot, [opensAtFoot].
class IssueTalk extends ConsumerWidget {
  const IssueTalk({
    super.key,
    required this.project,
    required this.issue,
    required this.now,
    this.top = const [],
    this.padding = EdgeInsets.zero,
    this.width,
    this.shown,
    this.opensAt,
    this.opensAtFoot = false,
    this.wordsOf,
    this.rows,
    this.spot,
    this.under,
  });

  final ProjectId project;
  final IssueGlance issue;
  final DateTime now;
  final List<Widget> top;

  /// Goes to one of what the issue says ([goTo]); none for null.
  final GlideRows? rows;

  /// Where it stood as you last left it, for it to open there again, by its
  /// [rows] ([FollowsFoot.spot]); none for null.
  final FootSpot? spot;

  /// The room under its end, as while the phone's sheet stands over it;
  /// none for null.
  final Widget? under;

  /// Takes the talk whose [rows] these are to [said], one of what [issue]
  /// says, built or not, near its top.
  static Future<void> goTo(
    GlideRows rows,
    IssueGlance issue,
    IssueComment said,
  ) => rows.goTo(ValueKey(issueSaidKeyOf(issue, said)), under: 12);

  /// What wraps the words of each of what the issue says, [said]'s, as the
  /// issue opened notes on them (A429); none for none, as at a glance.
  final Widget Function(IssueComment said, Widget words)? wordsOf;
  final EdgeInsets padding;

  /// How wide its items' column stands at the most, in the middle of its
  /// room ([SliverCentredColumn]); as wide as its room for null.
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
  Widget build(BuildContext context, WidgetRef ref) {
    final repository = ref.watch(projectGitHubProvider(project));
    final box = issueReplyBoxOf(project, repository, issue.number);
    final reply = ref.watch(replyPostProvider(box)).shown(issue.reply);
    final said = issue.said;
    final shown = this.shown;
    final wordsOf = this.wordsOf;
    Widget seen(IssueComment comment, Widget child) => shown == null
        ? child
        : _SeenInView(onSeen: () => shown(comment), child: child);
    Widget card(int at, IssueComment comment) => KeyedSubtree(
      // Its post and its comments are each GitHub's own, numbered apart.
      key: ValueKey(issueSaidKeyOf(issue, comment)),
      child: seen(
        comment,
        OnTalkLine(
          line: OnTalkLine.lineAt(at, said.length),
          child: StillRow(
            child: TalkCard(
              face: GitHubFace(login: comment.login, url: comment.avatarUrl),
              who: comment.login,
              yours: issue.isYou(comment.login),
              did: at == 0 ? openedLabel : commentedLabel,
              at: comment.at,
              now: now,
              tag: switch (comment.tag) {
                final tag? => tag[0].toUpperCase() + tag.substring(1),
                null => null,
              },
              body: SaidOnGitHub(
                repository: repository,
                at: InGitHubWords.at(
                  at == 0
                      ? issue.url
                      : '${issue.url}#issuecomment-${comment.id}',
                ),
                child: FoldsOf(
                  comment: (
                    project,
                    repository,
                    issue.number,
                    issueSaidKeyOf(issue, comment),
                  ),
                  child: switch (wordsOf) {
                    final wordsOf? => wordsOf(
                      comment,
                      DecisionText(comment.body.trim()),
                    ),
                    null => DecisionText(comment.body.trim()),
                  },
                ),
              ),
              blank: comment.body.trim().isEmpty,
            ),
          ),
        ),
      ),
    );
    final since = issue.outOfReachSince;
    final entries = [
      for (final each in top)
        KeyedSubtree(key: each.key ?? ValueKey(each), child: each),
      // Under its head, as over its list's rows.
      if (since != null)
        GitHubOutOfReach(
          key: const ValueKey(#outOfReach),
          since: since,
          side: 0,
        ),
      for (final (at, comment) in said.indexed) card(at, comment),
      if (reply != null)
        KeyedSubtree(
          key: const ValueKey('reply'),
          child: IssueReplyCard(project: project, issue: issue, reply: reply),
        ),
    ];
    // Laid out as they scroll into view, as every long list is: an issue
    // can hold many comments.
    final talk = FollowsFoot.slivers(
      // What says since when it stands is none of what came in it.
      entries: entries.length - (since == null ? 0 : 1),
      sends: sendsFrom(ref, box),
      calls: {
        for (final comment in issue.comments) issueSaidKeyOf(issue, comment),
      },
      said: {if (reply != null) ('reply', reply.at)},
      opensAtFoot: opensAtFoot,
      spot: spot,
      slivers: [
        SliverCentredColumn(
          padding: padding,
          column: width,
          sliver: GlideList(
            rows: rows,
            holdsSight: true,
            gap: ReviewConversation.gap,
            opensAt: switch (opensAt) {
              final comment? => ValueKey(issueSaidKeyOf(issue, comment)),
              null => null,
            },
            children: entries,
          ),
        ),
        if (under case final under?) SliverToBoxAdapter(child: under),
      ],
    );
    return SaidOnGitHub(repository: repository, child: talk);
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

/// The box your reply to an issue is edited in, where it waits (L727): its
/// own, apart from the issue's ([issueReplyBoxOf]).
KeptBox _issueDraftBox(ProjectId project, String? repository, int number) =>
    PlaceBox(
      DraftPlace.project(project, 'issue draft:$number:${repository ?? ''}'),
    );

/// What a reply is known by while you edit it: when it was written, as each
/// written over it has a time of its own.
String _replyId(IssueReply reply) => reply.at.toUtc().toIso8601String();

/// Whether your reply to [issue], of [project], is being edited where it
/// waits, for the view whose box isn't drawn meanwhile. Posted or deleted on
/// another device, what you had changed goes to that box, on Comment
/// ([useDraftEdit]). A pull request's, in its Conversation, is of its own
/// [repository] ([PullTalk]).
bool useIssueReplyEdit(
  WidgetRef ref,
  ProjectId project,
  IssueGlance? issue, {
  String? repository,
}) {
  final number = issue?.number;
  final reads = ref.watch(projectGitHubProvider(project));
  repository ??= reads;
  final reply = issue?.reply;
  final into = issueReplyBoxOf(project, repository, number ?? 0);
  return useDraftEdit(
    ref,
    box: number == null ? null : _issueDraftBox(project, repository, number),
    draft: reply == null ? null : _replyId(reply),
    reads: reply?.words,
    into: into,
    // Your reply is GitHub's to have, whichever side the box stands on.
    onBack: () =>
        ref.read(issueBoxSideProvider(into).notifier).choose(ReviewBox.comment),
  );
}

/// Your words on their way to being an issue's reply, by the box they were
/// edited in, over the reply that stood, by its id: they show in its place
/// from the press until the server's own takes it (L727).
final _repliesSavingProvider =
    NotifierProvider<
      _RepliesSaving,
      Map<Object, ({String over, String words})>
    >(_RepliesSaving.new);

class _RepliesSaving
    extends Notifier<Map<Object, ({String over, String words})>> {
  @override
  Map<Object, ({String over, String words})> build() => const {};

  void saving(Object box, {required String over, required String words}) =>
      state = {...state, box: (over: over, words: words)};

  void refused(Object box) => state = {...state}..remove(box);
}

/// Your reply to [issue] waiting for Post, where GitHub will show it, on the
/// card your review waits on (design page 106's `.ry`; github.md, *An
/// issue, opened*): Draft, Your reply, and drafted by its agent, with its
/// face, while its agent's words stand ([DraftedBy]; n33); its pencil, which
/// edits it where it stands ([DraftInPlace]; L727), and Delete, which puts it
/// away; its words; and Post reply, which posts them at once (A804), who they
/// go as beside it. On their way they hold still, and nothing takes a press;
/// GitHub's words for why it didn't take them stand over the button
/// ([PostFoot]). In a pull request's Conversation, [pull], it's your comment
/// there (A784).
class IssueReplyCard extends ConsumerWidget {
  const IssueReplyCard({
    super.key,
    required this.project,
    required this.issue,
    required this.reply,
    this.pull,
  });

  final ProjectId project;
  final IssueGlance issue;
  final IssueReply reply;
  final PullTalk? pull;

  /// Its title, and what its trash says.
  static const title = 'Your reply';
  static const deleteLabel = 'Delete';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final by = reply.byChat;
    final number = issue.number;
    final reads = ref.watch(projectGitHubProvider(project));
    final repository = pull?.repository ?? reads;
    final box = _issueDraftBox(project, repository, number);
    final id = _replyId(reply);
    final editing = ref.watch(draftEditedIn(box)) != null;
    // At a glance, which its toast's Undo leaves open.
    final within = PopoversWithin.of(context);
    final saving = switch (ref.watch(
      _repliesSavingProvider.select((all) => all[box]),
    )) {
      final saving? when saving.over == id => saving.words,
      _ => null,
    };
    final posts = replyPostProvider(
      issueReplyBoxOf(project, repository, number),
    );
    final post = ref.watch(posts);
    final going = post.holds;
    return WaitsCard(
      title: title,
      drafted: true,
      whose: switch (by) {
        final by? when saving == null => DraftedBy(
          chat: by,
          agent: ref.watch(agentNameProvider(by)),
        ),
        _ => null,
      },
      editing: editing,
      held: !going,
      onEdit: () => ref
          .read(draftEditsProvider.notifier)
          .edit(box, id, saving ?? reply.words),
      onDelete: () => unawaited(
        ref
            .read(noteToastProvider.notifier)
            .deleteUnposted(
              (backend) => backend.dropIssueReply(
                project,
                number,
                repository: pull?.repository,
              ),
              said: UnpostedKind.reply.deletedLabel,
              line: reply.words,
              within: within,
            ),
      ),
      deleteLabel: deleteLabel,
      body: editing
          // For the chat that works on it, as the issue's box is.
          ? MentionsFor(
              chat: pull?.chat ?? issue.chat,
              note: true,
              project: project,
              child: DraftInPlace(
                box: box,
                draft: id,
                stood: reply.words,
                by: by,
                project: project,
                onSave: (words) => _saveReply(ref, box, id, words),
              ),
            )
          : PendingDim(
              on: saving != null || going,
              child: DecisionText(
                going
                    ? _drawnOnGitHub(ref, project, reply.words)
                    : saving ?? reply.words,
              ),
            ),
      // While it's edited, its foot is the box's, Cancel and Save.
      foot: [
        if (!editing)
          PostFoot(
            why: post.whyOf(reply),
            words: reply.words,
            as: _goesAs(ref, project, issue),
            button: PostReplyButton(
              // Your edit of it is on its way still: it isn't what stands here.
              onPressed: going || saving != null
                  ? null
                  : () => unawaited(
                      ref
                          .read(posts.notifier)
                          .post(reply, onPull: pull != null),
                    ),
            ),
          ),
      ],
    );
  }

  /// Keeps [words], from [box], as your reply over [over], the one that
  /// stood, naming the draft of it they are, which the server lets go of in
  /// the same call, for every device (A784). One from before that lets go of
  /// none of it, nor keeps what the issue's box holds, so this device writes
  /// both after it.
  Future<void> _saveReply(
    WidgetRef ref,
    KeptBox box,
    String over,
    String words,
  ) async {
    final backend = ref.read(backendProvider);
    final sync = ref.read(draftSyncProvider);
    final keeps = ref.read(keptSendsProvider);
    final saves = ref.read(_repliesSavingProvider.notifier);
    final issues = issueReplyBoxOf(
      project,
      pull?.repository ?? ref.read(projectGitHubProvider(project)),
      issue.number,
    );
    final takes = ref.read(serverAsNewProvider);
    final sends = sync.sending(box);
    saves.saving(box, over: over, words: words);
    try {
      await keeps.until(
        // Should the app close on it, its words are back in their box, open
        // over that reply (A635).
        keeps.made(
          ToIssueReply(project, issue.number, onPull: pull != null),
          from: box,
          beside: jsonEncode({editsBeside: over}),
          words: words,
        ),
        (_) => sends(
          (place) => backend.replyToIssue(
            project,
            issue.number,
            words,
            repository: pull?.repository,
            box: place,
          ),
        ),
        from: box,
        draft: sends.draft,
      );
    } catch (_) {
      saves.refused(box);
      rethrow;
    }
    if (takes) return;
    sync
      ..typed(issues)
      // Its own box is let go of with nothing in it.
      ..typed(box);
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

/// Who your words go to GitHub as from [project]'s [issue], beside what posts
/// them (A804): "As" your login there, with your face, as its comments have it,
/// else as its project's people do. None while your login isn't known.
Widget? _goesAs(WidgetRef ref, ProjectId project, IssueGlance? issue) {
  final login = issue?.login ?? '';
  if (issue == null || login.isEmpty) return null;
  return GoesAs(
    login: login,
    url:
        [
          for (final said in issue.said)
            if (issue.isYou(said.login) && said.avatarUrl.isNotEmpty)
              said.avatarUrl,
        ].lastOrNull ??
        keptFaceOf(ref, project, login),
    label: postedAsLabel(login),
  );
}

/// Post reply (design page 106's `.ry-b` and `.rx-b`): in ink, as Post
/// review is. It posts what stands over it at once (A804), on the card your
/// reply waits on and in the box; faded while that's nothing, or on its way.
/// In the box while a reply waits on the card already, it [adds] yours under
/// that one, and says so, since GitHub gets the two as one comment: the card's
/// own posts the whole.
class PostReplyButton extends StatelessWidget {
  const PostReplyButton({
    super.key,
    required this.onPressed,
    this.adds = false,
  });

  final VoidCallback? onPressed;
  final bool adds;

  /// Its words, the sheet's button's in Unposted too; and those while it [adds].
  static const label = 'Post reply';
  static const addLabel = 'Add to reply';

  @override
  Widget build(BuildContext context) => Button(
    label: adds ? addLabel : label,
    look: ButtonLook.ink,
    small: true,
    firstClickOnly: true,
    onPressed: onPressed,
  );
}

/// How the Post of your reply to an issue stands, by its box, wherever you
/// pressed it and whatever shows it since (A804).
final replyPostProvider =
    NotifierProvider.family<ReplyPosts, ReplyPost, IssueReplyBox>(
      ReplyPosts.new,
    );

/// A Post of your reply, from your press: on its way, or taken by GitHub, until
/// what the server tells takes your reply away, its words standing as you
/// pressed them, [pressed]; else [why] the last one didn't go, while your reply
/// reads [words], null until they're known.
@immutable
class ReplyPost {
  const ReplyPost.none() : this._();
  const ReplyPost.standing(IssueReply pressed) : this._(pressed: pressed);
  const ReplyPost.refused(String why, {required String? words})
    : this._(why: why, words: words);
  const ReplyPost._({this.pressed, this.why, this.words});

  final IssueReply? pressed;
  final String? why;
  final String? words;

  /// Whether your reply holds still, no other going meanwhile.
  bool get holds => pressed != null;

  /// The reply the card shows, [reply] being the server's: the one you pressed
  /// while it holds, whether the server has it yet, and whatever another device
  /// makes of it meanwhile.
  IssueReply? shown(IssueReply? reply) => pressed ?? reply;

  /// Why [reply] didn't go; null for one that hasn't been tried, or that
  /// changed since. It's told by the words, as the server's answer can come
  /// before what the reply reads by then does.
  String? whyOf(IssueReply reply) => reply.words == words ? why : null;
}

class ReplyPosts extends Notifier<ReplyPost> {
  ReplyPosts(this.box);

  final IssueReplyBox box;

  @override
  ReplyPost build() => const ReplyPost.none();

  /// Posts [pressed] once, your reply that waits on its card, or, from the box,
  /// one that [keep] keeps there first, answering what it was kept as
  /// ([Backend.replyToIssue]): to the issue of the box's own repository,
  /// whichever its project reads by then. Where the server holds other words by
  /// then, as changed on another device, nothing goes. It answers once it's
  /// kept, and throws what [keep] threw, with nothing posted. Nothing while one
  /// is on its way. [onPull] for a pull request's Conversation (A784).
  Future<void> post(
    IssueReply pressed, {
    Future<String?> Function()? keep,
    required bool onPull,
  }) async {
    if (state.holds) return;
    final stands = state = ReplyPost.standing(pressed);
    final draft = _Posted(keep == null ? pressed : null);
    // Followed until it's settled, whatever shows it meanwhile.
    final ProviderListenable<AsyncValue<IssueGlance>> of = onPull
        ? pullAnswersProvider(box)
        : issueReadProvider((box.project, box.number));
    // A project that reads another repository by now tells of another issue.
    bool here() =>
        onPull ||
        ref.read(projectGitHubProvider(box.project)) == box.repository;
    late final ProviderSubscription<AsyncValue<IssueGlance>> read;
    void settles() {
      read.close();
      state = const ReplyPost.none();
    }

    read = ref.listen(of, (_, now) {
      if (now.value case final issue? when here()) {
        if (draft.goneFrom(issue.reply)) settles();
      }
    });
    final String? kept;
    try {
      kept = keep == null ? pressed.words : await keep();
    } catch (_) {
      if (ref.mounted) settles();
      rethrow;
    }
    // One that went away meanwhile, as deleted on another device, is settled,
    // with nothing to send, nor any card to say why on.
    bool isStanding() => ref.mounted && identical(state, stands);
    void refused(String why, String? words) {
      read.close();
      unawaited(_refused(why, words));
    }

    Future<void> goes() async {
      final String words;
      try {
        words = kept ?? await _keptBefore(pressed.words);
      } on Object catch (error, stack) {
        if (!isStanding()) return;
        final issue = here() ? read.read().value : null;
        return refused(_whyLost(error, stack), issue?.reply?.words);
      }
      if (!isStanding()) return;
      draft.keptAs(words, read.read().value?.reply);
      final why = await _send(words);
      if (why == null && ref.mounted) {
        ref.read(issueBoxSideProvider(box).notifier).posted();
      }
      if (!isStanding()) return;
      if (why != null) return refused(why, words);
      final issue = read.read().value;
      if (!here() || issue == null || draft.takenFrom(issue.reply)) settles();
    }

    unawaited(goes());
  }

  /// [words] as a server from before A804 kept them, which doesn't say: as
  /// GitHub gets them ([Backend.gitHubWords]; L645), or as they are on one that
  /// lacks that too. Throws where it can't be known now: a guess would have the
  /// Post refused, as changed by somebody.
  Future<String> _keptBefore(String words) async {
    if (!gitHubReadsOtherwise(words)) return words;
    try {
      return await ref.read(backendProvider).gitHubWords(box.project, words);
    } on ServerLacks {
      return words;
    }
  }

  /// Sends your reply that reads [words] to GitHub; why it didn't go, null for
  /// one that did.
  Future<String?> _send(String words) async {
    try {
      await ref
          .read(backendProvider)
          .postIssueReply(
            box.project,
            box.number,
            words: words,
            repository: box.repository,
          );
      return null;
    } on Object catch (error, stack) {
      return _whyLost(error, stack);
    }
  }

  /// Why your reply didn't go, one of its calls having failed with [error]:
  /// what nobody refused goes to the log too.
  String _whyLost(Object error, StackTrace stack) {
    if (error is! Refused) reportError(error, stack, 'while posting a reply');
    return whyNotPosted(error);
  }

  /// Says [why] on the card, by the [words] that didn't go, null where nobody
  /// knows them. One whose answer GitHub lost may be there: the server looks for
  /// it as Post's sheet is read, and then tells it among the comments. The sheet
  /// says what your reply reads by now too, which is what a reply that had
  /// changed says it on, or one whose words aren't known.
  Future<void> _refused(String why, String? words) async {
    final refused = state = ReplyPost.refused(why, words: words);
    try {
      final sheet = await ref
          .read(backendProvider)
          .issuePostSheet(box.project, box.number, repository: box.repository);
      if (words != null && why != replyChangedSincePressed) return;
      if (ref.mounted && identical(state, refused)) {
        state = ReplyPost.refused(why, words: sheet.words);
      }
    } on Object {
      // Its next Post looks again.
    }
  }
}

/// The one draft of yours a Post posts, among those the server tells of its
/// issue: [_draft], known from the card, or, from the box, once the server tells
/// one that reads as it kept it. Another device's, written after it went, is
/// none of it.
class _Posted {
  _Posted(this._draft);

  IssueReply? _draft;

  /// What it was kept as; null until it is, or for one that stood.
  String? _words;

  /// Whether GitHub took it, and whether the server told of the issue since it
  /// was kept.
  var _taken = false;
  var _told = false;

  /// The server has it, reading [words], its issue's reply [now] as last told.
  void keptAs(String words, IssueReply? now) {
    _words = words;
    _knows(now);
  }

  /// GitHub took it: whether it's gone from its issue already, whose reply is
  /// [now] as last told.
  bool takenFrom(IssueReply? now) {
    _taken = true;
    return switch (_draft) {
      final draft? => now != draft,
      // Told of only after it went.
      null => _told,
    };
  }

  /// The server tells the issue's reply, [now]: whether this one is gone from
  /// it. Until GitHub took it, another in its place is this one, changed.
  bool goneFrom(IssueReply? now) {
    _knows(now);
    if (_words != null) _told = true;
    return switch (_draft) {
      final draft? => now == null || _taken && now != draft,
      null => _taken,
    };
  }

  void _knows(IssueReply? now) {
    if (now != null && now.words == _words) _draft ??= now;
  }
}

/// The side each issue's box writes on, by the box ([issueReplyBoxOf]),
/// as you chose it, or as it stood when you wrote its words, while they
/// stand (A429; A473's rule): Note or Comment; none before, once they went,
/// and for another device's words, the box's own then ([issueBoxSideOf]).
/// Kept while the app runs, read by the phone's foot as by the box.
final issueBoxSideProvider =
    NotifierProvider.family<IssueBoxSide, ReviewBox?, Object>(IssueBoxSide.new);

class IssueBoxSide extends Notifier<ReviewBox?> {
  IssueBoxSide(this.box);

  final Object box;

  /// The side its box shows, as it last stood: what you write goes there.
  var shown = ReviewBox.comment;

  @override
  ReviewBox? build() => null;

  /// You chose [side].
  void choose(ReviewBox side) => state = side;

  /// You wrote in it: its words stay on the side they were written on,
  /// whatever moves the box's own meanwhile.
  void typed() => state ??= shown;

  /// Its words went, or you cancelled: the side is the box's own again,
  /// unless it holds words, kept or written since.
  void went() {
    if ((ref.read(composerDraftsProvider)[box] ?? '').trim().isEmpty) reset();
  }

  /// The side is the box's own again.
  void reset() => state = null;

  /// Closes its box to its line; none while it doesn't stand.
  VoidCallback? rests;

  /// Your reply from it is on GitHub, wherever you posted it: its box closes
  /// to its line, as a comment is done with once it's posted (design page
  /// 153's `#posted`).
  void posted() => rests?.call();
}

/// The side [issue]'s box opens on (A473's rule; S591): [chosen], the one
/// you chose or wrote on; else, while it holds the words the server keeps
/// ([written]), the side they were kept on ([IssueGlance.draftNote]); else
/// Note while a chat works on the issue, Comment while none does.
ReviewBox issueBoxSideOf(
  ReviewBox? chosen,
  IssueGlance? issue, {
  required bool written,
}) =>
    chosen ??
    switch (issue) {
      IssueGlance(:final draft?, :final draftNote?)
          when written && draft.text.trim().isNotEmpty =>
        draftNote ? ReviewBox.note : ReviewBox.comment,
      IssueGlance(chat: _?) => ReviewBox.note,
      _ => ReviewBox.comment,
    };

/// Takes into project [project]'s issue [number]'s box the words another
/// device wrote in it, [draft], as the issue's watch brings them (S591;
/// github.md, *An issue, opened*: "What you wrote and didn't post waits in
/// the box, on all your devices"), by a chat's draft's rules ([DraftSync]),
/// which keeps what you type in it.
void useIssueDraft(WidgetRef ref, IssueReplyBox box, ChatDraft? draft) {
  final sync = ref.read(draftSyncProvider);
  useEffect(() {
    if (draft != null) Future.microtask(() => sync.heardIn(box, draft));
    return null;
  }, [box, draft?.version]);
}

/// An issue's box at its foot, the review's (design page 106's `.rx`; n16,
/// n26; github.md, *An issue, opened*): a new note's card ([NewNoteCard]),
/// its head On “the issue”, with the eye, which shows your words as
/// GitHub will ([PreviewToggle]); then the one message box, on Comment, in
/// GitHub's colour, writing your reply on GitHub, its foot at rest. It
/// holds Cancel, which folds it and keeps your words, as a review's does,
/// and Post reply, who they go as beside it, which posts them at once, as
/// Ctrl+Enter does (A804): they go to the card a reply waits on, where they hold
/// still until your comment takes its place ([ReplyPosts]). Enter keeps them
/// there and posts nothing (A701). While a reply waits there already, all three
/// add yours under it, and the button says so. GitHub takes words alone: a
/// picture put in on Note refuses them, and all stays in the box. It isn't drawn
/// while you edit that reply, where it waits ([DraftInPlace]; L727).
///
/// Its switch turns it to Note (A429; design page 106's `draft` and
/// `glance`), in your agent's colour: your words go to your agent about the
/// whole issue, here only, and Draft reply has it write your reply for
/// GitHub from them, or the one waiting again ([Backend.askIssueDraft]).
/// With no chat on the issue, your note asks who answers, in Start's sheet
/// ([onFirstNote]), its words staying in the box until it goes. Note and
/// Comment hold one text, which the server keeps for every device
/// ([IssueReplyBox]). At rest it's one line, its buttons coming once you're
/// in it.
///
/// At the foot of a pull request's Conversation it's the same box, [pull]
/// (A784; design page 153): on Comment as it opens, GitHub keeping a comment of
/// its own there, no part of your review; its Note goes on the review itself,
/// as + Note's does, with an agent on the review or waiting for one.
class IssueBox extends HookConsumerWidget {
  const IssueBox({
    super.key,
    required this.project,
    required this.number,
    required this.issue,
    this.onFirstNote,
    this.typeIn,
    this.onNoted,
    this.onNoting,
    this.page,
    this.pull,
    this.onDone,
  });

  final ProjectId project;
  final int number;
  final IssueGlance? issue;

  /// The pull request whose Conversation it stands at the foot of; none for an
  /// issue's.
  final PullTalk? pull;

  /// An ask to take the keys ([MessageBox.typeIn]), as the phone's sheet
  /// that holds it opens.
  final KeysAsk? typeIn;

  /// Told once it's done with: Cancel, its words kept, or they went. The phone's
  /// sheet that holds it goes then (A473), its foot there from the start, as
  /// in any card you opened to write; none for a box that stays.
  final VoidCallback? onDone;

  /// Its words went as note [note]: the issue opened shows its thread, as
  /// one on words shows its own; none at a glance ([onNoting]).
  final ValueChanged<String>? onNoted;

  /// Asked as a note goes from it at a glance, which says where its last one
  /// went ([IssueNoteSent.goes]): what it gives is told the note once the
  /// server has it. None where the note's thread shows beside it.
  final ValueChanged<String> Function()? onNoting;

  /// The issue's page, in the issue opened, once it opened; none at a
  /// glance, whose note opens it as it goes.
  final AgentPage? page;

  /// Your first note, while no chat works on the issue: Start's sheet asks
  /// who answers it. None in a pull request's Conversation, whose review keeps
  /// your note until an agent takes it (S567).
  final ValueChanged<FirstNoteOn>? onFirstNote;

  /// What it notes on, as its head says it, and what it says while empty.
  static const onLabel = 'the issue';
  static const onPullLabel = 'the pull request';
  static const hint = 'Write a comment for GitHub';

  /// What its Send note says.
  static const sendNoteLabel = 'Send note';

  /// What its Cancel says.
  static const cancelLabel = 'Cancel';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final pull = this.pull;
    final reads = ref.watch(projectGitHubProvider(project));
    final box = pull?.box ?? issueReplyBoxOf(project, reads, number);
    final element = pull == null ? onLabel : onPullLabel;
    final focus = useFocusNode();
    final words = ref.watch(
      composerDraftsProvider.select((all) => all[box] ?? ''),
    );
    final previewing = ref.watch(
      boxPreviewsProvider.select((all) => all.contains(box)),
    );
    final backend = ref.read(backendProvider);
    // What the server keeps of it, and the order what it sends goes in.
    // Read as it builds, as all it needs once its words went, when the box
    // may be gone.
    final sync = ref.read(draftSyncProvider);
    final keeps = ref.read(keptSendsProvider);
    useIssueDraft(ref, box, issue?.draft);
    // Which of its two it writes (A473's rule): the one you chose or wrote
    // on while its words stand, else the side its kept words were written
    // on, else Note while a chat works on the issue, Comment while none
    // does.
    final sides = ref.read(issueBoxSideProvider(box).notifier);
    final side = issueBoxSideOf(
      ref.watch(issueBoxSideProvider(box)),
      issue,
      written: words.trim().isNotEmpty,
    );
    useEffect(() {
      sides.shown = side;
      return null;
    }, [sides, side]);
    // Once what you wrote is posted, the keys it has go, and its buttons with
    // them, unless you wrote more there meanwhile.
    useEffect(() {
      void rests() {
        if (!boxHolds(ref, box)) focus.unfocus();
      }

      sides.rests = rests;
      return () {
        if (sides.rests == rests) sides.rests = null;
      };
    }, [sides, focus]);
    final noting = side == ReviewBox.note;
    // The words went, or you cancelled: the side is the box's own again once
    // it holds none, and Preview gives way to its field.
    final previews = ref.read(boxPreviewsProvider.notifier);
    void gone() {
      sides.went();
      previews.done(box);
    }

    // Cancel folded its buttons away over the words it keeps, until you're in
    // it again (A701).
    final folded = useState(false);
    useEffect(() {
      void moved() {
        if (focus.hasFocus) folded.value = false;
      }

      focus.addListener(moved);
      return () => focus.removeListener(moved);
    }, [focus]);

    final chat = pull == null ? issue?.chat : pull.chat;
    final agent = chat == null ? null : ref.watch(agentNameProvider(chat));
    // Your note on the whole issue, or on the review itself, to your agent,
    // here only; with [drafts], Draft reply, in a new note there, asking for
    // your reply on GitHub from it (S591's `askDraft`).
    Future<void> note(
      String text,
      List<YourImage> images,
      List<MessageChip> chips, {
      bool drafts = false,
    }) async {
      final kept = trimmedWithChips(text, chips);
      final goings = ref.read(goingProvider.notifier);
      final sent = onNoting?.call();
      // Through the app's one sender (A338): an answer lost on the way goes
      // again under its id, so that the server never holds it twice.
      final entry = await goings.send(
        unshownGoing(box),
        pull == null
            ? ToIssue(
                project,
                number,
                on: page?.id,
                version: page?.latestVersion ?? 0,
                asksDraft: drafts,
              )
            : ToNewNote(
                pull.page,
                version: 0,
                path: reviewItselfPath,
                text: '',
                address: '',
                via: drafts ? NewNoteVia.draft : NewNoteVia.note,
              ),
        from: box,
        landed: (sendId, {made}) => switch (pull?.page ?? page?.id) {
          final page? => pageEntrySent(page, sendId, made: made),
          null => pageEntryAnsweredBy(made),
        },
        words: kept.text,
        images: images,
        chips: kept.chips,
      );
      gone();
      if (entry.note case final note? when context.mounted) {
        onNoted?.call(note);
      }
      // Whether or not the box stands then, as while you edit your reply.
      if (entry.note case final note?) sent?.call(note);
      onDone?.call();
    }

    // With no chat on the issue, your note asks who answers it, its words
    // staying in the box until it goes; with [drafts], as Draft reply.
    void firstNote({bool drafts = false}) {
      if (issue == null || !boxHolds(ref, box)) return;
      onFirstNote?.call((
        draft: box,
        path: issueNotePath,
        quoted: null,
        drafts: drafts,
      ));
      onDone?.call();
    }

    // Your words kept as your reply, under any that waits: GitHub gets nothing.
    // They name the draft they are, which goes from the box in the same call,
    // for every device (A784). It answers what they were kept as.
    Future<String?> keep(
      String text,
      List<YourImage> images,
      List<MessageChip> chips,
    ) async {
      if (images.isNotEmpty) throw const Refused(wordsAloneOnGitHub);
      final takes = ref.read(serverAsNewProvider);
      final sends = sync.sending(box);
      final sent = await keeps.until(
        keeps.made(
          ToIssueReply(project, number, onPull: pull != null),
          from: box,
          words: text,
        ),
        (_) => sends(
          (place) => backend.replyToIssue(
            project,
            number,
            text,
            joins: true,
            // As the box stands for, whichever the project reads by now.
            repository: box.repository,
            box: place,
          ),
        ),
        from: box,
        draft: sends.draft,
      );
      gone();
      // A server from before A784 keeps the box's until this device writes what
      // it holds since (S591), with no pause, for Ruddr to close on it.
      if (!takes) {
        sync
          ..typed(box)
          ..writesNow(box);
      }
      // The phone's sheet, unless you put it away meanwhile.
      if (context.mounted) onDone?.call();
      return sent?.made;
    }

    // How a Post of your reply stands. While one is on its way, what you write
    // meanwhile waits in the box; while a reply waits on its card, yours goes
    // under it there, and that card posts the whole.
    final posts = ref.read(replyPostProvider(box).notifier);
    final going = ref.watch(replyPostProvider(box)).holds;
    final adds = !going && issue?.reply != null;
    Future<void> post(
      String text,
      List<YourImage> images,
      List<MessageChip> chips,
    ) => posts.post(
      IssueReply(words: text.trim(), at: ref.read(clockProvider).now()),
      keep: () => keep(text, images, chips),
      onPull: pull != null,
    );
    final gives = adds ? keep : post;

    final switcher = BoxSwitch(
      page: null,
      agent: agent,
      chosen: side,
      onChosen: (to) {
        sides.choose(to);
        // The side its words are on is kept with them.
        if (words.trim().isNotEmpty) sync.typed(box);
      },
    );
    final cancel = Button(
      label: cancelLabel,
      look: ButtonLook.ghost,
      small: true,
      onPressed: () {
        gone();
        focus.unfocus();
        // The phone's sheet goes as it stands.
        if (onDone case final done?) return done();
        folded.value = true;
      },
    );
    if (noting) {
      final waitsForWho = chat == null && pull == null;
      return WordsForGitHub(
        project: null,
        child: NewNoteCard(
          // Another repository's issue has a box of its own: the field holds
          // its words from when it's built.
          key: ValueKey(box),
          page: null,
          draft: box,
          label: null,
          chat: chat,
          going: null,
          agent: agent,
          element: element,
          name: null,
          focus: focus,
          ready: () => true,
          onSend: waitsForWho ? null : note,
          onEnter: firstNote,
          onClose: focus.unfocus,
          edge: kindColourOf(ReviewBox.note, palette),
          actions: [
            PreviewToggle(box: box),
            switcher,
          ],
          preview: previewing ? BoxPreview(box: box) : null,
          typeIn: typeIn,
          footAtRest: onDone != null,
          footGone: folded.value,
          foot: (tools) => CardFoot(
            tools: tools,
            buttons: [
              cancel,
              DraftCommentChip(
                drafted: false,
                asks: DraftCommentChip.replyLabel,
                // With no chat yet, your note asks who answers first.
                onAsk: !tools.written || issue == null
                    ? null
                    : waitsForWho
                    ? () => firstNote(drafts: true)
                    : () => tools.send(
                        (text, images, chips) =>
                            note(text, images, chips, drafts: true),
                      ),
              ),
              Button(
                label: sendNoteLabel,
                look: ButtonLook.ink,
                small: true,
                onPressed: !tools.written || issue == null
                    ? null
                    : waitsForWho
                    ? firstNote
                    : () => tools.send(note),
              ),
            ],
          ),
        ),
      );
    }
    return WordsForGitHub(
      project: project,
      repository: pull?.repository,
      child: NewNoteCard(
        key: ValueKey(box),
        page: null,
        draft: box,
        label: null,
        chat: chat,
        going: null,
        agent: null,
        element: element,
        name: null,
        focus: focus,
        // Read as you press, as the card's own can be pressed just before.
        ready: () => !ref.read(replyPostProvider(box)).holds,
        onSend: keep,
        onCtrlEnter: gives,
        onClose: focus.unfocus,
        hint: hint,
        edge: kindColourOf(ReviewBox.comment, palette),
        actions: [
          PreviewToggle(box: box),
          switcher,
        ],
        preview: previewing ? BoxPreview(box: box) : null,
        noImages: noImagesOnGitHub,
        typeIn: typeIn,
        footAtRest: onDone != null,
        footGone: folded.value,
        foot: (tools) => CardFoot(
          tools: tools,
          // GitHub takes a comment's words alone (S516).
          pictures: false,
          as: switch (_goesAs(ref, project, issue)) {
            // Beside what posts, which adding to a reply doesn't.
            final who? => ShownFade(shown: !adds, child: who),
            null => null,
          },
          buttons: [
            cancel,
            PostReplyButton(
              adds: adds,
              onPressed: going || !tools.written
                  ? null
                  : () => tools.send(gives),
            ),
          ],
        ),
      ),
    );
  }
}

/// [words] of yours on their way to GitHub from [project], drawn as it gets them
/// ([gitHubWordsProvider]); as they are until the server said, and where it
/// can't.
String _drawnOnGitHub(WidgetRef ref, ProjectId project, String words) =>
    gitHubReadsOtherwise(words)
    ? ref.watch(gitHubWordsProvider((project, words))).value ?? words
    : words;

/// Post's card for your reply to project [project]'s issue [number], or for
/// your comment in that pull request's Conversation, [onPull] (A784), as
/// Unposted opens it, whose row shows a line of it alone, of its
/// own [repository], where it's known, whichever the project reads now
/// (github.md, *Post shows what leaves*), as Post review's is ([PostSheet];
/// A725): read again as it opens, the reply's words, as GitHub will draw them,
/// as Preview does ([SaidOnGitHub]; L778);
/// then who it's sent as, and Post reply, which sends it once
/// ([Backend.postIssueReply]) and closes it once GitHub has it, and the box
/// your reply came from to its line ([IssueBoxSide.posted]). One refused, or lost on its way, stays open, saying why in GitHub's words,
/// and reads the sheet again.
class PostReplySheet extends ConsumerWidget {
  const PostReplySheet({
    super.key,
    required this.project,
    required this.number,
    this.repository,
    this.onPull = false,
    required this.close,
  });

  final ProjectId project;
  final int number;
  final String? repository;
  final bool onPull;
  final VoidCallback close;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final backend = ref.read(backendProvider);
    final box = issueReplyBoxOf(
      project,
      repository ?? ref.watch(projectGitHubProvider(project)),
      number,
    );
    final side = ref.read(issueBoxSideProvider(box).notifier);
    return PostSheet<IssuePostSheet>(
      glyph: onPull ? Glyphs.pullRequest : Glyphs.issue,
      titleOf: (_) => 'Post your reply to #$number',
      postLabel: PostReplyButton.label,
      read: () =>
          backend.issuePostSheet(project, number, repository: repository),
      // It sends the one reply its sheet read.
      sends: (_) => true,
      countOf: (_) => 1,
      wordsOf: (sheet) => sheet.words,
      goesAs: (sheet) => (
        login: sheet.login,
        url: keptFaceOf(ref, project, sheet.login),
        label: postedAsLabel(sheet.login),
      ),
      post: (sheet) => backend.postIssueReply(
        project,
        number,
        words: sheet.words,
        repository: repository,
      ),
      onPosted: side.posted,
      close: close,
      body: (sheet, _, _) => [
        PostInset(
          child: DefaultTextStyle.merge(
            style: TextStyle(
              fontSize: FontSizes.s,
              height: 1.45,
              color: palette.ink,
            ),
            child: SaidOnGitHub(
              repository:
                  repository ?? ref.watch(projectGitHubProvider(project)),
              child: DecisionText(sheet.words),
            ),
          ),
        ),
      ],
    );
  }
}
