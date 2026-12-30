import 'dart:async';

import 'package:flutter/foundation.dart' show listEquals, mapEquals, setEquals;
import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:ruddr_client/find_words.dart';

import '../backend/backend.dart';
import '../model/agents.dart';
import '../model/answered_thread.dart';
import '../model/chat.dart';
import '../model/chat_find.dart';
import '../model/chat_thread.dart';
import '../model/found.dart';
import '../model/project.dart';
import '../model/thread.dart' show LostConnection, Pause, SubscriptionChange;
import '../model/time_order.dart';
import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/sizes.dart';
import '../theme/tokens.dart';
import '../widgets/beam.dart' show AvatarPalettes;
import '../widgets/control.dart';
import '../widgets/count_pill.dart';
import '../widgets/cross_fade.dart';
import '../widgets/floating.dart';
import '../widgets/fold.dart';
import '../widgets/found_words.dart' as lit;
import '../widgets/glide_list.dart';
import '../widgets/hover_rest.dart';
import '../widgets/layout_table.dart';
import '../widgets/line_box.dart';
import '../widgets/middle_cut.dart' show EndCut, lineWidthOf, showingFound;
import '../widgets/pending_dim.dart';
import '../widgets/popover.dart' show RightClickMenu;
import '../widgets/section_label.dart';
import '../widgets/sliver_mouse_region.dart';
import '../widgets/state_fade.dart';
import '../widgets/tail_fade.dart';
import '../widgets/tip.dart';
import '../widgets/touch_target.dart';
import '../widgets/width_builder.dart';
import 'agent_card.dart' show agentTip;
import 'answered_bar.dart' show answeredNameOf;
import 'attention.dart';
import 'bring_in.dart';
import 'built_rows.dart';
import 'chat_avatar.dart';
import 'chat_draws.dart';
import 'chat_acts.dart' show chatActLateProvider;
import 'chat_find_view.dart' show openFoundIn;
import 'chat_menu.dart';
import 'found_words.dart';
import 'info_run.dart'
    show subscriptionDetail, subscriptionDetailChanges, subscriptionLabel;
import 'interrupted.dart';
import 'list_spots.dart' show ChatsSpot;
import 'mentions.dart' show ChatNames, chatNamesProvider, chatNumbers;
import 'message_text.dart';
import 'needs_you.dart';
import 'new_chat.dart';
import 'news.dart' show RowCalls, rowCallsProvider;
import 'open_chat.dart';
import 'open_item.dart';
import 'on_its_way.dart' show underWay;
import 'pause.dart' show freshLabel, startingLabel;
import 'projects_rail.dart' show ProjectDot;
import 'rail_choices.dart' show railChoicesProvider;
import 'rail_state.dart' show railProvider;
import 'team.dart';
import 'time.dart';
import 'warm_chat.dart';

/// Every chat, what needs you first ([needsYouFirst]; shell.md, *One list
/// by activity*; chat-list/p1 A): the rows whose dot calls you, or that
/// something needs you on, as its gold count says (needs-you/p2 E), then the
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
/// ([keptIn]); a new chat's row stays on top. A new chat you left with
/// words in its box keeps a row among the chats, by when you last wrote in
/// it, in Focus under Working and new, and keeps its place there as you
/// open it again (shell.md, *A new chat's draft keeps its row*; A206). As
/// it groups, its rows glide to
/// their groups and each group's name opens in over its first row, and the
/// reverse as it stops (motion.md, *Lists*).
///
/// Through Chats' Focus lens, [focus] (needs-you/p2 E, n13 to n20), it lists
/// Needs you, then Not blocking, then Working and new, each under its label
/// while it lists any ([FocusParts]), a chat once, in its first part, the
/// archived none, and ungrouped: the parts are its grouping. A lens keeps
/// the one list, the rows that stay gliding to their places and the rest
/// folding away. The open chat's row keeps its place there too until you
/// leave it, though it leaves its part.
///
/// A sliver, in the scroll of whoever shows it, which builds the rows on
/// screen and a little past it, however many chats there are (A421).
class ChatList extends HookConsumerWidget {
  const ChatList({
    super.key,
    required this.chats,
    this.project,
    this.selecting = true,
    this.grouped = false,
    this.keeping,
    this.focus = false,
    this.spot,
    this.finding = false,
    this.picked,
  });

  /// The chats it lists, as they're placed ([PlacedChats]): each row reads
  /// what it draws itself.
  final List<Chat> chats;

  /// The chats whose rows it keeps built once they leave it, shut where
  /// they stood, still and out of sight, for when they come back
  /// ([GlideList.keeps]): in the rail, every chat it lists in either
  /// view, so that going between Chats and Projects builds none of their
  /// rows anew (A181). None when null.
  final List<Chat>? keeping;

  /// The project whose chats [chats] are, in Projects; null in Chats.
  final ProjectId? project;

  /// Whether the open chat's row is selected.
  final bool selecting;

  /// Whether it splits by project, as All does.
  final bool grouped;

  /// Whether it shows through Chats' Focus lens.
  final bool focus;

  /// Where the scroll it's in is kept, by its rows; none for null, as while
  /// a Find looks.
  final ChatsSpot? spot;

  /// Whether [chats] are those a Find found: each row stands in the list's
  /// order, the open one's among them, and the place it keeps in the list
  /// stays as it was, for as the Find closes (L646).
  final bool finding;

  /// While a Find looks, the row Enter opens, which is the one selected;
  /// null for none.
  final ChatId? picked;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final grouped = this.grouped && !focus;
    final open = ref.watch(openChatIdProvider);
    // What it reads of what waits on its rows, which its rows draw
    // themselves.
    final waits = ref.watch(
      chatWaitsProvider.select((all) => ListedWaits.of(all, focus: focus)),
    );
    final draft = ref.watch(newChatProvider);
    final keys = ref.watch(chatKeysProvider);
    // The new chats you left with words in their boxes, by the ids their
    // rows go by among [chats] ([draftRowsProvider]), the one open again as
    // it stands (A206).
    final leftNew = ref.watch(newChatDraftsProvider);
    final drafts = {
      for (final left in leftNew)
        left.row!: left.key == draft?.key ? draft! : left,
    };
    // A new chat has a row of its own until its chat comes, which carries on
    // in it.
    Key keyOf(Chat chat) => ValueKey<Object?>(
      chat.id == NewChat.id
          ? draft!.key
          : keys[chat.id] ?? drafts[chat.id]?.key ?? chat.id,
    );
    // A new chat's row opens on top, where you made it; one you left with
    // words and opened again stands among the chats, where it stood, while
    // it holds words ([draftStands]).
    final stands = switch (draft) {
      NewChat(:final key, row: _?) => draftStands(
        draft,
        written: ref.watch(draftWrittenOf(key)),
      ),
      _ => false,
    };
    // Once the chat it started is listed, its row carries on in the new
    // chat's, under its key, as the chat area still shows the new chat
    // until the chat's model comes (A425).
    final started = switch (draft?.started) {
      final chat? when chats.any((each) => each.id == chat) => chat,
      _ => null,
    };
    final drafted = switch (draft) {
      final made?
          when !finding &&
              !stands &&
              started == null &&
              (project == null || made.project?.id == project) =>
        made.chat,
      _ => null,
    };
    final shows = draft != null
        ? (stands ? draft.row! : started ?? NewChat.id)
        : open;
    final selected = finding
        ? chats.where((chat) => chat.id == picked).firstOrNull
        : !selecting
        ? null
        : drafted ??
              switch (chats.where((chat) => chat.id == shows).firstOrNull) {
                final chat? => listedChatOf(chat, chats),
                null => null,
              };
    // Each row as it was last built comes again while the list hands it the
    // same, so that opening a chat builds the rows whose selection moves,
    // and no other (A131).
    final built = useMemoized(
      () => BuiltRows<ListedRow>((last, row) => last.handedAs(row)),
    );
    final news = useMemoized(() => teamNewsOf(chats), [chats]);
    ListedRow rowOf(Chat chat, [RowReads reads = RowReads.news]) {
      final left = drafts[chat.id];
      return built.row(
        ListedRow(
          key: keyOf(chat),
          chat: chat.id,
          draft: left != null || chat.id == NewChat.id ? chat : null,
          left: left,
          newsAt: news[chat.id],
          reads: reads,
          selected: identical(chat, selected),
          picked: finding && identical(chat, selected),
        ),
      );
    }

    // Its runs of rows: one, or one for each project, each where its first
    // row stands ([byProject]); in Focus, its three parts, which keep the
    // chats you wrote in a while, the time read again as the first of them
    // leaves (A217). None of it is of the chat that shows, so that opening
    // another orders none of them again (A661).
    final ids = useMemoized(() => _rowedIn(chats), [chats]);
    final calls = ref.watch(
      rowCallsProvider.select((calls) => calls.among(ids)),
    );
    final (:listed, :parts) = useMemoized(
      () => _listedBy(
        chats,
        rowed: ids,
        calls: calls,
        waits: waits,
        focus: focus,
        isDraft: (chat) => drafts.containsKey(chat.id),
      ),
      [chats, calls, waits, focus, leftNew],
    );
    final rowed = {for (final chat in listed) chat.id};
    final now = useTime(ref.watch(clockProvider), (now) => parts?.ends(now));
    final runs = parts?.at(now) ?? (grouped ? byProject(listed) : [listed]);
    // Grouped, each run under its project's name, and the chats in no
    // project under No project (agents.md, *Chats with no project*).
    bool headed(List<Chat> run) =>
        grouped && (run.first.project.isNotEmpty || run.first.inNoProject);
    // The open chat's row stands where the list last placed it, from where
    // you opened it until you leave it (chat-list/p1 A; [keptIn]), and in
    // Focus, in its part, though it leaves it ([keptInParts]). Chats and
    // each project keep their own place for it, which the list you come back
    // to holds until you leave that chat, in whichever list (L530): as
    // another chat opens, or none, every list's place ends but the one it
    // opened in, which keeps its rows as you saw them as you opened it.
    final placed = useRef(<ProjectId?, PlacedRows>{});
    final drawn = useRef(project);
    final placedWith = useRef(shows);
    // The key and the id the selected row went by as the list last drew it.
    final stood = useRef<(Key, ChatId)?>(null);
    if (placedWith.value != shows) {
      placed.value.removeWhere(
        (list, _) => list != project || drawn.value != project,
      );
      placedWith.value = shows;
    }
    final keeping = !finding && drafted == null && rowed.contains(selected?.id)
        ? selected
        : null;
    // The row of the chat the window opened with has no place you saw until
    // the window heard what orders the rows: it takes its own then (A490).
    final heard = ref.watch(waitsHeardProvider);
    // A new chat's row, which its chat's carries on in, known by the same
    // key, keeps the place it had (L602). A new chat's row on top of the
    // list, which goes as you leave it for another chat, counts as one over
    // that chat's, so the next row takes its place (L641).
    final last = switch (placed.value[project]) {
      final drawn? when !drawn.heard && shows == ref.read(startChatProvider) =>
        null,
      final drawn? when keeping != null => switch (stood.value) {
        (final key, final id) when key == keyOf(keeping) && id != keeping.id =>
          placedAs(drawn, id, keeping),
        _ => drawn,
      },
      final drawn => drawn,
    };
    final List<List<Chat>> rows;
    if (focus) {
      rows = keeping == null
          ? runs
          : keptInParts(
              runs,
              keeping,
              last?.focus == true ? last!.runs : null,
              onTop: last?.onTop ?? false,
            );
    } else {
      final stood = last?.grouped == grouped && last?.focus == false
          ? last
          : null;
      final at = keeping == null
          ? null
          : switch (stood == null
                    ? null
                    : placeOf(stood.runs, keeping.id, headed: headed)) {
                  final at? when stood!.onTop => placedOver(runs, keeping, at),
                  final at => at,
                } ??
                placeOf(runs, keeping.id, headed: headed);
      rows = switch ((keeping, at)) {
        (final keeping?, final at?) => keptIn(
          runs,
          keeping,
          at,
          headed: headed,
        ),
        _ => runs,
      };
    }
    if (!finding) {
      placed.value[project] = (
        grouped: grouped,
        focus: focus,
        heard: heard,
        onTop: drafted != null,
        runs: rows,
      );
      drawn.value = project;
      stood.value = selected == null ? null : (keyOf(selected), selected.id);
    }
    final kept = switch (this.keeping) {
      final chats? => {
        for (final chat in chats)
          if (!chat.archived) keyOf(chat),
      }.contains,
      null => null,
    };
    final sizes = Sizes.of(context);
    // Where it stands goes by the rows of its chats, a new chat's on none:
    // anew as a Find closes, which kept no place, for it to come back to
    // where it stood.
    final spot = this.spot;
    final laidOut = useMemoized(GlideRows.new, [spot]);
    spot?.lists(laidOut, {
      for (final run in rows)
        for (final chat in run)
          if (!drafts.containsKey(chat.id)) keyOf(chat): chat.id,
    }, ordered: heard && ref.watch(projectsProvider.select(_known)));
    final list = GlideList(
      rows: spot == null ? null : laidOut,
      held: spot?.holding,
      gap: sizes.rowsGap,
      gapOverFirst: false,
      keeps: kept,
      selected: selected == null ? null : keyOf(selected),
      selection: sizes.rowDecoration(rowGround(context)),
      children: [
        // A new chat's row opens at the top, where you made it, until its
        // chat comes and takes its place.
        if (drafted != null) rowOf(drafted),
        // In Focus, each part under its label while it lists any.
        for (final (index, part)
            in focus ? rows.indexed : const <(int, List<Chat>)>[])
          if (part.isNotEmpty) ...[
            SectionLabel(
              FocusPart.values[index].label,
              key: ValueKey(FocusPart.values[index]),
            ),
            for (final chat in part) rowOf(chat, FocusPart.values[index].reads),
          ],
        for (final run in focus ? const <List<Chat>>[] : rows) ...[
          if (headed(run))
            ProjectGroupName(
              key: ValueKey(('group', chatGroupOf(run.first))),
              chat: run.first,
            ),
          for (final chat in run) rowOf(chat),
        ],
      ],
    );
    // The rows it keeps out of sight stay as they were built too, so that
    // each comes back as it left while it draws the same (A181).
    built.done(keeps: kept);
    // Leaving the list brings your chat back, even with Ctrl held, which
    // holds a preview between its rows (L141).
    return OverList.sliver(
      sliver: SliverMouseRegion(
        onExit: (_) => ref.read(warmChatProvider.notifier).drop(),
        // Its rows' projects follow their names in Chats ungrouped, and
        // leave them in Projects, or grouped, under their projects' names.
        sliver: ProjectNames(shown: project == null && !grouped, child: list),
      ),
    );
  }
}

/// Whether the server answered with [list], or that it can't be read.
bool _known(AsyncValue<Object?> list) => list.hasValue || list.hasError;

/// The parts of Chats' Focus lens, in their order (needs-you/p2 E): each
/// under its label, its rows reading as [reads] says.
enum FocusPart {
  needsYou('Needs you', RowReads.needs),
  notBlocking('Not blocking', RowReads.notBlocking),
  workingAndNew('Working and new', RowReads.news);

  const FocusPart(this.label, this.reads);

  final String label;
  final RowReads reads;
}

/// The rows a list of [chats] shows, in their order, those that call for you
/// first: all but its members', and but the archived, which wait at its foot
/// instead ([ArchivedChats]); and in [focus], the parts it shows of them.
/// Only the rows it lists read their dots, and a new chat's draft
/// ([isDraft]) has none, and is among what's new (A206). It reads what marks
/// them once for all of them ([rowCallsProvider]; A661).
({List<Chat> listed, FocusParts? parts}) rowsListed(
  WidgetRef ref,
  List<Chat> chats, {
  required ListedWaits waits,
  required bool focus,
  required bool Function(Chat chat) isDraft,
}) {
  final rowed = _rowedIn(chats);
  return _listedBy(
    chats,
    rowed: rowed,
    calls: ref.watch(rowCallsProvider.select((calls) => calls.among(rowed))),
    waits: waits,
    focus: focus,
    isDraft: isDraft,
  );
}

/// Those of [chats] a list of them shows a row for: all but its members, and
/// but the archived.
Set<ChatId> _rowedIn(List<Chat> chats) => {
  for (final chat in listedChats(chats))
    if (!chat.archived) chat.id,
};

/// [rowsListed], of the chats with a row, [rowed], as [calls] mark them.
({List<Chat> listed, FocusParts? parts}) _listedBy(
  List<Chat> chats, {
  required Set<ChatId> rowed,
  required RowCalls calls,
  required ListedWaits waits,
  required bool focus,
  required bool Function(Chat chat) isDraft,
}) {
  bool dotted(Chat chat) =>
      !isDraft(chat) &&
      rowed.contains(chat.id) &&
      callsYou(rowMarkBy(calls, chat));
  final listed = [
    for (final chat in listedChats(
      needsYouFirst(
        chats,
        dotted: (chat) => dotted(chat) || waits.gold.contains(chat.id),
      ),
    ))
      if (!chat.archived) chat,
  ];
  return (
    listed: listed,
    parts: focus
        ? FocusParts(
            listed,
            waits,
            chats: chats,
            fresh: (chat) => isDraft(chat) || dotted(chat),
          )
        : null,
  );
}

/// What the list of chats reads of what waits on its rows
/// ([chatWaitsProvider]), which the rows draw themselves: those something
/// needs you on, which lead it (chat-list/p1 A), and in Focus, what parts
/// and orders those with anything waiting ([FocusParts]). A change of what
/// waits that changes none of it builds no list.
@immutable
class ListedWaits {
  ListedWaits.of(Map<ChatId, ChatWaits> waits, {required bool focus})
    : gold = {
        for (final MapEntry(:key, :value) in waits.entries)
          if (value.gold > 0) key,
      },
      parts = {
        if (focus)
          for (final MapEntry(:key, :value) in waits.entries)
            if (!value.isEmpty)
              key: (
                first: switch (value.first) {
                  Need(approval: null, entries: []) => 0,
                  Need() => 1,
                  _ => 2,
                },
                since: value.firstSince,
                // Only a row in Not blocking is ordered by it.
                notBlockingSince: value.gold > 0
                    ? null
                    : value.notBlockingSince,
              ),
      };

  /// The rows something needs you on, their gold counts.
  final Set<ChatId> gold;

  /// In Focus, each row with anything waiting on you, by its chat: what
  /// needs you there first, in shell.md's order, a stop (0), an Allow? (1)
  /// or a decision (2), and since when it has waited ([ChatWaits.first]),
  /// and, on a row nothing needs you on, which Not blocking orders by it,
  /// since when the newest of what goes on without you was asked. None
  /// outside Focus, which reads none of it.
  final Map<ChatId, ({int first, DateTime? since, DateTime? notBlockingSince})>
  parts;

  @override
  bool operator ==(Object other) =>
      other is ListedWaits &&
      setEquals(other.gold, gold) &&
      mapEquals(other.parts, parts);

  @override
  int get hashCode => Object.hash(
    Object.hashAllUnordered(gold),
    Object.hashAllUnordered(parts.keys),
  );
}

/// The rows Chats lists though its filter hides their projects (L644), each
/// by the chat the list shows, a member's its coordinator's: those something
/// needs you on, since the ticks narrow the list and Needs you always shows
/// everything (design page 1, *Filter and group*, note 2); and the open one
/// that did, which goes once you leave it, as every open row keeps its place
/// until then (chat-list/p1 A).
final neededThoughHiddenProvider =
    NotifierProvider<NeededThoughHidden, Set<ChatId>>(NeededThoughHidden.new);

class NeededThoughHidden extends Notifier<Set<ChatId>> {
  @override
  Set<ChatId> build() {
    final hidden = ref.watch(railChoicesProvider.select((rail) => rail.hidden));
    final gold = ref
        .watch(
          chatWaitsProvider.select((all) => ListedWaits.of(all, focus: false)),
        )
        .gold;
    final chats = ref.watch(placedChats).chats;
    final shows = ref.watch(newChatProvider.select((draft) => draft == null))
        ? ref.watch(openChatIdProvider)
        : null;
    final open = switch (chats.where((chat) => chat.id == shows).firstOrNull) {
      final chat? => listedChatOf(chat, chats).id,
      null => null,
    };
    final last = stateOrNull ?? const <ChatId>{};
    return {
      for (final Chat(:id, :projectId, :archived) in chats)
        if (hidden.contains(projectId) &&
            !archived &&
            (gold.contains(id) || (id == open && last.contains(id))))
          id,
    };
  }

  @override
  bool updateShouldNotify(Set<ChatId> previous, Set<ChatId> next) =>
      !setEquals(previous, next);
}

/// [rows], the list's rows in its order, as Focus parts them
/// (needs-you/p2 E, n15 to n17), one for each [FocusPart]: those that
/// something needs you on, as [waits] has them, in shell.md's order, as
/// Needs you listed them: a stop first, then an Allow?, then a decision,
/// each the oldest first ([ChatWaits.first]); then those with only what goes
/// on without you, the newest of it first; then those whose team works, its
/// avatars moving, an agent pausing counted out of work from its first
/// pausing row (S379), or that are [fresh], with a message you haven't seen, by
/// when their teams last had something for you, the newest first, as their
/// times read, whether they work or rest, and after them those you wrote in
/// within [Chat.recentFor], or in one of their team's members, by when you
/// last did, the newest first (A217). A chat stands once, in its first part,
/// and one that works while it waits on you stays under Needs you. Its
/// team's members are among [chats].
class FocusParts {
  factory FocusParts(
    List<Chat> rows,
    ListedWaits waits, {
    required List<Chat> chats,
    required bool Function(Chat chat) fresh,
  }) {
    final byId = {for (final chat in chats) chat.id: chat};
    // An agent pausing is out of work here from its first pausing row,
    // its turn going on as its row says it (S379; the owner, 2026-12-07:
    // "Paused chats should leave the 'working' on the focused tab
    // immediately"), a team's members too, which its pause marks pausing.
    bool worksOn(Chat? chat) => chat != null && chat.works && !chat.pausing;
    bool works(Chat chat) =>
        worksOn(chat) ||
        chat.members.any((member) => worksOn(byId[member.chat]));
    bool gold(Chat chat) => waits.gold.contains(chat.id);
    bool waiting(Chat chat) => waits.parts.containsKey(chat.id);
    final news = teamNewsOf(chats);
    final wrote = teamWroteOf(chats);
    final resting = [
      for (final chat in rows)
        if (!waiting(chat) && !works(chat) && !fresh(chat))
          if (wrote[chat.id] case final at?) (chat: chat, wrote: at),
    ]..sort((a, b) => b.wrote.compareTo(a.wrote));
    return FocusParts._(
      needs: _sortedBy(
        [
          for (final chat in rows)
            if (gold(chat)) chat,
        ],
        (chat) => waits.parts[chat.id]?.since,
        newestFirst: false,
        rank: (chat) => waits.parts[chat.id]?.first ?? 2,
      ),
      notBlocking: _sortedBy(
        [
          for (final chat in rows)
            if (waiting(chat) && !gold(chat)) chat,
        ],
        (chat) => waits.parts[chat.id]?.notBlockingSince,
        newestFirst: true,
      ),
      active: _sortedBy(
        [
          for (final chat in rows)
            if (!waiting(chat) && (works(chat) || fresh(chat))) chat,
        ],
        (chat) => news[chat.id],
        newestFirst: true,
      ),
      written: resting,
    );
  }

  FocusParts._({
    required this.needs,
    required this.notBlocking,
    required this.active,
    required this.written,
  });

  /// Its parts' rows but those you wrote in, in their order.
  final List<Chat> needs;
  final List<Chat> notBlocking;
  final List<Chat> active;

  /// The rows with nothing waiting that neither work nor are fresh, which
  /// you wrote in, or in one of their team's members, when you last did,
  /// the newest first.
  final List<({Chat chat, DateTime wrote})> written;

  /// Its parts at [now]: Working and new keeps those of [written] you wrote
  /// in within [Chat.recentFor] before it, after [active].
  List<List<Chat>> at(DateTime now) => [
    needs,
    notBlocking,
    [
      ...active,
      for (final row in written)
        if (now.isBefore(row.wrote.add(Chat.recentFor))) row.chat,
    ],
  ];

  /// When the first row Working and new keeps at [now] as one you wrote in
  /// leaves it ([at]): the last it keeps, [written] being the newest first;
  /// null while it keeps none.
  DateTime? ends(DateTime now) => [
    for (final row in written)
      if (now.isBefore(row.wrote.add(Chat.recentFor)))
        row.wrote.add(Chat.recentFor),
  ].lastOrNull;
}

/// [chats] by [rank], the lowest first, when given, then by [at], the
/// newest or the oldest first, those whose time isn't known after those
/// whose is, and those it puts level in their order.
List<Chat> _sortedBy(
  List<Chat> chats,
  DateTime? Function(Chat chat) at, {
  required bool newestFirst,
  int Function(Chat chat)? rank,
}) {
  final indexed = chats.indexed.toList()
    ..sort((a, b) {
      final ranked = rank == null ? 0 : rank(a.$2).compareTo(rank(b.$2));
      if (ranked != 0) return ranked;
      final ordered = newestFirst
          ? laterFirst(at(a.$2), at(b.$2))
          : soonerFirst(at(a.$2), at(b.$2));
      return ordered != 0 ? ordered : a.$1.compareTo(b.$1);
    });
  return [for (final (_, chat) in indexed) chat];
}

/// Focus's [parts] with [open]'s row where it stood in [last], the parts as
/// the list last placed them, which stays there until you leave it, though
/// it leaves its part or Focus (chat-list/p1 A; needs-you/p2 E): at its
/// place in its part, last where it holds fewer; and where a new chat's row
/// stood [onTop] of [last], which goes, as far down as that had it (L641).
/// Where [last] didn't hold it, the parts as they are.
List<List<Chat>> keptInParts(
  List<List<Chat>> parts,
  Chat open,
  List<List<Chat>>? last, {
  bool onTop = false,
}) {
  for (final (index, part) in (last ?? const <List<Chat>>[]).indexed) {
    final stood = part.indexWhere((chat) => chat.id == open.id);
    if (stood < 0) continue;
    final kept = [
      for (final part in parts)
        [
          for (final chat in part)
            if (chat.id != open.id) chat,
        ],
    ];
    final at = onTop
        ? _rowsIn(last!.take(index)) + 1 + stood - _rowsIn(kept.take(index))
        : stood;
    kept[index].insert(at.clamp(0, kept[index].length), open);
    return kept;
  }
  return parts;
}

/// How many rows [runs] hold.
int _rowsIn(Iterable<List<Chat>> runs) =>
    runs.fold(0, (rows, run) => rows + run.length);

/// The runs of rows a list last placed: [grouped], or in [focus]'s parts,
/// whether the window had [heard] what orders them, and whether a new chat's
/// row stood [onTop] of them.
typedef PlacedRows = ({
  bool grouped,
  bool focus,
  bool heard,
  bool onTop,
  List<List<Chat>> runs,
});

/// [last] with [chat]'s row where its new chat's stood, by the id [was]
/// that went by (L602): among the chats, for one you had left with words
/// and opened again, else on top of them, where you made it, in Focus
/// first in Working and new, which lists what's new.
PlacedRows placedAs(PlacedRows last, ChatId was, Chat chat) {
  final top = last.focus ? FocusPart.workingAndNew.index : 0;
  return (
    grouped: last.grouped,
    focus: last.focus,
    heard: last.heard,
    // Its row on top is the chat's now.
    onTop: false,
    runs: [
      for (final (index, run) in last.runs.indexed)
        [
          if (was == NewChat.id && index == top) chat,
          for (final each in run) each.id == was ? chat : each,
        ],
    ],
  );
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
        rows: _rowsIn(over),
        at: at,
      );
    }
  }
  return null;
}

/// Where [open]'s row stands in [runs] to be as far down the list as [at],
/// with a new chat's row over all of them, which goes (L641): the next row
/// of its run over it, or a run over its own that takes that row's place,
/// where it has none.
RowPlace placedOver(List<List<Chat>> runs, Chat open, RowPlace at) {
  final own = runs.where((run) => run.any((chat) => chat.id == open.id));
  final over = _rowsIn(
    runs.where(
      (run) =>
          run != own.firstOrNull && at.above.contains(chatGroupOf(run.first)),
    ),
  );
  final under = at.rows + 1 + at.at - over;
  return under >= 0 && under < (own.firstOrNull?.length ?? 0)
      ? (above: at.above, names: at.names, rows: over, at: under)
      : (above: at.above, names: at.names, rows: at.rows + 1, at: at.at);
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
/// stands, its rows in theirs ([chatGroupOf]), but the chats in no project,
/// last (agents.md, *Chats with no project*).
List<List<Chat>> byProject(Iterable<Chat> rows) {
  final groups = <Object?, List<Chat>>{};
  for (final chat in rows) {
    groups.putIfAbsent(chatGroupOf(chat), () => []).add(chat);
  }
  final none = groups.remove(_noProject);
  return [...groups.values, ?none];
}

/// The group [chat]'s row stands in, split by project: its project's, for
/// one the server hasn't placed yet, its folder's, and for one in no
/// project, No project's.
Object? chatGroupOf(Chat chat) =>
    chat.inNoProject ? _noProject : chat.projectId ?? chat.project;

/// No project's group, of the chats in no project.
const _noProject = #noProject;

/// A group's name in the list split by project (app.css's `.lgrp`): the
/// project's colour and its name, in the third ink, and in ink while the
/// pointer rests on it. A tap opens the project in Projects, on its
/// Overview, as its name in a chat's header does (design page 1, *Filter
/// and group*, note 3). The chats in no project's is No project, in its
/// grey, which opens nothing (agents.md, *Chats with no project*).
class ProjectGroupName extends HookConsumerWidget {
  const ProjectGroupName({super.key, required this.chat});

  /// Its first chat, whose project it names.
  final Chat chat;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final hovered = useState(false);
    final project = chat.projectId;
    final open = project == null
        ? null
        : () => ref.read(railProvider.notifier).openProject(project);
    return TouchTarget(
      active: project != null,
      child: MouseRegion(
        cursor: project != null ? SystemMouseCursors.click : MouseCursor.defer,
        onEnter: (_) => hovered.value = true,
        onExit: (_) => hovered.value = false,
        child: Semantics(
          button: open == null ? null : true,
          onTap: open,
          child: GestureDetector(
            excludeFromSemantics: true,
            behavior: HitTestBehavior.opaque,
            onTap: open,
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
                        chat.inNoProject ? 'No project' : chat.project,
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
      ),
    );
  }
}

/// What a chat's row says under its name, on one line in [style], its
/// agent, [agent], by its descriptor's name (A147): how its session is
/// coming, while it comes in (S100), from [from], where it was found, and
/// after [coordinator], the chat it waits for, else why its agent
/// stopped, while it is stopped, else that it starts, once its start shows,
/// and since when at [now] (A487), else what a usage limit that holds it
/// waits for (A165), else why its turn ended short and when Ruddr tries
/// again, while it resumes it (S146), else which thread
/// has news for you until you read it (threads.md, *The list's dot*; the
/// coordinator's p5), or where its agent answered your note, by
/// [answeredName], until you read it (S356; threads.md, *A reply to your
/// note says where it is*), the newer of the two, while it is newer than
/// its latest message (L187), else
/// the command its agent left running in the background as it rests,
/// since when it runs at [now], unless the row is [dotted]
/// (chat-list/p2 A), else its latest message, as its bubble reads it
/// (A69), each chat [chats] lists written by its number `@name` (L181),
/// and before its first, where it came in from, once in (page 17's
/// Bringing in). What a Find looks for, [find], is marked in its latest
/// message and in Ruddr's own line in its place, which that Find reads
/// (L651), and in none of the others.
Widget latestOf(
  Chat chat,
  TextStyle style, {
  required AgentDescriptor agent,
  FoundAgent? from,
  String? coordinator,
  ChatNames chats = ChatNames.none,
  bool dotted = false,
  DateTime? now,
  required Hours hours,
  String? answeredName,
  String find = '',
}) =>
    _insteadOfLatest(
      chat,
      style,
      agent: agent,
      from: from,
      coordinator: coordinator,
      chats: chats,
      dotted: dotted,
      now: now,
      hours: hours,
      answeredName: answeredName,
      find: find,
    ) ??
    MessageLine(
      chat.latest ?? '',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: style,
      chats: chats,
      find: find,
    );

/// Whether what [chat]'s row says, [dotted] or not, is its latest message
/// ([latestOf]), and nothing in its place.
bool saysLatest(
  Chat chat, {
  required AgentDescriptor agent,
  bool dotted = false,
}) =>
    _insteadOfLatest(
      chat,
      const TextStyle(),
      agent: agent,
      dotted: dotted,
      // Whichever way it writes the hour.
      hours: Hours.twentyFour,
    ) ==
    null;

/// What [chat]'s row says in its latest message's place ([latestOf]); null
/// while it says that message.
Widget? _insteadOfLatest(
  Chat chat,
  TextStyle style, {
  required AgentDescriptor agent,
  FoundAgent? from,
  String? coordinator,
  ChatNames chats = ChatNames.none,
  bool dotted = false,
  DateTime? now,
  required Hours hours,
  String? answeredName,
  String find = '',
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
  Chat(state: AgentState.stopped, stop: _?) => Text(
    '${stopReasonOf(chat, agent)}.',
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: style,
  ),
  // Its start, once it shows (A487), and since when, which counts nothing on
  // the rail, as a command left running says it; your Start fresh's own
  // words stand below while it's on its way.
  Chat(starting: true, startsFresh: false, :final startingSince?) => EndCut(
    underWay(startingLabel),
    kept: switch (now) {
      final now? => ' · since ${sinceWhen(startingSince, now, hours)}',
      null => '',
    },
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
  Chat(answeredThreads: [final answered, ...], :final agentName)
      when _answerIsNewest(answered, chat) =>
    Text(
      '${answered.kind.label} · ${answeredName ?? answered.title}: '
      '$agentName replied',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: style,
    ),
  Chat(:final newsThread?, :final agentName)
      when _threadIsNewest(newsThread, chat.latestWrittenAt) =>
    Text(
      'Thread · ${newsThread.topic}: $agentName '
      '${newsThread.byAgent && !newsThread.yoursIn ? 'started it' : 'replied'}',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: style,
    ),
  // Its time is since when it runs, which counts nothing on the rail, kept
  // whole: the command is cut short before it (L386).
  Chat(runsInBackground: true, :final command?, :final commandSince)
      when !dotted =>
    EndCut(
      command,
      kept: switch ((commandSince, now)) {
        (final since?, final now?) =>
          ' · since ${sinceWhen(since, now, hours)}',
        _ => '',
      },
      style: style,
    ),
  // Your Start fresh on its way, as its thread's foot says it (A426).
  Chat(line: final Pause starting) when starting.starting => Text(
    freshLabel(starting, now ?? starting.at, hours),
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: style,
  ),
  Chat(latest: null || '', line: null) when from?.place != null => Text(
    'Came in from ${from!.place!.label}',
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: style,
  ),
  // Its line at rest as the server decides it (S380; shell.md, *Changed by
  // Quiet chats*), when it is one of Ruddr's, in its thread's own words:
  // a usage limit's, its wait's or a switch's line, with what follows it
  // there, or a lost connection's run line. Its words are [Chat.latest].
  Chat(line: final SubscriptionChange change) => MessageLine(
    [
      subscriptionLabel(change, agent.name),
      ?subscriptionDetail(
        change,
        now ?? change.at,
        hours,
        coordinator: coordinator,
        wait: chat.atWork ? null : chat.limitWait,
      ),
    ].join(' '),
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: style,
    written: true,
    find: find,
  ),
  Chat(line: final LostConnection run) => MessageLine(
    switch (lostConnectionWords(run, agent, hours)) {
      (:final what, :final detail) => [what, ?detail].join(' '),
    },
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: style,
    written: true,
    find: find,
  ),
  _ => null,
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

/// Whether [answered], the newest answer to a note of yours (S356), came
/// after [chat]'s latest message and after its thread's news, by the rule
/// a thread's news keeps (L187): a message or a thread's reply after it
/// takes the line.
bool _answerIsNewest(AnsweredThread answered, Chat chat) =>
    switch (chat.latestWrittenAt) {
      final latest? => answered.at.isAfter(latest),
      null => true,
    } &&
    switch (chat.newsThread?.agentAt) {
      final news? => answered.at.isAfter(news),
      null => chat.newsThread == null,
    };

/// The selected row's ground, drawn under it.
class RowSelection extends StatelessWidget {
  const RowSelection({super.key});

  @override
  Widget build(BuildContext context) {
    final sizes = Sizes.of(context);
    return DecoratedBox(decoration: sizes.rowDecoration(rowGround(context)));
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

/// A row's name, its project fading in or out with [ProjectNames]: [builder]
/// builds it with its project or without, as its fade starts and once it
/// has gone, and what draws it follows how far the project shows between
/// (A421).
class _ProjectFade extends StatefulWidget {
  const _ProjectFade({required this.builder});

  final Widget Function({required bool named, required Animation<double> shown})
  builder;

  @override
  State<_ProjectFade> createState() => _ProjectFadeState();
}

class _ProjectFadeState extends State<_ProjectFade>
    with SingleTickerProviderStateMixin {
  EasedState? _shown;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final to = ProjectNames.of(context) ? 1.0 : 0.0;
    final shown = _shown;
    if (shown == null) {
      _shown = EasedState(to, vsync: this);
    } else if (to != shown.end) {
      shown.ease(to, Motion.of(context).short);
      // Its one animation from its first fade on.
      shown.animation
        ..removeStatusListener(_faded)
        ..addStatusListener(_faded);
    }
  }

  /// Its fade ended: gone, its project leaves the line.
  void _faded(AnimationStatus status) {
    if (status.isCompleted && _shown!.end == 0) setState(() {});
  }

  @override
  void dispose() {
    _shown?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shown = _shown!;
    return widget.builder(
      named: shown.end > 0 || shown.t > 0,
      shown: shown.animation,
    );
  }
}

/// What was [said] in a chat of [words], as you typed them, as a Find among
/// your chats found it.
typedef FoundMessage = ({String words, MessagesIn said});

/// [found]'s message on a row's one line, its words lit: "You: " before
/// yours, and cut before them where they'd stand past its room
/// ([showingFound]).
class _FoundLine extends StatelessWidget {
  const _FoundLine(this.found, {required this.style});

  final FoundMessage found;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final words = FindWords.of(found.words);
    final text = found.said.newest.text;
    final lead = switch (found.said.by) {
      FoundKind.yours || FoundKind.attached => 'You: ',
      _ => '',
    };
    final match = words.marksIn(text).firstOrNull;
    return LayoutBuilder(
      builder: (context, room) {
        final shown = match == null
            ? text
            : showingFound(
                text,
                match.start,
                match.end,
                (text, _) =>
                    lineWidthOf(context, '$lead$text', style: style) <=
                    room.maxWidth,
              ).text;
        return lit.FoundWords.of(
          words,
          skips: lead.length,
          child: Text(
            '$lead$shown',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: style,
          ),
        );
      },
    );
  }
}

/// What a click on a chat's row opens, whatever waits on it: its chat
/// alone, its side panel as you left it, the row working as the chat
/// (needs-you/p4 A). What waits opens from the row's card ([NeedCard]),
/// and in the chat from its doors and its cards.
void openRowsChat(WidgetRef ref, Chat chat) =>
    ref.read(openChatIdProvider.notifier).open(chat.id, fromRail: true);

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

/// How a row of Chats' list tells its time (needs-you/p2 E): by its news,
/// as in All and Focus's Working and new; or in Focus's Needs you, by how
/// long what needs you has waited; or in its Not blocking, by how long the
/// newest of what goes on without you has. Its line is its chat's own in
/// each ([ChatRow]; the owner, 2026-12-01).
enum RowReads { news, needs, notBlocking }

/// A chat as its row in a list draws it ([ChatRow]), the same as another that
/// draws the same: its agent's calls, its steps, its context and when each of
/// its lines came change nothing there, and ask for no frame (A738). What
/// [chat] says beyond that may be behind, as [PlacedChats]' chats may.
@immutable
class RowChat {
  const RowChat(this.chat, {required this.timed});

  final Chat chat;

  /// Whether its list or what a Find found gives it its time, so that it draws
  /// none of its chat's.
  final bool timed;

  /// Its name, its times and its line at rest.
  Object get _says => (
    (chat.name, chat.agentName, chat.titled, chat.project, chat.coordinator),
    (chat.archivedAt, timed ? null : chat.newsAt ?? chat.latestAt),
    chat.latest,
    // Its line's item only where it's one of Ruddr's, which the row words
    // itself ([_insteadOfLatest]).
    switch (chat.line) {
      final Pause line => line,
      final SubscriptionChange line => line,
      final LostConnection line => line,
      final line => line == null,
    },
    chat.comingIn,
  );

  /// What stands in its line's place: a thread's news and an answer in one,
  /// where they're newer than its latest message; a command left running; and
  /// its start.
  Object get _saysInstead => (
    (chat.newsThread, chat.answeredThreads.firstOrNull),
    chat.newsThread == null && chat.answeredThreads.isEmpty
        ? null
        : chat.latestWrittenAt,
    chat.runsInBackground ? (chat.command, chat.commandSince) : null,
    chat.starting ? (chat.startingSince, chat.startsFresh) : null,
  );

  /// Where its agent stands, for its dot, its line and its time.
  Object get _stands => (
    (chat.state, chat.stop, chat.startLimit, chat.approvals.isNotEmpty),
    (chat.interruption, chat.interrupted, chat.switchingTo),
    (chat.atWork, chat.works, chat.paused, chat.restsPaused),
  );

  /// Its face, and what its tip and Ctrl say it runs on ([agentTip]).
  Object get _runs => (
    chatFaceOf(chat),
    (chat.role, chat.runsOn, chat.pick, chat.takesRole, chat.nextAgent),
  );

  @override
  bool operator ==(Object other) =>
      other is RowChat &&
      (chat.drawsAs(other.chat) && timed == other.timed ||
          chat.id == other.chat.id &&
              _says == other._says &&
              _saysInstead == other._saysInstead &&
              _stands == other._stands &&
              _runs == other._runs &&
              // By whose names it says a member's Allow? ([askWords]).
              listEquals(chat.members, other.chat.members));

  @override
  int get hashCode => Object.hash(chat.id, chat.name, chat.latest);
}

/// [builder]'s row of chat [chat], built again as what it draws of it changes
/// ([RowChat]), and alone. It stands as it was once its chat is gone from the
/// window, or as it folds away ([useDrawn]).
class _OfRowChat extends HookConsumerWidget {
  const _OfRowChat({
    required this.chat,
    required this.draft,
    required this.timed,
    required this.builder,
  });

  final ChatId chat;

  /// As [ListedRow]'s.
  final Chat? draft;

  /// As [RowChat]'s.
  final bool timed;
  final Widget Function(Chat chat) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) => switch (useDrawn(
    ref,
    drawnOf(chat, (chat) => RowChat(chat, timed: timed)),
    instead: switch (draft) {
      final draft? => RowChat(draft, timed: timed),
      null => null,
    },
  )) {
    RowChat(:final chat) => builder(chat),
    null => const SizedBox.shrink(),
  };
}

/// A chat's row as its list places it, which reads what it draws itself. So a
/// list builds as its rows come, go or move, a row as what it draws of its
/// chat changes, and its team's faces as theirs do (A507).
class ListedRow extends StatelessWidget {
  const ListedRow({
    super.key,
    required this.chat,
    this.draft,
    this.left,
    this.newsAt,
    this.selected = false,
    this.picked = false,
    this.reads = RowReads.news,
    this.found,
  });

  final ChatId chat;

  /// As [ChatRow]'s.
  final FoundMessage? found;

  /// The chat a new one's row stands for, which the window doesn't list.
  final Chat? draft;

  /// As [ChatRow]'s.
  final NewChat? left;
  final DateTime? newsAt;
  final bool selected;

  /// Whether a Find's arrows are on it, which bring it in sight.
  final bool picked;
  final RowReads reads;

  /// Whether its list hands it what it handed [other].
  bool handedAs(ListedRow other) =>
      chat == other.chat &&
      switch ((draft, other.draft)) {
        (null, null) => true,
        (final one?, final two?) => one.drawsAs(two),
        _ => false,
      } &&
      left?.key == other.left?.key &&
      newsAt == other.newsAt &&
      reads == other.reads &&
      found == other.found &&
      picked == other.picked &&
      selected == other.selected;

  @override
  Widget build(BuildContext context) {
    // Made here, over the row, so that the row builds none of them.
    final faces = _RowFaces(chat: chat);
    if (picked) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) return;
        for (final policy in [
          ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
          ScrollPositionAlignmentPolicy.keepVisibleAtStart,
        ]) {
          Scrollable.ensureVisible(context, alignmentPolicy: policy);
        }
      });
    }
    return _OfRowChat(
      chat: chat,
      draft: draft,
      timed: newsAt != null || found != null,
      builder: (chat) => ChatRow(
        chat: chat,
        left: left,
        newsAt: newsAt,
        reads: reads,
        selected: selected,
        faces: faces,
        found: found,
      ),
    );
  }
}

/// The faces of [chat]'s team's members that work ([Chat.works]), a command
/// left running included, on its row (app.css's `.lrow .lm`): up to nine of
/// them, then eight and a ball for the rest (shell.md, *A row shows up to
/// nine working members' faces*), ringed as the row says ([_FacesRing]).
class _RowFaces extends HookConsumerWidget {
  const _RowFaces({required this.chat});

  final ChatId chat;

  /// How many it shows at most, the ball among them.
  static const _most = 9;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = useDrawn(
      ref,
      drawnOf(chat, (chat) => (palette: chat.palette)),
    );
    final working = useDrawn(ref, workingOf(chat)) ?? ChatIds.none;
    return TeamAvatars(
      members: working.ids,
      ring: _FacesRing.of(context),
      dimRest: false,
      most: _most,
      ball: switch (palette) {
        (:final palette) => AvatarPalettes.dotOf(palette),
        null => null,
      },
    );
  }
}

/// What a row rings its team's faces with, on the ground it has now.
class _FacesRing extends InheritedWidget {
  const _FacesRing({required this.ring, required super.child});

  final Color ring;

  static Color of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_FacesRing>()!.ring;

  @override
  bool updateShouldNotify(_FacesRing oldWidget) => ring != oldWidget.ring;
}

/// A chat in the list: its avatar, its name with its project muted, what
/// waits on you there counted (needs-you/p2 E): what needs you on gold, what
/// goes on without you in a ring, gold first; then when its team last had
/// something for you ([newsAt]; chat-list/p3 A), a working agent's steps
/// showing on its avatar alone, and its latest message muted, with the
/// avatars of its team's working members under the time (the team state,
/// note 1). Its line stays its chat's own whatever waits, in All and in
/// Focus alike (the owner, 2026-12-01): the newest stop or Allow? holding
/// its team's turn ([ChatWaits.turn], [askWords]), else its latest
/// ([latestOf]); its decisions, a page's questions, checks and reviews
/// stay in its counts and its card. In Focus's waiting parts its time
/// reads as [reads] says.
///
/// Tapping it opens its chat alone, its side panel as you left it, whatever
/// waits ([openRowsChat]; needs-you/p4 A); on the phone, on its thread, the
/// chat's doors under its head saying what waits. On the desktop, resting
/// on a row with counts, Ctrl not held, shows what waits beside it
/// ([NeedCard]; L77), by the one rule of what a hover opens ([HoverRest]):
/// passing over it on the way to another shows none, and it stays while
/// the pointer crosses to it.
///
/// On the desktop, resting the pointer on it for [warmRest], or pressing
/// it, with Ctrl held, warms its chat out of sight, and leaving it lets the
/// chat go (chat/p1, B; A65), which shows as its preview, held as the
/// pointer goes on (L141); Ctrl not held, it warms none (L194). While a chat's preview shows in
/// place of yours, the other rows dim, but its and yours (chat/p2, A). A
/// right-click opens its menu under the pointer ([ChatMenu]), and on the
/// phone a long press, its sheet. An archived chat's says when it was
/// archived in place of its latest's time.
///
/// On the desktop, resting on its avatar names what its agent runs on, as
/// the head's avatar does ([agentTip]); while Ctrl is held, its avatar
/// shows its agent's mark at its foot, and its line under its name what it
/// runs on, its model and effort, the list coming back as Ctrl lets go,
/// nothing in the row moving (picker.md, *The list names it on a hover, and
/// with Ctrl*; small-r2/p3, 3 and 4). A new chat's row, open or a draft,
/// names none: it has no agent yet, whatever its card picked (A395).
///
/// A new chat you left with words or a picture in its box, [left], reads
/// Draft: before them, and a tap opens it again; its menu holds Discard the
/// draft alone ([DraftMenu]), and it warms nothing, having no agent yet
/// (shell.md, *A new chat's draft keeps its row*; A206), nor names one.
class ChatRow extends HookConsumerWidget {
  const ChatRow({
    super.key,
    required this.chat,
    this.left,
    this.newsAt,
    this.selected = false,
    this.faces,
    this.reads = RowReads.news,
    this.found,
  });

  /// Its chat, as far as the row draws it: what [RowChat] leaves out can be
  /// behind.
  final Chat chat;

  /// The message in it that a Find among your chats found, which it says in
  /// its line's place, with when that was, and how many say the words in its
  /// faces'; a tap opens the chat there. None in any other list (A630).
  final FoundMessage? found;

  /// The new chat you left with words in its box that it stands for, and
  /// the one of them open again; null for a chat's row (A206).
  final NewChat? left;

  /// How its time reads, in Focus's parts.
  final RowReads reads;

  /// From the row's right edge to its card: the rail's room beside its
  /// rows, its line and the gap past it (round2.html's `.hq`).
  static const cardGap = 8.0 + 1 + 8;

  /// When its team last had something for you, as the list orders it
  /// ([teamNewsOf]); its own [Chat.newsAt], else its [Chat.latestAt], when
  /// none is given.
  final DateTime? newsAt;

  final bool selected;

  /// Its team's working members' faces, which read their own.
  final Widget? faces;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final hours = Hours.of(context);
    final sizes = Sizes.of(context);
    final ground = rowGround(context);
    final hovered = useState(false);
    // An archived chat's says when it was archived (design page 17).
    final archivedAt = found == null ? chat.archivedAt : null;
    final at = found?.said.at ?? newsAt ?? chat.newsAt ?? chat.latestAt;
    // A start, or a command left running in the background, says since when
    // on its line, which changes at midnight.
    final since = chat.starting
        ? chat.startingSince
        : chat.runsInBackground
        ? chat.commandSince
        : null;
    // A usage limit's wait says when it resumes in its time's place
    // (A165; the limits page's `#desk`), until that minute is over (L619).
    final wait = chat.state == AgentState.idle && found == null
        ? chat.limitWait
        : null;
    // What waits on you there, and in Focus's waiting parts, since when it
    // has waited, which its time says.
    final waits =
        ref.watch(chatWaitsProvider.select((all) => all[chat.id])) ??
        ChatWaits.none;
    final waited = switch (reads) {
      RowReads.needs => waits.since,
      RowReads.notBlocking => waits.notBlockingSince,
      RowReads.news => null,
    };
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
            if (waited != null) waitLabelChanges(waited, now),
            // A limit's line at rest names its reset's day, as its thread
            // does, which changes at midnight.
            if (chat.line case final SubscriptionChange change)
              subscriptionDetailChanges(change, now, wait: wait),
          ].nonNulls.fold<DateTime?>(
            null,
            (soonest, at) =>
                soonest == null || at.isBefore(soonest) ? at : soonest,
          ),
    );
    final resumes = wait == null ? null : limitWaitTime(wait, now, hours);
    // A new chat whose start has been on its way past its wait says so in
    // its time's place (A425's answer 2), as does a chat with an act of
    // yours on it as long (A426's answer 1).
    final startsLate = found != null
        ? false
        : chat.id == NewChat.id
        ? ref.watch(newChatProvider.select((draft) => draft?.late ?? false))
        : (this.left?.late ?? false) || ref.watch(chatActLateProvider(chat.id));
    final time = switch ((archivedAt, at)) {
      _ when startsLate => 'On its way',
      _ when reads != RowReads.news =>
        waited == null ? '' : waitLabel(waited, now),
      (final archived?, _) => archivedLabel(archived, now),
      _ when resumes != null => resumes,
      (null, final at?) => whenLabel(at, now, hours),
      (null, null) => '',
    };
    // A right-click, or a long press on the phone, asks for its menu where
    // the pointer is (design page 17, menu; design page 23, The phone), and
    // the row keeps its ground while the menu, or the sheet it opens, shows.
    final menuShows = useState(false);
    final muted = TextStyle(color: palette.ink3);
    final timeStyle = muted.copyWith(
      fontSize: FontSizes.xs,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    // What a Find over it looks for, marked where it stands in the row.
    final find = FoundWords.of(context);
    // Coming in, where it was found, and the chat it waits for (S100).
    final from = ref.watch(broughtFromProvider.select((from) => from[chat.id]));
    final left = this.left;
    // A new chat's draft reads what its box holds as it is, from the
    // moment it changes (A206); none for a chat's row.
    final draftWords = left == null ? '' : ref.watch(draftLineOf(left.key));
    // The chats its line names by their numbers, while it names any: its
    // latest's, or its draft's.
    final named =
        chatNumbers.hasMatch(
          draftWords.isNotEmpty ? draftWords : chat.latest ?? '',
        )
        ? ref.watch(chatNamesProvider)
        : ChatNames.none;
    // Its coordinator by its chat's name, as what it waits for coming in, and
    // who picked its subscription (L539).
    final coordinatorName = chat.coordinator == null
        ? null
        : ref.watch(
            chatsProvider.select(
              (chats) => chats.value
                  ?.where((each) => each.id == chat.coordinator)
                  .firstOrNull
                  ?.agentName,
            ),
          );
    // While it carries a dot that calls for you, a stop or what needs you,
    // its name is bold beside it, and both end together; the interrupted
    // dot calls for no one (agents.md, *Its mark*; L217).
    final mark = rowMarkOf(ref, chat);
    final marked = callsYou(mark);
    final state = stateSaid(chat, mark);
    // Its card beside it, of what waits there, on the desktop, as the
    // pointer rests on it with Ctrl not held, which shows its chat instead
    // (L141). It grows from the row as it shows, and folds back there as it
    // goes (motion.md's sheets, menus and popovers).
    final shows = DecisionShows.of(context, ref);
    final naming = ref.watch(namesRunsOnProvider);
    final carded =
        !waits.isEmpty && shows != DecisionShows.ownScreen && !naming;
    final motion = Motion.of(context);
    final portal = useMemoized(OverlayPortalController.new);
    final growth = useAnimationController(duration: motion.short);
    growth.duration = motion.short;
    final growing = useMemoized(() => Motion.curved(growth), [growth]);
    useEffect(() {
      void ended(AnimationStatus status) {
        if (status.isDismissed && portal.isShowing) portal.hide();
      }

      growth.addStatusListener(ended);
      return () => growth.removeStatusListener(ended);
    }, [growth]);
    final carding = useListenableSelector(
      growth,
      () => growth.status.isForwardOrCompleted,
    );
    void hideCard() {
      if (!portal.isShowing) return;
      unawaited(growth.reverse());
      // A reverse that takes no time doesn't report it ended.
      if (growth.isDismissed) portal.hide();
    }

    // Its card shows once the pointer rests on it, while what waits is to
    // be shown, and goes once the pointer has left it and the card.
    final cardedNow = useRef(carded)..value = carded;
    final rests = useMemoized(
      () => HoverRest<Object>(
        onRest: (_) {
          if (!context.mounted || !cardedNow.value) return;
          portal.show();
          unawaited(growth.forward());
        },
        onLeave: () {
          if (context.mounted) hideCard();
        },
      ),
    );
    useEffect(() => rests.dispose, const []);
    // Ctrl pressed, or what waits gone, takes it back.
    useEffect(() {
      if (!carded) {
        rests.cancel();
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (context.mounted) hideCard();
        });
      }
      return null;
    }, [carded]);

    final grounded = hovered.value || menuShows.value || carding;
    final ring = rowRing(context, ground: grounded || selected);
    // A new chat's row is the open chat's already.
    final opens = chat.id != NewChat.id;
    // Passing over it on the way warms nothing; the phone has no rest; a
    // new chat's draft has no agent to warm.
    final warms =
        opens && left == null && FormFactor.of(context) == FormFactor.desktop;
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
    final lineStyle = muted.copyWith(fontSize: sizes.rowText);
    // While Ctrl is held with the pointer over the list ([namesRunsOnProvider];
    // L532), on the desktop, what its agent runs on: its
    // mark, and its model and effort in its line's place, a little darker
    // (design page 97's `.lpc`), or its agent alone where the server names
    // no model, as its tip does then. The desktop is the platform, not the
    // layout, as for every key (navigation.md, rule 5): a desktop window
    // narrowed to the phone's layout has Ctrl, and the phone, a screen as
    // big as a desktop's or a keyboard on it, names none (A395).
    // A new chat's row, open or left with words as a draft, has no agent
    // yet, whatever its card picked, and names none (A395).
    final runs = left == null && opens;
    final agent = ref.watch(agentProvider(chat.kind));
    final runsOnShown = naming && runs && !ref.watch(onPhoneProvider);
    final quiet = ref.watch(chatQuietProvider(chat.id));
    final dims = previewed != null && previewed != chat.id && !selected;
    Widget row(VoidCallback? openMenu) => Control(
      onLongPress: openMenu,
      // The press warms it at once, before the list's scroll lets the tap
      // have it. While another's preview stands it dims, inside what takes
      // its pointer: the dim's start builds what it dims anew, which would
      // take the row's hover with it.
      around: (face) => Listener(
        onPointerDown: warms ? (_) => rest() : null,
        child: PendingDim(on: dims, child: face),
      ),
      onTap: opens
          ? () {
              hideCard();
              if (left != null) {
                ref.read(newChatProvider.notifier).reopen(left.key);
              } else if (found case final found?) {
                openFoundIn(context, ref, found.said, found.words);
              } else {
                openRowsChat(ref, chat);
              }
            }
          : null,
      onHover: (over) {
        hovered.value = over;
        if (over) {
          if (warms) resting.value ??= Timer(warmRest, rest);
        } else {
          resting.value?.cancel();
          resting.value = null;
          if (warms) warming.leave(chat.id);
          rests.leave();
        }
      },
      onMove: (position) => rests.move(position, chat.id),
      on: grounded,
      // Its words say what it opens.
      says: ControlSays.words,
      selected: selected,
      opaque: true,
      touches: opens,
      builder: (context, look, row) => Container(
        padding: sizes.rowPadding,
        decoration: sizes.rowDecoration(
          ground.withValues(alpha: ground.a * look.on),
        ),
        child: row,
      ),
      child: Row(
        children: [
          if (runs)
            // Over the row where there's room, as page 97 draws it,
            // leaving the row under it to be read.
            Tip(
              tip: agentTip(
                chat,
                agent,
                next: switch (chat.nextAgent) {
                  final next? => ref.watch(agentProvider(next.kind)),
                  null => null,
                },
              ),
              above: true,
              excludeFromSemantics: true,
              child: ChatAvatar(
                chat: chat,
                size: sizes.avatar,
                ring: ring,
                agentMark: runsOnShown,
                quiet: quiet,
              ),
            )
          else
            ChatAvatar(
              chat: chat,
              size: sizes.avatar,
              ring: ring,
              quiet: quiet,
            ),
          SizedBox(width: sizes.rowSpacing),
          Expanded(
            // The page's grid: the time takes the room it needs at the
            // end of the first line, and the message ends under the name.
            child: _BesideItsTime(
              time: time,
              alone: time.isNotEmpty && time == resumes
                  ? limitWaitTime(wait!, now, hours, alone: true)
                  : null,
              style: timeStyle,
              // At the least, the room its counts take before it.
              counts: [
                waits.gold,
                waits.ring,
              ].where((count) => count > 0).length,
              builder: (said) => LayoutTable(
                columnWidths: const {
                  0: FlexColumnWidth(),
                  1: IntrinsicColumnWidth(),
                },
                defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                children: [
                  TableRow(
                    children: [
                      // Its project fades out of the row as the rail
                      // goes to Projects, and in as it comes back
                      // ([ProjectNames]): only this name builds as
                      // it does, the row staying as it was.
                      _ProjectFade(
                        builder: ({required named, required shown}) {
                          // A new chat with no folder yet has none.
                          final project = named && chat.project.isNotEmpty;
                          final name = project ? '${chat.name} ' : chat.name;
                          return Semantics(
                            // Its project where the row shows it, then its
                            // state, which its avatar shows.
                            label: [
                              chat.name,
                              if (project) chat.project,
                              ?state,
                            ].join(', '),
                            excludeSemantics: true,
                            child: LineBox(
                              fontSize: sizes.rowName,
                              child: TailFade(
                                shown: shown,
                                from: name.length,
                                child: Text.rich(
                                  TextSpan(
                                    style: TextStyle(
                                      fontSize: sizes.rowName,
                                      fontWeight: marked
                                          ? FontWeight.w600
                                          : FontWeight.w500,
                                      // Muted until its agent titles it.
                                      color: chat.titled ? null : palette.ink3,
                                    ),
                                    children: [
                                      ...foundMarked(
                                        [TextSpan(text: name)],
                                        find,
                                        palette,
                                      ),
                                      if (project)
                                        TextSpan(
                                          style: muted.copyWith(
                                            fontWeight: FontWeight.w400,
                                          ),
                                          children: [
                                            const TextSpan(text: '· '),
                                            ...foundMarked(
                                              [TextSpan(text: chat.project)],
                                              find,
                                              palette,
                                            ),
                                          ],
                                        ),
                                    ],
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                      // Its counts before its time, gold first,
                      // each opening in across as it comes. They end at
                      // the column's right, where the faces under them
                      // end, however wide those make it (L453).
                      Align(
                        alignment: Alignment.centerRight,
                        child: Padding(
                          padding: EdgeInsets.only(left: sizes.rowSpacing),
                          child: Semantics(
                            // What its counts are of, after its time.
                            label: [
                              if (time.isNotEmpty) time,
                              ...waits.told,
                            ].join(', '),
                            excludeSemantics: true,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Fold(
                                  axis: Axis.horizontal,
                                  child: waits.gold == 0
                                      ? null
                                      : Padding(
                                          padding: const EdgeInsets.only(
                                            right: 4,
                                          ),
                                          child: CountBadge(
                                            waits.gold,
                                            gold: true,
                                          ),
                                        ),
                                ),
                                Fold(
                                  axis: Axis.horizontal,
                                  child: waits.ring == 0
                                      ? null
                                      : Padding(
                                          padding: const EdgeInsets.only(
                                            right: 4,
                                          ),
                                          child: CountBadge(waits.ring),
                                        ),
                                ),
                                Text(
                                  said,
                                  maxLines: 1,
                                  softWrap: false,
                                  style: timeStyle,
                                ),
                              ],
                            ),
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
                          // Its chat's own line, whatever else
                          // waits (the owner, 2026-12-01): a stop
                          // or an Allow? holding its team's turn,
                          // the newest (L280), else its latest; what
                          // its agent runs on while Ctrl is held,
                          // the two crossing as it's held and let go.
                          child: CrossFade(
                            alignment: AlignmentDirectional.centerStart.resolve(
                              Directionality.of(context),
                            ),
                            child: runsOnShown
                                ? Text(
                                    chat.runsOn?.label ?? agent.name,
                                    key: const ValueKey(#runsOn),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: lineStyle.copyWith(
                                      color: palette.ink2,
                                    ),
                                  )
                                : KeyedSubtree(
                                    key: const ValueKey(#line),
                                    child: switch (waits.turn) {
                                      _ when found != null => _FoundLine(
                                        found!,
                                        style: lineStyle,
                                      ),
                                      // A new chat's draft: Draft:, then
                                      // its words or its pictures, while its
                                      // box holds any (A206).
                                      _ when draftWords.isNotEmpty =>
                                        MessageLine(
                                          draftWords,
                                          lead: 'Draft: ',
                                          leadStyle: TextStyle(
                                            color: palette.ink,
                                            fontWeight: FontWeight.w500,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: lineStyle,
                                          chats: named,
                                        ),
                                      final need? => Text.rich(
                                        TextSpan(
                                          children: foundMarked(
                                            [
                                              TextSpan(
                                                text: askWords(
                                                  need,
                                                  chat,
                                                  ref.watch(
                                                    agentProvider(
                                                      need.chat.kind,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ],
                                            find,
                                            palette,
                                          ),
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: lineStyle,
                                      ),
                                      null => latestOf(
                                        chat,
                                        lineStyle,
                                        agent: ref.watch(
                                          agentProvider(chat.kind),
                                        ),
                                        from: from,
                                        coordinator: coordinatorName,
                                        chats: named,
                                        dotted: mark != null,
                                        now: now,
                                        hours: hours,
                                        find: find,
                                        answeredName: switch (chat
                                            .answeredThreads
                                            .firstOrNull) {
                                          final answered? => answeredNameOf(
                                            ref,
                                            answered,
                                          ),
                                          null => null,
                                        },
                                      ),
                                    },
                                  ),
                          ),
                        ),
                      ),
                      // Its working members; or how many of its messages say
                      // what Find looks for, where it's more than one.
                      Align(
                        alignment: Alignment.centerRight,
                        child: switch (found) {
                          (said: MessagesIn(:final count), words: _)
                              when count > 1 =>
                            Semantics(
                              label: '$count messages',
                              excludeSemantics: true,
                              child: CountBadge(count),
                            ),
                          _? => const SizedBox.shrink(),
                          null => _FacesRing(
                            ring: ring,
                            child: faces ?? const SizedBox.shrink(),
                          ),
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
    void menuOpen(bool shows) {
      if (context.mounted) menuShows.value = shows;
    }

    final menu = RightClickMenu.forRow(
      // A new chat's draft's, while it has words to discard.
      enabled: opens && (left == null || draftWords.isNotEmpty),
      menu: (context, _, asked) => left != null
          ? DraftMenu(draft: left, openOn: asked, onOpen: menuOpen)
          : ChatMenu(chat: chat.id, openOn: asked, onOpen: menuOpen),
      buildRow: row,
    );
    // Beside the row, past the rail's edge, level with its top as far as
    // the window lets it, and no taller than the window.
    return Floating(
      controller: portal,
      place: (_) => const FloatBeside(gap: cardGap),
      growth: growing,
      floating: (context) => KeepsOpen(
        rest: rests,
        child: NeedCard(chat: chat, waits: waits, onOpen: hideCard),
      ),
      child: menu,
    );
  }
}

/// A chat's row beside its avatar, as [builder] lays it out given what it says
/// in its time's place: [time], but, of a chat a usage limit holds, when it
/// goes on [alone], as one that waits for room reads, where "resumes" before
/// it would leave its name no room, as on a phone 320 wide with its largest
/// text (A676). Screen readers hear all of it either way.
class _BesideItsTime extends StatelessWidget {
  const _BesideItsTime({
    required this.time,
    required this.alone,
    required this.style,
    required this.counts,
    required this.builder,
  });

  final String time;

  /// None for a time that says itself the same in any room.
  final String? alone;

  /// What its time is set in.
  final TextStyle style;

  /// How many counts stand before its time.
  final int counts;

  final Widget Function(String said) builder;

  @override
  Widget build(BuildContext context) {
    final alone = this.alone;
    if (alone == null || alone == time) return builder(time);
    return WidthBuilder(
      builder: (context, width) {
        final sizes = Sizes.of(context);
        final scaler = MediaQuery.textScalerOf(context);
        // A count's own room, at the least, and what parts it from the time.
        final before = counts * (scaler.scale(16) + 4);
        final name =
            width -
            sizes.rowSpacing -
            before -
            lineWidthOf(context, time, style: style);
        // Two letters of it and its ….
        return builder(name < 2 * scaler.scale(sizes.rowName) ? alone : time);
      },
    );
  }
}
