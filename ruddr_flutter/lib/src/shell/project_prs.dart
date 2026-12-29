import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:url_launcher/url_launcher.dart' show LaunchMode;

import '../backend/backend.dart';
import '../model/project.dart';
import '../model/pull_request.dart';
import '../model/review.dart' show CheckCounts, linesLabel;
import '../model/unposted.dart';
import '../theme/form_factor.dart';
import '../theme/palette.dart';
import '../theme/sizes.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import '../widgets/chips.dart';
import '../widgets/buttons.dart';
import '../widgets/control.dart' show Control;
import '../widgets/github_face.dart';
import '../widgets/glide_list.dart';
import '../widgets/glyph.dart';
import '../widgets/popover.dart';
import '../widgets/shown_fade.dart';
import '../widgets/switch_band.dart';
import '../widgets/view_swap.dart';
import '../widgets/wheel_glide.dart';
import '../widgets/whole_pixels.dart' show PixelLine;
import '../widgets/width_builder.dart';
import 'chat_area.dart' show viewRise;
import 'github_reach.dart';
import 'issue_glance.dart';
import 'issue_view.dart' show IssueOpenedShown, issueOpenedProvider;
import 'kept_follow.dart';
import 'list_groups.dart';
import 'message_text.dart' show gitHubTitleSpans, launchLinkProvider;
import 'ask_agent.dart' show AskAgentButton, AskRowMenu;
import 'chat_menu.dart' show chatActionsProvider;
import 'on_its_way.dart';
import 'project_unposted.dart';
import 'project_work.dart' show WorkChip;
import 'rail_state.dart' show ProjectPage;
import 'time.dart';
import 'unposted_state.dart';

// A project's PRs view (A381; github.md, *PR lanes and a project's PRs*;
// the GitHub page's Collaborators and Community; design page 98): its
// repository's open pull requests in two lanes, each in the GitHub page's
// columns, its pinned first, then your move, then the rest, and its
// upgrades and drafts folded at its end.

/// What project [ProjectId]'s pull requests last told, for the window's
/// life, which its PRs view opens on ([KeptFollow]).
final pullRequestsKeptProvider = Provider<Map<ProjectId, PullRequests>>(
  (_) => {},
);

/// Project [ProjectId]'s open pull requests, read while its PRs view shows
/// (github.md, *Reads and refresh*: a repository's PRs are read when their
/// view opens), what the server last told standing from its first frame:
/// those of the repository the project reads now alone. The project and
/// its pull requests come each on its own, in either order, so those told
/// of the one it read before are none of its, and it waits for its own, as
/// after your pick of your fork's source or your fork ([PullRequests.areOf];
/// A471).
final projectPullRequestsProvider = Provider.autoDispose
    .family<AsyncValue<PullRequests>, ProjectId>((ref, id) {
      final told = ref.watch(pullRequestsToldProvider(id));
      final project = ref.watch(
        projectsProvider.select(
          (projects) =>
              projects.value?.where((each) => each.id == id).firstOrNull,
        ),
      );
      return switch (told.value) {
        final pulls? when project != null && !pulls.areOf(project.gitHub) =>
          const AsyncLoading(),
        _ => told,
      };
    });

/// The pull request that closes an issue of a project, by its number: the
/// first of its PRs' list that does ([projectPullRequestsProvider]), which
/// stands under the issue's head wherever you opened it from (github.md,
/// *An issue, opened*); null for one that none there closes, and until the
/// list is read.
final pullClosingProvider = Provider.autoDispose
    .family<PullRequest?, (ProjectId, int)>((ref, issue) {
      final (project, number) = issue;
      return ref
          .watch(projectPullRequestsProvider(project))
          .value
          ?.rows
          .where((pull) => pull.closes.any((each) => each.number == number))
          .firstOrNull;
    });

/// Project [ProjectId]'s open pull requests as the server tells them, of
/// whichever repository it read ([PullRequests.repository]).
final pullRequestsToldProvider = NotifierProvider.autoDispose
    .family<ProjectPullRequestsFollow, AsyncValue<PullRequests>, ProjectId>(
      ProjectPullRequestsFollow.new,
    );

/// Follows project [key]'s pull requests while something reads them, from
/// what they last told ([pullRequestsKeptProvider]), as a project's work
/// is followed ([KeptFollow]).
class ProjectPullRequestsFollow extends KeptFollow<ProjectId, PullRequests> {
  ProjectPullRequestsFollow(super.key);

  @override
  Map<ProjectId, PullRequests> get kept => ref.read(pullRequestsKeptProvider);

  /// Opened again as the project reads another repository: the server ends
  /// its watch where GitHub refuses the one it read (S673).
  @override
  Stream<PullRequests> follow() {
    ref.watch(projectGitHubProvider(key));
    return ref.watch(backendProvider).watchPullRequests(key);
  }

  /// Its reading ends once the server says it's read, but one that knows
  /// nothing of them yet: the server's refusal after it says why.
  @override
  bool ended(PullRequests value) => value.read && !value.neverRead;
}

/// Which lane project [ProjectId]'s PRs view shows: Collaborators until you
/// switch, kept by the window while it runs.
final pullRequestLaneProvider =
    NotifierProvider.family<PullRequestLaneShown, PullRequestLane, ProjectId>(
      PullRequestLaneShown.new,
    );

/// Switches the lane a project's PRs view shows.
class PullRequestLaneShown extends Notifier<PullRequestLane> {
  PullRequestLaneShown(this.project);

  final ProjectId project;

  @override
  PullRequestLane build() => PullRequestLane.collaborators;

  void show(PullRequestLane lane) => state = lane;
}

/// [lane]'s pull requests among [all], in the order its view lists them
/// (the GitHub page's Collaborators, rules 2 and 7): its [rows], then
/// dependabot's [upgrades] and its [drafts], each folded at its end. Each
/// part lists its pinned first, in the order they were pinned, then those
/// that are your move, Review requested again first, then the rest; within
/// each, the oldest first. A pinned upgrade or draft stands among the
/// pinned at the top, out of its fold, since a pin keeps one in view
/// (A381's round 2 answer).
({List<PullRequest> rows, List<PullRequest> upgrades, List<PullRequest> drafts})
laneRows(List<PullRequest> all, PullRequestLane lane) {
  final rows = <PullRequest>[];
  final upgrades = <PullRequest>[];
  final drafts = <PullRequest>[];
  for (final row in all) {
    if (row.lane != lane) continue;
    if (row.pin != null) {
      rows.add(row);
    } else if (row.dependabot) {
      upgrades.add(row);
    } else if (row.draft) {
      drafts.add(row);
    } else {
      rows.add(row);
    }
  }
  return (
    rows: rows..sort(_inOrder),
    upgrades: upgrades..sort(_inOrder),
    drafts: drafts..sort(_inOrder),
  );
}

/// Whether [a] stands before [b] in their lane ([laneRows]).
int _inOrder(PullRequest a, PullRequest b) {
  switch ((a.pin, b.pin)) {
    case (final a?, final b?) when a != b:
      return a.compareTo(b);
    case (_?, null):
      return -1;
    case (null, _?):
      return 1;
    case _:
  }
  int rank(PullRequest row) => !row.yourMove
      ? 2
      : row.requestedAgain
      ? 0
      : 1;
  final ranked = rank(a).compareTo(rank(b));
  if (ranked != 0) return ranked;
  final older = a.openedAt.compareTo(b.openedAt);
  return older != 0 ? older : a.number.compareTo(b.number);
}

/// [count] as a row's review load says its lines, its thousands apart:
/// 10,096.
String thousandsLabel(int count) {
  final digits = '$count';
  final out = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) out.write(',');
    out.write(digits[i]);
  }
  return out.toString();
}

/// What a row's review load says under its lines (the GitHub page's rule
/// 4): its hand-written files, then its generated code's lines apart, as
/// "17 files · 2 gen." or "1 file".
String loadFilesLabel(PullRequest row) => [
  '${row.files} ${row.files == 1 ? 'file' : 'files'}',
  if (row.generatedLines > 0) '${linesLabel(row.generatedLines)} gen.',
].join(' · ');

/// What a lane's upgrades fold says after how many it holds, with how many
/// of them fail CI (github.md, *dependabot's upgrades fold*): "by
/// dependabot · both fail CI".
String upgradesInfo(List<PullRequest> upgrades) {
  final failing = [
    for (final row in upgrades)
      if (row.failedChecks > 0) row,
  ].length;
  final fail = switch (failing) {
    0 => 'none fail CI',
    2 when upgrades.length == 2 => 'both fail CI',
    1 => '1 fails CI',
    _ => '$failing fail CI',
  };
  return ', by dependabot · $fail';
}

/// How many days [row] has been open at [now], as its Age says it.
int ageOf(PullRequest row, DateTime now) => now.difference(row.openedAt).inDays;

/// Project [project]'s PRs view's switch, beside its heading, or in a band
/// of its own over its lane where its head can't hold it (A385): its lanes,
/// Collaborators then Community, each with how many it holds, its folds'
/// included (design page 98), the rail's tabs (look.md, *Tabs*); on the
/// phone across the whole width ([fill]; design page 116). Then Unposted,
/// with how many wait there, while something does ([unposted]; page 122;
/// A398).
class PullRequestLaneSwitch extends ConsumerWidget {
  const PullRequestLaneSwitch({
    super.key,
    required this.project,
    this.unposted = UnpostedTab.none,
    this.fill = false,
  });

  final ProjectId project;

  /// Unposted after its lanes ([useUnpostedTab]).
  final UnpostedTab unposted;

  /// Whether its tabs fill the width they're given: its lanes each as wide,
  /// and with Unposted, each as wide as its words need (page 122's phone).
  final bool fill;

  /// How wide project [project]'s switch stands in [context]'s type, each
  /// tab saying how many its lane holds as [ref] reads them: with its tabs'
  /// sides whole, and at its least, their sides narrowed as far as a picker
  /// short of room narrows them (look.md, *Tabs*), as a head lays out what
  /// stands beside it.
  static ({double whole, double least}) widthsIn(
    BuildContext context,
    WidgetRef ref,
    ProjectId project, {
    UnpostedTab unposted = UnpostedTab.none,
  }) {
    final tabs = _tabs(
      context,
      _sizesIn(ref, project),
      unposted,
      PullRequestLane.collaborators,
      onChosen: (_) {},
    );
    return (
      whole: tabs.wholeWidthIn(context),
      least: tabs.leastWidthIn(context),
    );
  }

  /// How many pull requests each of project [project]'s lanes holds, as
  /// [ref] watches them: a record, equal while its counts are, so that a
  /// row's pin or CI changing leaves the switch be.
  static ({int collaborators, int community}) _sizesIn(
    WidgetRef ref,
    ProjectId project,
  ) => ref.watch(
    projectPullRequestsProvider(project).select((read) {
      var collaborators = 0;
      var community = 0;
      for (final row in read.value?.rows ?? const <PullRequest>[]) {
        switch (row.lane) {
          case PullRequestLane.collaborators:
            collaborators++;
          case PullRequestLane.community:
            community++;
        }
      }
      return (collaborators: collaborators, community: community);
    }),
  );

  /// Its tabs, each saying how many its lane holds, [sizes], then
  /// Unposted, null among them, while it [unposted] stands; [chosen]
  /// raised, a click on one [onChosen].
  static Tabs<PullRequestLane?> _tabs(
    BuildContext context,
    ({int collaborators, int community}) sizes,
    UnpostedTab unposted,
    PullRequestLane? chosen, {
    required ValueChanged<PullRequestLane?> onChosen,
    bool fill = false,
  }) => Tabs<PullRequestLane?>(
    fill: fill && !unposted.stands,
    fillsByWords: fill && unposted.stands,
    values: [...PullRequestLane.values, if (unposted.stands) null],
    chosen: chosen,
    labelOf: (lane) => lane?.label ?? UnpostedTab.label,
    sizeOf: (lane) => switch (lane) {
      PullRequestLane.collaborators => sizes.collaborators,
      PullRequestLane.community => sizes.community,
      null => unposted.count,
    },
    comesOf: (lane) => lane == null ? unposted.comes : 1,
    onChosen: onChosen,
    height: Tabs.heightOn(context),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) => _tabs(
    context,
    _sizesIn(ref, project),
    unposted,
    ref.watch(unpostedShownProvider((project, UnpostedKind.review)))
        ? null
        : ref.watch(pullRequestLaneProvider(project)),
    onChosen: (lane) {
      final chosen = ref.read(
        unpostedChosenProvider((project, UnpostedKind.review)).notifier,
      );
      if (lane == null) return chosen.show();
      chosen.leave();
      ref.read(pullRequestLaneProvider(project).notifier).show(lane);
    },
    fill: fill,
  );
}

/// [project]'s open pull requests in the lane its switch shows
/// ([PullRequestLaneSwitch]), the other lane fading in as another view
/// does (motion.md, *Another view fades in*): one to its right, forward,
/// from below, and one to its left, back, from above; or under Unposted, a
/// further tab, your reviews that wait for Post ([UnpostedList]; design page
/// 122; A398), the lane you were on back in its place once the last goes.
class ProjectPullRequests extends HookConsumerWidget {
  const ProjectPullRequests({
    super.key,
    required this.project,
    this.switchOver = false,
  });

  final Project project;

  /// Whether its lanes' switch stands over them, in a band of its own
  /// ([SwitchBand]) on their rows' edge, as where its view's header can't
  /// hold it beside its heading (A385), and on the phone, whose app bar
  /// holds none (A472).
  final bool switchOver;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lane = ref.watch(pullRequestLaneProvider(project.id));
    final phone = FormFactor.of(context) == FormFactor.phone;
    final of = (project.id, UnpostedKind.review);
    final unposted = useUnpostedShown(ref, of);
    final tab = useUnpostedTab(context, ref, of);
    final at = unposted ? PullRequestLane.values.length : lane.index;
    final was = useRef(at);
    final forward = at >= was.value;
    was.value = at;
    final rows = UnpostedPost(
      project: project.id,
      builder: (context, post) => ViewSwap(
        rise: forward ? viewRise : -viewRise,
        child: unposted
            ? UnpostedList(
                key: const ValueKey(#unposted),
                project: project,
                kind: UnpostedKind.review,
                sides: _Lane._sidesOf(context),
                onPost: post,
              )
            : _Lane(key: ValueKey(lane), project: project, lane: lane),
      ),
    );
    // An issue a row closes opens at a glance over the lane (A397), and on
    // the phone on its own screen (A473).
    final lanes = IssueGlanceScope(
      project: project.id,
      child: phone
          ? rows
          : Stack(
              fit: StackFit.expand,
              children: [
                rows,
                IssueGlanceOver(project: project.id),
              ],
            ),
    );
    if (!switchOver) return lanes;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SwitchBand(
          side: _Lane.rowsSideOf(context),
          child: PullRequestLaneSwitch(
            project: project.id,
            unposted: tab,
            fill: phone,
          ),
        ),
        Expanded(child: lanes),
      ],
    );
  }
}

/// The columns of a lane's rows and of its head (the GitHub page's
/// `.prl.pa`): its author's face (github-prs/p1 A), the pull request,
/// whose move, [move] wide, its review load, [load] wide, its CI and its
/// age, [gap] apart. Short of room, CI gives way first, then Review load,
/// once the pull request would be narrower than whose move; the face, the
/// pull request, whose move and the age stay (A381's round 2 answer).
/// Shorter still, the pull request keeps whose move's width, and whose
/// move gives up the rest, down to its tag's dot (A381's round 3 answer).
@immutable
class LaneColumns {
  const LaneColumns({
    this.move = moveWidth,
    required this.load,
    required this.ci,
  });

  /// The columns of a lane's rows [width] wide inside their sides, whose
  /// widest review load is [loads] wide: Review load as wide as that, from
  /// [leastLoad] up, the pull request giving it the room, then CI and
  /// Review load given way as the pull request would be narrower than
  /// [moveWidth], then whose move narrowed, down to [MoveTag.leastWidth],
  /// so that the pull request keeps [moveWidth].
  factory LaneColumns.of(double width, {required double loads}) {
    final load = math.max(leastLoad, loads);
    // The pull request's room with the columns given.
    double left({required bool ci, required bool load}) =>
        width -
        faceWidth -
        moveWidth -
        ageWidth -
        (ci ? ciWidth + gap : 0) -
        (load ? loadWidth(loads) + gap : 0) -
        3 * gap;
    if (left(ci: true, load: true) >= moveWidth) {
      return LaneColumns(load: load, ci: true);
    }
    if (left(ci: false, load: true) >= moveWidth) {
      return LaneColumns(load: load, ci: false);
    }
    // The pull request keeps whose move's width, and whose move takes
    // what's left of its own, which is the pull request's room were whose
    // move whole.
    return LaneColumns(
      move: left(ci: false, load: false).clamp(MoveTag.leastWidth, moveWidth),
      load: null,
      ci: false,
    );
  }

  static const faceWidth = 24.0;
  static const moveWidth = 168.0;
  static const leastLoad = 80.0;
  static const ciWidth = 178.0;
  static const ageWidth = 40.0;
  static const gap = 12.0;

  /// The room at a row's sides.
  static const side = 8.0;

  /// Review load's width for a lane whose widest is [loads].
  static double loadWidth(double loads) => math.max(leastLoad, loads);

  /// Whose move's width: [moveWidth], or less once the pull request would
  /// be narrower.
  final double move;

  /// Review load's width; null once it has given way.
  final double? load;

  /// Whether CI shows, or has given way.
  final bool ci;

  /// [face], [pullRequest], [move], [load], [ci] and [age] in their
  /// columns, those given way left out.
  Widget row({
    required Widget face,
    required Widget pullRequest,
    required Widget move,
    required Widget load,
    required Widget ci,
    required Widget age,
  }) {
    final loadWidth = this.load;
    return Row(
      spacing: gap,
      children: [
        SizedBox(width: faceWidth, child: face),
        Expanded(child: pullRequest),
        SizedBox(width: this.move, child: move),
        if (loadWidth != null) SizedBox(width: loadWidth, child: load),
        if (this.ci) SizedBox(width: ciWidth, child: ci),
        SizedBox(
          width: ageWidth,
          child: Align(alignment: Alignment.centerRight, child: age),
        ),
      ],
    );
  }

  @override
  bool operator ==(Object other) =>
      other is LaneColumns &&
      other.move == move &&
      other.load == load &&
      other.ci == ci;

  @override
  int get hashCode => Object.hash(move, load, ci);
}

/// The hairline under a lane's pinned rows (page 98's `.pr-sep`; n11): the
/// kit's line, across the lane from its rows' faces to as far in on their
/// other side.
class _PinnedEnd extends StatelessWidget {
  const _PinnedEnd({super.key});

  @override
  Widget build(BuildContext context) => PixelLine(
    margin: const EdgeInsets.symmetric(
      vertical: 4,
      horizontal: LaneColumns.side,
    ),
    color: Palette.of(context).line,
  );
}

/// One lane of [project]'s pull requests ([laneRows]): the columns' names,
/// its rows, then its upgrades' fold and its drafts', each opening its rows
/// downward from it and folding them back (motion.md, *Lists*). A row
/// pinned or unpinned glides to its place, and a hairline parts the pinned
/// rows from what follows them, none when every row or none is pinned
/// (page 98's n11), opening in and folding away as pins come and go. Once its
/// reading ended with none in the lane, the face that waited rests over No
/// open PRs and the repository it read, until one comes (page 115; A470).
/// With GitHub out of reach, a line over its rows, or its face, says since
/// when they stand, as the issues' tabs' does ([GitHubOutOfReach]; S672);
/// with none ever read, it says it couldn't read them, with Try again.
class _Lane extends HookConsumerWidget {
  const _Lane({super.key, required this.project, required this.lane});

  final Project project;
  final PullRequestLane lane;

  /// The room at the lane's sides, which on the phone stands its rows'
  /// faces where every list there stands its own (design page 116).
  static double _sidesOf(BuildContext context) =>
      FormFactor.of(context) == FormFactor.phone
      ? Sizes.phone.rowPadding.left - LaneColumns.side
      : 12;

  /// How far in from the lane's sides its rows stand their faces, and its
  /// head its columns' names.
  static double rowsSideOf(BuildContext context) =>
      _sidesOf(context) + LaneColumns.side;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final read = ref.watch(projectPullRequestsProvider(project.id));
    final pulls = read.value;
    final all = pulls?.rows ?? const <PullRequest>[];
    final (:rows, :upgrades, :drafts) = laneRows(all, lane);
    final upgradesOpen = useState(false);
    final draftsOpen = useState(false);
    final phone = FormFactor.of(context) == FormFactor.phone;
    // Its widest review load, folded rows' too, so that opening a fold
    // leaves the columns be.
    final scaler = MediaQuery.textScalerOf(context);
    final loads = useMemoized(
      () => phone
          ? 0.0
          : PullRequestTile.loadsWidthOf(context, [
              ...rows,
              ...upgrades,
              ...drafts,
            ]),
      [all, lane, scaler, phone],
    );
    final now = useTime(ref.watch(clockProvider), (now) {
      DateTime? soonest;
      for (final row in all) {
        final next = row.openedAt.add(Duration(days: ageOf(row, now) + 1));
        if (soonest == null || next.isBefore(soonest)) soonest = next;
      }
      return soonest;
    });
    final held = rows.length + upgrades.length + drafts.length;
    // Whether a reading ended with none in the lane. One read again, as when
    // the view opens again, says so still until a pull request comes or the
    // reading fails (loading.md: a view opened before shows what it had).
    // Another repository read, as your pick of your fork's source or your
    // fork, is read anew: its wait, never the last one's none (A471).
    final noneOf = useRef<({String? repository})?>(null);
    final its = (repository: project.gitHub);
    final none =
        pulls != null &&
        pulls.everRead &&
        held == 0 &&
        (pulls.read || noneOf.value == its);
    noneOf.value = none ? its : null;
    // Nothing in the lane yet, and the reading not ended: no empty lane
    // before the server knows, but the view's wait in its place, as Work's
    // (loading.md, *No empty state before the view knows*; S159).
    final failed = "Couldn't read ${project.name}'s PRs";
    final readAgain = ref
        .read(pullRequestsToldProvider(project.id).notifier)
        .readAgain;
    final wait = held > 0
        ? null
        : none
        ? ViewNone('No open PRs', where: project.gitHub)
        : pulls != null && pulls.neverRead
        ? ViewFailed(failed, why: GitHubOutOfReach.why, again: readAgain)
        : waitOf(
            pulls == null ? read : const AsyncLoading<PullRequests>(),
            reading: "Reading ${project.name}'s PRs",
            failed: failed,
            again: readAgain,
          );
    final sides = _sidesOf(context);
    // Under the phone's switch, which keeps its own room.
    final padding = EdgeInsets.fromLTRB(sides, phone ? 0 : 6, sides, 24);
    // Its pinned rows stand first ([laneRows]).
    final pinned = rows.where((row) => row.pin != null).length;
    Widget tile(PullRequest row, LaneColumns? columns) => PullRequestTile(
      key: ValueKey(('pr', row.number)),
      row: row,
      columns: columns,
      now: now,
      onPin: (ref) => ref
          .read(backendProvider)
          .pinPullRequest(project.id, row.number, pinned: row.pin == null),
      // Its page on GitHub, in the browser, as a posted note's opens.
      onGitHub: switch (project.gitHub) {
        final repository? => (ref) => unawaited(
          ref.read(launchLinkProvider)(
            pullOnGitHub(repository, row.number),
            mode: LaunchMode.externalApplication,
          ),
        ),
        null => null,
      },
      // Its review where the lane was, yours alone until an agent joins
      // (github-prs/p3 A).
      onOpen: () =>
          ref.read(chatActionsProvider).reviewPull(project.id, row.number),
      ask: ({onOpen, openOn}) => AskAgentButton(
        project: project.id,
        number: row.number,
        onOpen: onOpen,
        openOn: openOn,
        // Its sheet alone, asked for by the row's menu on the phone.
        button: openOn == null ? null : (_) => const SizedBox.shrink(),
      ),
    );
    Widget fold(
      String key, {
      required String label,
      required String info,
      required ValueNotifier<bool> open,
    }) => Padding(
      key: ValueKey(key),
      padding: EdgeInsets.fromLTRB(
        (phone ? PullRequestTile.phoneFace : LaneColumns.faceWidth) +
            LaneColumns.gap,
        5,
        0,
        5,
      ),
      child: GroupRow(
        label: label,
        info: info,
        joins: true,
        open: open.value,
        onTap: () => open.value = !open.value,
      ),
    );
    return WaitsFor(
      wait: wait,
      frame: (face) => UnderGitHubReach(
        since: pulls?.outOfReachSince,
        padding: padding,
        face: face,
      ),
      builder: (context) => Semantics(
        container: true,
        label: "The project's PRs",
        child: WidthBuilder(
          builder: (context, width) {
            final columns = phone
                ? null
                : LaneColumns.of(
                    width - 2 * sides - 2 * LaneColumns.side,
                    loads: loads,
                  );
            return GlideScrollView.slivers(
              padding: padding,
              slivers: [
                if (columns != null)
                  SliverToBoxAdapter(child: _ColumnsHead(columns: columns)),
                GlideList(
                  children: [
                    if (pulls?.outOfReachSince case final since?)
                      GitHubOutOfReach(
                        key: const ValueKey(#outOfReach),
                        since: since,
                      ),
                    for (final (index, row) in rows.indexed) ...[
                      tile(row, columns),
                      if (index == pinned - 1 && pinned < held)
                        const _PinnedEnd(key: ValueKey(#pinnedEnd)),
                    ],
                    if (upgrades.isNotEmpty) ...[
                      fold(
                        'upgrades',
                        label:
                            '${upgrades.length} '
                            '${upgrades.length == 1 ? 'upgrade' : 'upgrades'}',
                        info: upgradesInfo(upgrades),
                        open: upgradesOpen,
                      ),
                      if (upgradesOpen.value)
                        for (final row in upgrades) tile(row, columns),
                    ],
                    if (drafts.isNotEmpty) ...[
                      fold(
                        'drafts',
                        label:
                            '${drafts.length} '
                            '${drafts.length == 1 ? 'draft' : 'drafts'}',
                        info: ', never your move until marked ready',
                        open: draftsOpen,
                      ),
                      if (draftsOpen.value)
                        for (final row in drafts) tile(row, columns),
                    ],
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// The names of a lane's columns over its rows (the GitHub page's
/// `.col-h`), the last at its column's end.
class _ColumnsHead extends StatelessWidget {
  const _ColumnsHead({required this.columns});

  final LaneColumns columns;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      LaneColumns.side,
      10,
      LaneColumns.side,
      6,
    ),
    child: columns.row(
      face: const SizedBox.shrink(),
      pullRequest: const ColumnName('Pull request'),
      move: const ColumnName('Whose move'),
      load: const ColumnName('Review load'),
      ci: const ColumnName('CI'),
      age: const ColumnName('Age'),
    ),
  );
}

/// A column's name over a list's rows, as a PRs' lane and the Issues view
/// name theirs: small and muted, ending in … as its column narrows, as
/// whose move does.
class ColumnName extends StatelessWidget {
  const ColumnName(this.words, {super.key});

  final String words;

  @override
  Widget build(BuildContext context) => Text(
    words,
    maxLines: 1,
    softWrap: false,
    overflow: TextOverflow.ellipsis,
    style: TextStyle(fontSize: FontSizes.xs, color: Palette.of(context).ink3),
  );
}

/// A pull request's row (the GitHub page's `.pr`): its author's face
/// (github-prs/p1 A); its title, a draft's lighter, and under it its
/// number, its author, you for yours, its pin once pinned, a badge for each
/// issue it closes (github-prs/p2 B) and your review, pending; its tag, in
/// amber while it's your move; its review load, its hand-written lines, a +
/// where GitHub left some uncounted, and its files with its generated
/// lines apart; its CI, Passed with its checks, the first that failed with
/// how many of how many, or No checks; and how many days it's been open,
/// in its lane's [columns]. Its hover shows Ask an agent, [ask], then Pin,
/// or Unpin once pinned, then GitHub's door, [onGitHub], over its end (p1
/// A; github.md, *The row's hover holds Ask an agent*), standing while Ask
/// an agent's sheet is open. A
/// click on it opens its review, [onOpen] (github-prs/p3 A).
///
/// On the phone, with no [columns], it says the same in three lines (design
/// page 116; github.md, *Pull requests on the phone*): its title and its
/// age; its byline and its checks on one line ([ChecksLine]); its tag, and
/// its review load on one line; and your review, pending, on a line under
/// them. A long press opens what its hover holds, in
/// a sheet ([AskRowMenu]), which can outlast it: so what it does, it does by
/// the [WidgetRef] it's given ([RightClickMenu]).
class PullRequestTile extends HookConsumerWidget {
  const PullRequestTile({
    super.key,
    required this.row,
    this.columns,
    required this.now,
    required this.onPin,
    this.onGitHub,
    this.onOpen,
    this.ask,
  });

  final PullRequest row;

  /// Its lane's columns; null on the phone, where it stands in lines.
  final LaneColumns? columns;
  final DateTime now;
  final void Function(WidgetRef ref) onPin;
  final VoidCallback? onOpen;

  /// Opens it on GitHub; null where its project names no repository.
  final void Function(WidgetRef ref)? onGitHub;

  /// Its Ask an agent, given what to tell as its sheet opens and closes;
  /// or, given what it opens on, its sheet alone, for the phone's menu.
  final Widget Function({ValueChanged<bool>? onOpen, Object? openOn})? ask;

  /// How big its author's face is on the phone (page 116's `.ppr .gav`).
  static const phoneFace = 28.0;

  /// Its review load's lines' type, and its files'.
  static TextStyle _linesStyle(Palette palette) => TextStyle(
    fontFamily: Fonts.mono,
    fontFeatures: const [FontFeature.tabularFigures()],
    fontSize: 12.5,
    fontWeight: FontWeight.w500,
    color: palette.ink,
  );
  static TextStyle _filesStyle(Palette palette) =>
      TextStyle(fontSize: FontSizes.xs, color: palette.ink3);

  /// [row]'s review load's lines, a + where GitHub left some uncounted.
  static String _linesOf(PullRequest row) =>
      '${thousandsLabel(row.lines)}${row.uncounted ? '+' : ''}';

  /// How wide the widest review load of [rows] is drawn in [context], of
  /// its lines' and its files' words.
  static double loadsWidthOf(BuildContext context, List<PullRequest> rows) {
    final palette = Palette.of(context);
    final type = DefaultTextStyle.of(context).style;
    final painter = TextPainter(
      maxLines: 1,
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    );
    var widest = 0.0;
    for (final row in rows) {
      for (final (words, style) in [
        (_linesOf(row), _linesStyle(palette)),
        (loadFilesLabel(row), _filesStyle(palette)),
      ]) {
        painter
          ..text = TextSpan(text: words, style: type.merge(style))
          ..layout();
        widest = math.max(widest, painter.width);
      }
    }
    painter.dispose();
    return widest.ceilToDouble();
  }

  /// It in three lines, on the phone.
  Widget _inLines(BuildContext context) {
    final palette = Palette.of(context);
    return RightClickMenu(
      enabled: FormFactor.of(context) == FormFactor.phone,
      menu: (context, ref, asked) => AskRowMenu(
        openOn: asked,
        title: '#${row.number} · ${row.byYou ? 'you' : row.author}',
        under: TextSpan(
          children: gitHubTitleSpans(
            row.title,
            palette: palette,
            fontSize: SheetTitle.underSize,
          ),
        ),
        items: [
          (
            glyph: Glyphs.pin,
            label: row.pin == null ? 'Pin' : 'Unpin',
            onTap: () => onPin(ref),
          ),
        ],
        onGitHub: switch (onGitHub) {
          final open? => () => open(ref),
          null => null,
        },
        ask: switch (ask) {
          final ask? => (openOn) => ask(openOn: openOn),
          null => null,
        },
      ),
      child: ListRowGround(
        padding: const EdgeInsets.symmetric(
          horizontal: LaneColumns.side,
          vertical: 10,
        ),
        onTap: onOpen ?? () {},
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: LaneColumns.gap,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: GitHubFace(
                login: row.author,
                url: row.avatarUrl,
                size: phoneFace,
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 5,
                children: [
                  Row(
                    spacing: 10,
                    children: [
                      Expanded(child: _Title(row)),
                      _Age(row: row, now: now),
                    ],
                  ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 10,
                    children: [
                      Expanded(
                        child: PullRequestByline(row: row, now: now),
                      ),
                      ChecksLine(row: row),
                    ],
                  ),
                  // Its load goes under its tag where they don't both fit,
                  // as in a larger type.
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 10,
                    runSpacing: 2,
                    children: [
                      MoveTag(
                        words: row.move,
                        yours: row.yourMove,
                        flush: true,
                      ),
                      Text(
                        loadLineOf(row),
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFeatures: const [FontFeature.tabularFigures()],
                          fontSize: _phoneText,
                          color: palette.ink3,
                        ),
                      ),
                    ],
                  ),
                  if (row.reviewPending)
                    const ReviewPendingMark(
                      style: TextStyle(fontSize: _phoneText),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// [row]'s review load on one line, on the phone: its lines, then its
  /// files, as "10,096 lines, 593 files".
  static String loadLineOf(PullRequest row) =>
      '${_linesOf(row)} ${row.lines == 1 ? 'line' : 'lines'}, '
      '${loadFilesLabel(row)}';

  /// How far its hover's actions stand from its end, and the room their
  /// ground keeps before them (the GitHub page's `.acts`).
  static const _actionsEnd = 6.0;
  static const _actionsRoom = 12.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final hovered = useState(false);
    final asking = useState(false);
    final pinned = row.pin != null;
    final columns = this.columns;
    if (columns == null) return _inLines(context);
    return ListRowGround(
      padding: const EdgeInsets.symmetric(
        horizontal: LaneColumns.side,
        vertical: 5,
      ),
      minHeight: 48,
      onHover: (over) => hovered.value = over,
      onTap: onOpen ?? () {},
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          columns.row(
            face: Center(
              child: GitHubFace(
                login: row.author,
                url: row.avatarUrl,
                size: LaneColumns.faceWidth,
              ),
            ),
            pullRequest: _TitleLines(row: row, now: now),
            move: Align(
              alignment: Alignment.centerLeft,
              child: MoveTag(words: row.move, yours: row.yourMove),
            ),
            load: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Text(_linesOf(row), maxLines: 1, style: _linesStyle(palette)),
                Text(
                  loadFilesLabel(row),
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: _filesStyle(palette),
                ),
              ],
            ),
            ci: _Checks(row: row),
            age: _Age(row: row, now: now),
          ),
          // Over its end, on its hover's ground, so that what it covers
          // doesn't show through.
          Positioned(
            top: 0,
            bottom: 0,
            right: _actionsEnd - LaneColumns.side,
            child: ShownFade(
              shown: hovered.value || asking.value,
              // Hidden, built as nothing: the lane narrows to nothing as a
              // review takes the window (github-prs/p3 A).
              rest: const SizedBox.shrink(),
              child: Container(
                // Over the whole of its age and the room before it, so
                // that none of its figures shows from under it.
                constraints: const BoxConstraints(
                  minWidth:
                      LaneColumns.ageWidth +
                      LaneColumns.gap +
                      LaneColumns.side -
                      _actionsEnd,
                ),
                padding: const EdgeInsets.only(left: _actionsRoom),
                alignment: Alignment.centerRight,
                color: Color.alphaBlend(palette.hover, palette.page),
                // Cut at the row's start while the lane narrows under a
                // review taking the window, as they fade, never pressed
                // into less room than they take.
                child: UnconstrainedBox(
                  alignment: Alignment.centerRight,
                  constrainedAxis: Axis.vertical,
                  clipBehavior: Clip.hardEdge,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 4,
                    children: [
                      ?ask?.call(onOpen: (open) => asking.value = open),
                      IconButtonGhost(
                        glyph: Glyphs.pin,
                        label: pinned ? 'Unpin' : 'Pin',
                        onPressed: () => onPin(ref),
                      ),
                      if (onGitHub case final open?)
                        IconButtonGhost(
                          glyph: Glyphs.external,
                          label: 'Open on GitHub',
                          onPressed: () => open(ref),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// How many days a row's been open, as its Age says it.
class _Age extends StatelessWidget {
  const _Age({required this.row, required this.now});

  final PullRequest row;
  final DateTime now;

  @override
  Widget build(BuildContext context) => Text(
    '${ageOf(row, now)} d',
    maxLines: 1,
    style: TextStyle(
      fontFamily: Fonts.mono,
      fontFeatures: const [FontFeature.tabularFigures()],
      fontSize: FormFactor.of(context) == FormFactor.phone ? 12.5 : 12,
      color: Palette.of(context).ink3,
    ),
  );
}

/// A row's title, a draft's in the lighter weight and ink
/// (the GitHub page's `.pr-t`).
class _Title extends StatelessWidget {
  const _Title(this.row);

  final PullRequest row;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final size = Sizes.of(context).rowName;
    return Text.rich(
      TextSpan(
        children: gitHubTitleSpans(row.title, palette: palette, fontSize: size),
      ),
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: size,
        fontWeight: row.draft ? FontWeight.w400 : FontWeight.w500,
        color: row.draft ? palette.ink2 : palette.ink,
      ),
    );
  }
}

/// A row's title over its byline ([PullRequestByline]).
class _TitleLines extends StatelessWidget {
  const _TitleLines({required this.row, required this.now});

  final PullRequest row;
  final DateTime now;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 2,
    children: [
      _Title(row),
      PullRequestByline(row: row, now: now),
    ],
  );
}

/// The type of a row's second and third lines on the phone, but for its tag
/// (page 116's `.ppr .p2`, `.pl`).
const _phoneText = 13.0;

/// The line under a row's title: its number, its author, you for yours,
/// its pin once pinned ([PinnedMark]), a badge for each issue it closes
/// ([IssueBadge]) and your review, pending. Short of room, its number and
/// author end in … first, down to its number; then each piece that doesn't
/// fit beside them, its pin, a badge or your review, goes whole to a line
/// under them, so that the row grows only then, and each badge still takes
/// the pointer (github-prs/p1 A and p2 B; A381's round 3 answer). On the
/// phone your review, pending, has a line of its own under the row's three.
class PullRequestByline extends StatelessWidget {
  const PullRequestByline({super.key, required this.row, required this.now});

  final PullRequest row;
  final DateTime now;

  /// The room before its pin, and between two of its badges.
  static const _pinGap = 6.0;
  static const _badgesGap = 4.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final phone = FormFactor.of(context) == FormFactor.phone;
    final style = TextStyle(
      fontSize: phone ? _phoneText : FontSizes.s,
      color: palette.ink3,
    );
    final number = TextSpan(
      text: '#${row.number}',
      style: TextStyle(
        fontFamily: Fonts.mono,
        fontSize: phone ? 12.5 : 12,
        fontWeight: FontWeight.w500,
        color: palette.ink2,
      ),
    );
    // Its number and …, the narrowest its lead goes.
    final painter = TextPainter(
      text: TextSpan(
        style: DefaultTextStyle.of(context).style.merge(style),
        children: [
          number,
          const TextSpan(text: '…'),
        ],
      ),
      maxLines: 1,
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final leastLead = painter.width.ceilToDouble();
    painter.dispose();
    Text dot() => Text(' · ', maxLines: 1, style: style);
    final pieces = <(Widget, {bool separator})>[
      if (row.pin != null) ...[
        (const SizedBox(width: _pinGap), separator: true),
        (const PinnedMark(), separator: false),
      ],
      for (final (index, issue) in row.closes.indexed) ...[
        (
          index == 0 ? dot() : const SizedBox(width: _badgesGap),
          separator: true,
        ),
        (IssueBadge(issue: issue, pull: row, now: now), separator: false),
      ],
      if (row.reviewPending && !phone) ...[
        (dot(), separator: true),
        (ReviewPendingMark(style: style), separator: false),
      ],
    ];
    return _BylineFlow(
      leastLead: leastLead,
      separators: [for (final (_, :separator) in pieces) separator],
      children: [
        Text.rich(
          TextSpan(
            children: [
              number,
              TextSpan(text: ' · ${row.byYou ? 'you' : row.author}'),
            ],
          ),
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.ellipsis,
          style: style,
        ),
        for (final (piece, separator: _) in pieces) piece,
      ],
    );
  }
}

/// Your review of a row's pull request, begun and not posted (github.md,
/// *Left unposted, the row reads "your review, pending"*), after its pencil,
/// in [style], its words in the second ink.
class ReviewPendingMark extends StatelessWidget {
  const ReviewPendingMark({super.key, required this.style});

  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.only(right: 4),
          child: Glyph(Glyphs.edit, size: 12, color: palette.ink3),
        ),
        Flexible(
          child: Text(
            'your review, pending',
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            style: style.copyWith(color: palette.ink2),
          ),
        ),
      ],
    );
  }
}

/// A byline's lead, then its pieces, as [PullRequestByline] lays them out:
/// the pieces in order, each whole, on the lead's line while they fit
/// beside it, the lead ending in … first, down to [leastLead]; the rest on
/// lines under it, each as full as it holds, centred on its line. A
/// separator, as a · or the room between two badges, goes with the piece
/// after it, and stands at no line's start under the first. No row of the
/// app's lays out so: a [Row] cuts what doesn't fit, and a [Wrap] would
/// send a piece down before its lead gave way.
class _BylineFlow extends MultiChildRenderObjectWidget {
  const _BylineFlow({
    required this.leastLead,
    required this.separators,
    required super.children,
  });

  final double leastLead;

  /// Which of its children after the lead are separators.
  final List<bool> separators;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderBylineFlow(leastLead, separators);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderBylineFlow renderObject,
  ) {
    renderObject
      ..leastLead = leastLead
      ..separators = separators;
  }
}

class _BylineData extends ContainerBoxParentData<RenderBox> {
  /// Whether it shows: a separator that would start a line doesn't.
  bool shown = true;
}

/// Where [_RenderBylineFlow] lays a child: its line, and how far along it.
typedef _Placed = ({RenderBox child, Size size, int line, double x});

class _RenderBylineFlow extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _BylineData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _BylineData> {
  _RenderBylineFlow(this._leastLead, this._separators);

  double _leastLead;
  set leastLead(double value) {
    if (value == _leastLead) return;
    _leastLead = value;
    markNeedsLayout();
  }

  List<bool> _separators;
  set separators(List<bool> value) {
    if (listEquals(value, _separators)) return;
    _separators = value;
    markNeedsLayout();
  }

  /// The room between its lines, as between a row's title and its byline.
  static const _lineGap = 2.0;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _BylineData) child.parentData = _BylineData();
  }

  /// Its children laid out [constraints] allow, and where each goes, the
  /// separators that would start a line left out; laid out for real
  /// unless [dry].
  (List<_Placed>, Size) _flow(BoxConstraints constraints, {required bool dry}) {
    final width = constraints.maxWidth;
    final children = getChildrenAsList();
    if (children.isEmpty) return (const [], constraints.smallest);
    Size lay(RenderBox child, double maxWidth) {
      final loose = BoxConstraints(maxWidth: maxWidth);
      if (dry) return child.getDryLayout(loose);
      child.layout(loose, parentUsesSize: true);
      return child.size;
    }

    final lead = children.first;
    final rest = children.sublist(1);
    final sizes = [for (final child in rest) lay(child, width)];
    // Each piece with its separator before it, by their places in [rest].
    final units = <({int? separator, int piece})>[];
    int? separator;
    for (var at = 0; at < rest.length; at++) {
      if (at < _separators.length && _separators[at]) {
        separator = at;
      } else {
        units.add((separator: separator, piece: at));
        separator = null;
      }
    }
    double whole(({int? separator, int piece}) unit) =>
        (unit.separator == null ? 0 : sizes[unit.separator!].width) +
        sizes[unit.piece].width;
    // As many as fit beside the lead at its narrowest stay on its line.
    final natural = lead.getMaxIntrinsicWidth(double.infinity);
    final least = math.min(natural, _leastLead);
    var beside = 0;
    var used = 0.0;
    while (beside < units.length &&
        least + used + whole(units[beside]) <= width) {
      used += whole(units[beside]);
      beside++;
    }
    final placed = <_Placed>[];
    final leadSize = lay(lead, math.max(0, math.min(natural, width - used)));
    placed.add((child: lead, size: leadSize, line: 0, x: 0));
    var line = 0;
    var x = leadSize.width;
    for (final (at, unit) in units.indexed) {
      final down = at >= beside;
      if (down && (line == 0 || x + whole(unit) > width && x > 0)) {
        line++;
        x = 0;
      }
      if (unit.separator case final separator? when x > 0) {
        placed.add((
          child: rest[separator],
          size: sizes[separator],
          line: line,
          x: x,
        ));
        x += sizes[separator].width;
      }
      placed.add((
        child: rest[unit.piece],
        size: sizes[unit.piece],
        line: line,
        x: x,
      ));
      x += sizes[unit.piece].width;
    }
    final heights = List.filled(line + 1, 0.0);
    final widths = List.filled(line + 1, 0.0);
    for (final each in placed) {
      heights[each.line] = math.max(heights[each.line], each.size.height);
      widths[each.line] = math.max(widths[each.line], each.x + each.size.width);
    }
    final height =
        heights.fold(0.0, (all, each) => all + each) + _lineGap * line;
    return (
      placed,
      constraints.constrain(Size(widths.reduce(math.max), height)),
    );
  }

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) =>
      _flow(constraints, dry: true).$2;

  @override
  void performLayout() {
    final (placed, size) = _flow(constraints, dry: false);
    this.size = size;
    final tops = <int, double>{};
    final heights = <int, double>{};
    for (final each in placed) {
      heights[each.line] = math.max(heights[each.line] ?? 0, each.size.height);
    }
    var top = 0.0;
    for (var line = 0; line < heights.length; line++) {
      tops[line] = top;
      top += heights[line]! + _lineGap;
    }
    var child = firstChild;
    while (child != null) {
      (child.parentData! as _BylineData).shown = false;
      child = childAfter(child);
    }
    for (final each in placed) {
      (each.child.parentData! as _BylineData)
        ..shown = true
        ..offset = Offset(
          each.x,
          tops[each.line]! + (heights[each.line]! - each.size.height) / 2,
        );
    }
  }

  @override
  double computeMinIntrinsicWidth(double height) {
    var least = _leastLead;
    var child = childAfter(firstChild!);
    while (child != null) {
      least = math.max(least, child.getMaxIntrinsicWidth(height));
      child = childAfter(child);
    }
    return least;
  }

  @override
  double computeMaxIntrinsicWidth(double height) {
    var all = 0.0;
    var child = firstChild;
    while (child != null) {
      all += child.getMaxIntrinsicWidth(height);
      child = childAfter(child);
    }
    return all;
  }

  @override
  double computeMinIntrinsicHeight(double width) =>
      getDryLayout(BoxConstraints(maxWidth: width)).height;

  @override
  double computeMaxIntrinsicHeight(double width) =>
      getDryLayout(BoxConstraints(maxWidth: width)).height;

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      defaultComputeDistanceToFirstActualBaseline(baseline);

  @override
  void paint(PaintingContext context, Offset offset) {
    var child = firstChild;
    while (child != null) {
      final data = child.parentData! as _BylineData;
      if (data.shown) context.paintChild(child, offset + data.offset);
      child = data.nextSibling;
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    var child = lastChild;
    while (child != null) {
      final data = child.parentData! as _BylineData;
      if (data.shown &&
          result.addWithPaintOffset(
            offset: data.offset,
            position: position,
            hitTest: (result, transformed) =>
                child!.hitTest(result, position: transformed),
          )) {
        return true;
      }
      child = data.previousSibling;
    }
    return false;
  }
}

/// A pinned row's pin, after its author (github-prs/p1 A; the GitHub
/// page's `.pnd`).
class PinnedMark extends StatelessWidget {
  const PinnedMark({super.key});

  @override
  Widget build(BuildContext context) =>
      Glyph(Glyphs.pin, size: 12, color: Palette.of(context).ink2);
}

/// An issue a pull request closes, as a badge after its author
/// (github-prs/p2 B; the GitHub page's `.isb`): a chip of the work's, in
/// the line ([WorkChip.inLine]), the issue's glyph, green while it's open,
/// and its number. Resting on it shows its card ([IssueCard]), floating,
/// so that nothing below the row moves. A click on it, or on its card,
/// opens the issue at a glance over its lane, grown from where it was
/// clicked (github-prs/p4 A; [IssueGlanceOver]), its card closing. On the
/// phone a tap opens it on its own screen (A473; [IssueOpenedShown.open]).
class IssueBadge extends ConsumerStatefulWidget {
  const IssueBadge({
    super.key,
    required this.issue,
    required this.pull,
    required this.now,
  });

  final PullRequestIssue issue;

  /// The pull request that closes it, which its glance names.
  final PullRequest pull;

  final DateTime now;

  @override
  ConsumerState<IssueBadge> createState() => _IssueBadgeState();
}

class _IssueBadgeState extends ConsumerState<IssueBadge> {
  /// How much touch it takes on the phone, less than a control's least: its
  /// row's title, a line over it, stays its row's, which opens its review.
  static const _touch = 32.0;

  /// What closes its card while it shows.
  VoidCallback? _closeCard;

  /// Opens its issue at a glance from [at], in the lane it stands in; none
  /// outside a lane.
  void Function(Offset at)? get _opens {
    final project = IssueGlanceScope.of(context);
    if (project == null) return null;
    return (at) {
      _closeCard?.call();
      ref
          .read(issueGlanceProvider(project).notifier)
          .open(widget.issue.number, widget.pull, at: at);
    };
  }

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final issue = widget.issue;
    final chip = WorkChip(
      label: '#${issue.number}',
      glyph: Glyphs.issue,
      glyphInk: issue.open ? palette.positive : palette.ink3,
      outlined: true,
      inLine: true,
    );
    if (FormFactor.of(context) == FormFactor.phone) {
      final project = IssueGlanceScope.of(context);
      return project == null
          ? chip
          : Control(
              least: _touch,
              onTap: () => ref
                  .read(issueOpenedProvider(project).notifier)
                  .open(
                    issue.number,
                    from: ProjectPage.pullRequests,
                    pull: widget.pull,
                  ),
              child: chip,
            );
    }
    final opens = _opens;
    Widget clicks(Widget child) => opens == null
        ? child
        : MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (tap) => opens(tap.globalPosition),
              child: child,
            ),
          );
    return Popover(
      hover: true,
      onOpen: (open) {
        if (!open) _closeCard = null;
      },
      anchor: (context, _) => clicks(chip),
      panel: (context, close) {
        _closeCard = close;
        return clicks(
          IssueCard(issue: issue, now: widget.now, opens: opens != null),
        );
      },
    );
  }
}

/// [issue]'s age as its card says it: in days, and in years from its
/// first, as "1 y".
String issueAgeLabel(PullRequestIssue issue, DateTime now) {
  final days = now.difference(issue.openedAt).inDays;
  return days < 365 ? '$days d' : '${days ~/ 365} y';
}

/// An issue's card, as resting on its badge shows it (github-prs/p2 B;
/// design page 98's `.icard`): its glyph and title, then its number,
/// whether it's open or closed, its comments and its age, then its labels,
/// and that a click [opens] it at a glance, where one does.
class IssueCard extends StatelessWidget {
  const IssueCard({
    super.key,
    required this.issue,
    required this.now,
    this.opens = false,
  });

  final PullRequestIssue issue;
  final DateTime now;
  final bool opens;

  /// What its foot says where a click opens it (page 98's `.ic-f`).
  static const opensLabel = 'A click opens it at a glance';

  /// Its width, as the page draws it.
  static const width = 340.0;

  /// How far its lines under its title stand in, under the title's words.
  static const _under = 19.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final comments = issue.comments;
    return PopPanel(
      width: width,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 4,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 6,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2.5),
                  child: Glyph(
                    Glyphs.issue,
                    size: 13,
                    color: issue.open ? palette.positive : palette.ink3,
                  ),
                ),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      children: gitHubTitleSpans(
                        issue.title,
                        palette: palette,
                        fontSize: FontSizes.m,
                      ),
                    ),
                    style: const TextStyle(
                      fontSize: FontSizes.m,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(left: _under),
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: '#${issue.number}',
                      style: TextStyle(
                        fontFamily: Fonts.mono,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: palette.ink2,
                      ),
                    ),
                    TextSpan(
                      text: [
                        '',
                        issue.open ? 'open' : 'closed',
                        commentsLabel(comments),
                        issueAgeLabel(issue, now),
                      ].join(' · '),
                    ),
                  ],
                ),
                style: TextStyle(fontSize: FontSizes.s, color: palette.ink3),
              ),
            ),
            if (issue.labels.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(left: _under),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    for (final label in issue.labels) IssueLabel(label),
                  ],
                ),
              ),
            if (opens)
              Padding(
                padding: const EdgeInsets.only(left: _under),
                child: Text(
                  opensLabel,
                  style: TextStyle(fontSize: FontSizes.xs, color: palette.ink3),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// Whose move a pull request is, as its tag says it (the GitHub page's
/// `.wm`): in its words, on the accent's soft ground after its dot while
/// it's [yours].
class MoveTag extends StatelessWidget {
  const MoveTag({
    super.key,
    required this.words,
    required this.yours,
    this.flush = false,
  });

  final String words;
  final bool yours;

  /// Whether its words start at its own start while it has no ground, as in
  /// the phone's row, where they stand under its byline's.
  final bool flush;

  /// The room at its sides, its dot's size, and the room after its dot.
  static const _side = 8.0;
  static const _dot = 6.0;
  static const _afterDot = 6.0;

  /// The narrowest it goes, its words given way: your move's dot inside
  /// its sides.
  static const leastWidth = 2 * _side + _dot + _afterDot;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final phone = FormFactor.of(context) == FormFactor.phone;
    final tall = TextSize.box(context, phone ? 22 : 20);
    return Container(
      height: tall,
      padding: EdgeInsets.symmetric(horizontal: flush && !yours ? 0 : _side),
      decoration: ControlDecoration(color: yours ? palette.accentSoft : null),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (yours) ...[
            Container(
              width: _dot,
              height: _dot,
              decoration: BoxDecoration(
                color: palette.accent,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: _afterDot),
          ],
          Flexible(
            child: Text(
              words,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: phone ? 12.5 : 11.5,
                fontWeight: FontWeight.w500,
                height: 1,
                color: yours ? palette.ink : palette.ink3,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// What a PR's checks say, on its lane's row and in its review alike, so that
/// the two never disagree (the GitHub page's `.pr-ci`): ✓ Passed over how
/// many checks ran, ✕ and the first that failed over how many of how many
/// failed, even while others still run, Running over how many of how many
/// are done while they run and none has failed (A385), or No checks over
/// none ran. On one [line], the phone's, it says how many failed, or are
/// done while they run, else that they passed or that there are none
/// (github.md, *Pull requests on the phone*), as its review's list does.
({String? mark, String words, String under, String line}) checksOf(
  CheckCounts row,
) {
  final CheckCounts(:checks, :failedChecks, :runningChecks) = row;
  if (checks == 0) {
    return (
      mark: null,
      words: 'No checks',
      under: 'none ran',
      line: 'No checks',
    );
  }
  if (failedChecks > 0) {
    final failed = '$failedChecks of $checks failed';
    return (
      mark: '✕',
      words: row.failingCheck ?? '',
      under: failed,
      line: failed,
    );
  }
  if (runningChecks > 0) {
    final done = '${checks - runningChecks} of $checks done';
    return (mark: null, words: 'Running', under: done, line: done);
  }
  return (
    mark: '✓',
    words: 'Passed',
    under: '$checks ${checks == 1 ? 'check' : 'checks'}',
    line: 'Passed',
  );
}

/// [row]'s [checksOf], their [words] after their mark, ✕ in the negative's
/// ink, in [style].
class _ChecksWords extends StatelessWidget {
  const _ChecksWords({
    required this.row,
    required this.words,
    required this.style,
  });

  final PullRequest row;
  final String words;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Text.rich(
      TextSpan(
        children: [
          if (checksOf(row).mark case final mark?)
            TextSpan(
              text: '$mark ',
              style: TextStyle(
                color: row.failedChecks > 0 ? palette.negative : palette.ink3,
              ),
            ),
          TextSpan(text: words),
        ],
      ),
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      style: style,
    );
  }
}

/// A row's CI in its lane's column, its two lines ([checksOf]).
class _Checks extends StatelessWidget {
  const _Checks({required this.row});

  final PullRequest row;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final (:words, :under, mark: _, line: _) = checksOf(row);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 2,
      children: [
        _ChecksWords(
          row: row,
          words: words,
          style: TextStyle(
            fontSize: FontSizes.s,
            fontWeight: FontWeight.w500,
            color: row.checks == 0 ? palette.ink3 : palette.ink,
          ),
        ),
        Text(
          under,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: FontSizes.xs, color: palette.ink3),
        ),
      ],
    );
  }
}

/// A row's CI on the phone's one line ([checksOf]).
class ChecksLine extends StatelessWidget {
  const ChecksLine({super.key, required this.row});

  final PullRequest row;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return _ChecksWords(
      row: row,
      words: checksOf(row).line,
      style: TextStyle(
        fontSize: _phoneText,
        color: row.checks == 0 ? palette.ink3 : palette.ink2,
      ),
    );
  }
}
