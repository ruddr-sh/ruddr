import 'dart:async';

import 'package:flutter/services.dart' show HardwareKeyboard;
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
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
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/control.dart';
import '../widgets/end_actions.dart';
import '../widgets/github_face.dart';
import '../widgets/glyph.dart';
import '../widgets/none_found.dart';
import '../widgets/popover.dart' show MenuItem;
import '../widgets/tip.dart';
import '../widgets/touch_target.dart';
import '../widgets/whole_or_none.dart' show WholeOrElse;
import '../widgets/width_builder.dart';
import 'ask_agent.dart' show AskRowMenu, StartIssueButton, StartIssueSheet;
import 'chat_avatar.dart' show ChatAvatar;
import 'chat_menu.dart' show chatActionsProvider;
import 'issue_glance.dart';
import 'issue_view.dart' show issueOpenedProvider;
import 'find_field.dart';
import 'github_reach.dart';
import 'github_row.dart';
import 'github_tabs.dart';
import 'issues_state.dart';
import 'list_groups.dart';
import 'message_text.dart' show launchLinkProvider;
import 'on_its_way.dart';
import 'open_chat.dart' show openChatIdProvider;
import 'page_pane.dart' show MoreBadges;
import 'project_prs.dart' show projectPullRequestsProvider;
import 'project_work.dart' show WorkChip;
import 'rail_choices.dart' show railChoicesProvider;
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

/// The columns of an issue's row (page 106's `.ir`; page 157's `.lst.two`): its
/// author's face, the issue, the rest, its [pull] request and its [agent], each a
/// column, its Last word, [lastWord] wide, and its time, [time] wide, [gap] apart.
abstract final class IssueColumns {
  static const pull = 92.0;
  static const agent = 142.0;
  static const lastWord = 132.0;
  static const time = GitHubRowTime.width;
  static const gap = GitHubRows.gap;

  /// How tall a row stands.
  static const height = 50.0;

  /// How wide the agent's column stands without its name, which goes first as
  /// the list narrows: its face, and how many more there are.
  static const agentFace = 44.0;

  /// What a row's columns take but its issue's and its agent's, with the room
  /// between them.
  static const _others = GitHubRows.face + pull + lastWord + time + 5 * gap;

  /// How narrow a row still names its agent: its issue as wide as its pull
  /// request and its agent beside it.
  static const _named = _others + agent + pull + gap + agent;

  /// How narrow a row stands at its least. Narrower, as the list gives way to a
  /// review taking the window, it's cut at its end rather than pressed.
  static const least = 588.0;

  /// [face], [issue], [pull], [agent], these two told whether the agent has its
  /// name, [lastWord] and [time] in their columns.
  static Widget row({
    required Widget face,
    required Widget Function({required bool named}) issue,
    required Widget pull,
    required Widget Function({required bool named}) agent,
    required Widget lastWord,
    required Widget time,
  }) => WidthBuilder(
    builder: (context, width) {
      final named = width >= _named;
      final row = Row(
        spacing: gap,
        children: [
          SizedBox(width: GitHubRows.face, child: face),
          Expanded(child: issue(named: named)),
          SizedBox(width: IssueColumns.pull, child: pull),
          SizedBox(
            width: named ? IssueColumns.agent : agentFace,
            child: agent(named: named),
          ),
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

/// Which tab project [ProjectId]'s Issues view shows: the one you left it
/// on, kept by the window while it runs (github.md: "The list opens on the
/// tab you left it on"), Collaborators before you've left one.
final issueTabProvider =
    NotifierProvider.family<GitHubTabShown<IssueTab>, IssueTab, ProjectId>(
      (_) => GitHubTabShown(IssueTab.collaborators),
    );

/// A project's Issues' tabs (design page 106's `.tabs.prt`): Yours,
/// Collaborators and Community, each with how many it holds.
final issueTabs = GitHubTabs<IssueTab>(
  values: IssueTab.values,
  labelOf: (tab) => tab.label,
  sizesIn: _tabSizesIn,
  shown: issueTabProvider.call,
  unposted: UnpostedKind.reply,
);

/// How many issues each of project [project]'s tabs holds, as [ref] watches
/// them, by a record, equal while its counts are.
int Function(IssueTab tab) _tabSizesIn(WidgetRef ref, ProjectId project) {
  final sizes = ref.watch(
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
  return (tab) => switch (tab) {
    IssueTab.yours => sizes.yours,
    IssueTab.collaborators => sizes.collaborators,
    IssueTab.community => sizes.community,
  };
}

/// A project's Issues' switch ([issueTabs]).
typedef IssueTabSwitch = GitHubTabSwitch<IssueTab>;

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

/// Whether project [ProjectId]'s Issues lists only the issues an open pull
/// request closes (issue-agents/p1 A), in each of its tabs: off as the view
/// opens, since it lasts as long as that shows.
final issuesWithPullProvider = NotifierProvider.autoDispose
    .family<IssuesWithPull, bool, ProjectId>((_) => IssuesWithPull());

class IssuesWithPull extends Notifier<bool> {
  @override
  bool build() => false;

  void turn() => state = !state;
}

/// The button that keeps the issues an open pull request closes, and lets the
/// others back ([issuesWithPullProvider]): beside the column's name (page 157's
/// `.prf`), and in the phone's [appBar], which has no columns, beside Find's
/// glass.
class IssuesWithPullButton extends ConsumerWidget {
  const IssuesWithPullButton({
    super.key,
    required this.project,
    this.appBar = false,
  });

  final ProjectId project;
  final bool appBar;

  static const label = 'Only with a pull request';

  /// How big it is beside the column's name.
  static const side = 20.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) => IconButtonGhost(
    glyph: Glyphs.filter,
    label: label,
    small: !appBar,
    side: appBar ? null : side,
    color: appBar ? null : Palette.of(context).ink3,
    pressed: ref.watch(issuesWithPullProvider(project)),
    onPressed: ref.read(issuesWithPullProvider(project).notifier).turn,
  );
}

/// Find, in a project's Issues view's head (github.md, *Find narrows the
/// tab as you type*): it narrows the tab shown; Escape or × clears it. It takes
/// the room its head leaves it, [width], from [least] to [most], and says what it
/// looks through where that holds the words. Where the head can't hold it at its
/// least, as with a review beside the list, and
/// while Unposted, a fourth tab, takes its room ([asGlass]; design page 122;
/// A398), it rests as its glass. A click on that opens the field in its
/// place, with the keys in it, as Ctrl+F does, the rest of the head giving
/// way, and it folds back once the keys leave it empty. The phone's app bar
/// has its own ([IssuesBarFind]).
class IssuesFind extends HookConsumerWidget {
  const IssuesFind({
    super.key,
    required this.project,
    this.width = least,
    this.asGlass = false,
  });

  final ProjectId project;
  final double width;

  /// Whether it rests as its glass, whatever room the head has.
  final bool asGlass;

  /// How wide it stands in the head at the least (page 106's `.iv .find`), and
  /// at the most (page 157's).
  static const least = 142.0;
  static const most = 300.0;

  /// What it says while empty, and what its glass does; and in more room, what
  /// it looks through.
  static const hint = 'Find an issue';
  static const wideHint = 'Find by title, person, label or words';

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
          hint: FindField.holds(context, wideHint, width) ? wideHint : hint,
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
    // The issues the filter keeps; all of them while it's off.
    final kept = ref.watch(issuesWithPullProvider(project))
        ? {
            for (final row
                in ref.watch(projectIssuesProvider(project)).value?.rows ??
                    const <ProjectIssue>[])
              if (row.pulls.isNotEmpty) row.number,
          }
        : null;
    final found = asked.isEmpty
        ? null
        : ref.watch(unpostedShownProvider(unposted))
        ? ref
              .watch(unpostedProvider(unposted))
              ?.where((row) => unpostedHolds(row, asked))
              .length
        : ref
              .watch(
                issuesFoundProvider((
                  project: project,
                  repository: ref.watch(projectGitHubProvider(project)),
                  tab: ref.watch(issueTabProvider(project)),
                  words: asked,
                )),
              )
              .value
              ?.found
              .where((one) => kept?.contains(one.number) ?? true)
              .length;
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
      IssuesFound,
      ({ProjectId project, String? repository, IssueTab tab, String words})
    >(
      (ref, of) => ref
          .read(backendProvider)
          .findIssues(of.project, of.tab, of.words.trim()),
      retry: (_, _) => null,
    );

/// What a row says after its number where Find matched it by what it doesn't show
/// (A400's answer 5; page 157's rule 5): who answered it, or in whose comment it
/// says so, say; [chatName] names the chat it matched by. None where the row shows
/// what you typed, as its agent's name while that stands ([named]).
String? foundInLabel(IssueFound found, {String? chatName, bool named = true}) =>
    switch ((found.where, found.login)) {
      (IssueFoundIn.answered, final login?) => '$login answered',
      (IssueFoundIn.assignee, final login?) => 'assigned to $login',
      (IssueFoundIn.comment, final login?) => "in a comment of $login's",
      (IssueFoundIn.comment, null) => 'in a comment',
      (IssueFoundIn.post, _) => 'in its text',
      (IssueFoundIn.label, _) => 'in a label',
      (IssueFoundIn.pull, _) => switch (found.pull) {
        final pull? => '#$pull closes it',
        null => null,
      },
      (IssueFoundIn.chat, _) || (IssueFoundIn.shown, _) => switch (chatName) {
        final name? when !named || found.where == IssueFoundIn.chat =>
          'with $name',
        _ => null,
      },
      (
        IssueFoundIn.number ||
            IssueFoundIn.title ||
            IssueFoundIn.author ||
            IssueFoundIn.answered ||
            IssueFoundIn.assignee,
        _,
      ) =>
        null,
    };

/// Project [project]'s open issues in the tab its switch shows
/// ([IssueTabSwitch], [IssuesTabList]), or your replies that wait for Post
/// under Unposted ([GitHubTabsView]). A row's click opens its issue in the
/// list's place, which ‹ brings back as it was (A432); with Shift, at a glance
/// over the list ([IssueGlanceOver]), which goes as the view does. Leaving the
/// view moves the tab's look, for every device.
class ProjectIssuesList extends HookConsumerWidget {
  const ProjectIssuesList({
    super.key,
    required this.project,
    this.switchOver = false,
  });

  final Project project;

  /// Whether its tabs stand over it ([GitHubTabsView.switchOver]).
  final bool switchOver;

  /// Its line for [count] issues that came in since the tab opened.
  static String cameInLabel(int count) => '$count new since you opened it';

  /// What its face at rest says for a tab with no issue, once its reading
  /// has ended (github.md; A470).
  static const noneLabel = 'No open issues';

  /// Its line for a Find that matched none in the tab (github.md).
  static const nothingFoundLabel = 'No results';

  /// Its line where the filter leaves none, with no Find asked.
  static const noneWithPullLabel = 'No issues with a pull request';

  /// The section of the issues your chats are on (issue-agents/p1 A), how many of
  /// them it lists before the rest, folded under one line, and how many of their
  /// faces it draws folded.
  static const agentsLabel = 'With your agents';
  static const agentsListed = 5;
  static const agentsFaces = 5;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = project.id;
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
    final unposted = ref.watch(unpostedShownProvider((id, UnpostedKind.reply)));
    // Unposted takes you off the tab as another does.
    useEffect(() {
      if (unposted) looking.leave();
      return null;
    }, [unposted]);
    return GitHubTabsView(
      project: project,
      tabs: issueTabs,
      // Another repository's is a list of its own, in this one's place at
      // once: none of what it held, its order or its look, is that one's
      // (A493).
      list: (tab) => IssuesTabList(
        key: ValueKey(project.gitHub),
        project: project,
        tab: tab,
      ),
      find: unposted ? ref.watch(issuesFindProvider(id)) : '',
      glance: IssueGlanceOver(project: id, fromIssues: true),
      switchOver: switchOver,
    );
  }
}

/// [tab] of project [project]'s open issues: the columns' names over its
/// rows (page 106's `.col-h`); what changed since you last looked at it
/// first, under New since you last looked, with its count; then those one of your
/// chats is on, under With your agents (issue-agents/p1 A; page 157), which a click
/// folds to a line with their faces, in every project on this device, and past
/// [ProjectIssuesList.agentsListed] ends in how many more, which opens them; and the
/// rest under Earlier, no head shown with neither; the latest on top in each. The
/// filter by its Pull request's name keeps those an open one closes. Each
/// time it opens, once the server has told the issues and its first read
/// of GitHub ended, it takes its look ([IssuesLooking.open]): its rows
/// stand where they stand from then on, what came in since waits, a line
/// at the top saying how many, which takes the next look. Until then it
/// draws what was kept, in the order a look would give. It comes back
/// scrolled where it was left. Find narrows it, each row Find matched
/// outside its words saying where, the last answer standing while the next
/// is on its way; Nothing found where it matched none; and at its foot, how many it
/// matched in the other tabs, a click on which goes there with your words. With
/// GitHub out of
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
    // Whether the chats on each are known: the first time a project is read, its
    // PRs come after its issues, and the chats by them (S1020). The PRs' list,
    // read with the issues, also has one opened from its row say which closes it
    // from its first frame ([pullClosingProvider]).
    final pullsCame = ref.watch(
      projectPullRequestsProvider(id).select(
        (pulls) =>
            pulls.hasError ||
            (pulls.value?.read ?? false) ||
            pulls.value?.readAt != null,
      ),
    );
    final agentsKnown =
        pullsCame || !(issues?.rows.any((row) => row.agents != null) ?? false);
    final looking = ref.read(issuesLookProvider(id).notifier);
    // Its look, taken once each time it opens, on what the server holds
    // now, once a read of GitHub has ended and the chats on each are known, its
    // rows coming one by one until then, each where a look would put it; and held
    // until the line of what came in takes the next:
    // it stands as it was as the tab goes, whatever the next one takes. One
    // that lists none has no row to keep still, and takes the next by
    // itself as an issue of your own comes in.
    final look = useState<IssuesLook?>(null);
    final opened = useRef(false);
    final held = look.value;
    final again = issues != null && held != null && held.takesNext(issues);
    if (told && agentsKnown && (!opened.value || again)) {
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
    final lastFound = useRef<IssuesFound?>(null);
    if (asked.isEmpty) lastFound.value = null;
    if (finding?.value case final value?) lastFound.value = value;
    final found = finding == null || finding.hasError
        ? null
        : finding.value ?? lastFound.value;
    final now = useTime(
      ref.watch(clockProvider),
      (now) => ageLabelsChange([
        for (final row in issues?.rows ?? const <ProjectIssue>[]) row.at,
      ], now),
    );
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
      _ => (
        fresh: const <ProjectIssue>[],
        withAgents: const <ProjectIssue>[],
        earlier: const <ProjectIssue>[],
      ),
    };
    final withPull = ref.watch(issuesWithPullProvider(id));
    bool kept(ProjectIssue row) => !withPull || row.pulls.isNotEmpty;
    final byFind = {
      for (final each in found?.found ?? const <IssueFound>[])
        each.number: each,
    };
    bool narrowed(ProjectIssue row) =>
        kept(row) && (found == null || byFind.containsKey(row.number));
    final fresh = [...shown.fresh.where(narrowed)];
    final withAgents = [...shown.withAgents.where(narrowed)];
    final earlier = [...shown.earlier.where(narrowed)];
    // How many Find matched in each other tab that don't stand in this one: one
    // of yours counts in Yours and in its other.
    final elsewhere = {
      for (final other in IssueTab.values)
        if (other != tab)
          other: [
            for (final row in issues?.rows ?? const <ProjectIssue>[])
              if (row.inTab(other) &&
                  !row.inTab(tab) &&
                  kept(row) &&
                  (found?.elsewhere.contains(row.number) ?? false))
                row,
          ].length,
    };
    // It opens on what Find matched, whatever you left, and a click folds it for
    // that Find alone: what you left stands again once Find is empty.
    final finds = found != null;
    final foldedInFind = useState(false);
    useEffect(() {
      if (!finds) foldedInFind.value = false;
      return null;
    }, [finds]);
    final foldLeft = ref.watch(
      railChoicesProvider.select((all) => all.agentsFolded),
    );
    final agentsOpen = !(finds ? foldedInFind.value : foldLeft);
    final moreAgents = useState(false);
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
    // asked says what it found instead, and the filter that it keeps none, under
    // the columns' names, which hold what turns it off.
    final empty = useRef(false);
    empty.value =
        issues != null &&
        !issues.neverRead &&
        shown.fresh.isEmpty &&
        shown.withAgents.isEmpty &&
        shown.earlier.isEmpty &&
        cameIn == 0 &&
        (issues.read || empty.value);
    final wait = empty.value && finding == null && !withPull
        ? ViewNone(ProjectIssuesList.noneLabel, where: project.gitHub)
        : reading;
    Widget tile(ProjectIssue row) => IssueTile(
      key: ValueKey(('issue', row.number)),
      project: project,
      row: row,
      now: now,
      found: byFind[row.number],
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
    final phone = FormFactor.of(context) == FormFactor.phone;
    return WaitsFor(
      wait: wait,
      frame: (face) => UnderGitHubReach(
        since: issues?.outOfReachSince,
        padding: GitHubList.paddingOf(context),
        face: face,
      ),
      builder: (context) => GitHubList(
        project: project,
        tab: tab,
        narrowed: found != null || withPull,
        label: "The project's issues",
        names: phone ? null : IssueColumnsHead(project: id),
        namesOver: IssueColumnsHead.over,
        since: issues?.outOfReachSince,
        rows: [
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
          if (fresh.isEmpty &&
              withAgents.isEmpty &&
              earlier.isEmpty &&
              (found != null || withPull))
            NoneFound(
              found == null
                  ? ProjectIssuesList.noneWithPullLabel
                  : ProjectIssuesList.nothingFoundLabel,
              key: const ValueKey(#nothingFound),
            ),
          if (fresh.isNotEmpty) ...[
            ListSection(
              'New since you last looked',
              fresh.length,
              key: const ValueKey(#fresh),
            ),
            for (final row in fresh) tile(row),
          ],
          if (withAgents.isNotEmpty) ...[
            FoldingSection(
              key: const ValueKey(#withAgents),
              name: ProjectIssuesList.agentsLabel,
              count: withAgents.length,
              open: agentsOpen,
              folded: _AgentsFaces(issues: withAgents),
              onTap: finds
                  ? () => foldedInFind.value = !foldedInFind.value
                  : ref.read(railChoicesProvider.notifier).foldAgents,
            ),
            if (agentsOpen) ...[
              for (final row in withAgents.take(ProjectIssuesList.agentsListed))
                tile(row),
              if (withAgents.length > ProjectIssuesList.agentsListed) ...[
                GroupRow(
                  key: const ValueKey(#moreWithAgents),
                  label:
                      '${withAgents.length - ProjectIssuesList.agentsListed} more',
                  info: '',
                  open: moreAgents.value,
                  onTap: () => moreAgents.value = !moreAgents.value,
                ),
                if (moreAgents.value)
                  for (final row in withAgents.skip(
                    ProjectIssuesList.agentsListed,
                  ))
                    tile(row),
              ],
            ],
          ],
          if ((fresh.isNotEmpty || withAgents.isNotEmpty) &&
              (earlier.isNotEmpty || found == null && !withPull))
            ListSection(
              'Earlier',
              found != null || withPull ? earlier.length : null,
              key: const ValueKey(#earlier),
            ),
          for (final row in earlier) tile(row),
          for (final MapEntry(key: other, value: count) in elsewhere.entries)
            if (count > 0)
              _Elsewhere(
                key: ValueKey(('elsewhere', other)),
                tab: other,
                count: count,
                onTap: () =>
                    ref.read(issueTabProvider(id).notifier).show(other),
              ),
        ],
      ),
    );
  }
}

/// The names of an issue row's columns over the rows (page 106's
/// `.col-h`; page 157's): Issue, Pull request, with the filter that keeps the
/// issues of one ([IssuesWithPullButton]), Agent and Last word, over their
/// columns, as a PRs' lane names its own ([ColumnName]).
class IssueColumnsHead extends ConsumerWidget {
  const IssueColumnsHead({super.key, required this.project});

  final ProjectId project;

  /// How far its button stands past a name's line ([GitHubList.namesOver]).
  static const over = 1.75;

  @override
  Widget build(BuildContext context, WidgetRef ref) => IssueColumns.row(
    face: const SizedBox.shrink(),
    issue: ({required named}) => const ColumnName('Issue'),
    pull: Row(
      spacing: 3,
      children: [
        Flexible(
          child: ColumnName(
            'Pull request',
            on: ref.watch(issuesWithPullProvider(project)),
          ),
        ),
        IssuesWithPullButton(project: project),
      ],
    ),
    agent: ({required named}) => const ColumnName('Agent'),
    lastWord: const ColumnName('Last word'),
    time: const SizedBox.shrink(),
  );
}

/// The faces of the chats on [issues], the first issue's first, each chat once,
/// as With your agents draws them folded (page 157's `.fcs`).
class _AgentsFaces extends ConsumerWidget {
  const _AgentsFaces({required this.issues});

  final List<ProjectIssue> issues;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Padding(
    padding: const EdgeInsetsDirectional.only(start: 7),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 5,
      children: [
        for (final chat in chatsNamed(ref, {
          for (final issue in issues) ...issue.onIt,
        }).take(ProjectIssuesList.agentsFaces))
          ChatAvatar(chat: chat, size: 15, dot: false),
      ],
    ),
  );
}

/// How many issues Find matched in another [tab], at the list's foot (page 157's
/// `.more`): a click goes there with your words.
class _Elsewhere extends StatelessWidget {
  const _Elsewhere({
    super.key,
    required this.tab,
    required this.count,
    required this.onTap,
  });

  final IssueTab tab;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final phone = FormFactor.of(context) == FormFactor.phone;
    return ListRowGround(
      // Under its rows' titles.
      padding: EdgeInsets.only(
        left:
            GitHubRows.side +
            (phone ? GitHubRows.phoneFace : GitHubRows.face) +
            GitHubRows.gap,
        right: GitHubRows.side,
      ),
      minHeight: 38,
      onTap: onTap,
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '$count more',
              style: TextStyle(fontWeight: FontWeight.w500, color: palette.ink),
            ),
            TextSpan(text: ' in ${tab.label}'),
          ],
        ),
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: GitHubRowByline.sizeOn(context),
          color: palette.ink2,
        ),
      ),
    );
  }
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
    return Control(
      says: ControlSays.label,
      label: ProjectIssuesList.cameInLabel(count),
      onTap: onTap,
      opaque: true,
      least: 0,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 6, 8, 4),
        child: Text(
          ProjectIssuesList.cameInLabel(count),
          style: TextStyle(fontSize: FontSizes.xs, color: palette.ink3),
        ),
      ),
    );
  }
}

/// An issue's row (design page 106's `.ir`): its author's face; its title,
/// its code spans drawn as code, over its number and its author, you for
/// yours, and where Find matched it ([found]), muted; the PR that closes it, by
/// its badge, which opens its review here ([_Pulls]); the chat on it, by its face
/// and its name, which opens it ([_Agents]); its Last word, who
/// spoke last by their face and name, or No reply yet; and its time. Its
/// hover holds Start, none with a chat on it, then GitHub's door, over its
/// title's end ([EndActions]; L712). A click elsewhere on it is [onOpen],
/// from where it was clicked, at a glance when Shift is held.
///
/// On the phone it says the same in lines (design page 120; github.md,
/// *Issues on the phone*): its title and its time; its number and its
/// author, and its Last word; and its PR, then its chat, on a line of its own,
/// only where there is any. A long press opens what its hover holds, in a sheet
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
  final IssueFound? found;
  final void Function(Offset at, {required bool atGlance}) onOpen;

  /// GitHub's door's words.
  static const gitHubLabel = 'Open on GitHub';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final hovered = useState(false);
    final starting = useState(false);
    final tapped = useRef(Offset.zero);
    // The chat it was started in, and those on it, the newest first.
    final chat = chatsNamed(ref, [?row.chat]).firstOrNull;
    final chats = chatsNamed(ref, row.onIt);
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
    final by = row.byYou ? 'you' : row.author;
    final foundChat = chatsNamed(ref, [?found?.chat]).firstOrNull?.name;
    Widget byline({bool named = true}) => GitHubRowByline(
      number: row.number,
      by: by,
      found: switch (found) {
        final found? => foundInLabel(found, chatName: foundChat, named: named),
        null => null,
      },
    );
    final time = GitHubRowTime(ageLabel(row.at, now));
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
    final label = gitHubRowLabel('Issue', row.number, row.title);
    if (phone) {
      return Semantics(
        label: label,
        child: GitHubPhoneRow(
          number: row.number,
          title: row.title,
          by: by,
          login: row.author,
          avatarUrl: row.avatarUrl,
          time: time,
          // What the desktop's row shows on a hover, Start, or the chat that
          // works on it in its place, then GitHub's door (github.md, *Issues
          // on the phone*; design page 120).
          menu: (ref, asked) => AskRowMenu(
            openOn: asked.openOn,
            title: asked.title,
            under: asked.under,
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
          onOpen: opened,
          lines: [
            // Short of room, who spoke last gives way at half the line, its
            // number and its author taking the rest.
            WidthBuilder(
              builder: (context, width) => Row(
                spacing: GitHubPhoneRow.toEnd,
                children: [
                  Expanded(child: byline()),
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: width / 2),
                    child: lastWord,
                  ),
                ],
              ),
            ),
            if (chats.isNotEmpty || row.pulls.isNotEmpty)
              Row(
                spacing: 8,
                children: [
                  if (row.pulls.isNotEmpty)
                    _Pulls(project: project.id, pulls: row.pulls),
                  if (chats.isNotEmpty) Flexible(child: _Agents(chats: chats)),
                ],
              ),
          ],
        ),
      );
    }
    return Semantics(
      label: label,
      child: Listener(
        onPointerDown: (event) => tapped.value = event.position,
        child: ListRowGround(
          padding: const EdgeInsets.symmetric(horizontal: GitHubRows.side),
          minHeight: IssueColumns.height,
          onHover: (over) => hovered.value = over,
          onTap: opened,
          child: IssueColumns.row(
            face: Center(
              child: GitHubFace(
                login: row.author,
                url: row.avatarUrl,
                size: GitHubRows.face,
              ),
            ),
            // Its actions over its title's end, clear of every column with a
            // name.
            issue: ({required named}) => EndActions(
              shown: hovered.value || starting.value,
              actions: [
                if (row.chat == null)
                  StartIssueButton(
                    project: project.id,
                    number: row.number,
                    title: row.title,
                    onOpen: (open) => starting.value = open,
                  ),
                if (onGitHub != null)
                  IconButtonGhost(
                    glyph: Glyphs.external,
                    label: gitHubLabel,
                    onPressed: () => onGitHub(ref),
                  ),
              ],
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 3.5,
                children: [
                  GitHubRowTitle(row.title),
                  byline(named: named),
                ],
              ),
            ),
            pull: _Pulls(project: project.id, pulls: row.pulls),
            agent: ({required named}) => _Agents(chats: chats, named: named),
            lastWord: lastWord,
            time: Align(alignment: Alignment.centerRight, child: time),
          ),
        ),
      ),
    );
  }
}

/// The chats of [ids] the window has, in their order, as [ref] watches each.
List<Chat> chatsNamed(WidgetRef ref, Iterable<ChatId> ids) => [
  for (final id in ids)
    ?ref.watch(
      chatsProvider.select(
        (chats) => chats.value?.where((each) => each.id == id).firstOrNull,
      ),
    ),
];

/// The open PRs that close an issue on its row (page 157's `.prb`), [pulls], lowest
/// first: the newest's badge, a click opening its review here, and how many more
/// there are, which lists them ([MoreBadges]); nothing for none.
class _Pulls extends ConsumerWidget {
  const _Pulls({required this.project, required this.pulls});

  final ProjectId project;
  final List<int> pulls;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // By the ref of what was clicked: the phone's sheet can outlast the row.
    void open(WidgetRef ref, int number) =>
        ref.read(chatActionsProvider).reviewPull(project, number);
    final [...older, newest] = pulls.isEmpty ? [null] : pulls;
    if (newest == null) return const SizedBox.shrink();
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 4,
      children: [
        Flexible(
          child: TouchTarget.heard(
            child: Semantics(
              button: true,
              label: 'Open #$newest',
              child: MouseRegion(
                cursor: SystemMouseCursors.click,
                child: GestureDetector(
                  onTap: () => open(ref, newest),
                  child: WorkChip(
                    label: '#$newest',
                    glyph: Glyphs.pullRequest,
                    glyphInk: Palette.of(context).positive,
                    outlined: true,
                    inLine: true,
                  ),
                ),
              ),
            ),
          ),
        ),
        if (older.isNotEmpty)
          MoreBadges([
            for (final number in older.nonNulls.toList().reversed)
              (close) => Consumer(
                builder: (context, ref, _) => MenuItem(
                  glyph: Glyphs.pullRequest,
                  label: [
                    '#$number',
                    ?ref
                        .watch(projectPullRequestsProvider(project))
                        .value
                        ?.rows
                        .where((pull) => pull.number == number)
                        .firstOrNull
                        ?.title,
                  ].join(' '),
                  onTap: () {
                    close();
                    open(ref, number);
                  },
                ),
              ),
          ], what: 'more pull request'),
      ],
    );
  }
}

/// The chats on an issue on its row (page 157's `.ch`), [chats], the newest first:
/// the newest's face and its name, its face alone where it isn't [named], its name
/// in its tip, a click opening it; and how many more there are, which lists them
/// ([MoreBadges]); nothing for none.
class _Agents extends ConsumerWidget {
  const _Agents({required this.chats, this.named = true});

  final List<Chat> chats;
  final bool named;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // By the ref of what was clicked, as its PRs'.
    void open(WidgetRef ref, Chat chat) =>
        ref.read(openChatIdProvider.notifier).open(chat.id);
    if (chats.isEmpty) return const SizedBox.shrink();
    final newest = chats.first;
    final face = ChatAvatar(chat: newest, size: 16, dot: false);
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: named ? 7 : 4,
      children: [
        Flexible(
          child: TouchTarget.heard(
            child: Semantics(
              button: true,
              label: 'Open ${newest.name}',
              child: MouseRegion(
                cursor: SystemMouseCursors.click,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => open(ref, newest),
                  child: named
                      ? Row(
                          mainAxisSize: MainAxisSize.min,
                          spacing: 7,
                          children: [
                            face,
                            Flexible(
                              child: Text(
                                newest.name,
                                maxLines: 1,
                                softWrap: false,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12.7,
                                  color: Palette.of(context).ink,
                                ),
                              ),
                            ),
                          ],
                        )
                      : Tip(
                          tip: newest.name,
                          excludeFromSemantics: true,
                          child: face,
                        ),
                ),
              ),
            ),
          ),
        ),
        if (chats.length > 1)
          MoreBadges([
            for (final chat in chats.skip(1))
              (close) => Consumer(
                builder: (context, ref, _) => MenuItem(
                  lead: (size) =>
                      ChatAvatar(chat: chat, size: size, dot: false),
                  label: chat.name,
                  onTap: () {
                    close();
                    open(ref, chat);
                  },
                ),
              ),
          ], what: 'more agent'),
      ],
    );
  }
}
