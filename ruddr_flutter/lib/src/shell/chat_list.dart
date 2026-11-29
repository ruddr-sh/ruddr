import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/agents.dart';
import '../model/chat.dart';
import '../model/chat_thread.dart';
import '../model/found.dart';
import '../model/project.dart';
import '../theme/form_factor.dart';
import '../theme/palette.dart';
import '../theme/sizes.dart';
import '../theme/tokens.dart';
import '../widgets/glide_column.dart';
import '../widgets/line_box.dart';
import '../widgets/pending_dim.dart';
import '../widgets/popover.dart' show RightClickMenu;
import '../widgets/state_fade.dart';
import '../widgets/touch_target.dart';
import 'attention.dart';
import 'bring_in.dart';
import 'chat_avatar.dart';
import 'chat_menu.dart';
import 'interrupted.dart';
import 'mentions.dart' show ChatNames, chatNamesProvider, chatNumbers;
import 'message_text.dart';
import 'new_chat.dart';
import 'open_chat.dart';
import 'projects_rail.dart' show ProjectDot;
import 'rail_state.dart' show railProvider;
import 'team.dart';
import 'time.dart';
import 'warm_chat.dart';

/// Every chat, what needs you first ([needsYouFirst]; shell.md, *One list
/// by activity*; chat-list/p1 A): the rows whose dot calls you, then the
/// chats at work, then the rest, each by when its team last had something
/// for you, and the paused last. A row glides to its new place as news or
/// its part reorders the list, never as a working agent's lines come, and
/// the selection glides to the row of the chat you open. That row keeps
/// its place until you leave it, so it never moves under you, the others
/// ordering around it, and glides to its own as you leave. A team's members
/// have no rows: their coordinator's row stands for them, with their news,
/// and is the one selected while one of their chats is open.
///
/// In Projects it lists one [project]'s chats, which [chats] are, with a new
/// chat in it, and their rows leave the project's name out (the shell page,
/// project, note 3); while the chat area shows one of the project's views
/// instead of a chat, none is [selecting].
///
/// [grouped], it splits into a group for each project under its name and
/// colour, which opens the project in Projects, and the project's name
/// leaves the rows (design page 1, *Filter and group*, note 3). The groups
/// stand where their first rows would, so they move only as the list
/// does; the open chat's row stands where it stood until you leave it,
/// the groups in their order around it as far as that lets them
/// ([keptIn]); a new chat's row stays on top. As it groups, its rows glide to
/// their groups and each group's name opens in over its first row, and the
/// reverse as it stops (motion.md, *Lists*).
class ChatList extends HookConsumerWidget {
  const ChatList({
    super.key,
    required this.chats,
    this.project,
    this.selecting = true,
    this.grouped = false,
    this.keeping,
  });

  final List<Chat> chats;

  /// The chats whose rows it keeps built once they leave it, shut where
  /// they stood, still and out of sight, for when they come back
  /// ([GlideColumn.keeps]): in the rail, every chat it lists in either
  /// view, so that going between Chats and Projects builds none of their
  /// rows anew (A181). None when null.
  final List<Chat>? keeping;

  /// The project whose chats [chats] are, in Projects; null in Chats.
  final ProjectId? project;

  /// Whether the open chat's row is selected.
  final bool selecting;

  /// Whether it splits by project.
  final bool grouped;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final open = ref.watch(openChatIdProvider);
    final draft = ref.watch(newChatProvider);
    final keys = ref.watch(chatKeysProvider);
    // A new chat has a row of its own until its chat comes, which carries on
    // in it.
    Key keyOf(Chat chat) => ValueKey<Object?>(
      chat.id == NewChat.id ? draft!.key : keys[chat.id] ?? chat.id,
    );
    final drafted = switch (draft?.chat) {
      final chat? when project == null || chat.projectId == project => chat,
      _ => null,
    };
    final selected = !selecting
        ? null
        : drafted ??
              switch (chats.where((chat) => chat.id == open).firstOrNull) {
                final chat? => listedChatOf(chat, chats),
                null => null,
              };
    // Each row as it was last built comes again while what it draws from
    // is the same, so that opening a chat builds the rows whose selection
    // moves, and no other (A131).
    final built = useRef(<Key, ChatRow>{});
    final made = <Key, ChatRow>{};
    final news = teamNewsOf(chats);
    ChatRow rowOf(Chat chat) {
      final key = keyOf(chat);
      final row = ChatRow(
        key: key,
        chat: chat,
        newsAt: news[chat.id],
        selected: identical(chat, selected),
        working: [
          for (final member in membersOf(chat, chats))
            if (member.works) member,
        ],
      );
      return made[key] = switch (built.value[key]) {
        final last? when last.drawsAs(row) => last,
        _ => row,
      };
    }

    // An archived chat waits at the list's foot instead ([ArchivedChats]);
    // only the rows it lists read their dots.
    bool shown(Chat chat) => !chat.archived;
    final rowed = {
      for (final chat in listedChats(chats))
        if (shown(chat)) chat.id,
    };
    final listed = [
      for (final chat in listedChats(
        needsYouFirst(
          chats,
          dotted: (chat) =>
              rowed.contains(chat.id) && callsYou(rowMarkOf(ref, chat)),
        ),
      ))
        if (shown(chat)) chat,
    ];
    // Its runs of rows: one, or one for each project, each where its first
    // row stands ([byProject]).
    final runs = grouped ? byProject(listed) : [listed];
    // Grouped, each run under its project's name, but those in no project.
    bool headed(List<Chat> run) => grouped && run.first.project.isNotEmpty;
    // The open chat's row stands where the list last placed it, from where
    // you opened it until you leave it (chat-list/p1 A; [keptIn]).
    final placed = useRef<({bool grouped, List<List<Chat>> runs})?>(null);
    final keeping = drafted == null && rowed.contains(selected?.id)
        ? selected
        : null;
    final last = placed.value;
    final at = keeping == null
        ? null
        : (last?.grouped == grouped
                  ? placeOf(last!.runs, keeping.id, headed: headed)
                  : null) ??
              placeOf(runs, keeping.id, headed: headed);
    final rows = switch ((keeping, at)) {
      (final keeping?, final at?) => keptIn(runs, keeping, at, headed: headed),
      _ => runs,
    };
    placed.value = (grouped: grouped, runs: rows);
    final kept = switch (this.keeping) {
      final chats? => {
        for (final chat in chats)
          if (!chat.archived) keyOf(chat),
      }.contains,
      null => null,
    };
    // Leaving the list brings your chat back, even with Ctrl held, which
    // holds a preview between its rows (L141).
    final list = GlideColumn(
      gap: Sizes.of(context).rowsGap,
      keeps: kept,
      selected: selected == null ? null : keyOf(selected),
      selection: const RowSelection(),
      children: [
        // A new chat's row opens at the top, where you made it, until its
        // chat comes and takes its place.
        if (drafted != null) rowOf(drafted),
        for (final run in rows) ...[
          if (headed(run))
            ProjectGroupName(
              key: ValueKey(('group', run.first.projectId, run.first.project)),
              chat: run.first,
            ),
          for (final chat in run) rowOf(chat),
        ],
      ],
    );
    // The rows it keeps out of sight stay as they were built too, so that
    // each comes back as it left while it draws the same (A181).
    built.value = {
      if (kept != null)
        for (final MapEntry(:key, :value) in built.value.entries)
          if (kept(key) && !made.containsKey(key)) key: value,
      ...made,
    };
    return MouseRegion(
      onExit: (_) => ref.read(warmChatProvider.notifier).drop(),
      // Its rows' projects follow their names in Chats ungrouped, and
      // leave them in Projects, or grouped, under their projects' names.
      child: ProjectNames(shown: project == null && !grouped, child: list),
    );
  }
}

/// Where a row stands in the list's runs: the groups of the runs above
/// its own ([chatGroupOf]), how many of their names and rows stand above
/// it, and its place in its run.
typedef RowPlace = ({Set<Object?> above, int names, int rows, int at});

/// Where [chat]'s row stands in [runs], each under its name where it's
/// [headed]; null for none.
RowPlace? placeOf(
  List<List<Chat>> runs,
  ChatId chat, {
  required bool Function(List<Chat> run) headed,
}) {
  for (final (index, run) in runs.indexed) {
    final at = run.indexWhere((each) => each.id == chat);
    if (at >= 0) {
      final over = runs.take(index);
      return (
        above: {for (final run in over) chatGroupOf(run.first)},
        names: over.where(headed).length,
        rows: over.fold(0, (rows, run) => rows + run.length),
        at: at,
      );
    }
  }
  return null;
}

/// [runs] with [open]'s row where [at] says it stood, which stays there
/// until you leave it (A160's ruling on round 3): at its place in its
/// run, last where it holds fewer; and the other runs in their order, each
/// over its run while it fits in the names and rows that stood above it,
/// the rest under it. Where they don't fill those exactly, none crosses
/// it: the groups above it stay above and the rest below, each part in its
/// order. Ungrouped, its one run holds every row, which keeps its place in
/// it.
List<List<Chat>> keptIn(
  List<List<Chat>> runs,
  Chat open,
  RowPlace at, {
  required bool Function(List<Chat> run) headed,
}) {
  final own = runs.indexWhere((run) => run.any((chat) => chat.id == open.id));
  if (own < 0) return runs;
  final rows = [
    for (final chat in runs[own])
      if (chat.id != open.id) chat,
  ]..insert(at.at.clamp(0, runs[own].length - 1), open);
  final others = [...runs]..removeAt(own);
  var (names, left, over) = (at.names, at.rows, 0);
  for (final run in others) {
    final name = headed(run) ? 1 : 0;
    if (name > names || run.length > left) break;
    names -= name;
    left -= run.length;
    over++;
  }
  if (names == 0 && left == 0) {
    return [...others.take(over), rows, ...others.skip(over)];
  }
  bool above(List<Chat> run) => at.above.contains(chatGroupOf(run.first));
  return [...others.where(above), rows, ...others.where((run) => !above(run))];
}

/// [rows] split by project, in their order: each group where its first row
/// stands, its rows in theirs ([chatGroupOf]).
List<List<Chat>> byProject(Iterable<Chat> rows) {
  final groups = <Object?, List<Chat>>{};
  for (final chat in rows) {
    groups.putIfAbsent(chatGroupOf(chat), () => []).add(chat);
  }
  return [...groups.values];
}

/// The group [chat]'s row stands in, split by project: its project's, or
/// for one in no project yet, its folder's.
Object? chatGroupOf(Chat chat) => chat.projectId ?? chat.project;

/// A group's name in the list split by project (app.css's `.lgrp`): the
/// project's colour and its name, in the third ink, and in ink while the
/// pointer rests on it. A tap opens the project in Projects, on its
/// Overview, as its name in a chat's header does (design page 1, *Filter
/// and group*, note 3).
class ProjectGroupName extends HookConsumerWidget {
  const ProjectGroupName({super.key, required this.chat});

  /// Its first chat, whose project it names.
  final Chat chat;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final hovered = useState(false);
    final project = chat.projectId;
    return TouchTarget(
      active: project != null,
      child: MouseRegion(
        cursor: project != null ? SystemMouseCursors.click : MouseCursor.defer,
        onEnter: (_) => hovered.value = true,
        onExit: (_) => hovered.value = false,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: project == null
              ? null
              : () => ref.read(railProvider.notifier).openProject(project),
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              Sizes.of(context).rowPadding.left,
              10,
              Sizes.of(context).rowPadding.right,
              3,
            ),
            child: Row(
              spacing: 8,
              children: [
                ProjectDot(chat.palette),
                Expanded(
                  child: StateFade(
                    on: hovered.value && project != null,
                    builder: (context, t, _) => Text(
                      chat.project,
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: Sizes.of(context).rowText,
                        fontWeight: FontWeight.w600,
                        color: Color.lerp(palette.ink3, palette.ink, t),
                      ),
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

/// What a chat's row says under its name, on one line in [style], its
/// agent, [agent], by its descriptor's name (A147): how its session is
/// coming, while it comes in (S100), from [from], where it was found, and
/// after [coordinator], the chat it waits for, else why its agent
/// stopped, while it is stopped, else what a usage limit that holds it
/// waits for (A165), else why its turn ended short and when Ruddr tries
/// again, while it resumes it (S146), else which thread
/// has news for you until you read it (threads.md, *The list's dot*; the
/// coordinator's p5) while that news is newer than its latest message (L187), else
/// the command its agent left running in the background as it rests,
/// since when it runs at [now], unless the row is [dotted]
/// (chat-list/p2 A), else its latest message, as its bubble reads it
/// (A69), each chat [chats] lists written by its number `@name` (L181),
/// and before its first, where it came in from, once in (page 17's
/// Bringing in).
Widget latestOf(
  Chat chat,
  TextStyle style, {
  required AgentDescriptor agent,
  FoundAgent? from,
  String? coordinator,
  ChatNames chats = ChatNames.none,
  bool dotted = false,
  DateTime? now,
}) => switch (chat) {
  // Where it came from, by its agent's name where that names it (A147).
  Chat(:final comingIn?) => Text(
    comingLabel(
      comingIn,
      place: from?.place?.labelFor(agent.name),
      coordinator: coordinator,
    ),
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: style,
  ),
  // Its switch at a limit, through its restart (S204): where it goes on.
  Chat(:final switchingTo?) => MessageLine(
    switchingLabel(switchingTo),
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: style,
    chats: chats,
  ),
  Chat(state: AgentState.stopped, :final stop?) => Text(
    '${stopReason(stop, agent, interruption: chat.interruption)}.',
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: style,
  ),
  // A usage limit's wait (S219, A165; the limits page's `#desk`): what it
  // waits for, its time in the row's time's place.
  Chat(state: AgentState.idle, limitWait: final wait?) => MessageLine(
    limitWaitWords(wait),
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: style,
  ),
  // Its turn that ended short, while Ruddr resumes it (S146): why, and when
  // it tries again, as its working line says it.
  Chat(state: AgentState.idle, interrupted: final interruption?, :final kind)
      when !interruption.waitsForYou =>
    InterruptionText(interruption: interruption, kind: kind, style: style),
  Chat(:final newsThread?, :final memberName)
      when _threadIsNewest(newsThread, chat.latestWrittenAt) =>
    Text(
      'Thread · ${newsThread.topic}: ${memberName ?? 'coordinator'} '
      '${newsThread.byAgent && !newsThread.yoursIn ? 'started it' : 'replied'}',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: style,
    ),
  // Its time is since when it runs, which counts nothing on the rail.
  Chat(runsInBackground: true, :final command?, :final commandSince)
      when !dotted =>
    Text(
      runningLabel(command, switch ((commandSince, now)) {
        (final since?, final now?) => 'since ${sinceWhen(since, now)}',
        _ => null,
      }),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: style,
    ),
  Chat(latest: null || '') when from?.place != null => Text(
    'Came in from ${from!.place!.label}',
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: style,
  ),
  _ => MessageLine(
    chat.latest ?? '',
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: style,
    chats: chats,
  ),
};

/// Whether [thread]'s news came after the chat's latest message, which
/// came at [latest] (L187): a message after it takes the row's line, and
/// the thread keeps its news on Threads. An unknown time leaves it the
/// line.
bool _threadIsNewest(ChatThread thread, DateTime? latest) =>
    switch ((thread.agentAt, latest)) {
      (final news?, final latest?) => news.isAfter(latest),
      _ => true,
    };

/// The selected row's ground, drawn under it.
class RowSelection extends StatelessWidget {
  const RowSelection({super.key});

  @override
  Widget build(BuildContext context) {
    final sizes = Sizes.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: rowGround(context),
        borderRadius: BorderRadius.circular(sizes.rowRadius),
      ),
    );
  }
}

/// Whether the [ChatRow]s under it follow their names with their projects:
/// in Chats, ungrouped; in Projects, or grouped under the projects' names,
/// they don't. A row reads it where its name is drawn alone, so that the
/// rail going between Chats and Projects fades those names, and builds
/// nothing else of the rows (A181). Shown where none is above.
class ProjectNames extends InheritedWidget {
  const ProjectNames({super.key, required this.shown, required super.child});

  final bool shown;

  /// Whether the rows at [context] show their projects.
  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ProjectNames>()?.shown ?? true;

  @override
  bool updateShouldNotify(ProjectNames oldWidget) => shown != oldWidget.shown;
}

/// A row's name, its project fading in or out with [ProjectNames].
class _ProjectFade extends StatelessWidget {
  const _ProjectFade({required this.builder});

  final Widget Function(BuildContext context, double shown, Widget? child)
  builder;

  @override
  Widget build(BuildContext context) =>
      StateFade(on: ProjectNames.of(context), builder: builder);
}

/// A list row's ground as it is hovered or chosen: the rail's raised hover,
/// or the page's on the phone (app.css's `.lrow:hover` and `.phone
/// .lrow:hover`).
Color rowGround(BuildContext context) {
  final palette = Palette.of(context);
  return Sizes.of(context).rowsOnPage ? palette.hover : palette.hoverRaised;
}

/// What a list row's avatar is ringed with, on its [ground]: the rail's or
/// the page's, or the row's own once it is hovered or chosen (app.css's
/// `--ring`).
Color rowRing(BuildContext context, {required bool ground}) {
  final palette = Palette.of(context);
  return switch ((Sizes.of(context).rowsOnPage, ground)) {
    (_, true) => rowGround(context),
    (true, false) => palette.page,
    (false, false) => palette.surface,
  };
}

/// A chat in the list: its avatar, its name with its project muted, when
/// its team last had something for you ([newsAt]; chat-list/p3 A), a
/// working agent's steps showing on its avatar alone, and its latest
/// message muted, with the avatars of its team's working members under the
/// time (the team state, note 1). Tapping it opens the chat.
///
/// On the desktop, resting the pointer on it for [warmRest], or pressing
/// it, with Ctrl held, warms its chat out of sight, and leaving it lets the
/// chat go (chat/p1, B; A65), which shows as its preview, held as the
/// pointer goes on (L141); Ctrl not held, it warms none (L194). While a chat's preview shows in
/// place of yours, the other rows dim, but its and yours (chat/p2, A). A
/// right-click opens its menu under the pointer ([ChatMenu]), and on the
/// phone a long press, its sheet. An archived chat's says when it was
/// archived in place of its latest's time.
class ChatRow extends HookConsumerWidget {
  const ChatRow({
    super.key,
    required this.chat,
    this.newsAt,
    this.selected = false,
    this.working = const [],
  });

  final Chat chat;

  /// When its team last had something for you, as the list orders it
  /// ([teamNewsOf]); its own [Chat.newsAt], else its [Chat.latestAt], when
  /// none is given.
  final DateTime? newsAt;

  final bool selected;

  /// Its team's members that work ([Chat.works]), a command left running
  /// included.
  final List<Chat> working;

  /// Whether it draws as [other] does: the same chat, and the same members
  /// working, each as it stands but for when you saw it ([Chat.drawsAs],
  /// [DrawnChats]).
  bool drawsAs(ChatRow other) =>
      chat.drawsAs(other.chat) &&
      newsAt == other.newsAt &&
      selected == other.selected &&
      DrawnChats(working) == DrawnChats(other.working);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final sizes = Sizes.of(context);
    final ground = rowGround(context);
    final hovered = useState(false);
    // An archived chat's says when it was archived (design page 17).
    final archivedAt = chat.archivedAt;
    final at = newsAt ?? chat.newsAt ?? chat.latestAt;
    // A command left running in the background says since when on its
    // line, which changes at midnight.
    final since = chat.runsInBackground ? chat.commandSince : null;
    // A usage limit's wait says when it goes on in its time's place
    // (A165; the limits page's `#desk`), which changes at midnight.
    final wait = chat.state == AgentState.idle ? chat.limitWait : null;
    final now = useTime(
      ref.watch(clockProvider),
      (now) =>
          [
            switch ((archivedAt, at)) {
              (_?, _) => archivedLabelChanges(now),
              (null, final at?) => whenLabelChanges(at, now),
              (null, null) => null,
            },
            if (since != null) stampLabelChanges(since, now),
            limitWaitChange(wait, now),
          ].nonNulls.fold<DateTime?>(
            null,
            (soonest, at) =>
                soonest == null || at.isBefore(soonest) ? at : soonest,
          ),
    );
    final goesOn = wait == null ? null : limitWaitTime(wait, now);
    final time = switch ((archivedAt, at)) {
      (final archived?, _) => archivedLabel(archived, now),
      _ when goesOn != null => goesOn,
      (null, final at?) => whenLabel(at, now),
      (null, null) => '',
    };
    // A right-click, or a long press on the phone, asks for its menu where
    // the pointer is (design page 17, menu; design page 23, The phone), and
    // the row keeps its ground while the menu, or the sheet it opens, shows.
    final menuShows = useState(false);
    final muted = TextStyle(color: palette.ink3);
    // Coming in, where it was found, and the chat it waits for (S100).
    final from = ref.watch(broughtFromProvider.select((from) => from[chat.id]));
    // The chats its latest names by their numbers, while it names any.
    final named = chatNumbers.hasMatch(chat.latest ?? '')
        ? ref.watch(chatNamesProvider)
        : ChatNames.none;
    final coordinatorName = chat.comingIn == ComingIn.afterCoordinator
        ? ref.watch(
            chatsProvider.select(
              (chats) => chats.value
                  ?.where((each) => each.id == chat.coordinator)
                  .firstOrNull
                  ?.name,
            ),
          )
        : null;
    // While it carries a dot that calls for you, a stop or what needs you,
    // its name is bold beside it, and both end together; the interrupted
    // dot calls for no one (agents.md, *Its mark*; L217).
    final mark = rowMarkOf(ref, chat);
    final marked = callsYou(mark);
    final grounded = hovered.value || menuShows.value;
    final ring = rowRing(context, ground: grounded || selected);
    // A new chat's row is the open chat's already.
    final opens = chat.id != NewChat.id;
    // Passing over it on the way warms nothing; the phone has no rest.
    final warms = opens && FormFactor.of(context) == FormFactor.desktop;
    final warming = ref.read(warmChatProvider.notifier);
    final resting = useRef<Timer?>(null);
    // A row that leaves the rail while its chat warms hears no pointer
    // leave it, and lets its chat go as it goes.
    final rowOf = useRef(chat.id)..value = chat.id;
    useEffect(
      () => () {
        resting.value?.cancel();
        warming.rowGone(rowOf.value);
      },
      const [],
    );
    void rest() {
      resting.value?.cancel();
      resting.value = null;
      warming.rest(chat.id);
    }

    final previewed = ref.watch(previewProvider.select((warm) => warm?.chat));
    final row = TouchTarget(
      active: opens,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) {
          hovered.value = true;
          if (warms) resting.value ??= Timer(warmRest, rest);
        },
        onExit: (_) {
          hovered.value = false;
          resting.value?.cancel();
          resting.value = null;
          if (warms) warming.leave(chat.id);
        },
        // The press warms it at once, before the list's scroll lets the tap
        // have it.
        child: Listener(
          onPointerDown: warms ? (_) => rest() : null,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: opens
                ? () => ref
                      .read(openChatIdProvider.notifier)
                      .open(chat.id, fromRail: true)
                : null,
            child: PendingDim(
              on: previewed != null && previewed != chat.id && !selected,
              child: StateFade(
                on: grounded,
                builder: (context, t, row) => Container(
                  padding: sizes.rowPadding,
                  decoration: BoxDecoration(
                    color: ground.withValues(alpha: ground.a * t),
                    borderRadius: BorderRadius.circular(sizes.rowRadius),
                  ),
                  child: row,
                ),
                child: Row(
                  children: [
                    ChatAvatar(chat: chat, size: sizes.avatar, ring: ring),
                    SizedBox(width: sizes.rowSpacing),
                    Expanded(
                      // The page's grid: the time takes the room it needs at the
                      // end of the first line, and the message ends under the name.
                      child: Table(
                        columnWidths: const {
                          0: FlexColumnWidth(),
                          1: IntrinsicColumnWidth(),
                        },
                        defaultVerticalAlignment:
                            TableCellVerticalAlignment.middle,
                        children: [
                          TableRow(
                            children: [
                              // Its project fades out of the row as the rail
                              // goes to Projects, and in as it comes back
                              // ([ProjectNames]): only this name builds as
                              // it does, the row staying as it was.
                              _ProjectFade(
                                builder: (context, shown, _) {
                                  // A new chat with no folder yet has none.
                                  final project =
                                      shown > 0 && chat.project.isNotEmpty;
                                  return LineBox(
                                    fontSize: sizes.rowName,
                                    child: Text.rich(
                                      TextSpan(
                                        text: project
                                            ? '${chat.name} '
                                            : chat.name,
                                        style: TextStyle(
                                          fontSize: sizes.rowName,
                                          fontWeight: marked
                                              ? FontWeight.w600
                                              : FontWeight.w500,
                                          // Muted until its agent titles it.
                                          color: chat.titled
                                              ? null
                                              : palette.ink3,
                                        ),
                                        children: [
                                          if (project)
                                            TextSpan(
                                              text: '· ${chat.project}',
                                              style: muted.copyWith(
                                                fontWeight: FontWeight.w400,
                                                color: palette.ink3.withValues(
                                                  alpha: palette.ink3.a * shown,
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  );
                                },
                              ),
                              Padding(
                                padding: EdgeInsets.only(
                                  left: sizes.rowSpacing,
                                ),
                                child: Text(
                                  time,
                                  maxLines: 1,
                                  softWrap: false,
                                  style: muted.copyWith(
                                    fontSize: FontSizes.xs,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                          TableRow(
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(top: 1),
                                child: LineBox(
                                  fontSize: sizes.rowText,
                                  child: latestOf(
                                    chat,
                                    muted.copyWith(fontSize: sizes.rowText),
                                    agent: ref.watch(agentProvider(chat.kind)),
                                    from: from,
                                    coordinator: coordinatorName,
                                    chats: named,
                                    dotted: mark != null,
                                    now: now,
                                  ),
                                ),
                              ),
                              // Its working members (app.css's `.lrow .lm`).
                              Align(
                                alignment: Alignment.centerRight,
                                child: TeamAvatars(
                                  members: working,
                                  ring: ring,
                                  dimRest: false,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return RightClickMenu(
      enabled: opens,
      menu: (context, asked) => ChatMenu(
        chat: chat.id,
        openOn: asked,
        onOpen: (shows) {
          if (context.mounted) menuShows.value = shows;
        },
      ),
      child: row,
    );
  }
}
