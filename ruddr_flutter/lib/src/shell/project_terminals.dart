import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/live_terminal.dart';
import '../model/project.dart';
import '../theme/form_factor.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/glyph.dart';
import '../widgets/popover.dart' show RightClickMenu;
import 'chat_menu.dart' show ChatMenu;
import 'chat_terminals.dart' show PrintedDot, showChatTerminals;
import 'on_its_way.dart' show ViewNone, WaitsFor, readingOf, waitOf;
import 'project_view.dart'
    show ProjectTree, TreeColumns, TreeGroup, TreeRowFrame, archivedLatestFirst;
import 'team.dart' show listedChats, sinceWhen;
import 'time.dart';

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

/// Whether one of project [ProjectId]'s terminals printed since you last
/// looked at it, which its Terminals' dot says, as a chat's door's does.
final projectTerminalsUnseenProvider = Provider.autoDispose
    .family<bool, ProjectId>(
      (ref, project) => ref.watch(
        projectTerminalsProvider(
          project,
        ).select((listed) => listed.value?.any((each) => each.unseen) ?? false),
      ),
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
String terminalStep(ChatTerminal terminal, DateTime now) => switch (terminal) {
  ChatTerminal(running: false, :final endedAt?) =>
    'Ended ${_atWhen(endedAt, now)}',
  ChatTerminal(running: false) => 'Ended',
  ChatTerminal(printing: true) => 'Printing',
  ChatTerminal(unseen: true, :final printedAt?) =>
    'Printed ${_atWhen(printedAt, now)}',
  _ =>
    'Quiet since ${sinceWhen(terminal.printedAt ?? terminal.startedAt, now)}',
};

/// Since when a terminal's row says it runs (design page 38's `.pt-r.t
/// .cch`): since its start while it runs, then from its start to its end.
String terminalSince(ChatTerminal terminal, DateTime now) => switch (terminal) {
  ChatTerminal(running: false, :final endedAt?) =>
    '${sinceWhen(terminal.startedAt, now)} to ${sinceWhen(endedAt, now)}',
  _ => 'since ${sinceWhen(terminal.startedAt, now)}',
};

/// When [at] was, after a word: at its time that day, else as a since says
/// it, yesterday or its date ([sinceWhen]).
String _atWhen(DateTime at, DateTime now) {
  final when = sinceWhen(at, now);
  final day = at.toLocal();
  final today = now.toLocal();
  return day.year == today.year &&
          day.month == today.month &&
          day.day == today.day
      ? 'at $when'
      : when;
}

/// When [terminalStep] and [terminalSince] of [terminal] next change after
/// [now]: as each time they give does ([stampLabelChanges]).
DateTime? _labelsChange(ChatTerminal terminal, DateTime now) {
  final changes = [
    for (final at in [
      terminal.startedAt,
      ?terminal.endedAt,
      ?terminal.printedAt,
    ])
      ?stampLabelChanges(at, now),
  ];
  return changes.isEmpty
      ? null
      : changes.reduce((a, b) => a.isBefore(b) ? a : b);
}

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
class ProjectTerminals extends ConsumerWidget {
  const ProjectTerminals({super.key, required this.project});

  final Project project;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
                      : "New terminal in a chat's ⋯, or Ctrl+Shift+`, starts "
                            'one',
                )
              : null),
      builder: (_) => ProjectTree(
        project: project.id,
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
      menu: (context, asked) => ChatMenu(chat: chat.id, openOn: asked),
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

/// A terminal's row in its project's Terminals (design page 38's
/// `.pt-r.m.t`), hanging under its chat's as a member's does: its icon,
/// what runs in it, in mono; whether it runs; what it printed and when
/// ([terminalStep]), dotted while you haven't seen it; and since when
/// ([terminalSince]), in the Overview's columns, each there while the
/// row's width has room for it ([TreeColumns]); narrower, as on the
/// phone, those that go stand under its name, muted, as an archived
/// chat's when it was archived, so that it keeps all four. A click opens
/// its chat with the door's panel on it.
class TerminalTreeRow extends HookConsumerWidget {
  const TerminalTreeRow({super.key, required this.terminal});

  final ChatTerminal terminal;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final now = useTime(
      ref.watch(clockProvider),
      (now) => _labelsChange(terminal, now),
    );
    final muted = TextStyle(color: palette.ink3);
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = TreeColumns.at(constraints.maxWidth);
        final running = terminal.running ? 'running' : 'ended';
        final since = terminalSince(terminal, now);
        // What its columns have no room for, under its name.
        final under = [if (!columns.word) running, if (!columns.cache) since];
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
                  child: Text(terminalStep(terminal, now), style: muted),
                ),
                const SizedBox(width: 6),
                PrintedDot(shown: terminal.unseen),
              ],
            ),
          ),
          if (columns.context) ...[
            const SizedBox(width: 10),
            const SizedBox(width: 44),
          ],
          if (columns.cache) ...[
            const SizedBox(width: 10),
            SizedBox(width: 176, child: Text(since, style: muted)),
          ],
        ];
        return TreeRowFrame(
          lead: Glyph(Glyphs.terminal, size: 14, color: palette.ink3),
          member: true,
          // Two lines with what goes under its name.
          height: under.isEmpty ? 26 : 44,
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
