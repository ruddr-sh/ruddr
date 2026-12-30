import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/live_terminal.dart';
import '../model/project.dart';
import '../theme/form_factor.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/glyph.dart';
import '../widgets/key_layout.dart';
import '../widgets/popover.dart' show RightClickMenu;
import '../widgets/tip.dart' show keyName;
import '../widgets/whole_line.dart';
import 'chat_menu.dart' show ChatMenu;
import 'chat_terminals.dart' show PrintedDot, showChatTerminals;
import 'on_its_way.dart' show ViewNone, WaitsFor, readingOf, waitOf;
import 'project_view.dart'
    show ProjectTree, TreeGroup, TreeRowFrame, archivedLatestFirst, columnsIn;
import 'rail_state.dart' show ProjectPage;
import 'team.dart' show listedChats, sinceWhen;
import 'time.dart';
import 'window_keys.dart' show Keys;

// A project's Terminals (A258; terminal.md, *A chat's own terminals*, p8 A;
// design page 38 v10, section 8's A): every chat's terminals of yours,
// gathered as Decisions and Pages gather what each chat's door shows, each
// under its chat in the Overview's tree.

/// Project [ProjectId]'s terminals of yours, every chat's of it, as the
/// server lists them (S378). One the server refuses fails it, and it stays
/// failed.
final projectTerminalsProvider = StreamProvider.autoDispose
    .family<List<ChatTerminal>, ProjectId>(
      (ref, project) =>
          ref.watch(backendProvider).watchProjectTerminals(project),
      retry: (_, _) => null,
    );

/// A chat in its project's Terminals, with its terminals under it, its
/// own and its team's, as the server lists them.
typedef ChatTerminals = (Chat, List<ChatTerminal>);

/// The chats project [project]'s Terminals lists, each with its terminals
/// under it, its own and its team's, as the server lists them: those the
/// Overview lists, in its order, that have terminals, and under its
/// Archived foot the archived ones that have terminals, the latest
/// archived first, as the Overview's foot holds them. A chat with none
/// isn't listed.
final projectTerminalChatsProvider = Provider.autoDispose
    .family<
      ({List<ChatTerminals> listed, List<ChatTerminals> archived}),
      ProjectId
    >((ref, project) {
      final terminals =
          ref.watch(projectTerminalsProvider(project)).value ??
          const <ChatTerminal>[];
      if (terminals.isEmpty) return (listed: const [], archived: const []);
      // Its project's chats as they draw, as the Overview watches them, so
      // that a change elsewhere in the list, or one its rows don't draw,
      // builds none of it (A181).
      final chats = ref
          .watch(
            chatsProvider.select(
              (chats) => DrawnChats([
                for (final chat in chats.value ?? const <Chat>[])
                  if (chat.projectId == project) chat,
              ]),
            ),
          )
          .chats;
      List<ChatTerminals> withTerminals(Iterable<Chat> chats) => [
        for (final chat in chats)
          if ([
                for (final each in terminals)
                  if (each.chat == chat.id) each,
              ]
              case final own when own.isNotEmpty)
            (chat, own),
      ];
      final all = listedChats(byActivity(chats));
      return (
        listed: withTerminals(all.where((chat) => !chat.archived)),
        archived: withTerminals(archivedLatestFirst(all)),
      );
    });

/// What project [ProjectId]'s Terminals' header says after its name
/// [String] ([terminalsSummary]), of every terminal it lists, under its
/// Archived foot too.
final projectTerminalsSummaryProvider = Provider.autoDispose
    .family<String, (ProjectId, String)>(
      (ref, of) => ref.watch(
        projectTerminalChatsProvider(of.$1).select(
          (chats) => terminalsSummary(of.$2, [
            for (final (_, terminals) in [...chats.listed, ...chats.archived])
              ...terminals,
          ]),
        ),
      ),
    );

/// What a project's Terminals' header says after its project's name, as
/// [terminals] stand: how many run and how many ended, a count of none
/// left out, and with none at all, the project's name alone.
String terminalsSummary(String project, List<ChatTerminal> terminals) {
  final running = terminals.where((each) => each.running).length;
  final ended = terminals.length - running;
  return [
    project,
    if (running > 0 || ended > 0)
      [
        if (running > 0) '$running running',
        if (ended > 0) '$ended ended',
      ].join(', '),
  ].join(' · ');
}

/// What a terminal's row says of its output (design page 38's `.pt-r.t
/// .stp`): Ended at its end, Printing while it prints, Printed at its last
/// print while you haven't looked at it since, else Quiet since then, or
/// since it started when it never printed.
String terminalStep(
  ChatTerminal terminal,
  DateTime now,
  Hours hours,
) => switch (terminal) {
  ChatTerminal(running: false, :final endedAt) => endedWords(
    endedAt,
    now,
    hours,
  ),
  ChatTerminal(printing: true) => 'Printing',
  ChatTerminal(unseen: true, :final printedAt?) =>
    'Printed ${_atWhen(printedAt, now, hours)}',
  _ =>
    'Quiet since ${sinceWhen(terminal.printedAt ?? terminal.startedAt, now, hours)}',
};

/// That a terminal ended, and when, as its row and its own view say it:
/// `Ended at 14:20`, or `Ended` alone with no time told of it.
String endedWords(DateTime? at, DateTime now, Hours hours) =>
    at == null ? 'Ended' : 'Ended ${_atWhen(at, now, hours)}';

/// Since when a terminal's row says it runs (design page 38's `.pt-r.t
/// .cch`): since its start while it runs, then from its start to its end.
String terminalSince(
  ChatTerminal terminal,
  DateTime now,
  Hours hours,
) => switch (terminal) {
  ChatTerminal(running: false, :final endedAt?) =>
    '${sinceWhen(terminal.startedAt, now, hours)} to ${sinceWhen(endedAt, now, hours)}',
  _ => 'since ${sinceWhen(terminal.startedAt, now, hours)}',
};

/// When [at] was, after a word: at its time that day, else as a since says
/// it, yesterday or its date ([sinceWhen]).
String _atWhen(DateTime at, DateTime now, Hours hours) {
  final when = sinceWhen(at, now, hours);
  final day = at.toLocal();
  final today = now.toLocal();
  return day.year == today.year &&
          day.month == today.month &&
          day.day == today.day
      ? 'at $when'
      : when;
}

/// When [terminalStep] and [terminalSince] of [terminal] next change after
/// [now]: as each time they give does ([stampLabelsChange]).
DateTime? _labelsChange(ChatTerminal terminal, DateTime now) =>
    stampLabelsChange([
      terminal.startedAt,
      ?terminal.endedAt,
      ?terminal.printedAt,
    ], now);

/// A project's Terminals (design page 38's section 8, Open): the
/// Overview's tree ([ProjectTree]), each chat that has terminals its row, by
/// activity, with its terminals under it, its own and its team's, and a
/// line between chats; under them, the archived ones that have terminals,
/// under the tree's Archived foot. Until the server first lists them, and
/// the chats they're under, Ruddr's face once they've been on their way a
/// while, or why it couldn't list them (loading.md). With none, the face at
/// rest says so, and where one starts, as it starts from its chat, never
/// here (github.md, *A view that holds nothing says so with its face at
/// rest*; A474): in its chat's menu, or by its key where there's one.
class ProjectTerminals extends HookConsumerWidget {
  const ProjectTerminals({super.key, required this.project});

  final Project project;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    useValueListenable(KeyLayout.now);
    final read = ref.watch(
      projectTerminalsProvider(project.id).select(readingOf),
    );
    // With terminals and no chat yet to list them under, the view doesn't
    // know that it holds none.
    final chatsRead = ref.watch(
      chatsProvider.select((chats) => chats.hasValue),
    );
    final phone = FormFactor.of(context) == FormFactor.phone;
    final (:listed, :archived) = ref.watch(
      projectTerminalChatsProvider(project.id),
    );
    List<TreeGroup> groupsOf(List<ChatTerminals> chats) => [
      for (final (chat, terminals) in chats)
        (
          chat: chat.id,
          rows: [
            _ChatRow(key: ValueKey(('chat', chat.id)), chat: chat),
            for (final terminal in terminals)
              TerminalTreeRow(
                key: ValueKey(('terminal', terminal.address)),
                terminal: terminal,
              ),
          ],
        ),
    ];
    return WaitsFor(
      wait:
          waitOf(
            read.hasValue && !chatsRead ? const AsyncLoading<void>() : read,
            reading: 'Reading the terminals',
            failed: "Couldn't read the terminals",
            again: () => ref.invalidate(projectTerminalsProvider(project.id)),
          ) ??
          (listed.isEmpty && archived.isEmpty
              ? ViewNone(
                  'No terminals',
                  where: phone
                      ? "New terminal in a chat's ⋮ starts one"
                      : "New terminal in a chat's ⋯, or "
                            '${keyName(Keys.newTerminal)}, starts one',
                )
              : null),
      builder: (_) => ProjectTree(
        project: project.id,
        of: ProjectPage.terminals,
        groups: groupsOf(listed),
        archived: groupsOf(archived),
      ),
    );
  }
}

/// A chat's row in its project's Terminals (design page 38's `.ptree.tv
/// .pt-r.c`): its avatar and its name, in bold, and nothing more. A click
/// opens the chat with its door's panel on the terminal it last showed; a
/// right-click, or a long press on the phone, its chat's menu, as the
/// Overview's row does (L379; navigation.md, *Doors, menus and keys*,
/// rule 2).
class _ChatRow extends ConsumerWidget {
  const _ChatRow({super.key, required this.chat});

  final Chat chat;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    return RightClickMenu(
      menu: (context, _, asked) => ChatMenu(chat: chat.id, openOn: asked),
      child: TreeRowFrame(
        chat: chat,
        member: false,
        height: 30,
        hangFrom: 8,
        ring: palette.page,
        onTap: () => showChatTerminals(ref, chat.id),
        children: [
          Expanded(
            child: Text(
              chat.name,
              style: TextStyle(fontWeight: FontWeight.w500, color: palette.ink),
            ),
          ),
        ],
      ),
    );
  }
}

/// What a terminal's row shows at its width: the drawing's columns while
/// they leave what it printed room for a few words. Narrower, since when it
/// runs goes first, then the room before it, then whether it runs, and the
/// name narrows last, so that every row keeps the same columns at the same
/// places.
class _TerminalColumns {
  const _TerminalColumns._({
    required this.word,
    required this.apart,
    required this.since,
    required this.narrower,
  });

  /// The columns of rows [width] wide, whose hours are wider by [widens] than
  /// the drawing's ([hourWidens]).
  factory _TerminalColumns.at(double width, {required double widens}) {
    final room = width - _least - _printedLeast - widens;
    final held = columnsIn(room, const [_word, _apart, _since]);
    return _TerminalColumns._(
      word: held > 0,
      apart: held > 1,
      since: held > 2,
      narrower: room < 0 ? -room : 0,
    );
  }

  /// A row's room for its icon, name and gaps, with its margins.
  static const _least = 248.0;

  /// The room what it printed keeps before a column goes: a few words.
  static const _printedLeast = 120.0;

  /// The room each column takes, with its gap.
  static const _word = 66.0;
  static const _apart = 54.0;
  static const _since = 186.0;

  final bool word;

  /// The room between what it printed and since when it runs.
  final bool apart;
  final bool since;

  /// How much narrower than the drawing's the name is.
  final double narrower;
}

/// A terminal's row in its project's Terminals (design page 38's
/// `.pt-r.m.t`), hanging under its chat's as a member's does: its icon,
/// what runs in it, in mono; whether it runs; what it printed and when
/// ([terminalStep]), dotted while you haven't seen it; and since when
/// ([terminalSince]), each column there while the row's width has room for
/// it ([_TerminalColumns]); narrower, as on the
/// phone, those that go stand under its name, muted, as an archived
/// chat's when it was archived, so that it keeps all four. A click opens
/// its chat with the door's panel on it.
class TerminalTreeRow extends HookConsumerWidget {
  const TerminalTreeRow({super.key, required this.terminal});

  final ChatTerminal terminal;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final hours = Hours.of(context);
    final now = useTime(
      ref.watch(clockProvider),
      (now) => _labelsChange(terminal, now),
    );
    final muted = TextStyle(color: palette.ink3);
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = _TerminalColumns.at(
          constraints.maxWidth,
          widens: hourWidens(context, muted),
        );
        final running = terminal.running ? 'running' : 'ended';
        final since = terminalSince(terminal, now, hours);
        // What its columns have no room for, under its name.
        final under = [if (!columns.word) running, if (!columns.since) since];
        final name = Text(
          terminal.name,
          style: TextStyle(
            fontFamily: Fonts.mono,
            fontSize: 12,
            color: palette.ink,
          ),
        );
        final line = [
          SizedBox(width: math.max(0, 164 - columns.narrower), child: name),
          if (columns.word) ...[
            const SizedBox(width: 10),
            SizedBox(width: 56, child: Text(running)),
          ],
          const SizedBox(width: 10),
          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: WholeLine(
                    child: Text(
                      terminalStep(terminal, now, hours),
                      style: muted,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                PrintedDot(shown: terminal.unseen),
              ],
            ),
          ),
          if (columns.apart) const SizedBox(width: _TerminalColumns._apart),
          if (columns.since) ...[
            const SizedBox(width: 10),
            SizedBox(width: 176, child: Text(since, style: muted)),
          ],
        ];
        return TreeRowFrame(
          lead: Glyph(Glyphs.terminal, size: 14, color: palette.ink3),
          member: true,
          // Two lines with what goes under its name.
          height: under.isEmpty ? 26 : 44,
          lines: under.isEmpty ? 1 : 2,
          hangFrom: 8,
          ring: palette.page,
          onTap: () =>
              showChatTerminals(ref, terminal.chat, address: terminal.address),
          children: under.isEmpty
              ? line
              : [
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: line),
                        Text(
                          under.join(' · '),
                          style: muted,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
        );
      },
    );
  }
}
