import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:ruddr_client/message_words.dart'
    show LineRun, titleRunsOf, titleTextsOf;

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/count_label.dart';
import '../model/page.dart' show PageId;
import '../model/project.dart';
import '../model/review.dart';
import '../model/work.dart';
import '../theme/form_factor.dart';
import '../theme/palette.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import '../widgets/chips.dart';
import '../widgets/glide_list.dart';
import '../widgets/glyph.dart';
import '../widgets/middle_cut.dart' show EndCut, lineWidthOf, spanWidthOf;
import '../widgets/unread_dot.dart';
import '../widgets/wheel_glide.dart';
import '../widgets/whole_line.dart';
import 'chat_avatar.dart';
import 'chat_menu.dart' show chatActionsProvider;
import 'find_field.dart';
import 'kept_follow.dart';
import 'list_groups.dart';
import 'list_spots.dart';
import 'message_text.dart' show titleSpansOf;
import 'on_its_way.dart';
import 'pages_state.dart' show agentPageProvider;
import 'team.dart' show hasEnded;
import 'time.dart';
import 'trail.dart';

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
/// Code door.
typedef WorkOf = (ProjectId project, ChatId? chat);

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
/// asks you to check its work, or answered your note; on the [phone],
/// shorter.
String workWaitsWords(WorkWaits waits, {bool phone = false}) => switch (waits) {
  WorkWaits.ask => phone ? 'asks you to check' : 'asks you to check its work',
  WorkWaits.answer => 'answered your note',
};

/// What a row of the work says (round 3 of design page 4, `.wr .l1`): what it
/// leads with, its [lead], then [what] it is and where it [stands].
///
/// It leads with its chat's name, and says what it is: a chat's its agent,
/// [agent] by its name, as Claude; a team's that it is one, with how many
/// of its units are in flight and how many landed today (S374;
/// [teamCountsOf]), else, from a server before S374, how many units it
/// has once it has any, or that its units landed once every one has; then
/// that its chat ended, as its own row says ([hasEnded]).
///
/// A PR's review leads with its PR's title instead, so that two of one chat
/// read apart, and says whose it is, or nothing [inChat], that chat's own
/// Code, where every row is its (L758).
///
/// Where it stands: how its review closed, merged or closed, once it did
/// (S291; review.md, *A PR's review closes with its PR*), and why it waits on
/// you, while it does: its agent asks you to check its work, or answered your
/// note. On the [phone], a chat's or a team's row that waits says where it
/// stands alone, and any row its why shorter. Its row cuts the others short,
/// never where it stands.
({List<LineRun> lead, List<LineRun> what, String stands}) workWordsOf(
  WorkRow row,
  Chat chat,
  String agent, {
  bool phone = false,
  bool inChat = false,
}) {
  final waits = switch (row.waits) {
    final waits? => workWaitsWords(waits, phone: phone),
    null => null,
  };
  final stands = [?row.closed?.name, ?waits].join(' · ');
  final name = LineRun(chat.name);
  final ended = [if (hasEnded(chat)) const LineRun(' · ended')];
  if (_titleOf(row) case final title?) {
    return (
      lead: titleRunsOf(title),
      what: inChat ? const [] : [name, ...ended],
      stands: stands,
    );
  }
  if (phone && waits != null) {
    return (lead: [name], what: const [], stands: stands);
  }
  final units = row.units.length;
  return (
    lead: [name],
    what: [
      LineRun(switch (row.kind) {
        WorkKind.chat || WorkKind.pr => agent,
        WorkKind.team when row.landed => 'a team · its units landed',
        WorkKind.team when row.inFlight != null => teamCountsOf(
          inFlight: row.inFlight!,
          landedToday: row.landedToday ?? 0,
        ),
        WorkKind.team when units == 0 => 'a team',
        WorkKind.team => 'a team · ${countLabel(units, 'unit')}',
      }),
      ...ended,
    ],
    stands: stands,
  );
}

/// The title [row] leads with, its PR's (L758); null for a chat's or a
/// team's.
String? _titleOf(WorkRow row) => row.kind == WorkKind.pr ? row.title : null;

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

/// [folder] as its chip names it: its name and branch, or that what it
/// holds isn't committed yet; a PR's, which is [named] by its repository and
/// number (L752), by those in its folder's place.
String workFolderLabel(WorkFolder folder, {String? named}) => folder.uncommitted
    ? '${folder.name} · not committed'
    : '${named ?? folder.name} · ${folder.branch}';

/// Whether [row], of the chat named [name], holds what Find looks for: in
/// its chat's name, a folder's name or branch, a unit, what its PR is [named]
/// by, or its PR's title, as it's drawn or as it was typed ([titleTextsOf]).
bool workFinds(String find, WorkRow row, String name, {String? named}) =>
    findsIn(find, [
      name,
      ?named,
      for (final folder in row.folders) ...[folder.name, folder.branch],
      ...row.units,
      if (row.title case final title?) ...titleTextsOf(title),
    ]);

/// The rows of a project's work by their group, each the latest first and
/// those of no time last, and only those whose chat the window has, by its
/// name in [names]; Find reads what [pulls] names a PR's by too.
Map<ReviewGroup, List<WorkRow>> workByGroup(
  List<WorkRow> rows,
  Map<ChatId, String> names, {
  Map<PageId, String> pulls = const {},
  String find = '',
}) {
  final groups = <ReviewGroup, List<WorkRow>>{};
  for (final row in rows) {
    final name = names[row.chat];
    if (name == null || !workFinds(find, row, name, named: pulls[row.page])) {
      continue;
    }
    (groups[row.group] ??= []).add(row);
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
/// chat, folder or unit, then the three groups every list has, Waiting on
/// you, To review and Reviewed, each under its heading with how many it
/// holds, while it holds any, Reviewed folded until a click opens it. While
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
/// [chat], it is that chat's work in its Code door (A156): its rows alone,
/// under its own Find, as every list has (navigation.md, *Doors, menus and
/// keys*, rule 4; doors/p2 A), without the switch, which the door has, a row
/// opening its review in the door.
class ProjectWork extends HookConsumerWidget {
  const ProjectWork({super.key, required this.project, this.chat});

  final Project project;
  final ChatId? chat;

  /// How wide its rows keep, given the window (`.wl > *`).
  static const reading = 900.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final phone = FormFactor.of(context) == FormFactor.phone;
    final read = ref.watch(projectWorkProvider(project.id));
    final work = read.value;
    final chat = this.chat;
    final rows = [
      for (final row in work?.rows ?? const <WorkRow>[])
        if (chat == null || row.chat == chat) row,
    ];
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
        reading: "Reading ${project.name}'s work",
        failed: "Couldn't read ${project.name}'s work",
        again: () => ref.invalidate(projectWorkProvider(project.id)),
      );
    } else if (!project.repository) {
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
    final find = ref.watch(workFindProvider((project.id, chat)));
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
    final codeSwitch = Padding(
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
        if (phone && chat == null) codeSwitch,
        WorkFind(project: project.id, chat: chat),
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
          : phone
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
                  ? spots.projectScrollOf(project.id, CodeShows.work)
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
                      ? spots.projectRowsOf(project.id, CodeShows.work)
                      : spots.rowsOf(chat, CodeShows.work),
                  children: [
                    for (final group in ReviewGroup.values)
                      if (groups[group] case final shown?
                          when shown.isNotEmpty) ...[
                        if (group == ReviewGroup.reviewed)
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
                        if (group != ReviewGroup.reviewed ||
                            finding ||
                            reviewedOpen.value)
                          for (final row in shown)
                            WorkRowTile(
                              key: ValueKey(row.key),
                              row: row,
                              now: now,
                              inChat: chat != null,
                              // Under Waiting on you, it opens at what
                              // waits (A230).
                              onTap: () => ref
                                  .read(chatActionsProvider)
                                  .reviewWork(
                                    row.chat,
                                    page: row.page,
                                    expand: chat == null,
                                    waiting: group == ReviewGroup.waitingOnYou,
                                    from: PlaceHere.of(context, ref),
                                  ),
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
}

/// The Find of project [project]'s Work (`.wl .fnd`), or of [chat]'s in
/// it, in its Code door: "Find work by its chat, folder or unit", "Find
/// work" on the phone, as wide as the list, and how many rows it finds
/// while it looks, of the chat's alone in its door.
class WorkFind extends ConsumerWidget {
  const WorkFind({super.key, required this.project, this.chat});

  final ProjectId project;
  final ChatId? chat;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final WorkOf of = (project, chat);
    final find = ref.watch(workFindProvider(of));
    final rows = find.trim().isEmpty
        ? null
        : [
            for (final row
                in ref.watch(projectWorkProvider(project)).value?.rows ??
                    const <WorkRow>[])
              if (chat == null || row.chat == chat) row,
          ];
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

/// A row of a project's work (`.wr`): its faces, a team's coordinator's
/// with a member's; its chat's name, or its PR's title, what it is and where
/// it stands ([workWordsOf]), cut short before where it stands, which always
/// shows, those of a PR's under its title on the phone and where the title
/// doesn't stand whole beside them; its folders as chips, a branch's or one
/// not committed, after a team's units;
/// and at its end, but on the phone, how many files it changes with their
/// lines added and removed, and its time. One waiting on you carries the
/// dot at its start, and so does one whose review closed with a thread for
/// you, under Reviewed (S291). A click opens its review. It reads its chat
/// and the chats of its faces, two at the most, each alone.
class WorkRowTile extends ConsumerWidget {
  const WorkRowTile({
    super.key,
    required this.row,
    required this.now,
    this.inChat = false,
    required this.onTap,
  });

  final WorkRow row;
  final DateTime now;

  /// Whether it stands in its chat's own Code, which says the chat's name for
  /// no PR.
  final bool inChat;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hours = Hours.of(context);
    final chat = ref.watch(
      chatsProvider.select((chats) => _chatOf(chats, row.chat)),
    );
    if (chat == null) return const SizedBox.shrink();
    final faces = [
      for (final face in row.faces.take(2))
        ?ref.watch(chatsProvider.select((chats) => _chatOf(chats, face))),
    ];
    final palette = Palette.of(context);
    final phone = FormFactor.of(context) == FormFactor.phone;
    final padding = phone
        ? const EdgeInsets.all(10)
        : const EdgeInsets.symmetric(horizontal: 12, vertical: 10);
    final at = row.at;
    final named = _pullNamed(ref, row);
    final chips = [
      for (final unit in row.units) WorkChip(label: unit, mono: false),
      for (final folder in row.folders)
        WorkChip(
          glyph: folder.uncommitted ? Glyphs.folder : Glyphs.branch,
          label: workFolderLabel(folder, named: named),
          outlined: folder.uncommitted,
        ),
    ];
    final detail = TextStyle(fontSize: FontSizes.xs, color: palette.ink3);
    return MergeSemantics(
      child: ListRowGround(
        padding: padding,
        onTap: onTap,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Row(
              children: [
                SizedBox(
                  width: phone ? 40 : 52,
                  child: WorkFaces(chats: faces, size: phone ? 28 : 32),
                ),
                SizedBox(width: phone ? 12 : 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 6,
                    children: [
                      // What it leads with takes the room it needs, cut short
                      // at the row's, less what it leaves the others; what
                      // it is takes what's left, cut short before where it
                      // stands, which always shows (A202).
                      LayoutBuilder(
                        builder: (context, room) {
                          final words = workWordsOf(
                            row,
                            chat,
                            ref.watch(agentProvider(chat.kind)).name,
                            phone: phone,
                            inChat: inChat,
                          );
                          final titled = _titleOf(row) != null;
                          final detail = TextStyle(
                            fontSize: FontSizes.s,
                            color: palette.ink3,
                          );
                          final kept = words.stands.isEmpty
                              ? ''
                              : words.what.isEmpty
                              ? words.stands
                              : ' · ${words.stands}';
                          final what = titleSpansOf(
                            words.what,
                            palette: palette,
                            fontSize: FontSizes.s,
                          );
                          final leadStyle = TextStyle(
                            fontSize: phone ? 15 : 14,
                            fontWeight: FontWeight.w600,
                            color: palette.ink,
                          );
                          final leadSpan = TextSpan(
                            children: titleSpansOf(
                              words.lead,
                              palette: palette,
                              fontSize: leadStyle.fontSize!,
                            ),
                          );
                          final lead = Text.rich(
                            leadSpan,
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.ellipsis,
                            style: leadStyle,
                          );
                          final whatLine = Text.rich(
                            TextSpan(children: what),
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.ellipsis,
                            style: detail,
                          );
                          final rest = kept.isEmpty
                              ? WholeLine(child: whatLine)
                              : EndCut.spans(what, kept: kept, style: detail);
                          final more = what.isNotEmpty || kept.isNotEmpty;
                          // What it is, and where it stands, take a line
                          // each under its name where the phone's text is
                          // larger, which leaves them none beside it (A496).
                          final apart =
                              kept.isNotEmpty && TextSize.larger(context);
                          // A PR's title has a line to itself, whose it is and
                          // where it stands under it, on the phone, and where
                          // it doesn't stand whole beside them (L758).
                          final over =
                              titled &&
                              more &&
                              (phone ||
                                  spanWidthOf(
                                            context,
                                            leadSpan,
                                            style: leadStyle,
                                          ) +
                                          8 +
                                          spanWidthOf(
                                            context,
                                            TextSpan(
                                              children: [
                                                ...what,
                                                TextSpan(text: kept),
                                              ],
                                            ),
                                            style: detail,
                                          ) >
                                      room.maxWidth);
                          if (apart || over) {
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                lead,
                                if (apart) ...[
                                  if (what.isNotEmpty) whatLine,
                                  Text(words.stands, style: detail),
                                ] else
                                  rest,
                              ],
                            );
                          }
                          // Where it stands, after the least of what it is.
                          final keeps = kept.isEmpty
                              ? 0.0
                              : 8 +
                                    lineWidthOf(
                                      context,
                                      what.isEmpty ? kept : '…$kept',
                                      style: detail,
                                    );
                          return Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              ConstrainedBox(
                                constraints: BoxConstraints(
                                  maxWidth: math.max(0, room.maxWidth - keeps),
                                ),
                                child: lead,
                              ),
                              if (more)
                                Flexible(
                                  child: Padding(
                                    padding: const EdgeInsets.only(left: 8),
                                    child: rest,
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                      if (chips.isNotEmpty)
                        Wrap(spacing: 6, runSpacing: 6, children: chips),
                    ],
                  ),
                ),
                if (!phone) ...[
                  const SizedBox(width: 14),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    spacing: 5,
                    children: [
                      ChangedLines(
                        files: row.files,
                        added: row.added,
                        removed: row.removed,
                        style: TextStyle(
                          fontFamily: Fonts.mono,
                          fontSize: 12,
                          color: palette.ink3,
                        ),
                      ),
                      if (at != null)
                        Text(whenLabel(at, now, hours), style: detail),
                    ],
                  ),
                ],
              ],
            ),
            if (row.waitsOnYou)
              Positioned(
                left: -padding.left - 2,
                top: 0,
                bottom: 0,
                child: const Center(child: UnreadDot()),
              ),
          ],
        ),
      ),
    );
  }
}

/// A row's faces (`.faces`): the first chat's, and the second's after it,
/// the second over the first, ringed by the page.
class WorkFaces extends StatelessWidget {
  const WorkFaces({super.key, required this.chats, required this.size});

  final List<Chat> chats;
  final double size;

  /// How much of the first the second leaves showing.
  static const _shift = 18.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return SizedBox(
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (final (index, chat) in chats.take(2).indexed)
            Positioned(
              left: index * _shift - (index == 0 ? 0 : 2),
              top: index == 0 ? 0 : -2,
              child: index == 0
                  ? ChatAvatar(chat: chat, size: size, dot: false)
                  : DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: palette.page,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(2),
                        child: ChatAvatar(chat: chat, size: size, dot: false),
                      ),
                    ),
            ),
        ],
      ),
    );
  }
}

/// A chip of a row of the work (`.fd`): a folder's, in mono under its
/// glyph, on the raised hover's ground, or [outlined] for one not
/// committed; or a unit's, by its code in the face's type. One wider than
/// its row cuts its label short. [inLine], it stands in a line of words, as
/// an issue's badge after a pull request's author does (design page 98's
/// `.isb`; A381).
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
