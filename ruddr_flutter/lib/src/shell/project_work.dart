import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:ruddr_client/message_words.dart'
    show LineRun, titleRunsOf, titleTextsOf;

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/chat_on.dart';
import '../model/count_label.dart';
import '../model/page.dart' show PageId;
import '../model/project.dart';
import '../model/pull_standing.dart' show PullState;
import '../model/review.dart';
import '../model/state.dart' show UnitStatus;
import '../model/work.dart';
import '../theme/form_factor.dart';
import '../theme/palette.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart' show IconButtonGhost;
import '../widgets/chips.dart';
import '../widgets/end_actions.dart';
import '../widgets/glide_list.dart';
import '../widgets/glyph.dart';
import '../widgets/middle_cut.dart' show EndCut, lineWidthOf;
import '../widgets/popover.dart' show RightClickMenu, SheetTitle;
import '../widgets/unread_dot.dart';
import '../widgets/wheel_glide.dart';
import '../widgets/whole_line.dart';
import 'ask_agent.dart' show AskRowMenu;
import 'chat_avatar.dart';
import 'chat_menu.dart' show ChatActions, chatActionsProvider;
import 'chat_on.dart';
import 'find_field.dart';
import 'glance_pane.dart' show GlanceHere, GlancePane;
import 'kept_follow.dart';
import 'list_groups.dart';
import 'list_spots.dart';
import 'message_text.dart' show gitHubTitleSpans, titleSpansOf;
import 'on_its_way.dart';
import 'open_chat.dart' show openChatIdProvider;
import 'pages_state.dart' show agentPageProvider;
import 'pull_actions.dart' show IssueStateSaid, PullMarkSize, PullStateSaid;
import 'review_pull_says.dart';
import 'team.dart' show hasEnded;
import 'time.dart';
import 'trail.dart';
import 'work_mark.dart';

// A project's Code (A115; review.md, *Round 3: where Review lives*; round
// 3 of design page 4, `#d-code`): its Work, the work to review in the
// project's repository, whoever did it and wherever, in the three groups
// every list has; and its Files, the repository itself (A118;
// files_view.dart).

/// The rows each project's work last told, by its id, kept in memory for
/// the window's life (S159): Code opens on them at once, and the server's
/// snapshot brings what changed. Nothing goes to the device's disk.
final workKeptProvider = Provider<Map<ProjectId, WorkRows>>((_) => {});

/// Project [id]'s work, as the server tells it (S130's reviews.work): a row
/// for each chat's work, each team's and each PR's review a chat holds,
/// read while Code or a chat's door on it shows, the rows it last told
/// standing from its first frame (S159).
final projectWorkProvider = NotifierProvider.autoDispose
    .family<ProjectWorkRows, AsyncValue<WorkRows>, ProjectId>(
      ProjectWorkRows.new,
    );

/// Follows project [key]'s work while something reads it, from the rows
/// it last told ([workKeptProvider]), keeping each it tells, as a project's
/// artifacts are followed (S171; [KeptFollow]).
class ProjectWorkRows extends KeptFollow<ProjectId, WorkRows> {
  ProjectWorkRows(super.key);

  @override
  Map<ProjectId, WorkRows> get kept => ref.read(workKeptProvider);

  @override
  Stream<WorkRows> follow() => ref.watch(backendProvider).watchWork(key);
}

/// How many rows of project [id]'s work wait on you, by the rows it holds:
/// those under Waiting on you, and a closed review's under Reviewed with a
/// thread for you ([WorkRow.waitsOnYou]).
final workWaitingProvider = Provider.autoDispose.family<int, ProjectId>(
  (ref, project) => ref.watch(
    projectWorkProvider(project).select(
      (work) => [
        for (final row in work.value?.rows ?? const <WorkRow>[])
          if (row.waitsOnYou) row,
      ].length,
    ),
  ),
);

/// Whose work a Work lists: a project's, or narrowed to one chat's, in its
/// Code door, of no project where the chat is in none (A801).
typedef WorkOf = (ProjectId? project, ChatId? chat);

/// The rows of [of]'s Work, as they stand: its project's, or those of one chat's
/// own Code, with what the chat is on that none of them is ([workOf]).
List<WorkRow> _rowsOf(WidgetRef ref, WorkOf of) {
  final (project, chat) = of;
  final rows = project == null
      ? const <WorkRow>[]
      : ref.watch(projectWorkProvider(project)).value?.rows ??
            const <WorkRow>[];
  if (chat == null) return rows;
  return workOf(chat, [
    for (final row in rows)
      if (row.chat == chat) row,
  ], ref.watch(chatOnProvider(chat)).value ?? ChatOn.nothing);
}

/// What the Find of a Work looks for, project [WorkOf]'s or one chat's in
/// it, while it shows: each its own, so that a chat's never narrows its
/// project's.
final workFindProvider = NotifierProvider.autoDispose
    .family<FindText, String, WorkOf>((_) => FindText());

/// What Code's head switches between (`.ct-sw`): its Work, then its Files.
enum CodeShows {
  work('Work'),
  files('Files');

  const CodeShows(this.label);

  final String label;
}

/// What each project's Code shows as a window opens, by its project, which
/// `main` sets from what started the app: as Reopen handed it over from the
/// window it replaced (A255), or none.
final startCodeShowsProvider = Provider<Map<ProjectId, CodeShows>>(
  (ref) => const {},
);

/// What project [ProjectId]'s Code shows, its Work until you switch, but
/// what it showed as Reopen handed it over ([startCodeShowsProvider]), kept
/// by the window while it runs.
final codeShowsProvider =
    NotifierProvider.family<CodeShown, CodeShows, ProjectId>(CodeShown.new);

/// Switches what a project's Code shows.
class CodeShown extends Notifier<CodeShows> {
  CodeShown(this.project);

  final ProjectId project;

  @override
  CodeShows build() =>
      ref.read(startCodeShowsProvider)[project] ?? CodeShows.work;

  void show(CodeShows shows) => state = shows;
}

/// How far in from their side Code's views stand what a narrow column of
/// them holds: Files' Find, and in a chat's Code door its Work's rows and
/// the door's switch over both, so that the three share one edge
/// (look.md, *Tabs*).
const codeColumnSide = 10.0;

/// Code's switch (`.ct-sw`), in its head and, on the phone, over its list:
/// Work, then Files, the rail's tabs (look.md, *Tabs*).
class CodeSwitch extends ConsumerWidget {
  const CodeSwitch({super.key, required this.project});

  final ProjectId project;

  /// How wide it stands in [context]'s type: with its tabs' sides whole,
  /// and at its least, their sides narrowed as far as a picker short of
  /// room narrows them (look.md, *Tabs*), as a head lays out what stands
  /// beside it.
  static ({double whole, double least}) widthsIn(BuildContext context) {
    final tabs = _tabs(context, CodeShows.work, onChosen: (_) {});
    return (
      whole: tabs.wholeWidthIn(context),
      least: tabs.leastWidthIn(context),
    );
  }

  /// Its tabs, [chosen] raised, a click on one [onChosen].
  static Tabs<CodeShows> _tabs(
    BuildContext context,
    CodeShows chosen, {
    required ValueChanged<CodeShows> onChosen,
  }) => Tabs<CodeShows>(
    values: CodeShows.values,
    chosen: chosen,
    labelOf: (shows) => shows.label,
    onChosen: onChosen,
    height: Tabs.heightOn(context),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) => _tabs(
    context,
    ref.watch(codeShowsProvider(project)),
    onChosen: ref.read(codeShowsProvider(project).notifier).show,
  );
}

/// Why a row of the work waits on you, as its line says it
/// ([workWordsOf]), and a chat's row's card its review (A188): its agent
/// asks you to check its work, or answered your note.
String workWaitsWords(WorkWaits waits) => switch (waits) {
  WorkWaits.ask => 'asks you to check its work',
  WorkWaits.answer => 'answered your note',
};

/// What a row of the work says in words (round 3 of design page 4; design page
/// 158): what it leads with, its [lead], and [what] that is, beside it; then, on
/// its last line, [whose] it is and where it [stands].
///
/// A chat's own work and a team's lead with the chat's name, and say what they
/// are: a chat's its agent, [agent] by its name, as Claude; a team's that it is
/// one, with how many of its units are in flight and how many landed today
/// (S374; [teamCountsOf]), else, from a server before S374, how many units it
/// has once it has any, or that its units landed once every one has; then that
/// its chat ended, as its own row says ([hasEnded]).
///
/// A PR's review leads with its PR's title, and a branch's with the branch, so
/// that two of one chat read apart (L758), and each says whose it is, or
/// nothing [inChat], that chat's own Code, where every row is its.
///
/// One of a chat's own Code that no review names ([WorkRow.onGitHub]) leads with
/// its title, or with its name on GitHub while nobody has read that.
///
/// A member's pull request, in its coordinator's chat, says whose it is by the
/// member's name, [member], after the chat's out of that chat's own Code.
///
/// Where it stands: how its review closed, merged or closed, once it did (S291;
/// review.md, *A PR's review closes with its PR*), unless its PR's state says it
/// already; and why it waits on you, while it does.
({
  List<LineRun> lead,
  List<LineRun> what,
  List<LineRun> whose,
  List<String> stands,
})
workWordsOf(
  WorkRow row,
  Chat chat,
  String agent, {
  bool inChat = false,
  String? member,
}) {
  final stands = [
    if (row.pull == null) ?row.closed?.name,
    if (row.waits case final waits?) workWaitsWords(waits),
  ];
  final name = [
    LineRun(chat.name),
    if (hasEnded(chat)) const LineRun(' · ended'),
  ];
  if (_leadOf(row) case final lead?) {
    return (
      lead: lead,
      what: const [],
      whose: [
        if (!inChat) ...name,
        if (member != null) LineRun(inChat ? member : ' · $member'),
      ],
      stands: stands,
    );
  }
  final units = row.units.length;
  return (
    lead: [name.first],
    what: [
      LineRun(switch (row.kind) {
        WorkKind.team when row.landed => 'a team · its units landed',
        WorkKind.team when row.inFlight != null => teamCountsOf(
          inFlight: row.inFlight!,
          landedToday: row.landedToday ?? 0,
        ),
        WorkKind.team when units == 0 => 'a team',
        WorkKind.team => 'a team · ${countLabel(units, 'unit')}',
        WorkKind.chat ||
        WorkKind.pr ||
        WorkKind.branch ||
        WorkKind.issue => agent,
      }),
      ...name.skip(1),
    ],
    whose: const [],
    stands: stands,
  );
}

/// What [row] leads with in its chat's name's place: a PR's title (L758), or a
/// branch's name; null for a chat's or a team's, and for one that says neither.
List<LineRun>? _leadOf(WorkRow row) => switch (row) {
  WorkRow(:final onGitHub?, title: null) => [LineRun(onGitHub)],
  WorkRow(onGitHub: _?, :final title?) => titleRunsOf(title),
  WorkRow(kind: WorkKind.pr, :final title?) => titleRunsOf(title),
  WorkRow(kind: WorkKind.branch, folders: [final folder, ...]) => [
    LineRun(folder.branch),
  ],
  _ => null,
};

/// What a team's row says it is (round 3 of design page 4, `.wr .l1`):
/// "a team", then how many of its units are in flight, [inFlight], and how
/// many landed today, [landedToday], each once there's one, as
/// "a team · 4 units in flight, 3 landed today".
String teamCountsOf({required int inFlight, required int landedToday}) {
  final counts = [
    if (inFlight > 0) '${countLabel(inFlight, 'unit')} in flight',
    if (landedToday > 0) '$landedToday landed today',
  ];
  return ['a team', if (counts.isNotEmpty) counts.join(', ')].join(' · ');
}

/// Whether [row], of the chat named [name], holds what Find looks for: in
/// its chat's name, a folder's name or branch, a unit, what its PR is [named]
/// by, or its PR's title, as it's drawn or as it was typed ([titleTextsOf]); in an
/// issue it closes, by its number or its title; or in a unit's title.
bool workFinds(String find, WorkRow row, String name, {String? named}) =>
    findsIn(find, [
      name,
      ?named,
      for (final folder in row.folders) ...[folder.name, folder.branch],
      ...row.units,
      for (final unit in row.unitRows) unit.title,
      if (row.title case final title?) ...titleTextsOf(title),
      for (final issue in row.closes ?? const <WorkIssue>[]) ...[
        issue.named,
        if (issue.title case final title?) ...titleTextsOf(title),
      ],
    ]);

/// The groups Code's Work lists, in their order: those every list has, and,
/// before what you're done with, the pull requests you've read that are still
/// open, so that you see their checks end and their approval come (A796;
/// review-card/p2; design page 158); then, in a chat's own Code, the issues it's
/// on that none of its pull requests closes (A800; beside-chat/p2 D; design page
/// 161).
enum WorkGroup {
  waitingOnYou('Waiting on you'),
  toReview('To review'),
  openPulls('Open pull requests'),
  openIssues('Open issues'),
  reviewed('Reviewed');

  const WorkGroup(this.label);

  /// Its heading's words.
  final String label;

  /// Where [row] stands: where the server says, but for one you've read whose
  /// pull request is open, and for an issue, until it's closed.
  static WorkGroup of(WorkRow row) => switch (row.group) {
    ReviewGroup.waitingOnYou => waitingOnYou,
    // One nobody has read yet is taken for open.
    _ when row.issueOn != null => row.issueOn!.ended ? reviewed : openIssues,
    _ when row.pullOn != null => row.pullOn!.ended ? reviewed : openPulls,
    ReviewGroup.reviewed when row.pull?.state.over == false => openPulls,
    ReviewGroup.reviewed => reviewed,
    ReviewGroup.toReview || ReviewGroup.generated => toReview,
  };
}

/// The rows of a project's work by their group, each the latest first and
/// those of no time last, and only those whose chat the window has, by its
/// name in [names]; Find reads what [pulls] names a PR's by too.
Map<WorkGroup, List<WorkRow>> workByGroup(
  List<WorkRow> rows,
  Map<ChatId, String> names, {
  Map<PageId, String> pulls = const {},
  String find = '',
}) {
  final groups = <WorkGroup, List<WorkRow>>{};
  for (final row in rows) {
    final name = names[row.chat];
    if (name == null ||
        !workFinds(find, row, name, named: row.onGitHub ?? pulls[row.page])) {
      continue;
    }
    (groups[WorkGroup.of(row)] ??= []).add(row);
  }
  for (final group in groups.values) {
    group.sort((a, b) {
      final (at, other) = (a.at, b.at);
      if (at == null || other == null) {
        return at == other ? 0 : (at == null ? 1 : -1);
      }
      return other.compareTo(at);
    });
  }
  return groups;
}

/// The names of the chats whose work [rows] holds, by their ids, of those
/// the window has: each chat read alone, so that another chat's message
/// never rebuilds what reads them, nor a chat's message what reads its name.
Map<ChatId, String> workNames(WidgetRef ref, List<WorkRow> rows) => {
  for (final id in {for (final row in rows) row.chat})
    id: ?ref.watch(chatsProvider.select((chats) => _chatOf(chats, id)?.name)),
};

/// What names each PR's review that [rows] hold, by its page, as its card says
/// it ([AgentPage.reviewName]; L752): none from a server that says none.
Map<PageId, String> workPulls(WidgetRef ref, List<WorkRow> rows) => {
  for (final row in rows) ?row.page: ?_pullNamed(ref, row),
};

/// What names [row]'s review, a PR's; null for any other.
String? _pullNamed(WidgetRef ref, WorkRow row) => switch (row) {
  WorkRow(:final onGitHub?) => onGitHub,
  WorkRow(kind: WorkKind.pr, :final page?) => ref.watch(
    agentPageProvider(
      page,
    ).select((page) => page?.reviewPull == null ? null : page!.reviewName),
  ),
  _ => null,
};

/// Chat [id] among [chats], once the window has it.
Chat? _chatOf(AsyncValue<List<Chat>> chats, ChatId id) =>
    chats.value?.where((chat) => chat.id == id).firstOrNull;

/// Code's Work (round 3 of design page 4, `.wl`): Find first, by a row's
/// chat, folder or unit, then its groups ([WorkGroup]), Waiting on you, To
/// review, Open pull requests and Reviewed, each under its heading with how
/// many it holds, while it holds any, Reviewed folded until a click opens it. While
/// Find looks, what it finds, every group open on it, and a group left
/// with none folding away. A row that comes to stand in another group
/// glides there (motion.md, *Lists*). A row opens its review
/// ([ChatActions.reviewWork]). On the phone, Code's switch stands over it,
/// and its rows have no time or lines. With no row yet and its first
/// reading not ended (S159), Ruddr's face stands in its middle once it has
/// been on its way a while, Find coming with the rows, which fade in as it
/// goes; one that failed says why, and reads again on a click (loading.md).
/// A project's folder in no repository says, under the still face, that Work
/// has no changes to show (S212), once the reading ended with no chat of it
/// having opened another repository's branch (S283). Any other that ended
/// with no row says so over Ruddr's face at rest, and where they come from,
/// Find standing over it where it stands over the rows (github.md, *A view
/// that holds nothing says so with its face at rest*; L550), until the first
/// comes; Find finding nothing among rows keeps its own words. Narrowed to
/// [chat], it is that chat's work in its Code door (A156): its rows alone, with
/// what the chat is on that none of them is ([workOf]; A800), under its own
/// Find, as every list has (navigation.md, *Doors, menus and keys*, rule 4;
/// doors/p2 A), without the switch, which the door has, a row opening its review
/// in the door; and with no [project], for a chat in none, what it's on alone.
class ProjectWork extends HookConsumerWidget {
  const ProjectWork({super.key, required this.project, this.chat})
    : assert(project != null || chat != null);

  final Project? project;
  final ChatId? chat;

  /// How wide its rows keep, given the window (`.wl > *`).
  static const reading = 900.0;

  /// Opens the page on GitHub of the pull request [page] reviews at a glance,
  /// [here], once its review says its address, which its row doesn't, its tab
  /// among [chat]'s, the chat open: one that can't be read opens as a click
  /// does, [orElse], whose place says why. Nothing opens where you went
  /// elsewhere meanwhile.
  static Future<void> _glance(
    ChatActions chats,
    GlanceHere here,
    PageId page, {
    required ChatId? chat,
    required VoidCallback orElse,
  }) async {
    final address = await chats.pullAddress(page);
    if (!here.stands) return;
    address == null ? orElse() : here.site(address, chat: chat);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final phone = FormFactor.of(context) == FormFactor.phone;
    final chat = this.chat;
    final project = this.project;
    final read = project == null
        ? ref
              .watch(chatOnProvider(chat!))
              .whenData((_) => const WorkRows([], read: true))
        : ref.watch(projectWorkProvider(project.id));
    final work = read.value;
    final rows = _rowsOf(ref, (project?.id, chat));
    // Nothing yet, and its reading not ended (S159): no empty list before
    // the server knows, but page 26's face in its place. Once it ended with
    // none, a folder in no repository has no changes to show, which its
    // still face says, with nothing to try again (S212; loading.md, Out of
    // reach): until then, a chat of it may have opened another repository's
    // branch (S283), whose rows stand.
    final ViewWait? wait;
    if (rows.isNotEmpty) {
      wait = null;
    } else if (work?.read != true) {
      wait = waitOf(
        work == null ? read : const AsyncLoading<WorkRows>(),
        reading: "Reading ${project?.name ?? 'the chat'}'s work",
        failed: "Couldn't read ${project?.name ?? 'the chat'}'s work",
        again: () => ref.invalidate(
          project == null
              ? chatOnProvider(chat!)
              : projectWorkProvider(project.id),
        ),
      );
    } else if (project != null && !project.repository) {
      wait = ViewFailed(
        "${project.name} isn't a git repository, "
        'so Work has no changes to show',
      );
    } else {
      wait = ViewNone(
        'No changes yet',
        where: chat == null
            ? "A chat's changes show here as its agent makes them"
            : 'They show here as its agent makes them',
      );
    }
    final find = ref.watch(workFindProvider((project?.id, chat)));
    final finding = find.trim().isNotEmpty;
    final spots = ref.read(listSpotsProvider);
    final groups = workByGroup(
      rows,
      workNames(ref, rows),
      pulls: finding ? workPulls(ref, rows) : const {},
      find: find,
    );
    // A chat's Reviewed stands as you left it in it (A344); a project's is
    // its list's own.
    final reviewedOpen = useKept(
      chat == null
          ? null
          : ref.read(listSpotsProvider).foldsOf(chat).workReviewed,
      false,
    );
    final now = useTime(ref.watch(clockProvider), (now) {
      DateTime? soonest;
      for (final row in rows) {
        final at = row.at;
        final next = at == null ? null : whenLabelChanges(at, now);
        if (next != null && (soonest == null || next.isBefore(soonest))) {
          soonest = next;
        }
      }
      return soonest;
    });
    final heading = phone
        ? const EdgeInsets.fromLTRB(10, 14, 10, 4)
        : const EdgeInsets.fromLTRB(12, 18, 12, 6);
    final codeSwitch = project == null
        ? null
        : Padding(
            key: const ValueKey('switch'),
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: CodeSwitch(project: project.id),
            ),
          );
    // Where the list stands in [room]: its sides, its top and its foot.
    ({double side, double top, double right, double foot}) edges(
      BoxConstraints room,
    ) {
      // In a chat's Code door, its rows stand on the edge its switch
      // and Files' Find stand on.
      final (side, top, foot) = phone
          ? (chat == null ? 8.0 : codeColumnSide, 6.0, 16.0)
          : (chat == null ? 24.0 : codeColumnSide, 14.0, 24.0);
      return (
        side: side,
        top: top,
        right: math.max(side, room.maxWidth - side - reading),
        foot: foot,
      );
    }

    // What stands over the rows: on the phone, Code's switch, then Find.
    final head = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (phone && chat == null) ?codeSwitch,
        WorkFind(project: project?.id, chat: chat),
      ],
    );
    return WaitsFor(
      wait: wait,
      // With no row, what stands over the rows stands over the face, in
      // its place; on the phone, while it reads, Code's switch alone, where
      // it stands over the rows.
      frame: wait is ViewNone
          ? (face) => LayoutBuilder(
              builder: (context, room) {
                final (:side, :top, :right, foot: _) = edges(room);
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: EdgeInsets.fromLTRB(side, top, right, 0),
                      child: head,
                    ),
                    Expanded(child: face),
                  ],
                );
              },
            )
          : phone && codeSwitch != null
          ? (face) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 6, 8, 0),
                  child: codeSwitch,
                ),
                Expanded(child: face),
              ],
            )
          : null,
      builder: (context) => Semantics(
        container: true,
        label: "The project's work",
        // [reading] wide at the most, at the left, its padding measured
        // outside the scroll, as Notes' is; it builds only the rows that
        // show, however many it holds (L236).
        child: LayoutBuilder(
          builder: (context, room) {
            final (:side, :top, :right, :foot) = edges(room);
            return GlideScrollView.slivers(
              padding: EdgeInsets.fromLTRB(side, top, right, foot),
              // A chat's work in its Code door stands where you left it, and
              // a project's in its Code (L713), what Find finds from its top
              // (A344).
              spot: finding
                  ? null
                  : chat == null
                  ? spots.projectScrollOf(project!.id, CodeShows.work)
                  : spots.scrollOf(chat, CodeShows.work),
              slivers: [
                // Built however far the list scrolls, as the rows past what
                // shows aren't, so that Ctrl+F always finds it (navigation.md,
                // *Keys for what's used most*), and brings it back into sight
                // as the cursor goes into it.
                SliverToBoxAdapter(child: head),
                GlideList(
                  rows: finding
                      ? null
                      : chat == null
                      ? spots.projectRowsOf(project!.id, CodeShows.work)
                      : spots.rowsOf(chat, CodeShows.work),
                  children: [
                    for (final group in WorkGroup.values)
                      if (groups[group] case final shown?
                          when shown.isNotEmpty) ...[
                        if (group == WorkGroup.reviewed)
                          FoldingSection(
                            key: ValueKey(group),
                            name: group.label,
                            count: shown.length,
                            open: finding || reviewedOpen.value,
                            padding: heading,
                            onTap: () =>
                                reviewedOpen.value = !reviewedOpen.value,
                          )
                        else
                          ListSection(
                            group.label,
                            shown.length,
                            key: ValueKey(group),
                            padding: heading,
                          ),
                        if (group != WorkGroup.reviewed ||
                            finding ||
                            reviewedOpen.value)
                          for (final row in shown)
                            WorkRowTile(
                              key: ValueKey(row.key),
                              row: row,
                              now: now,
                              inChat: chat != null,
                              onTap: () => _opens(
                                context,
                                ref,
                                row,
                                // Under Waiting on you, it opens at what
                                // waits (A230).
                                waiting: group == WorkGroup.waitingOnYou,
                              ),
                              onIssue: (index) =>
                                  _opensIssue(context, ref, row, index),
                              onUnit: (unit) =>
                                  _opens(context, ref, row, unit: unit.name),
                            ),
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

  /// Opens [row], clicked: its review, at what waits on you while it's
  /// [waiting], or a team's at its [unit]'s own changes; else the pull request or
  /// the issue it is of those its chat is on. With Shift held, a pull request's page
  /// on GitHub at a glance (live.md, *A Glance*; A808).
  void _opens(
    BuildContext context,
    WidgetRef ref,
    WorkRow row, {
    bool waiting = false,
    String? unit,
  }) {
    if (row.pullOn case final pull?) {
      return openPullOn(context, ref, row.chat, pull);
    }
    if (row.issueOn case final issue?) return openIssueOn(context, ref, issue);
    final chats = ref.read(chatActionsProvider);
    final from = PlaceHere.of(context, ref);
    void review() => chats.reviewWork(
      row.chat,
      page: row.page,
      expand: chat == null,
      waiting: waiting,
      unit: unit,
      from: from,
    );
    final here = row.kind == WorkKind.pr
        ? GlancePane.asked(context, ref)
        : null;
    if ((here, row.page) case (final here?, final page?)) {
      final open = ref.read(openChatIdProvider);
      unawaited(_glance(chats, here, page, chat: open, orElse: review));
    } else {
      review();
    }
  }

  /// Opens the [index]th of the issues [row]'s pull request closes, clicked.
  void _opensIssue(
    BuildContext context,
    WidgetRef ref,
    WorkRow row,
    int index,
  ) {
    final issue = row.closes![index];
    // Its pull request's own can be another than the project's, whose chat only
    // reviews it.
    if (issue.repository ?? row.repository case final repository?) {
      openIssueOf(context, ref, repository, issue.number);
    }
  }
}

/// The Find of project [project]'s Work (`.wl .fnd`), or of [chat]'s in
/// it, in its Code door: "Find work by its chat, folder or unit", "Find
/// work" on the phone, as wide as the list, and how many rows it finds
/// while it looks, of the chat's alone in its door.
class WorkFind extends ConsumerWidget {
  const WorkFind({super.key, required this.project, this.chat});

  final ProjectId? project;
  final ChatId? chat;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final WorkOf of = (project, chat);
    final find = ref.watch(workFindProvider(of));
    final rows = find.trim().isEmpty ? null : _rowsOf(ref, of);
    final found = rows == null
        ? null
        : workByGroup(
            rows,
            workNames(ref, rows),
            pulls: workPulls(ref, rows),
            find: find,
          ).values.fold<int>(0, (sum, group) => sum + group.length);
    return FindField(
      hint: FormFactor.of(context) == FormFactor.phone
          ? 'Find work'
          : 'Find work by its chat, folder or unit',
      text: find,
      onChanged: ref.read(workFindProvider(of).notifier).look,
      found: found,
      maxWidth: double.infinity,
    );
  }
}

/// What takes a link you gave a chat off it, its × ([ChatActions.takeOff]).
const takeOffLabel = 'Take it off this chat';

/// A row of a project's work (`.wr`; design page 158's `.wkr.nw` and page 161's
/// `.wkr.rgd`): one mark, of the agent whose it is, in the ring of its checks, with
/// what it is at its corner ([WorkMark]), or a team's two faces ([TeamMark]); what
/// it says ([_RowWords]); and under them, by the mark's bent line, the issues its
/// pull request closes, or a team's units, each of which a click on it opens
/// ([onIssue], [onUnit]). One waiting on you carries the dot at its start, and so
/// does one whose review closed with a thread for you, under Reviewed (S291). A
/// click opens its review. One you linked has × on a hover, over its time, and on
/// the phone on a long press.
///
/// It reads its chat, and the chats of its faces, a team's two at the most, each
/// alone. From a server before S1027, which tells none of what the mark says, its
/// faces lead it as they did ([WorkRow.ledByMark]).
class WorkRowTile extends HookConsumerWidget {
  const WorkRowTile({
    super.key,
    required this.row,
    required this.now,
    this.inChat = false,
    required this.onTap,
    this.onIssue,
    this.onUnit,
  });

  final WorkRow row;
  final DateTime now;

  /// Whether it stands in its chat's own Code, which says the chat's name for
  /// no PR, and for no branch.
  final bool inChat;
  final VoidCallback onTap;

  /// Opens one of the issues its pull request closes, by its place among them.
  final ValueChanged<int>? onIssue;
  final ValueChanged<WorkUnit>? onUnit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hours = Hours.of(context);
    final chat = ref.watch(
      chatsProvider.select((chats) => _chatOf(chats, row.chat)),
    );
    final hovered = useState(false);
    if (chat == null) return const SizedBox.shrink();
    final phone = FormFactor.of(context) == FormFactor.phone;
    final padding = phone
        ? const EdgeInsets.all(10)
        : const EdgeInsets.symmetric(horizontal: 12, vertical: 10);
    String? nameOf(ChatId? of) => of == null
        ? null
        : ref.watch(chatsProvider.select((chats) => _chatOf(chats, of)?.name));
    final takesOff = switch ((row.pullOn, row.issueOn)) {
      _ when !row.linked => null,
      (ChatPull(:final repository, :final number), _) ||
      (null, ChatIssue(:final repository, :final number)) =>
        (WidgetRef ref) =>
            ref.read(chatActionsProvider).takeOff(row.chat, repository, number),
      _ => null,
    };
    final words = _RowWords(
      row: row,
      words: workWordsOf(
        row,
        chat,
        ref.watch(agentProvider(chat.kind)).name,
        inChat: inChat,
        member: nameOf(row.member),
      ),
      named: _pullNamed(ref, row),
      onIt: nameOf(row.issueOn?.onIt),
      time: switch (row.at) {
        final at? => whenLabel(at, now, hours),
        null => null,
      },
      // Over its time, which its hover covers.
      ends: takesOff == null || phone
          ? null
          : (line) => EndActions(
              shown: hovered.value,
              ground: _groundIn(context),
              past: 5,
              actions: [
                IconButtonGhost(
                  glyph: Glyphs.x,
                  label: takeOffLabel,
                  firstClickOnly: true,
                  onPressed: () => takesOff(ref),
                ),
              ],
              child: line,
            ),
    );
    final Widget content;
    if (row.ledByMark) {
      content = _marked(context, ref, chat, words, phone: phone);
    } else {
      final faces = _facesIn(ref);
      content = Row(
        children: [
          SizedBox(
            width: phone ? 40 : 52,
            child: WorkFaces(chats: faces, size: phone ? 28 : 32),
          ),
          SizedBox(width: phone ? 12 : 14),
          Expanded(child: words),
        ],
      );
    }
    final middle = row.ledByMark ? WorkMarkSize.middleOf(phone: phone) : null;
    final ground = ListRowGround(
      padding: padding,
      onHover: takesOff == null ? null : (over) => hovered.value = over,
      onTap: onTap,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          content,
          if (row.waitsOnYou)
            Positioned(
              left: -padding.left - 2,
              top: 0,
              bottom: middle == null ? 0 : null,
              height: middle == null ? null : 2 * middle,
              child: const Center(child: UnreadDot()),
            ),
        ],
      ),
    );
    if (!row.ledByMark) return MergeSemantics(child: ground);
    // What hangs from it, and ×, are heard by themselves.
    return Semantics(
      container: true,
      child: takesOff == null
          ? ground
          : RightClickMenu(
              menu: (context, ref, asked) => AskRowMenu(
                openOn: asked,
                title: row.onGitHub!,
                under: TextSpan(
                  children: gitHubTitleSpans(
                    row.title ?? '',
                    palette: Palette.of(context),
                    fontSize: SheetTitle.underSize,
                  ),
                ),
                items: [
                  (
                    glyph: Glyphs.x,
                    label: takeOffLabel,
                    onTap: () => takesOff(ref),
                  ),
                ],
              ),
              child: ground,
            ),
    );
  }

  /// What it stands on: the panel's surface beside its chat, else the page.
  Color _groundIn(BuildContext context) {
    final palette = Palette.of(context);
    return inChat && FormFactor.of(context) == FormFactor.desktop
        ? palette.surface
        : palette.page;
  }

  /// The chats of its first two faces, which the window has.
  List<Chat> _facesIn(WidgetRef ref) => [
    for (final face in row.faces.take(2))
      ?ref.watch(chatsProvider.select((chats) => _chatOf(chats, face))),
  ];

  Widget _marked(
    BuildContext context,
    WidgetRef ref,
    Chat chat,
    Widget words, {
    required bool phone,
  }) {
    final size = phone ? WorkMarkSize.onPhone : WorkMarkSize.inPanel;
    final ground = _groundIn(context);
    final isA = _isOf(row);
    // Whose it is, where none of its words say it; then what, but for what the
    // rest of it says, as a folder not committed.
    final says = [
      if (inChat &&
          row.member == null &&
          _leadOf(row) != null &&
          row.issueOn == null)
        chat.name,
      ?switch (row.kind) {
        WorkKind.pr => 'pull request',
        WorkKind.issue => 'issue',
        _ when isA == WorkIs.branch => 'branch',
        _ => null,
      },
    ].join(', ');
    return MarkedRow(
      size: size,
      mark: row.kind == WorkKind.team && row.faces.length > 1
          ? TeamMark(
              faces: _facesIn(ref),
              isA: isA,
              size: size,
              ground: ground,
              says: says,
            )
          : WorkMark(
              face: row.by,
              checks: row.pull?.checks,
              isA: isA,
              size: size,
              ground: ground,
              says: says,
            ),
      words: words,
      under: [
        for (final (index, issue) in row.closes!.indexed)
          HangsUnder.issue(
            key: ValueKey((issue.repository, issue.number)),
            repository: issue.repository,
            number: issue.number,
            title: issue.title,
            open: issue.open,
            size: phone ? 13 : FontSizes.s,
            onTap: onIssue == null ? null : () => onIssue!(index),
          ),
        for (final (index, unit) in row.unitRows.indexed)
          HangsUnder(
            key: ValueKey(unit.name),
            leads: WorkMark(
              face: unit.member,
              checks: unit.checks,
              isA: null,
              size: WorkMarkSize.ofUnit,
              ground: ground,
              says: switch (unit.member) {
                final member? => ref.watch(
                  chatsProvider.select((chats) => _chatOf(chats, member)?.name),
                ),
                null => null,
              },
            ),
            leadRoom: WorkMarkSize.ofUnit.words,
            words: (palette, ink) => [
              TextSpan(
                text: '${unit.name}  ',
                style: TextStyle(
                  fontWeight: FontWeight.w500,
                  color: palette.ink,
                ),
              ),
              TextSpan(
                text: unit.title,
                style: TextStyle(color: ink),
              ),
            ],
            end: unitStandsWords(unit),
            over: index == 0 ? 8 : 4,
            line: 22,
            size: phone ? 13 : FontSizes.s,
            onTap: onUnit == null ? null : () => onUnit!(unit),
          ),
        if (row.moreUnits > 0)
          HangsUnder(
            key: const ValueKey(#more),
            words: (palette, _) => [
              TextSpan(
                text: countLabel(row.moreUnits, 'more unit'),
                style: TextStyle(color: palette.ink3),
              ),
            ],
            over: 4,
            line: 22,
            size: phone ? 13 : FontSizes.s,
          ),
      ],
    );
  }
}

/// What [row] is, at its mark's corner: its pull request by its state, a branch,
/// a folder not committed where all its work is in such ones, or an issue; null
/// for one that says none, as a chat's with no folder.
WorkIs? _isOf(WorkRow row) => switch (row) {
  WorkRow(kind: WorkKind.pr, :final pull, :final closed) => WorkIs.pull(
    pull?.state ??
        switch (closed) {
          ReviewClose.merged => PullState.merged,
          ReviewClose.closed => PullState.closed,
          null => null,
        },
  ),
  WorkRow(kind: WorkKind.issue, :final issueOn) => WorkIs.issue(
    open: (issueOn?.ended ?? false) ? false : issueOn?.open,
  ),
  WorkRow(kind: WorkKind.branch) => WorkIs.branch,
  WorkRow(folders: []) => null,
  WorkRow(:final folders) =>
    folders.every((folder) => folder.uncommitted)
        ? WorkIs.folder
        : WorkIs.branch,
};

/// Where [unit] stands, as the line it hangs by says it: its checks while they
/// run, else why it waits on you, else where its work is.
String unitStandsWords(WorkUnit unit) => switch (unit) {
  WorkUnit(checks: PullChecks(:final checks, :final runningChecks))
      when checks > 0 =>
    '${checks - runningChecks} of ${countLabel(checks, 'check')}',
  WorkUnit(:final waits?) => workWaitsWords(waits),
  WorkUnit(:final status) => switch (status) {
    UnitStatus.queued => 'up next',
    UnitStatus.working => 'working',
    UnitStatus.review => 'in review',
    UnitStatus.fixing => 'fixing its findings',
    UnitStatus.passed => 'passed',
    UnitStatus.parked => 'parked',
    UnitStatus.held => 'held',
    UnitStatus.landed => 'landed',
    UnitStatus.dropped => 'dropped',
    UnitStatus.other => '',
  },
};

/// What a row of the work says, on the same lines whatever it is (A796;
/// review.md, *Its row in Work says the same*; design page 158):
///
/// - **What it leads with** ([workWordsOf]), and a PR's state at the line's end.
/// - **What it changes:** a PR's by what it's [named], as `harbor#479`, its checks
///   and its size; any other's by its folder, then its branch, unless it leads
///   with it, or that it isn't committed, and its size. Several folders take a
///   line each, the size on the last, in all. Its [time] ends the first. On the
///   phone, it says no size. Only a branch is cut short here: a PR's checks take
///   a second line where they need it.
/// - **Its last line,** where there's something for it: its chat's name, for one
///   that leads with a title or a branch, out of that chat's own Code; whose
///   move its PR is, in the gold pill only while it's yours; where it stands;
///   and a team's units, as chips, from a server before S1027, whose units hang
///   from no row. None of it is cut short: it goes on to a line under it where it
///   has no room.
///
/// An issue's says its number, the agent that's [onIt], by its name, or that it was
/// opened here, and when, with its state at its title's end (A800).
class _RowWords extends StatelessWidget {
  const _RowWords({
    required this.row,
    required this.words,
    required this.named,
    this.onIt,
    required this.time,
    this.ends,
  });

  final WorkRow row;
  final ({
    List<LineRun> lead,
    List<LineRun> what,
    List<LineRun> whose,
    List<String> stands,
  })
  words;
  final String? named;
  final String? onIt;
  final String? time;

  /// What stands over the end of the line with its [time], the line given, as the ×
  /// that its hover brings there.
  final Widget Function(Widget line)? ends;

  /// How tall its last line is, its pill's, the pill there or not.
  static const _lastLine = 22.0;

  @override
  Widget build(BuildContext context) {
    final facts = _facts(context);
    final last = _last(context);
    final ends = this.ends ?? (line) => line;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _first(context),
        const SizedBox(height: 2),
        for (final (index, line) in facts.indexed)
          if (time case final time? when index == 0)
            ends(
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                spacing: 8,
                children: [
                  Expanded(child: line),
                  Text(
                    time,
                    style: TextStyle(
                      fontSize: FontSizes.xs,
                      color: Palette.of(context).ink3,
                    ),
                  ),
                ],
              ),
            )
          else
            line,
        if (last != null)
          Padding(
            padding: const EdgeInsets.only(top: 5),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: TextSize.box(context, _lastLine),
              ),
              child: Align(
                alignment: Alignment.centerLeft,
                heightFactor: 1,
                child: last,
              ),
            ),
          ),
      ],
    );
  }

  /// [span] on one line, cut at its end.
  static Widget _line(InlineSpan span, TextStyle style) => Text.rich(
    span,
    maxLines: 1,
    softWrap: false,
    overflow: TextOverflow.ellipsis,
    style: style,
  );

  Widget _first(BuildContext context) {
    final palette = Palette.of(context);
    final size = FormFactor.of(context) == FormFactor.phone ? 15.0 : 14.0;
    final lead = _line(
      TextSpan(
        children: titleSpansOf(words.lead, palette: palette, fontSize: size),
      ),
      TextStyle(
        fontSize: size,
        fontWeight: FontWeight.w600,
        color: palette.ink,
      ),
    );
    if (words.what.isEmpty) {
      return Row(
        spacing: 8,
        children: [
          Expanded(child: lead),
          if (row.pull case final pull?)
            PullStateSaid(pull.state, size: PullMarkSize.onCard)
          else if (row.issueOn?.open case final open?)
            IssueStateSaid(open: open),
        ],
      );
    }
    // What it leads with takes the room it needs; what it is takes what's left.
    return LayoutBuilder(
      builder: (context, room) => Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: room.maxWidth),
            child: lead,
          ),
          Flexible(
            child: Padding(
              padding: const EdgeInsets.only(left: 8),
              child: WholeLine(
                child: _line(
                  TextSpan(
                    children: titleSpansOf(
                      words.what,
                      palette: palette,
                      fontSize: FontSizes.s,
                    ),
                  ),
                  TextStyle(fontSize: FontSizes.s, color: palette.ink3),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _facts(BuildContext context) {
    final palette = Palette.of(context);
    final phone = FormFactor.of(context) == FormFactor.phone;
    final style = reviewFactsStyle(palette);
    final size = (files: row.files, added: row.added, removed: row.removed);
    TextSpan bold(String words) => TextSpan(
      text: words,
      style: TextStyle(fontWeight: FontWeight.w500, color: palette.ink2),
    );
    if (row.issueOn case final issue?) {
      return [
        Text.rich(
          dotted([
            // One that nobody has read yet leads with its number.
            if (row.title != null) bold(named!),
            if (onIt case final onIt?)
              TextSpan(
                children: [
                  const TextSpan(text: 'with '),
                  bold(onIt),
                ],
              )
            else if (issue.openedHere)
              const TextSpan(text: 'opened here'),
          ]),
          style: style,
        ),
      ];
    }
    // Whole, on a second line where one has no room for it. A PR whose page the
    // window has yet to read goes by its repository alone till then.
    if (named ?? (row.pull == null ? null : row.folders.firstOrNull?.name)
        case final named?) {
      return [
        Text.rich(
          dotted([
            if (row.onGitHub == null || row.title != null) bold(named),
            ...reviewFactsOf(
              palette,
              pull: row.pull,
              size: phone ? null : size,
            ),
          ]),
          style: style,
        ),
      ];
    }
    final changes = phone
        ? const <InlineSpan>[]
        : reviewFactsOf(palette, pull: null, size: size);
    // One whose review closed says no count that it lost as it did.
    final said = changes.isEmpty && !phone && row.closed == null
        ? const [TextSpan(text: 'no changes')]
        : changes;
    if (row.folders.isEmpty) return [Text.rich(dotted(said), style: style)];
    // A branch is cut short, but where the phone's text is larger.
    final larger = TextSize.larger(context);
    return [
      for (final (index, folder) in row.folders.indexed)
        if ([
              bold(folder.name),
              if (folder.uncommitted)
                const TextSpan(text: ' · not committed')
              else if (row.kind != WorkKind.branch) ...[
                const TextSpan(text: ' · '),
                TextSpan(
                  text: folder.branch,
                  style: const TextStyle(
                    fontFamily: Fonts.mono,
                    fontSize: FontSizes.xs,
                  ),
                ),
              ],
            ]
            case final where)
          if (index == row.folders.length - 1 && said.isNotEmpty)
            // Its size stands whole, its branch cut before it.
            EndCut.before(
              TextSpan(
                children: [
                  const TextSpan(text: ' · '),
                  ...said,
                  if (index > 0 && row.files > 0)
                    const TextSpan(text: ' in all'),
                ],
              ),
              where,
              style: style,
            )
          else
            Text.rich(
              TextSpan(children: where),
              maxLines: larger ? null : 1,
              overflow: larger ? null : TextOverflow.ellipsis,
              style: style,
            ),
    ];
  }

  Widget? _last(BuildContext context) {
    final palette = Palette.of(context);
    final style = TextStyle(fontSize: FontSizes.s, color: palette.ink3);
    final whose = titleSpansOf(
      words.whose,
      palette: palette,
      fontSize: FontSizes.s,
    );
    final pull = row.pull;
    final move = pull?.move;
    final yours = pull != null && move != null && pull.yourMove;
    final said = [if (move != null && !yours) move, ...words.stands];
    final units = row.ledByMark ? const <String>[] : row.units;
    if (yours || units.isNotEmpty) {
      return Wrap(
        spacing: 8,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (whose.isNotEmpty)
            Text.rich(TextSpan(children: whose), style: style),
          if (yours) PullMovePill(pull: pull, move: move),
          if (said.isNotEmpty) Text(said.join(' · '), style: style),
          for (final unit in units) WorkChip(label: unit, mono: false),
        ],
      );
    }
    if (whose.isEmpty) {
      return said.isEmpty ? null : Text(said.join(' · '), style: style);
    }
    // A line each where the phone's text is larger, which leaves them none
    // beside each other (A496).
    if (TextSize.larger(context)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text.rich(TextSpan(children: whose), style: style),
          for (final each in said) Text(each, style: style),
        ],
      );
    }
    return Text.rich(
      dotted([
        TextSpan(children: whose),
        for (final each in said) TextSpan(text: each),
      ]),
      style: style,
    );
  }
}

/// A row's faces (`.faces`): the first chat's, and the second's after it,
/// the second over the first, ringed by the page.
class WorkFaces extends StatelessWidget {
  const WorkFaces({
    super.key,
    required this.chats,
    required this.size,
    this.shift = 18,
    this.ground,
    this.bare = false,
  });

  final List<Chat> chats;
  final double size;

  /// How much of the first the second leaves showing.
  final double shift;

  /// What they stand on: the page unless given.
  final Color? ground;

  /// As [ChatAvatar.bare].
  final bool bare;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    Widget faceOf(Chat chat) =>
        ChatAvatar(chat: chat, size: size, dot: false, bare: bare);
    return SizedBox(
      width: chats.length > 1 ? shift + size : size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (final (index, chat) in chats.take(2).indexed)
            Positioned(
              left: index * shift - (index == 0 ? 0 : 2),
              top: index == 0 ? 0 : -2,
              child: index == 0
                  ? faceOf(chat)
                  : DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: ground ?? palette.page,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(2),
                        child: faceOf(chat),
                      ),
                    ),
            ),
        ],
      ),
    );
  }
}

/// A chip (`.fd`): of a row of the work, a unit's, by its code in the face's
/// type, on the raised hover's ground; one wider than its row cuts its label
/// short. [inLine], it stands in a line of words, as an issue's badge after a
/// pull request's author does (design page 98's `.isb`; A381).
class WorkChip extends StatelessWidget {
  const WorkChip({
    super.key,
    required this.label,
    this.glyph,
    this.glyphInk,
    this.outlined = false,
    this.mono = true,
    this.inLine = false,
  });

  final String label;
  final GlyphData? glyph;

  /// Its glyph's ink, the third's unless given, as an open issue's green.
  final Color? glyphInk;

  final bool outlined;
  final bool mono;

  /// Whether it stands in a line of words: the line's height, 17, 5 in
  /// from its left and 4 from its right, its glyph 3 from its words, which
  /// are at the smallest size in the medium weight, an [outlined] one on
  /// the page's ground.
  final bool inLine;

  /// The type of its label [inLine], in mono.
  static const _lineType = TextStyle(
    fontFamily: Fonts.mono,
    fontSize: FontSizes.xs,
    fontWeight: FontWeight.w500,
    height: 1,
  );

  /// How wide one saying [label] stands [inLine], outlined, in [context]'s
  /// type, its [glyph] before it, out to a whole point.
  static double inLineWidthOf(
    BuildContext context,
    String label, {
    bool glyph = true,
  }) =>
      (lineWidthOf(context, label, style: _lineType) +
              2 +
              5 +
              (glyph ? 11 + 3 : 0) +
              4)
          .ceilToDouble();

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final glyph = this.glyph;
    final height = TextSize.box(context, inLine ? 17 : 21);
    return Container(
      height: height,
      padding: inLine
          ? const EdgeInsets.only(left: 5, right: 4)
          : const EdgeInsets.symmetric(horizontal: 7),
      decoration: BoxDecoration(
        color: !outlined
            ? palette.hoverRaised
            : inLine
            ? palette.page
            : null,
        borderRadius: BorderRadius.circular(Radii.control(height)),
        border: outlined ? Border.all(color: palette.line2) : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: inLine ? 3 : 5,
        children: [
          if (glyph != null)
            Glyph(glyph, size: 11, color: glyphInk ?? palette.ink3),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: mono ? Fonts.mono : null,
                fontSize: inLine ? FontSizes.xs : 11.5,
                fontWeight: mono && !inLine ? null : FontWeight.w500,
                height: inLine ? 1 : null,
                color: palette.ink2,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
