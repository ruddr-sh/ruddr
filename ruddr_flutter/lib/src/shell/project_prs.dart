import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart' show HardwareKeyboard;
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/acts.dart' show heldWithActs;
import '../backend/backend.dart';
import '../model/count_label.dart';
import '../model/project.dart';
import '../model/pull_request.dart';
import '../model/pull_standing.dart';
import '../model/review.dart' show CheckCounts, CheckCountsEnd, linesLabel;
import '../model/unposted.dart';
import '../theme/form_factor.dart';
import '../theme/palette.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/control.dart' show Control;
import '../widgets/end_actions.dart';
import '../widgets/facts_flow.dart';
import '../widgets/github_face.dart';
import '../widgets/glyph.dart';
import '../widgets/middle_cut.dart' show lineWidthOf;
import '../widgets/popover.dart';
import '../widgets/touch_target.dart';
import '../widgets/whole_pixels.dart' show PixelLine;
import '../widgets/width_builder.dart';
import 'github_door.dart' show GitHubDoor;
import 'github_reach.dart';
import 'github_row.dart';
import 'github_tabs.dart';
import 'issue_glance.dart';
import 'issue_view.dart' show IssueOpenedShown, issueOpenedProvider;
import 'kept_follow.dart';
import 'list_groups.dart';
import 'glance_pane.dart' show GlancePane;
import 'message_text.dart' show gitHubTitleSpans, openOutside;
import 'open_chat.dart' show openChatIdProvider;
import 'ask_agent.dart' show AskAgentButton, AskAgentSheet;
import 'chat_menu.dart' show chatActionsProvider;
import 'chat_on.dart' show openIssueOf;
import 'on_its_way.dart';
import 'page_acts.dart' show bringBackLabel, ignoreLabel, pageActionsProvider;
import 'page_pane.dart' show BarBadge;
import 'phone_line.dart' show PanelHereOf;
import 'project_work.dart' show WorkChip;
import 'pull_actions.dart' show PullMarkSize, PullRowMenu, PullStateMark;
import 'rail_state.dart' show ProjectPage;
import 'time.dart';
import 'trail.dart' show Place;

// A project's PRs view (A381; github.md, *PR lanes and a project's PRs*;
// the GitHub page's Collaborators and Community; design page 98): its
// repository's open pull requests in two lanes, each in the GitHub page's
// columns, its pinned first, then your move, then the rest, and its
// upgrades, its drafts and those you ignored folded at its end.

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

/// A pull request that closes an issue, and whose it is: its [project], and its
/// [repository], as `owner/name`, where that's another than the issue's.
typedef PullClosing = ({
  ProjectId project,
  String? repository,
  PullRequest pull,
});

/// The pull request that closes an issue of a project, by its number: the
/// first of its PRs' list that does ([projectPullRequestsProvider]), which
/// stands under the issue's head wherever you opened it from (github.md,
/// *An issue, opened*); null for one that none there closes, and until the
/// list is read. One that closes another repository's issue of that number
/// ([PullRequestIssue.repository]) doesn't close it.
///
/// Else the first that closes it from another project's list (A807), of those
/// the window has read ([pullRequestsKeptProvider]): it has no other read for
/// this, since the server reads GitHub for each list that's followed.
final pullClosingProvider = Provider.autoDispose
    .family<PullClosing?, (ProjectId, int)>((ref, issue) {
      final (project, number) = issue;
      PullRequest? closing(
        PullRequests? pulls, {
        required String? repository,
      }) => pulls?.rows
          .where(
            (pull) => pull.closes.any(
              (each) =>
                  each.number == number &&
                  each.repository?.toLowerCase() == repository,
            ),
          )
          .firstOrNull;
      final own = closing(
        ref.watch(projectPullRequestsProvider(project)).value,
        repository: null,
      );
      if (own != null) return (project: project, repository: null, pull: own);
      final reads = ref.watch(projectGitHubProvider(project))?.toLowerCase();
      if (reads == null) return null;
      for (final MapEntry(key: other, value: kept)
          in ref.read(pullRequestsKeptProvider).entries) {
        if (other == project || closing(kept, repository: reads) == null) {
          continue;
        }
        final pull = closing(
          ref.watch(projectPullRequestsProvider(other)).value,
          repository: reads,
        );
        if (pull == null) continue;
        return (
          project: other,
          repository: ref.watch(projectGitHubProvider(other)),
          pull: pull,
        );
      }
      return null;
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

  /// What the server tells of them, as your acts on their way make them
  /// ([pullActsProvider]; A663). Opened again as the project reads another
  /// repository: the server ends its watch where GitHub refuses the one it
  /// read (S673). Those told of another than the one it reads are none of its
  /// acts' ([PullRequests.areOf]).
  @override
  Stream<PullRequests> follow() {
    final gitHub = ref.watch(projectGitHubProvider(key));
    return heldWithActs(
      ref,
      ref.watch(pullActsProvider((key, gitHub))),
      ref.watch(backendProvider).watchPullRequests(key),
      (pulls) => pulls.areOf(gitHub) ? pulls.rows : const [],
      (row) => row.number,
      withList: (pulls, made, {required heard}) =>
          pulls.areOf(gitHub) ? pulls.withRows(made) : pulls,
      // Listed all again, as its watch opens or is heard after a drop, they
      // have the last word on what you pressed and the server answered while
      // nothing told it, but not on what it has yet to answer.
      relists: (pulls) => pulls.relisted && pulls.areOf(gitHub),
    );
  }

  /// Its reading ends once the server says it's read, but one that knows
  /// nothing of them yet: the server's refusal after it says why.
  @override
  bool ended(PullRequests value) => value.read && !value.neverRead;
}

/// Which lane project [ProjectId]'s PRs view shows: Collaborators until you
/// switch, kept by the window while it runs.
final pullRequestLaneProvider =
    NotifierProvider.family<
      GitHubTabShown<PullRequestLane>,
      PullRequestLane,
      ProjectId
    >((_) => GitHubTabShown(PullRequestLane.collaborators));

/// A project's PRs' tabs: its lanes, Collaborators then Community, each with
/// how many it holds, its folds' included (design page 98) but for those you
/// ignored (A663).
final pullRequestTabs = GitHubTabs<PullRequestLane>(
  values: PullRequestLane.values,
  labelOf: (lane) => lane.label,
  sizesIn: _laneSizesIn,
  shown: pullRequestLaneProvider.call,
  unposted: UnpostedKind.review,
  alike: true,
);

/// How many pull requests each of project [project]'s lanes holds, those you
/// ignored left out, as [ref] watches them: by a record, equal while its
/// counts are, so that a row's pin or CI changing leaves the switch be.
int Function(PullRequestLane lane) _laneSizesIn(
  WidgetRef ref,
  ProjectId project,
) {
  final sizes = ref.watch(
    projectPullRequestsProvider(project).select((read) {
      var collaborators = 0;
      var community = 0;
      for (final row in read.value?.rows ?? const <PullRequest>[]) {
        if (row.ignored ?? false) continue;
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
  return (lane) => switch (lane) {
    PullRequestLane.collaborators => sizes.collaborators,
    PullRequestLane.community => sizes.community,
  };
}

/// A project's PRs' switch ([pullRequestTabs]).
typedef PullRequestLaneSwitch = GitHubTabSwitch<PullRequestLane>;

/// [lane]'s pull requests among [all], in the order its view lists them
/// (the GitHub page's Collaborators, rules 2 and 7): its [rows], then
/// dependabot's [upgrades], its [drafts] and those you [ignored], whatever
/// else they are (A663), each folded at its end. Each part lists its pinned
/// first, in the order they were pinned, then those that are your move,
/// Review requested again first, then the rest; within each, the oldest
/// first. A pinned upgrade or draft stands among the pinned at the top, out
/// of its fold, since a pin keeps one in view (A381's round 2 answer).
({
  List<PullRequest> rows,
  List<PullRequest> upgrades,
  List<PullRequest> drafts,
  List<PullRequest> ignored,
})
laneRows(List<PullRequest> all, PullRequestLane lane) {
  final rows = <PullRequest>[];
  final upgrades = <PullRequest>[];
  final drafts = <PullRequest>[];
  final ignored = <PullRequest>[];
  for (final row in all) {
    if (row.lane != lane) continue;
    if (row.ignored ?? false) {
      ignored.add(row);
    } else if (row.pin != null) {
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
    ignored: ignored..sort(_inOrder),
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
/// "17 files · 2 generated" or "1 file".
String loadFilesLabel(PullRequest row) => [
  countLabel(row.files, 'file'),
  if (row.generatedLines > 0) '${linesLabel(row.generatedLines)} generated',
].join(' · ');

/// What a lane's upgrades fold says after how many it holds, with how many
/// of them fail CI (github.md, *dependabot's upgrades fold*): "by
/// dependabot · both failing CI"; and with how many had it cancelled, none of
/// their checks failing (S897), "1 failing CI, 1 with CI cancelled".
String upgradesInfo(List<PullRequest> upgrades) {
  final failing = upgrades.where((row) => row.failedChecks > 0).length;
  final cancelled = upgrades
      .where((row) => row.failedChecks == 0 && row.cancelledChecks > 0)
      .length;
  final fail = switch (failing) {
    0 => 'none failing CI',
    2 when upgrades.length == 2 => 'both failing CI',
    1 => '1 failing CI',
    _ => '$failing failing CI',
  };
  return [
    ', by dependabot · ',
    if (failing > 0 || cancelled == 0) fail,
    if (failing > 0 && cancelled > 0) ', ',
    if (cancelled > 0) '$cancelled with CI cancelled',
  ].join();
}

/// [project]'s open pull requests in the lane its switch shows
/// ([PullRequestLaneSwitch]), or your reviews that wait for Post under
/// Unposted ([GitHubTabsView]).
class ProjectPullRequests extends StatelessWidget {
  const ProjectPullRequests({
    super.key,
    required this.project,
    this.switchOver = false,
  });

  final Project project;

  /// Whether its lanes' switch stands over them
  /// ([GitHubTabsView.switchOver]).
  final bool switchOver;

  @override
  Widget build(BuildContext context) => GitHubTabsView(
    project: project,
    tabs: pullRequestTabs,
    list: (lane) => _Lane(project: project, lane: lane),
    // An issue a row closes opens there.
    glance: IssueGlanceOver(
      project: project.id,
      over: ProjectPage.pullRequests,
    ),
    switchOver: switchOver,
  );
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
    this.shortMoves = false,
  });

  /// The columns of a lane's rows [width] wide inside their sides, whose
  /// widest review load is [loads] wide: Review load as wide as that, from
  /// [leastLoad] up, the pull request giving it the room, then CI and
  /// Review load given way as the pull request would be narrower than
  /// [moveWidth], then whose move narrowed, down to [MoveTag.leastWidth],
  /// so that the pull request keeps [moveWidth].
  ///
  /// Its reviews requested, the widest [moves] wide as whose move says them,
  /// say so in fewer words once that doesn't fit, all of them as one, so that
  /// none reads otherwise than the next (L719).
  factory LaneColumns.of(
    double width, {
    required double loads,
    required double moves,
  }) {
    final load = math.max(leastLoad, loads);
    // The pull request's room with the columns given.
    double left({required bool ci, required bool load}) =>
        width -
        GitHubRows.face -
        moveWidth -
        ageWidth -
        (ci ? ciWidth + gap : 0) -
        (load ? loadWidth(loads) + gap : 0) -
        3 * gap;
    if (left(ci: true, load: true) >= moveWidth) {
      return LaneColumns(load: load, ci: true, shortMoves: moves > moveWidth);
    }
    if (left(ci: false, load: true) >= moveWidth) {
      return LaneColumns(load: load, ci: false, shortMoves: moves > moveWidth);
    }
    // The pull request keeps whose move's width, and whose move takes
    // what's left of its own, which is the pull request's room were whose
    // move whole.
    final move = left(
      ci: false,
      load: false,
    ).clamp(MoveTag.leastWidth, moveWidth);
    return LaneColumns(
      move: move,
      load: null,
      ci: false,
      shortMoves: moves > move,
    );
  }

  static const moveWidth = 168.0;
  static const leastLoad = 80.0;
  static const ciWidth = 178.0;
  static const ageWidth = GitHubRowTime.width;
  static const gap = GitHubRows.gap;

  /// Review load's width for a lane whose widest is [loads].
  static double loadWidth(double loads) => math.max(leastLoad, loads);

  /// Whose move's width: [moveWidth], or less once the pull request would
  /// be narrower.
  final double move;

  /// Review load's width; null once it has given way.
  final double? load;

  /// Whether CI shows, or has given way.
  final bool ci;

  /// Whether its reviews requested say so in fewer words ([MoveTag.short]).
  final bool shortMoves;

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
        SizedBox(width: GitHubRows.face, child: face),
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
      other.ci == ci &&
      other.shortMoves == shortMoves;

  @override
  int get hashCode => Object.hash(move, load, ci, shortMoves);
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
      horizontal: GitHubRows.side,
    ),
    color: Palette.of(context).line,
  );
}

/// One lane of [project]'s pull requests ([laneRows]): the columns' names,
/// its rows, then its upgrades' fold, its drafts' and that of those you
/// ignored (A663), each while it holds one, opening its rows downward from it
/// and folding them back (motion.md, *Lists*). A row pinned or unpinned
/// glides to its place, and a hairline parts the pinned
/// rows from what follows them, none when every row or none is pinned
/// (page 98's n11), opening in and folding away as pins come and go. Once its
/// reading ended with none in the lane, the face that waited rests over No
/// open PRs and the repository it read, until one comes (page 115; A470).
/// With GitHub out of reach, a line over its rows, or its face, says since
/// when they stand, as the issues' tabs' does ([GitHubOutOfReach]; S672);
/// with none ever read, it says it couldn't read them, with Try again.
class _Lane extends HookConsumerWidget {
  const _Lane({required this.project, required this.lane});

  final Project project;
  final PullRequestLane lane;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final read = ref.watch(projectPullRequestsProvider(project.id));
    final pulls = read.value;
    final all = pulls?.rows ?? const <PullRequest>[];
    final (:rows, :upgrades, :drafts, :ignored) = laneRows(all, lane);
    final upgradesOpen = useState(false);
    final draftsOpen = useState(false);
    final ignoredOpen = useState(false);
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
              ...ignored,
            ]),
      [all, lane, scaler, phone],
    );
    final moves = useMemoized(
      () => phone
          ? 0.0
          : MoveTag.requestsWidthOf(context, [
              ...rows,
              ...upgrades,
              ...drafts,
              ...ignored,
            ]),
      [all, lane, scaler, phone],
    );
    final now = useTime(
      ref.watch(clockProvider),
      (now) => ageLabelsChange([
        for (final row in all) ...[
          row.openedAt,
          for (final issue in row.closes) issue.openedAt,
        ],
      ], now),
    );
    final held = rows.length + upgrades.length + drafts.length + ignored.length;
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
    // The PR whose review stands beside the lane, its row marked (A659).
    final shown = ref.pullBeside(project.id);
    final padding = GitHubList.paddingOf(context);
    // Its pinned rows stand first ([laneRows]).
    final pinned = rows.where((row) => row.pin != null).length;
    Widget tile(PullRequest row, LaneColumns? columns) => PullRequestTile(
      key: ValueKey(('pr', row.number)),
      row: row,
      on: PullOfProject(project.id, row.number),
      columns: columns,
      selected: columns == null ? null : row.number == shown,
      now: now,
      onPin: (ref) => ref
          .read(backendProvider)
          .pinPullRequest(project.id, row.number, pinned: row.pin == null),
      // A server older than Ignore tells no row's, and has none (A663).
      onIgnore: switch (row.ignored) {
        final ignored? => (ref) {
          final acts = ref.read(pageActionsProvider);
          ignored
              ? acts.bringPullBack(project, row.number)
              : acts.ignorePull(project, row.number);
        },
        null => null,
      },
      // Its page on GitHub, in the browser, as a posted note's opens.
      onGitHub: switch (project.gitHub) {
        final repository? => (ref) => openOutside(
          ref,
          pullOnGitHub(repository, row.number),
        ),
        null => null,
      },
      // Its review beside the lane, yours alone until an agent joins
      // (github-prs/p3 A; A659).
      onOpen: () => openPull(ref, project.id, row.number),
      ask: ({onOpen, openOn, button}) => AskAgentButton(
        project: project.id,
        number: row.number,
        onOpen: onOpen,
        openOn: openOn,
        // Its sheet alone, asked for by the row's menu on the phone.
        button: openOn == null ? button : (_) => const SizedBox.shrink(),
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
        (phone ? GitHubRows.phoneFace : GitHubRows.face) + GitHubRows.gap,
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
      builder: (context) => WidthBuilder(
        builder: (context, width) {
          final columns = phone
              ? null
              : LaneColumns.of(
                  width - padding.horizontal - 2 * GitHubRows.side,
                  loads: loads,
                  moves: moves,
                );
          return GitHubList(
            project: project,
            tab: lane,
            label: "The project's PRs",
            chosen: (row) => row is PullRequestTile && (row.selected ?? false),
            names: columns?.row(
              face: const SizedBox.shrink(),
              pullRequest: const ColumnName('Pull request'),
              move: const ColumnName('Whose move'),
              load: const ColumnName('Review load'),
              ci: const ColumnName('CI'),
              age: const ColumnName('Age'),
            ),
            since: pulls?.outOfReachSince,
            rows: [
              for (final (index, row) in rows.indexed) ...[
                tile(row, columns),
                if (index == pinned - 1 && pinned < held)
                  const _PinnedEnd(key: ValueKey(#pinnedEnd)),
              ],
              if (upgrades.isNotEmpty) ...[
                fold(
                  'upgrades',
                  label: countLabel(upgrades.length, 'upgrade'),
                  info: upgradesInfo(upgrades),
                  open: upgradesOpen,
                ),
                if (upgradesOpen.value)
                  for (final row in upgrades) tile(row, columns),
              ],
              if (drafts.isNotEmpty) ...[
                fold(
                  'drafts',
                  label: countLabel(drafts.length, 'draft'),
                  info: ', never your move until marked ready',
                  open: draftsOpen,
                ),
                if (draftsOpen.value)
                  for (final row in drafts) tile(row, columns),
              ],
              if (ignored.isNotEmpty) ...[
                fold(
                  'ignored',
                  label: '${ignored.length} ignored',
                  info: ', until your review is asked again',
                  open: ignoredOpen,
                ),
                if (ignoredOpen.value)
                  for (final row in ignored) tile(row, columns),
              ],
            ],
          );
        },
      ),
    );
  }
}

/// Opens project [project]'s pull request [number] as a press on it asks, which
/// [ref] is of: its row, its badge, or the issue it closes naming it. That's its
/// review, ‹ going back to where it was opened [from], or, with Shift held, its
/// page on GitHub at a glance ([glancesPull]).
void openPull(WidgetRef ref, ProjectId project, int number, {Place? from}) {
  if (glancesPull(ref, ref.read(projectGitHubProvider(project)), number)) {
    return;
  }
  ref.read(chatActionsProvider).reviewPull(project, number, from: from);
}

/// Whether a press on a pull request, [number] of [repository], which [ref] is
/// of, asks for it at a glance, with Shift held ([GlancePane.asked]): GitHub's
/// page of it opens so, and its review doesn't (live.md, *A Glance*; A808).
bool glancesPull(WidgetRef ref, String? repository, int? number) {
  if (repository == null || number == null) return false;
  final here = GlancePane.asked(ref.context, ref);
  here?.site(
    pullOnGitHub(repository, number),
    chat: ref.read(openChatIdProvider),
  );
  return here != null;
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
/// or Unpin once pinned, then Ignore, [onIgnore], then GitHub's door,
/// [onGitHub], over its title's end ([EndActions]; p1 A; github.md, *The
/// row's hover holds Ask an agent*; L712), standing while Ask an agent's
/// sheet is open. A click on it opens its review, [onOpen] (github-prs/p3
/// A). One you ignored, in its lane's fold, holds Bring back in Pin's place
/// and Ignore's, its title lighter as a draft's, and its tag [MoveTag.quiet]
/// (A663).
///
/// On the phone, with no [columns], it says the same in three lines (design
/// page 116; github.md, *Pull requests on the phone*): its title and its
/// age; its byline and its checks on one line ([ChecksLine]); its tag, and
/// its review load on one line; and your review, pending, on a line under
/// them. A long press opens what its hover holds, and what you do to it on
/// GitHub (A787), in a sheet ([PullRowMenu]), which can outlast it: so what it
/// does, it does by the [WidgetRef] it's given ([RightClickMenu]). On the
/// desktop a right-click opens the same at the pointer, and its hover's ⋯, its
/// last, under it. A draft says so right after its title ([PullStateMark]).
class PullRequestTile extends HookConsumerWidget {
  const PullRequestTile({
    super.key,
    required this.row,
    required this.on,
    this.columns,
    this.selected,
    required this.now,
    required this.onPin,
    this.onIgnore,
    this.onGitHub,
    this.onOpen,
    this.ask,
  });

  final PullRequest row;

  /// Which one it is, for what you do to it on GitHub (A787).
  final PullPlace on;

  /// Its lane's columns; null on the phone, where it stands in lines.
  final LaneColumns? columns;

  /// Whether its review shows beside the lane; null on the phone.
  final bool? selected;
  final DateTime now;
  final void Function(WidgetRef ref) onPin;

  /// Ignores it, or brings it back once it's ignored; null where the server
  /// has no Ignore.
  final void Function(WidgetRef ref)? onIgnore;
  final VoidCallback? onOpen;

  /// Opens it on GitHub; null where its project names no repository.
  final void Function(WidgetRef ref)? onGitHub;

  /// Its Ask an agent, given what to tell as its sheet opens and closes, and
  /// what opens it in its words' place, null for the words; or, given what
  /// it opens on, its sheet alone, for the phone's menu.
  final Widget Function({
    ValueChanged<bool>? onOpen,
    Object? openOn,
    Widget Function(VoidCallback toggle)? button,
  })?
  ask;

  /// Whether it stands in its lane's fold of those you ignored.
  bool get _ignored => row.ignored ?? false;

  /// Whether its title is lighter ([GitHubRowTitle.lighter]): a draft's, and
  /// that of one you ignored.
  bool get _lighter => row.draft || _ignored;

  /// What pins and ignores it, given to [ref], as its hover and the phone's
  /// menu hold them alike, after Ask an agent: Pin, or Unpin, then Ignore,
  /// and once it's ignored, Bring back alone.
  List<({GlyphData glyph, String label, VoidCallback onTap})> _putsBy(
    WidgetRef ref,
  ) => [
    if (!_ignored)
      (
        glyph: Glyphs.pin,
        label: row.pin == null ? 'Pin' : 'Unpin',
        onTap: () => onPin(ref),
      ),
    if (onIgnore case final ignore?)
      (
        glyph: _ignored ? Glyphs.bringBack : Glyphs.eyeOff,
        label: _ignored ? bringBackLabel : ignoreLabel,
        onTap: () => ignore(ref),
      ),
  ];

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

  /// Its state right after its title: a draft's alone, every other one here
  /// being open (A787).
  Widget? get _mark => row.draft
      ? const PullStateMark(PullState.draft, size: PullMarkSize.inRow)
      : null;

  /// Its menu, as it was [asked] for ([PullRowMenu]).
  Widget _menuOf(
    WidgetRef ref,
    GitHubRowAsked asked, {
    ValueChanged<bool>? onOpen,
  }) => PullRowMenu(
    on: on,
    number: row.number,
    openOn: asked.openOn,
    onOpen: onOpen,
    title: asked.title,
    under: asked.under,
    items: _putsBy(ref),
    onGitHub: switch (onGitHub) {
      final open? => () => open(ref),
      null => null,
    },
    ask: switch (ask) {
      final ask? => (openOn) => ask(openOn: openOn),
      null => null,
    },
  );

  /// It in three lines, on the phone.
  Widget _inLines(BuildContext context) {
    const style = TextStyle(fontSize: GitHubRowByline.phoneSize);
    return GitHubPhoneRow(
      number: row.number,
      title: row.title,
      lighter: _lighter,
      by: row.byYou ? 'you' : row.author,
      login: row.author,
      avatarUrl: row.avatarUrl,
      time: GitHubRowTime(ageLabel(row.openedAt, now)),
      room: 10,
      mark: _mark,
      menu: _menuOf,
      onOpen: onOpen ?? () {},
      lines: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: GitHubPhoneRow.toEnd,
          children: [
            Expanded(
              child: PullRequestByline(row: row, now: now),
            ),
            ChecksLine(row: row),
          ],
        ),
        // Its load goes under its tag where they don't both fit, as in a
        // larger type.
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: GitHubPhoneRow.toEnd,
          runSpacing: 2,
          children: [
            MoveTag(
              words: row.move,
              yours: row.yourMove,
              quiet: _ignored,
              flush: true,
            ),
            Text(
              loadLineOf(row),
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: style.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
                color: Palette.of(context).ink3,
              ),
            ),
          ],
        ),
        if (row.reviewPending) const ReviewPendingMark(style: style),
      ],
    );
  }

  /// [row]'s review load on one line, on the phone: its lines, then its
  /// files, as "10,096 lines, 593 files".
  static String loadLineOf(PullRequest row) =>
      '${_linesOf(row)} ${nounOf(row.lines, 'line')}, '
      '${loadFilesLabel(row)}';

  /// The room between two of its hover's actions.
  static const _actionsGap = 4.0;

  /// How wide its hover's actions stand under [context], Ask an agent in its
  /// words, then [icons] of them its icon alone.
  static double _actionsWidth(BuildContext context, {required int icons}) =>
      EndActions.room +
      Button.widthOf(
        context,
        AskAgentSheet.title,
        small: true,
        glyph: Glyphs.agent,
      ) +
      icons * (_actionsGap + IconButtonGhost.sideOf(small: false));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final hovered = useState(false);
    final asking = useState(false);
    final mores = useState(0);
    final columns = this.columns;
    final label = gitHubRowLabel('Pull request', row.number, row.title);
    if (columns == null) {
      return Semantics(label: label, child: _inLines(context));
    }
    final putsBy = _putsBy(ref);
    // What you do to it on GitHub stands in its menu, which its ⋯ opens too
    // (A787).
    final more = row.standing?.may.isNotEmpty ?? false;
    final icons = putsBy.length + (onGitHub == null ? 0 : 1) + (more ? 1 : 0);
    Widget menuOf(WidgetRef ref, Object openOn, {ValueChanged<bool>? onOpen}) =>
        _menuOf(
          ref,
          gitHubRowAsked(
            openOn,
            number: row.number,
            by: row.byYou ? 'you' : row.author,
            title: row.title,
            palette: palette,
          ),
          onOpen: onOpen,
        );
    return RightClickMenu(
      menu: (context, ref, asked) => menuOf(ref, asked),
      child: Semantics(
        label: label,
        child: ListRowGround(
          padding: const EdgeInsets.symmetric(
            horizontal: GitHubRows.side,
            vertical: 5,
          ),
          minHeight: 48,
          selected: selected,
          onHover: (over) => hovered.value = over,
          onTap: onOpen ?? () {},
          child: columns.row(
            face: Center(
              child: GitHubFace(
                login: row.author,
                url: row.avatarUrl,
                size: GitHubRows.face,
              ),
            ),
            // Its actions over its title's end, clear of every column with a
            // name, and of the line under it, whose badges take the pointer
            // (github-prs/p2 B). Where the title would keep less than half its
            // column beside them, Ask an agent is its icon.
            pullRequest: WidthBuilder(
              builder: (context, width) => _TitleLines(
                row: row,
                lighter: _lighter,
                mark: _mark,
                now: now,
                shown: hovered.value || asking.value,
                actions: [
                  ?ask?.call(
                    onOpen: (open) => asking.value = open,
                    button: width >= 2 * _actionsWidth(context, icons: icons)
                        ? null
                        : (toggle) => IconButtonGhost(
                            glyph: Glyphs.agent,
                            label: AskAgentSheet.title,
                            onPressed: toggle,
                          ),
                  ),
                  for (final (:glyph, :label, :onTap) in putsBy)
                    IconButtonGhost(
                      glyph: glyph,
                      label: label,
                      onPressed: onTap,
                    ),
                  if (onGitHub case final open?)
                    GitHubDoor(onPressed: () => open(ref)),
                  if (more)
                    IconButtonGhost(
                      glyph: Glyphs.more,
                      label: 'More',
                      onPressed: () => mores.value++,
                    ),
                ],
                menu: more
                    ? AskedFor(
                        asked: mores.value,
                        builder: (context, asked) => menuOf(
                          ref,
                          asked,
                          onOpen: (open) => asking.value = open,
                        ),
                      )
                    : null,
              ),
            ),
            move: Align(
              alignment: Alignment.centerLeft,
              child: MoveTag(
                words: row.move,
                yours: row.yourMove,
                quiet: _ignored,
                short: columns.shortMoves,
              ),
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
            age: GitHubRowTime(ageLabel(row.openedAt, now)),
          ),
        ),
      ),
    );
  }
}

/// A row's title over its byline ([PullRequestByline]), its hover's [actions]
/// over the title's end while [shown] says so.
class _TitleLines extends StatelessWidget {
  const _TitleLines({
    required this.row,
    required this.lighter,
    required this.now,
    required this.shown,
    required this.actions,
    required this.menu,
    required this.mark,
  });

  final PullRequest row;

  /// Whether its title is ([GitHubRowTitle.lighter]).
  final bool lighter;

  /// What stands right after its title ([MarkedTitle]).
  final Widget? mark;
  final DateTime now;
  final bool shown;
  final List<Widget> actions;

  /// The menu of the last of [actions], its ⋯, under it: the row's, not theirs,
  /// so that it stands, and the card it opens after it, once they go.
  final Widget? menu;

  /// How far the actions stand past the title's line, each way, so that they
  /// have their whole height ([Button.smallHeight]).
  static const _past = 2.5;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 2,
    children: [
      SizedBox(
        width: double.infinity,
        child: Stack(
          fit: StackFit.passthrough,
          clipBehavior: Clip.none,
          children: [
            EndActions(
              shown: shown,
              spacing: PullRequestTile._actionsGap,
              past: _past,
              actions: actions,
              child: MarkedTitle(
                mark: mark,
                title: GitHubRowTitle(
                  row.title,
                  lighter: lighter,
                  height: null,
                ),
              ),
            ),
            if (menu case final menu?)
              Positioned(
                right: IconButtonGhost.sideOf(small: false),
                bottom: -_past,
                child: menu,
              ),
          ],
        ),
      ),
      PullRequestByline(row: row, now: now),
    ],
  );
}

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
      fontSize: phone ? GitHubRowByline.phoneSize : FontSizes.s,
      color: palette.ink3,
    );
    final number = GitHubRowByline.numberIn(context, row.number);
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
    return FactsFlow(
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
///
/// In the bar of the pull request's review, [onOpen] opens it, in the
/// review's place, or at a glance over it with Shift held (A770).
///
/// One of another repository says so before its number, and opens as a link to
/// it does, at a glance with Shift held ([openIssueOf]; A807).
class IssueBadge extends ConsumerStatefulWidget {
  const IssueBadge({
    super.key,
    required this.issue,
    this.pull,
    required this.now,
    this.onOpen,
  });

  final PullRequestIssue issue;

  /// The pull request that closes it, which its glance names; null where the
  /// list of them says it ([pullClosingProvider]).
  final PullRequest? pull;

  final DateTime now;

  /// Opens it from where it was clicked, or at a glance; null in a lane, which
  /// opens it itself.
  final IssueOpens? onOpen;

  /// How wide it stands in [context]'s type.
  static double widthOf(BuildContext context, PullRequestIssue issue) =>
      WorkChip.inLineWidthOf(context, issue.named);

  @override
  ConsumerState<IssueBadge> createState() => _IssueBadgeState();
}

/// The issues a pull request [closes] as they stand in its review's bar, after
/// its title (A770), each its row's badge ([IssueBadge]), and with no room for
/// it a row of the bar's ⋯, its number and its title; opened as [onOpen] says
/// of each, none while that's null.
List<BarBadge> closesBadgesOf(
  BuildContext context,
  List<PullRequestIssue>? closes, {
  required DateTime now,
  required IssueOpens Function(PullRequestIssue issue)? onOpen,
}) => [
  for (final issue in closes ?? const <PullRequestIssue>[])
    (
      width: IssueBadge.widthOf(context, issue),
      badge: IssueBadge(issue: issue, now: now, onOpen: onOpen?.call(issue)),
      row: (close) => MenuItem(
        glyph: Glyphs.issue,
        label: '${issue.named} ${issue.title}',
        onTap: onOpen == null
            ? null
            : () {
                close();
                onOpen(issue)(Offset.zero, glance: false);
              },
      ),
      opens: switch (onOpen?.call(issue)) {
        final opens? => () => opens(Offset.zero, glance: false),
        null => null,
      },
    ),
];

/// Opens an issue from where it was clicked, [at], or [glance]s at it there.
typedef IssueOpens = void Function(Offset at, {required bool glance});

class _IssueBadgeState extends ConsumerState<IssueBadge> {
  /// How much touch it takes on the phone, less than a control's least: its
  /// row's title, a line over it, stays its row's, which opens its review.
  static const _touch = 32.0;

  /// What closes its card while it shows.
  VoidCallback? _closeCard;

  /// Where it's being clicked, for its issue to grow from.
  Offset? _clicked;

  /// Opens its issue from [at], as [IssueBadge.onOpen] says, or at a glance in
  /// the lane it stands in; none outside both.
  void Function(Offset at)? get _opens {
    if (widget.onOpen case final onOpen?) {
      return (at) {
        _closeCard?.call();
        onOpen(at, glance: HardwareKeyboard.instance.isShiftPressed);
      };
    }
    final project = IssueGlanceScope.of(context);
    if (project == null) return null;
    if (widget.issue.repository case final repository?) {
      return (_) {
        _closeCard?.call();
        openIssueOf(context, ref, repository, widget.issue.number);
      };
    }
    return (at) {
      _closeCard?.call();
      ref
          .read(issueGlanceProvider(project).notifier)
          .open(
            widget.issue.number,
            widget.pull,
            at: at,
            over: ProjectPage.pullRequests,
          );
    };
  }

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final issue = widget.issue;
    final chip = WorkChip(
      label: issue.named,
      glyph: Glyphs.issue,
      glyphInk: issue.open ? palette.positive : palette.ink3,
      outlined: true,
      inLine: true,
    );
    if (FormFactor.of(context) == FormFactor.phone) {
      final project = IssueGlanceScope.of(context);
      final onTap = switch ((widget.onOpen, project)) {
        (final onOpen?, _) => () => onOpen(Offset.zero, glance: false),
        (null, _?) when issue.repository != null => () => openIssueOf(
          context,
          ref,
          issue.repository!,
          issue.number,
        ),
        (null, final project?) =>
          () => ref
              .read(issueOpenedProvider(project).notifier)
              .open(
                issue.number,
                from: ProjectPage.pullRequests,
                pull: widget.pull,
              ),
        _ => null,
      };
      return onTap == null
          ? chip
          : Control(least: _touch, onTap: onTap, child: chip);
    }
    final opens = _opens;
    Widget clicks(Widget child) => opens == null
        ? child
        : TouchTarget.heard(
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: (tap) => _clicked = tap.globalPosition,
                onTap: () {
                  final box = context.findRenderObject()! as RenderBox;
                  // By a key, from its middle.
                  opens(
                    _clicked ?? box.localToGlobal(box.size.center(Offset.zero)),
                  );
                  _clicked = null;
                },
                child: child,
              ),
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
          IssueCard(
            issue: issue,
            now: widget.now,
            opens: opens != null,
            inPlace: widget.onOpen != null || issue.repository != null,
          ),
        );
      },
    );
  }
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
    this.inPlace = false,
  });

  final PullRequestIssue issue;
  final DateTime now;
  final bool opens;

  /// Whether the click opens it in the place of what its badge stands on,
  /// Shift+click at a glance (A770).
  final bool inPlace;

  /// What its foot says where a click opens it (page 98's `.ic-f`).
  static const opensLabel = 'A click opens it at a glance';
  static const opensInPlaceLabel = 'Shift+click opens it at a glance';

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
                      text: issue.named,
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
                        ageLabel(issue.openedAt, now),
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
                  inPlace ? opensInPlaceLabel : opensLabel,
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
    this.quiet = false,
    this.flush = false,
    this.short = false,
  });

  final String words;
  final bool yours;

  /// Whether a review requested says so in fewer words, `Requested again` for
  /// `Review requested again`, as its column's head, Whose move, says the
  /// rest (L719). Never in the phone's row, which has no head.
  final bool short;

  static final _requested = RegExp('^Review requested');

  static TextStyle _styleOf({required bool phone}) => TextStyle(
    fontSize: phone ? 12.5 : 11.5,
    fontWeight: FontWeight.w500,
    height: 1,
  );

  /// How wide the widest of [rows] whose review is requested is drawn in
  /// [context], whole, in a lane's column; 0 for none.
  static double requestsWidthOf(BuildContext context, List<PullRequest> rows) {
    final style = _styleOf(phone: false);
    final requests = {
      for (final row in rows)
        if (row.move.startsWith(_requested)) (row.move, row.yourMove),
    };
    var widest = 0.0;
    for (final (words, yours) in requests) {
      final width =
          lineWidthOf(context, words, style: style) +
          2 * _side +
          (yours ? _dot + _afterDot : 0);
      widest = math.max(widest, width);
    }
    return widest.ceilToDouble();
  }

  /// Whether your move asks nothing of you now, as on a pull request you
  /// ignored (page 138's `.pl.ig .mv.you`): it has no ground, and its dot is
  /// in the fourth ink.
  final bool quiet;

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
    final asks = yours && !quiet;
    final says = short ? words.replaceFirst(_requested, 'Requested') : words;
    return Container(
      height: tall,
      padding: EdgeInsets.symmetric(horizontal: flush && !asks ? 0 : _side),
      decoration: ControlDecoration(color: asks ? palette.accentSoft : null),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (yours) ...[
            Container(
              width: _dot,
              height: _dot,
              decoration: BoxDecoration(
                color: asks ? palette.accent : palette.ink4,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: _afterDot),
          ],
          Flexible(
            child: Text(
              says,
              semanticsLabel: says == words ? null : words,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: _styleOf(
                phone: phone,
              ).copyWith(color: asks ? palette.ink : palette.ink3),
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
/// failed, or the first cancelled over how many were where none failed (S897),
/// even while others still run, Running over how many of how many
/// are done while they run and none has failed (A385), or No checks over
/// none ran. On one [line], the phone's, it says how many failed or were
/// cancelled, or are done while they run, else that they passed or that there are none
/// (github.md, *Pull requests on the phone*), as its review's list does. Where
/// no column says that they're checks, what it [said] does, as on a review's
/// card (review-card/p1 A).
({String? mark, String words, String under, String line, String said}) checksOf(
  CheckCounts row,
) {
  final CheckCounts(:checks, :failedChecks, :cancelledChecks, :runningChecks) =
      row;
  if (checks == 0) {
    return (
      mark: null,
      words: 'No checks',
      under: 'none have run',
      line: 'No checks',
      said: 'No checks',
    );
  }
  if (row.notSuccessful) {
    String counts(String checks) => switch ((failedChecks, cancelledChecks)) {
      (0, _) => '$cancelledChecks of $checks cancelled',
      (_, 0) => '$failedChecks of $checks failed',
      _ => '$failedChecks of $checks failed, $cancelledChecks cancelled',
    };
    return (
      mark: '✕',
      words: row.failingCheck ?? '',
      under: counts('$checks'),
      line: counts('$checks'),
      said: counts(countLabel(checks, 'check')),
    );
  }
  if (runningChecks > 0) {
    final ended = checks - runningChecks;
    final done = '$ended of $checks done';
    return (
      mark: null,
      words: 'Running',
      under: done,
      line: done,
      said: '$ended of ${countLabel(checks, 'check')} done',
    );
  }
  return (
    mark: '✓',
    words: 'Passed',
    under: countLabel(checks, 'check'),
    line: 'Passed',
    said: '${countLabel(checks, 'check')} passed',
  );
}

/// How far a PR's checks are while they run, whole, as its review's Checks key says
/// it (review.md, *The list*; A809): how many are done of how many, then how many of
/// them failed or were cancelled, where any did, and how many are to go, as "497 of
/// 506 checks done, 2 failed, 9 to go". A skipped one is done.
String checksUnderWayOf(CheckCounts row) => [
  '${row.checks - row.runningChecks} of ${countLabel(row.checks, 'check')} done',
  if (row.failedChecks > 0) '${row.failedChecks} failed',
  if (row.cancelledChecks > 0) '${row.cancelledChecks} cancelled',
  '${row.runningChecks} to go',
].join(', ');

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
                color: row.notSuccessful ? palette.negative : palette.ink3,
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
    final (:words, :under, mark: _, line: _, said: _) = checksOf(row);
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
        fontSize: GitHubRowByline.phoneSize,
        color: row.checks == 0 ? palette.ink3 : palette.ink2,
      ),
    );
  }
}
