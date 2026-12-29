import 'dart:async';

import 'package:flutter/services.dart' show HardwareKeyboard;
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:ruddr_client/message_words.dart' show titleWordsOf;
import 'package:url_launcher/url_launcher.dart' show LaunchMode;

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/issues.dart';
import '../model/project.dart';
import '../model/pull_request.dart';
import '../model/unposted.dart';
import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/sizes.dart';
import '../theme/tokens.dart';
import '../widgets/avatar.dart';
import '../widgets/beam.dart' show AvatarPalettes;
import '../widgets/chips.dart' show Tabs;
import '../widgets/buttons.dart';
import '../widgets/github_face.dart';
import '../widgets/glide_list.dart';
import '../widgets/glyph.dart';
import '../widgets/popover.dart' show RightClickMenu, SheetTitle;
import '../widgets/shown_fade.dart';
import '../widgets/switch_band.dart';
import '../widgets/view_swap.dart';
import '../widgets/wheel_glide.dart';
import '../widgets/whole_or_none.dart' show WholeOrElse;
import '../widgets/width_builder.dart';
import 'ask_agent.dart' show AskRowMenu, StartIssueButton, StartIssueSheet;
import 'chat_menu.dart' show chatActionsProvider;
import 'issue_glance.dart';
import 'issue_view.dart' show issueOpenedProvider;
import 'find_field.dart';
import 'github_reach.dart';
import 'github_row.dart';
import 'issues_state.dart';
import 'list_spots.dart';
import 'list_groups.dart';
import 'message_text.dart' show gitHubTitleSpans, launchLinkProvider;
import 'on_its_way.dart';
import 'open_chat.dart' show openChatIdProvider;
import 'project_decisions.dart' show NoneFound;
import 'project_prs.dart'
    show ColumnName, PullRequestTile, projectPullRequestsProvider;
import 'chat_area.dart' show viewRise;
import 'project_unposted.dart';
import 'project_work.dart' show WorkChip;
import 'rail_state.dart' show ProjectPage;
import 'time.dart';
import 'unposted_state.dart';

// A project's Issues view (A400; github.md, *Issues*, *The list*; design
// page 106, The list): its repository's open issues in three tabs, Yours,
// Collaborators and Community, what's new since you last looked at a tab
// first, the latest on top, each row saying who spoke last and where its
// work stands, with Start on its hover.

/// The address of project [repository]'s issue [number] on GitHub, of the
/// repository it names as `owner/name`.
Uri issueOnGitHub(String repository, int number) =>
    Uri.https('github.com', '/$repository/issues/$number');

/// The columns of an issue's row (page 106's `.ir`): its author's face,
/// [face] wide, the issue, the rest, its Work, [work] wide, its Last word,
/// [lastWord] wide, and its time, [time] wide, [gap] apart, [side] in from
/// the row's sides.
abstract final class IssueColumns {
  static const face = 24.0;
  static const work = 170.0;
  static const lastWord = 132.0;
  static const time = 34.0;
  static const gap = 12.0;
  static const side = 8.0;

  /// How tall a row stands.
  static const height = 50.0;

  /// How narrow a row stands at its least: its columns, and the issue as
  /// wide as its Work. Narrower, as the list gives way to a review taking
  /// the window, it's cut at its end rather than pressed.
  static const least = face + work + work + lastWord + time + 4 * gap;

  /// [face], [issue], [work], [lastWord] and [time] in their columns.
  static Widget row({
    required Widget face,
    required Widget issue,
    required Widget work,
    required Widget lastWord,
    required Widget time,
  }) => WidthBuilder(
    builder: (context, width) {
      final row = Row(
        spacing: gap,
        children: [
          SizedBox(width: IssueColumns.face, child: face),
          Expanded(child: issue),
          SizedBox(width: IssueColumns.work, child: work),
          SizedBox(width: IssueColumns.lastWord, child: lastWord),
          SizedBox(width: IssueColumns.time, child: time),
        ],
      );
      if (width >= least) return row;
      return UnconstrainedBox(
        alignment: Alignment.centerLeft,
        constrainedAxis: Axis.vertical,
        clipBehavior: Clip.hardEdge,
        child: SizedBox(width: least, child: row),
      );
    },
  );
}

/// Project [project]'s Issues view's tabs, beside its heading (design page
/// 106's `.tabs.prt`): Yours, Collaborators and Community, each with how
/// many it holds, the rail's tabs (look.md, *Tabs*); then Unposted, with how
/// many wait there, while something does ([unposted]; page 122; A398). On
/// the phone they take the whole width ([fill]), each as wide as its words
/// need (design page 120).
class IssueTabSwitch extends ConsumerWidget {
  const IssueTabSwitch({
    super.key,
    required this.project,
    this.unposted = UnpostedTab.none,
    this.fill = false,
  });

  final ProjectId project;

  /// Unposted after its tabs ([useUnpostedTab]).
  final UnpostedTab unposted;

  /// Whether its tabs take the whole width they're given
  /// ([Tabs.fillsByWords]).
  final bool fill;

  /// How wide project [project]'s switch stands in [context]'s type, as a
  /// head lays out what stands beside it ([PullRequestLaneSwitch.widthsIn]).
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
      IssueTab.collaborators,
      onChosen: (_) {},
    );
    return (
      whole: tabs.wholeWidthIn(context),
      least: tabs.leastWidthIn(context),
    );
  }

  /// How many issues each of project [project]'s tabs holds, as [ref]
  /// watches them, equal while its counts are.
  static ({int yours, int collaborators, int community}) _sizesIn(
    WidgetRef ref,
    ProjectId project,
  ) => ref.watch(
    projectIssuesProvider(project).select((read) {
      var yours = 0;
      var collaborators = 0;
      var community = 0;
      for (final row in read.value?.rows ?? const <ProjectIssue>[]) {
        if (row.yours) yours++;
        switch (row.group) {
          case PullRequestLane.collaborators:
            collaborators++;
          case PullRequestLane.community:
            community++;
        }
      }
      return (yours: yours, collaborators: collaborators, community: community);
    }),
  );

  /// Its tabs, then Unposted, null among them, while it [unposted] stands.
  static Tabs<IssueTab?> _tabs(
    BuildContext context,
    ({int yours, int collaborators, int community}) sizes,
    UnpostedTab unposted,
    IssueTab? chosen, {
    required ValueChanged<IssueTab?> onChosen,
    bool fill = false,
  }) => Tabs<IssueTab?>(
    fillsByWords: fill,
    values: [...IssueTab.values, if (unposted.stands) null],
    chosen: chosen,
    labelOf: (tab) => tab?.label ?? UnpostedTab.label,
    sizeOf: (tab) => switch (tab) {
      IssueTab.yours => sizes.yours,
      IssueTab.collaborators => sizes.collaborators,
      IssueTab.community => sizes.community,
      null => unposted.count,
    },
    comesOf: (tab) => tab == null ? unposted.comes : 1,
    onChosen: onChosen,
    height: Tabs.heightOn(context),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) => _tabs(
    context,
    _sizesIn(ref, project),
    unposted,
    ref.watch(unpostedShownProvider((project, UnpostedKind.reply)))
        ? null
        : ref.watch(issueTabProvider(project)),
    onChosen: (tab) {
      final chosen = ref.read(
        unpostedChosenProvider((project, UnpostedKind.reply)).notifier,
      );
      if (tab == null) return chosen.show();
      chosen.leave();
      ref.read(issueTabProvider(project).notifier).show(tab);
    },
    fill: fill,
  );
}

/// What Find holds in project [ProjectId]'s Issues view, kept by the window
/// while it runs.
final issuesFindProvider =
    NotifierProvider.family<IssuesFinding, String, ProjectId>(
      IssuesFinding.new,
    );

class IssuesFinding extends Notifier<String> {
  IssuesFinding(this.project);

  final ProjectId project;

  @override
  String build() => '';

  void look(String words) => state = words;
}

/// Find, in a project's Issues view's head (github.md, *Find narrows the
/// tab as you type*): it narrows the tab shown; Escape or × clears it. A
/// [FindField] this narrow draws no count of what it found. Where the head
/// can't hold it at its width, as beside a review that takes the window, and
/// while Unposted, a fourth tab, takes its room ([asGlass]; design page 122;
/// A398), it rests as its glass. A click on that opens the field in its
/// place, with the keys in it, as Ctrl+F does, the rest of the head giving
/// way, and it folds back once the keys leave it empty. The phone's app bar
/// has its own ([IssuesBarFind]).
class IssuesFind extends HookConsumerWidget {
  const IssuesFind({super.key, required this.project, this.asGlass = false});

  final ProjectId project;

  /// Whether it rests as its glass, whatever room the head has.
  final bool asGlass;

  /// How wide it stands in the head (page 106's `.iv .find`).
  static const width = 142.0;

  /// What it says while empty, and what its glass does.
  static const hint = 'Find an issue';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final find = ref.watch(issuesFindProvider(project));
    final focus = useFocusNode(debugLabel: hint);
    final focused = useListenableSelector(focus, () => focus.hasFocus);
    // Its field open, or its glass; null where the head's room says.
    final bool? opens = focused || find.isNotEmpty
        ? true
        : asGlass
        ? false
        : null;
    final motion = useAnimationController(initialValue: opens ?? true ? 1 : 0)
      ..duration = Motion.of(context).medium;
    final open = useMemoized(() => Motion.curved(motion), [motion]);
    useEffect(() => open.dispose, [open]);
    // Whether its field stood as the head last laid it out, and as the room
    // last said, which it goes back to.
    final stood = useRef(opens ?? true);
    final byRoom = useRef(true);
    final was = useRef(opens);
    useEffect(() {
      if (was.value == null && opens != null) {
        byRoom.value = stood.value;
        motion.value = stood.value ? 1 : 0;
      }
      was.value = opens;
      opens ?? byRoom.value ? motion.forward() : motion.reverse();
      return null;
    }, [opens]);
    final share = useAnimation(open);
    return WholeOrElse(
      between: false,
      shows: opens == null && !motion.isAnimating ? null : share,
      onWhole: (whole) => stood.value = whole,
      whole: SizedBox(
        width: width,
        child: FindField(
          hint: hint,
          text: find,
          onChanged: ref.read(issuesFindProvider(project).notifier).look,
          maxWidth: width,
          focusNode: focus,
        ),
      ),
      instead: IconButtonGhost(
        glyph: Glyphs.search,
        label: hint,
        onPressed: focus.requestFocus,
      ),
    );
  }
}

/// [IssuesFind] in the phone's app bar, as wide as the bar gives it, which
/// stands it as its glass until a tap opens it, with how many it found in
/// the tab on show, Unposted too (design pages 120 and 122).
class IssuesBarFind extends ConsumerWidget {
  const IssuesBarFind({super.key, required this.project});

  final ProjectId project;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final find = ref.watch(issuesFindProvider(project));
    final asked = find.trim();
    final unposted = (project, UnpostedKind.reply);
    final found = asked.isEmpty
        ? null
        : ref.watch(unpostedShownProvider(unposted))
        ? ref
              .watch(unpostedProvider(unposted))
              ?.where((row) => unpostedHolds(row, asked))
              .length
        : ref.watch(
            issuesFoundProvider((
              project: project,
              repository: ref.watch(projectGitHubProvider(project)),
              tab: ref.watch(issueTabProvider(project)),
              words: asked,
            )).select((found) => found.value?.length),
          );
    return FindField(
      hint: IssuesFind.hint,
      text: find,
      onChanged: ref.read(issuesFindProvider(project).notifier).look,
      found: found,
      maxWidth: double.infinity,
    );
  }
}

/// What Find found in a project's tab, by the project, the repository it
/// reads, the tab and the words, as the server's copy of that repository
/// answers it (S579): one's answer never narrows another's rows (A493).
final issuesFoundProvider = FutureProvider.autoDispose
    .family<
      List<IssueFound>,
      ({ProjectId project, String? repository, IssueTab tab, String words})
    >(
      (ref, of) => ref
          .read(backendProvider)
          .findIssues(of.project, of.tab, of.words.trim()),
      retry: (_, _) => null,
    );

/// What a row says after its number where Find matched it outside its own
/// words (A400's answer 5): in a comment, or in its text; none where its
/// number, its title or its author holds what you typed.
String? foundInLabel(IssueFound found) => switch (found.where) {
  IssueFoundIn.comment => 'in a comment',
  IssueFoundIn.post => 'in its text',
  IssueFoundIn.label => 'in a label',
  IssueFoundIn.number || IssueFoundIn.title || IssueFoundIn.author => null,
};

/// Project [project]'s open issues in the tab its switch shows
/// ([IssueTabSwitch]), another tab fading in as another view does
/// (motion.md, *Another view fades in*): one to its right forward, from
/// below, one to its left back, from above ([IssuesTabList]). A row's
/// click opens its issue in the list's place, which ‹ brings back as it
/// was (A432); with Shift, at a glance over the list ([IssueGlanceOver]),
/// which goes as the view does. Leaving the view moves the tab's look, for
/// every device. Under Unposted, a further tab, your replies that wait for
/// Post ([UnpostedList]; design page 122; A398), the tab you were on back in
/// its place once the last goes.
class ProjectIssuesList extends HookConsumerWidget {
  const ProjectIssuesList({
    super.key,
    required this.project,
    this.switchOver = false,
  });

  final Project project;

  /// Whether its tabs stand over it, in a band of their own
  /// ([SwitchBand]), where its view's head can't hold them beside its
  /// heading, as the PRs' lanes' switch does, and on the phone, whose app
  /// bar holds none (A473).
  final bool switchOver;

  /// The room at the list's sides.
  static const sides = 12.0;

  /// The room at the list's sides in [context], which on the phone stands
  /// its rows' faces where every list there stands its own, as the PRs'
  /// lanes do (design page 120).
  static double sidesOf(BuildContext context) =>
      FormFactor.of(context) == FormFactor.phone
      ? Sizes.phone.rowPadding.left - IssueColumns.side
      : sides;

  /// Its line for [count] issues that came in since the tab opened.
  static String cameInLabel(int count) => '$count new since you opened it';

  /// What its face at rest says for a tab with no issue, once its reading
  /// has ended (github.md; A470).
  static const noneLabel = 'No open issues';

  /// Its line for a Find that matched none in the tab (github.md).
  static const nothingFoundLabel = 'No results';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = project.id;
    final tab = ref.watch(issueTabProvider(id));
    final looking = ref.read(issuesLookProvider(id).notifier);
    final glance = ref.read(issueGlanceProvider(id).notifier);
    // As the view goes, you leave the tab, and a glance it opened goes with
    // it, never over the PRs' lanes.
    useEffect(
      () => () {
        looking.leave();
        Future.microtask(glance.dropFromIssues);
      },
      const [],
    );
    final of = (id, UnpostedKind.reply);
    final unposted = useUnpostedShown(ref, of);
    final unpostedTab = useUnpostedTab(context, ref, of);
    // Unposted takes you off the tab as another does.
    useEffect(() {
      if (unposted) looking.leave();
      return null;
    }, [unposted]);
    final at = unposted ? IssueTab.values.length : tab.index;
    final was = useRef(at);
    final forward = at >= was.value;
    was.value = at;
    final list = IssueGlanceScope(
      project: id,
      child: Stack(
        fit: StackFit.expand,
        children: [
          UnpostedPost(
            project: id,
            builder: (context, post) => ViewSwap(
              rise: forward ? viewRise : -viewRise,
              child: unposted
                  ? UnpostedList(
                      key: const ValueKey(#unposted),
                      project: project,
                      kind: UnpostedKind.reply,
                      sides: sidesOf(context),
                      find: ref.watch(issuesFindProvider(id)),
                      onPost: post,
                    )
                  // Another repository's is a list of its own, in this one's
                  // place at once: none of what it held, its order or its
                  // look, is that one's (A493).
                  : KeyedSubtree(
                      key: ValueKey(tab),
                      child: IssuesTabList(
                        key: ValueKey(project.gitHub),
                        project: project,
                        tab: tab,
                      ),
                    ),
            ),
          ),
          IssueGlanceOver(project: id, fromIssues: true),
        ],
      ),
    );
    if (!switchOver) return list;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SwitchBand(
          side: sidesOf(context) + IssueColumns.side,
          child: IssueTabSwitch(
            project: id,
            unposted: unpostedTab,
            fill: FormFactor.of(context) == FormFactor.phone,
          ),
        ),
        Expanded(child: list),
      ],
    );
  }
}

/// [tab] of project [project]'s open issues: the columns' names over its
/// rows (page 106's `.col-h`); what changed since you last looked at it
/// first, under New since you last looked, with its count, the rest under
/// Earlier, neither head shown with nothing new; the latest on top. Each
/// time it opens, once the server has told the issues and its first read
/// of GitHub ended, it takes its look ([IssuesLooking.open]): its rows
/// stand where they stand from then on, what came in since waits, a line
/// at the top saying how many, which takes the next look. Until then it
/// draws what was kept, in the order a look would give. It comes back
/// scrolled where it was left. Find narrows it, each row Find matched
/// outside its words saying where, the last answer standing while the next
/// is on its way; Nothing found where it matched none. With GitHub out of
/// reach, a line says since when, over the rows from the copy, or over the
/// face where it holds none ([GitHubOutOfReach]). With no issue, nothing come
/// in since it opened and no Find asked, Ruddr's face at rest says No open
/// issues, and the repository, as the PRs' lanes say theirs (A470); with none
/// ever read, it says it couldn't read them, with Try again. It's one
/// repository's: another's, as your pick of your fork's source or your fork
/// reads it, is another list (A493).
class IssuesTabList extends HookConsumerWidget {
  const IssuesTabList({super.key, required this.project, required this.tab});

  final Project project;
  final IssueTab tab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = project.id;
    final read = ref.watch(projectIssuesProvider(id));
    final issues = read.value;
    final told =
        issues != null &&
        issues.read &&
        issues.everRead &&
        ref.read(projectIssuesProvider(id).notifier).told;
    final looking = ref.read(issuesLookProvider(id).notifier);
    // Its look, taken once each time it opens, on what the server holds
    // now, once a read of GitHub has ended, its rows coming one by one
    // until then; and held until the line of what came in takes the next:
    // it stands as it was as the tab goes, whatever the next one takes. One
    // that lists none has no row to keep still, and takes the next by
    // itself as an issue of your own comes in.
    final look = useState<IssuesLook?>(null);
    final opened = useRef(false);
    final held = look.value;
    final again = issues != null && held != null && held.takesNext(issues);
    if (told && (!opened.value || again)) {
      opened.value = true;
      Future.microtask(() {
        if (context.mounted) look.value = looking.open(issues, tab);
      });
    }
    final drawn = switch (issues) {
      final issues? when held == null || again => IssuesLook.of(issues, tab),
      _ => held,
    };
    final asked = ref.watch(issuesFindProvider(id)).trim();
    final asking = issuesFoundProvider((
      project: id,
      repository: project.gitHub,
      tab: tab,
      words: asked,
    ));
    final finding = asked.isEmpty ? null : ref.watch(asking);
    // The last answer stands while the next is on its way.
    final lastFound = useRef<List<IssueFound>?>(null);
    if (asked.isEmpty) lastFound.value = null;
    if (finding?.value case final value?) lastFound.value = value;
    final found = finding == null || finding.hasError
        ? null
        : finding.value ?? lastFound.value;
    final now = useTime(ref.watch(clockProvider), (now) {
      DateTime? soonest;
      for (final row in issues?.rows ?? const <ProjectIssue>[]) {
        final next = waitLabelChanges(row.at, now);
        if (soonest == null || next.isBefore(soonest)) soonest = next;
      }
      return soonest;
    });
    final failed = "Couldn't read ${project.name}'s issues";
    final readAgain = ref.read(projectIssuesProvider(id).notifier).readAgain;
    final reading = issues != null && issues.neverRead
        ? ViewFailed(failed, why: GitHubOutOfReach.why, again: readAgain)
        : issues != null && (issues.read || issues.rows.isNotEmpty)
        ? finding != null && finding.hasError
              ? waitOf(
                  finding,
                  reading: '',
                  failed: "Couldn't find “$asked” in ${project.name}'s issues",
                  again: () => ref.invalidate(asking),
                )
              : null
        : waitOf(
            issues == null ? read : const AsyncLoading<ProjectIssues>(),
            reading: "Reading ${project.name}'s issues",
            failed: failed,
            again: readAgain,
            toDo: 'see Issues',
          );
    final shown = switch ((issues, drawn)) {
      (final issues?, final drawn?) => drawn.rowsOf(issues),
      _ => (fresh: const <ProjectIssue>[], earlier: const <ProjectIssue>[]),
    };
    final byFind = {for (final each in found ?? const []) each.number: each};
    bool narrowed(ProjectIssue row) =>
        found == null || byFind.containsKey(row.number);
    final fresh = [...shown.fresh.where(narrowed)];
    final earlier = [...shown.earlier.where(narrowed)];
    final cameIn = again
        ? 0
        : switch ((issues, look.value)) {
            (final issues?, final look?) => look.cameIn(issues),
            _ => 0,
          };
    // Whether a reading ended with none in the tab, nothing come in since
    // it opened. One read again, as when the view opens again, says so
    // still until an issue comes or the reading fails (loading.md: a view
    // opened before shows what it had), as the PRs' lanes do. A Find
    // asked says what it found instead.
    final empty = useRef(false);
    empty.value =
        issues != null &&
        !issues.neverRead &&
        shown.fresh.isEmpty &&
        shown.earlier.isEmpty &&
        cameIn == 0 &&
        (issues.read || empty.value);
    final wait = empty.value && finding == null
        ? ViewNone(ProjectIssuesList.noneLabel, where: project.gitHub)
        : reading;
    // The PRs' list, read with the issues, so that one opened from its row
    // says which closes it from its first frame ([pullClosingProvider]).
    ref.listen(projectPullRequestsProvider(id), (_, _) {});
    Widget tile(ProjectIssue row) => IssueTile(
      key: ValueKey(('issue', row.number)),
      project: project,
      row: row,
      now: now,
      found: switch (byFind[row.number]) {
        final found? => foundInLabel(found),
        null => null,
      },
      // In the list's place, which ‹ brings back as it was (A432), or at
      // a glance over the list with Shift.
      onOpen: (at, {required atGlance}) => atGlance
          ? ref
                .read(issueGlanceProvider(id).notifier)
                .open(row.number, null, at: at, fromIssues: true)
          : ref
                .read(issueOpenedProvider(id).notifier)
                .open(row.number, from: ProjectPage.issues),
    );
    final spots = ref.read(listSpotsProvider);
    final listed = (tab, project.gitHub);
    final phone = FormFactor.of(context) == FormFactor.phone;
    final sides = ProjectIssuesList.sidesOf(context);
    // Under the phone's tabs, which keep their own room.
    final padding = EdgeInsets.fromLTRB(sides, phone ? 0 : 6, sides, 24);
    return WaitsFor(
      wait: wait,
      frame: (face) => UnderGitHubReach(
        since: issues?.outOfReachSince,
        padding: padding,
        face: face,
      ),
      builder: (context) => Semantics(
        container: true,
        label: "The project's issues",
        child: GlideScrollView.slivers(
          // Each tab stands where you left it, what Find finds from its
          // top (A344).
          spot: found != null ? null : spots.projectScrollOf(id, listed),
          padding: padding,
          slivers: [
            // No column is named on the phone, whose rows stand in lines.
            if (!phone) const SliverToBoxAdapter(child: IssueColumnsHead()),
            GlideList(
              rows: found != null ? null : spots.projectRowsOf(id, listed),
              children: [
                if (issues?.outOfReachSince case final since?)
                  GitHubOutOfReach(
                    key: const ValueKey(#outOfReach),
                    since: since,
                  ),
                if (cameIn > 0)
                  _CameIn(
                    key: const ValueKey(#cameIn),
                    count: cameIn,
                    onTap: () {
                      if (issues != null) {
                        look.value = looking.open(issues, tab);
                      }
                    },
                  ),
                if (fresh.isEmpty && earlier.isEmpty && found != null)
                  const NoneFound(
                    ProjectIssuesList.nothingFoundLabel,
                    key: ValueKey(#nothingFound),
                  ),
                if (fresh.isNotEmpty) ...[
                  ListSection(
                    'New since you last looked',
                    fresh.length,
                    key: const ValueKey(#fresh),
                  ),
                  for (final row in fresh) tile(row),
                  const ListSection('Earlier', null, key: ValueKey(#earlier)),
                ],
                for (final row in earlier) tile(row),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// The names of an issue row's columns over the rows (page 106's
/// `.col-h`): Issue, Work and Last word, over their columns, as a PRs'
/// lane names its own ([ColumnName]).
class IssueColumnsHead extends StatelessWidget {
  const IssueColumnsHead({super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      IssueColumns.side,
      10,
      IssueColumns.side,
      6,
    ),
    child: IssueColumns.row(
      face: const SizedBox.shrink(),
      issue: const ColumnName('Issue'),
      work: const ColumnName('Work'),
      lastWord: const ColumnName('Last word'),
      time: const SizedBox.shrink(),
    ),
  );
}

/// The line over a tab's rows for what came in since it opened: how many,
/// muted, a click on it taking the next look.
class _CameIn extends StatelessWidget {
  const _CameIn({super.key, required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Semantics(
      button: true,
      label: ProjectIssuesList.cameInLabel(count),
      excludeSemantics: true,
      onTap: onTap,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 6, 8, 4),
            child: Text(
              ProjectIssuesList.cameInLabel(count),
              style: TextStyle(fontSize: FontSizes.xs, color: palette.ink3),
            ),
          ),
        ),
      ),
    );
  }
}

/// An issue's row (design page 106's `.ir`): its author's face; its title,
/// its code spans drawn as code, over its number and its author, you for
/// yours, and where Find matched it ([found]), muted; its Work, the chat it
/// was started in, by its face and name, which opens it, then a badge for
/// each PR that closes it, which opens its review here; its Last word, who
/// spoke last by their face and name, or No reply yet; and its time. Its
/// hover holds Start where its work will stand, none with a chat on it,
/// and GitHub's door over its time. A click elsewhere on it is [onOpen],
/// from where it was clicked, at a glance when Shift is held.
///
/// On the phone it says the same in lines (design page 120; github.md,
/// *Issues on the phone*): its title and its time; its number and its
/// author, and its Last word; and its Work on a line of its own, only where
/// there is any. A long press opens what its hover holds, in a sheet
/// ([AskRowMenu]).
class IssueTile extends HookConsumerWidget {
  const IssueTile({
    super.key,
    required this.project,
    required this.row,
    required this.now,
    this.found,
    required this.onOpen,
  });

  final Project project;
  final ProjectIssue row;
  final DateTime now;
  final String? found;
  final void Function(Offset at, {required bool atGlance}) onOpen;

  /// A row's label, as its semantics say it: its number and its title.
  static String labelOf(ProjectIssue row) =>
      'Issue #${row.number}, ${titleWordsOf(row.title)}';

  /// GitHub's door's words.
  static const gitHubLabel = 'Open on GitHub';

  /// The room above and under its lines on the phone (page 120's
  /// `.ppr.is`), and between them.
  static const _phoneRoom = 9.0;
  static const _linesGap = 5.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final hovered = useState(false);
    final starting = useState(false);
    final tapped = useRef(Offset.zero);
    final chat = switch (row.chat) {
      final id? => ref.watch(
        chatsProvider.select(
          (chats) => chats.value?.where((each) => each.id == id).firstOrNull,
        ),
      ),
      null => null,
    };
    final phone = FormFactor.of(context) == FormFactor.phone;
    final repository = project.gitHub;
    // By the row's ref, or its menu's, which can outlast it.
    final onGitHub = repository == null
        ? null
        : (WidgetRef ref) => unawaited(
            ref.read(launchLinkProvider)(
              issueOnGitHub(repository, row.number),
              mode: LaunchMode.externalApplication,
            ),
          );
    final bylineSize = GitHubRowByline.sizeOn(context);
    final title = GitHubRowTitle(row.title);
    final byline = GitHubRowByline(
      number: row.number,
      by: row.byYou ? 'you' : row.author,
      found: found,
    );
    final time = GitHubRowTime(spanLabel(now.difference(row.at)));
    final lastWord = switch (row.lastWord) {
      final word? => Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 7,
        children: [
          GitHubFace(login: word.login, url: word.avatarUrl, size: 16),
          Flexible(
            child: Text(
              word.byYou ? 'you' : word.login,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: bylineSize, color: palette.ink2),
            ),
          ),
        ],
      ),
      null => Text(
        'No reply yet',
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: bylineSize, color: palette.ink4),
      ),
    };
    void opened() => onOpen(
      tapped.value,
      atGlance: !phone && HardwareKeyboard.instance.isShiftPressed,
    );
    if (phone) {
      return Semantics(
        label: labelOf(row),
        child: RightClickMenu(
          // What the desktop's row shows on a hover, Start, or the chat that
          // works on it in its place, then GitHub's door (github.md, *Issues
          // on the phone*; design page 120).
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
            works: switch (chat) {
              final chat? => (
                chat: chat,
                onOpen: () =>
                    ref.read(openChatIdProvider.notifier).open(chat.id),
              ),
              null => null,
            },
            asks: (glyph: Glyphs.start, label: StartIssueSheet.head),
            ask: row.chat != null
                ? null
                : (asked) => StartIssueButton(
                    project: project.id,
                    number: row.number,
                    title: row.title,
                    openOn: asked,
                    button: (_) => const SizedBox.shrink(),
                  ),
            onGitHub: onGitHub == null ? null : () => onGitHub(ref),
          ),
          child: ListRowGround(
            padding: const EdgeInsets.symmetric(
              horizontal: IssueColumns.side,
              vertical: _phoneRoom,
            ),
            onTap: opened,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: IssueColumns.gap,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: GitHubFace(
                    login: row.author,
                    url: row.avatarUrl,
                    size: PullRequestTile.phoneFace,
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: _linesGap,
                    children: [
                      Row(
                        spacing: 10,
                        children: [
                          Expanded(child: title),
                          time,
                        ],
                      ),
                      // Short of room, who spoke last gives way at half the
                      // line, its number and its author taking the rest.
                      WidthBuilder(
                        builder: (context, width) => Row(
                          spacing: 10,
                          children: [
                            Expanded(child: byline),
                            ConstrainedBox(
                              constraints: BoxConstraints(maxWidth: width / 2),
                              child: lastWord,
                            ),
                          ],
                        ),
                      ),
                      if (chat != null || row.pulls.isNotEmpty)
                        _Work(project: project, row: row, chat: chat),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }
    final showsHover = hovered.value || starting.value;
    return Semantics(
      label: labelOf(row),
      child: Listener(
        onPointerDown: (event) => tapped.value = event.position,
        child: ListRowGround(
          padding: const EdgeInsets.symmetric(horizontal: IssueColumns.side),
          minHeight: IssueColumns.height,
          onHover: (over) => hovered.value = over,
          onTap: opened,
          child: IssueColumns.row(
            face: Center(
              child: GitHubFace(
                login: row.author,
                url: row.avatarUrl,
                size: IssueColumns.face,
              ),
            ),
            issue: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 3.5,
              children: [title, byline],
            ),
            work: _Work(
              project: project,
              row: row,
              chat: chat,
              start: ShownFade(
                shown: showsHover,
                rest: const SizedBox.shrink(),
                child: StartIssueButton(
                  project: project.id,
                  number: row.number,
                  title: row.title,
                  onOpen: (open) => starting.value = open,
                ),
              ),
            ),
            lastWord: lastWord,
            // GitHub's door over the time, on its hover.
            time: Stack(
              alignment: Alignment.centerRight,
              children: [
                time,
                if (onGitHub != null)
                  ShownFade(
                    shown: showsHover,
                    rest: const SizedBox.shrink(),
                    child: ColoredBox(
                      color: Color.alphaBlend(palette.hover, palette.page),
                      child: IconButtonGhost(
                        glyph: Glyphs.external,
                        label: gitHubLabel,
                        onPressed: () => onGitHub(ref),
                      ),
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

/// An issue row's Work (page 106's `.wk`): the chat it was started in, by
/// its face and name, a click opening it; then a badge for each PR that
/// closes it, a click opening its review here; with no chat, [start], where
/// the work will stand, as the desktop's row has it on its hover.
class _Work extends ConsumerWidget {
  const _Work({
    required this.project,
    required this.row,
    required this.chat,
    this.start,
  });

  final Project project;
  final ProjectIssue row;
  final Chat? chat;
  final Widget? start;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final chat = this.chat;
    return Row(
      spacing: 8,
      children: [
        if (chat != null)
          Flexible(
            child: Semantics(
              button: true,
              label: 'Open ${chat.name}',
              child: MouseRegion(
                cursor: SystemMouseCursors.click,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () =>
                      ref.read(openChatIdProvider.notifier).open(chat.id),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 7,
                    children: [
                      Avatar(
                        seed: chat.avatarSeed,
                        colors: AvatarPalettes.of(chat.palette),
                        size: 16,
                      ),
                      Flexible(
                        child: Text(
                          chat.name,
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12.7, color: palette.ink),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        for (final number in row.pulls)
          Semantics(
            button: true,
            label: 'Open #$number',
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              child: GestureDetector(
                onTap: () => ref
                    .read(chatActionsProvider)
                    .reviewPull(project.id, number),
                child: WorkChip(
                  label: '#$number',
                  glyph: Glyphs.pullRequest,
                  glyphInk: palette.positive,
                  outlined: true,
                  inLine: true,
                ),
              ),
            ),
          ),
        if (chat == null && row.chat == null) ?start,
      ],
    );
  }
}
