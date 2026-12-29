import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:hooks_riverpod/misc.dart' show ProviderListenable;

import '../backend/backend.dart';
import '../model/agents.dart';
import '../model/chat.dart';
import '../model/files.dart';
import '../model/project.dart';
import '../model/shortcuts.dart';
import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../widgets/floating.dart';
import '../widgets/pointer_gate.dart';
import 'composer_text.dart';
import 'files_state.dart';
import 'image_marks.dart';
import 'mentions.dart';
import 'open_chat.dart' show openChatIdProvider;
import 'time.dart';

// The one list a box opens (A85, A175; mentions.md, shortcuts.md): @ lists
// the agents you can mention; `$` the skills the agent that will read the
// words lists, `/` its commands at the message's start, and `#` the files,
// the project's or a folder's on the machine. A pick is a chip in your
// words (mentions.dart's [MentionMarks]).

/// Whose skills and commands a box lists (shortcuts.md, *Whose lists*): a
/// chat's agent's ([ChatListsFor]), or a new chat's, as its Agent row
/// stands ([NewChatListsFor]).
@immutable
sealed class ListsFor {
  const ListsFor();
}

/// Chat [chat]'s agent's, as it lists them in the chat's folder and role.
final class ChatListsFor extends ListsFor {
  const ChatListsFor(this.chat);

  final ChatId chat;

  @override
  bool operator ==(Object other) => other is ChatListsFor && other.chat == chat;

  @override
  int get hashCode => chat.hashCode;
}

/// A new chat's, for [kind]'s agent in [folder], in [role], in [project].
final class NewChatListsFor extends ListsFor {
  const NewChatListsFor(this.kind, this.folder, {this.role, this.project});

  final AgentKind kind;
  final String folder;
  final String? role;
  final ProjectId? project;

  @override
  bool operator ==(Object other) =>
      other is NewChatListsFor &&
      other.kind == kind &&
      other.folder == folder &&
      other.role == role &&
      other.project == project;

  @override
  int get hashCode => Object.hash(kind, folder, role, project);
}

/// Whose files a box's `#` lists: [project]'s worktree at [folder], else
/// the one [chat] works in, else its main one, as a chat's Code door picks
/// it (A156).
typedef FilesFor = ({ProjectId project, ChatId? chat, String? folder});

/// What a box's `$`, `/` and `#` list, and for whom (shortcuts.md, *Whose
/// lists*): by where the box is ([listsHere]), unless its place says. @
/// lists the agents in every box but one of [none].
@immutable
class BoxLists {
  const BoxLists({
    required this.agent,
    this.commands = false,
    this.files,
    this.openCard,
    this.answersBelow = false,
  });

  /// None, @'s neither: for a box no agent reads, whose place says why.
  static const none = BoxLists(agent: null);

  /// Whose skills `$` lists, and commands `/`: none while no chat answers
  /// the words yet, as a note's before you pick its chat, where `$` waits
  /// for that pick.
  final ListsFor? agent;

  /// Whether `/` lists the agent's commands at the message's start, as in
  /// a chat's box: a note's, a page's note's and a thread's reply's words
  /// reach the agent inside a note, where a command runs nothing.
  final bool commands;

  /// Whose files `#` lists; none where no project's are known, where a path
  /// from `~/` or `/` lists that folder all the same.
  final FilesFor? files;

  /// Opens the agent's card (picker.md), for /model and /effort typed
  /// whole, as Enter or Send gives them; none where no card opens.
  final VoidCallback? openCard;

  /// Whether the chat that answers is picked under the box, as in a file's
  /// note's card, which `$` says while it waits for one.
  final bool answersBelow;
}

/// What the box at [context] lists where its place names no lists of its
/// own, by where it is, as @ reads it ([MentionsFor]; L640): for the agent of
/// the chat its words are for, else, while none answers, the files of the
/// project they are on, `$` waiting for that chat. Never commands, which run
/// nothing inside a note: a chat's own box says it takes them.
BoxLists listsHere(BuildContext context, WidgetRef ref) => listsForChat(
  ref,
  MentionsFor.of(context, ref),
  project: MentionsFor.projectAt(context),
);

/// What a box whose words go to chat [chat]'s agent lists: its agent's
/// skills, with its commands where [commands] (a chat's own box), and the
/// files of the worktree it works in, in its project; the agent's card
/// opening for /model and /effort through [openCard]. None for no chat,
/// where `$` waits for one ([waitingSkillsRow]), picked under the box where
/// [answersBelow], and `#` lists [project]'s files; and the files of [files]
/// where given, as a note's on a file lists its worktree's. While another
/// agent waits to take the chat, from its pick on (A458; the coordinator on
/// A458, round 1), they're that agent's, who reads the message: as a new
/// chat of it lists them in the chat's folder, in the role it takes and the
/// project.
BoxLists listsForChat(
  WidgetRef ref,
  ChatId? chat, {
  bool commands = false,
  ProjectId? project,
  FilesFor? files,
  VoidCallback? openCard,
  bool answersBelow = false,
}) {
  // Its project and whose lists they are alone, so that a box builds
  // nothing as the chat's row changes otherwise, as it's seen (A280).
  final (project: its, :agent) = chat == null
      ? (project: null, agent: null)
      : ref.watch(
          chatsProvider.select((all) {
            final row = all.value?.where((each) => each.id == chat).firstOrNull;
            return (project: row?.projectId, agent: _listsOf(chat, row));
          }),
        );
  return BoxLists(
    agent: agent,
    commands: commands,
    files:
        files ??
        switch (its ?? project) {
          final project? => (project: project, chat: chat, folder: null),
          null => null,
        },
    openCard: openCard,
    answersBelow: answersBelow,
  );
}

/// Whose lists words to chat [chat], [row] as the app lists it, go by: its
/// agent's, or, while another waits to take the chat, that one's, who reads
/// them ([listsForChat]; A458).
ListsFor _listsOf(ChatId chat, Chat? row) => switch ((
  row,
  row?.nextAgent,
  row?.folder,
)) {
  (final row?, final next?, final folder?) when next.kind != row.kind =>
    NewChatListsFor(next.kind, folder, role: next.role, project: row.projectId),
  _ => ChatListsFor(chat),
};

/// What you picked in words that their place gives itself, and not their
/// box's Send ([MessageBox.onEnter]): the picks that go with them.
final givenPicksProvider = Provider<GivenPicks>(GivenPicks.new);

class GivenPicks {
  GivenPicks(this._ref);

  final Ref _ref;

  /// The picks among [chips] that chat [chat]'s agent takes ([takenBy]).
  FutureOr<List<MessageChip>> takenIn(ChatId chat, List<MessageChip> chips) =>
      takenBy(
        _listsOf(
          chat,
          _ref
              .read(chatsProvider)
              .value
              ?.where((each) => each.id == chat)
              .firstOrNull,
        ),
        chips,
      );

  /// The picks among [chips] that [agent] takes as its box's Send gives
  /// them ([chipListed]), the rest going as their words: at once where its
  /// lists are known, else once they come, which the words wait for as Send
  /// does. Never a command, as these words reach the agent inside a note, an
  /// answer or an ask, where none runs.
  FutureOr<List<MessageChip>> takenBy(ListsFor agent, List<MessageChip> chips) {
    if (chips.isEmpty) return chips;
    final lists = BoxLists(agent: agent);
    List<MessageChip>? taken(AsyncValue<ChatShortcuts> shortcuts) {
      final kept = <MessageChip>[];
      for (final chip in chips) {
        final pick = ShortcutChip(chip.kind, chip.value);
        switch (chipListed(pick, lists, shortcuts, '')) {
          case null:
            return null;
          case true:
            kept.add(chip);
          case false:
        }
      }
      return kept;
    }

    final came = Completer<List<MessageChip>>();
    final reading = _ref.container.listen(shortcutsProvider(agent), (_, now) {
      if (came.isCompleted) return;
      if (taken(now) case final kept?) came.complete(kept);
    });
    if (taken(reading.read()) case final kept?) {
      reading.close();
      return kept;
    }
    return came.future.whenComplete(reading.close);
  }
}

/// What a box lists for [ListsFor]'s agent (S230): the kept lists at once,
/// then each fresh one.
final shortcutsProvider = StreamProvider.autoDispose
    .family<ChatShortcuts, ListsFor>(
      (ref, of) => switch (of) {
        ChatListsFor(:final chat) =>
          ref.watch(backendProvider).watchShortcuts(chat),
        NewChatListsFor(
          :final kind,
          :final folder,
          :final role,
          :final project,
        ) =>
          ref
              .watch(backendProvider)
              .watchShortcutsFor(kind, folder, role: role, project: project),
      },
      retry: (_, _) => null,
    );

/// The worktree whose files [FilesFor]'s `#` lists, once its project's
/// worktrees are read: a chat's, the one its Files door reads
/// ([filesWorktreeProvider]); a folder's, the one Files would read picked
/// there ([shownWorktreeOf]). It's only where the list comes from: a pick
/// goes by its absolute path ([projectFileRows]), which the agent that gets
/// it opens wherever it works.
final boxFilesProvider = Provider.autoDispose.family<FilesTreeAt?, FilesFor>((
  ref,
  of,
) {
  final worktree = switch (of.folder) {
    final folder? => switch (ref
        .watch(filesWorktreesProvider(of.project))
        .value) {
      final worktrees? => shownWorktreeOf(
        worktrees,
        FilesPlace(worktree: folder),
      ),
      null => null,
    },
    null => ref.watch(
      filesWorktreeProvider(FilesOf(of.project, chat: of.chat)),
    ),
  };
  return worktree == null
      ? null
      : (project: of.project, worktree: worktree.path);
});

/// What folder [String], a path from `~/` or `/` ending in `/`, holds on
/// this machine (S230): its folders, then its files.
final machineFolderProvider = FutureProvider.autoDispose
    .family<List<FilesEntry>, String>(
      (ref, path) => ref.watch(backendProvider).machineFolder(path),
      retry: (_, _) => null,
    );

/// What you're typing for the list a box opens, up to the caret: its mark,
/// `@`, `$`, `/` or `#`, where it stands, and what you typed after it.
typedef BoxQuery = ({String mark, int start, String query});

/// Where a `$`, a `#` or a `/` you are typing in [value] stands, and what
/// you typed after it up to the caret: the word the caret ends, after a
/// space, a line's start or a chip, starting with one; `/` where
/// [commands], at the words' start alone (shortcuts/p2 A). Else an @ you
/// are typing ([mentionQueryIn]). None while words are selected.
BoxQuery? boxQueryIn(TextEditingValue value, {bool commands = false}) {
  final selection = value.selection;
  if (!selection.isValid || !selection.isCollapsed) return null;
  final text = value.text;
  final caret = selection.baseOffset;
  if (caret > text.length) return null;
  // A path with a space, in `#"` and the quote it closes with, runs to the
  // caret while its quote is open, as a folder's row puts it in.
  final open = caret < 2 ? -1 : text.lastIndexOf('#"', caret - 2);
  if (open >= 0 &&
      caret - open <= _longestPick &&
      (open == 0 || _boundsPick(text.codeUnitAt(open - 1)))) {
    final query = text.substring(open + 2, caret);
    if (!query.contains('"') &&
        !query.contains('\n') &&
        !query.codeUnits.any(
          (unit) => isMentionMark(unit) || isImageMark(unit),
        )) {
      return (mark: '#', start: open, query: query);
    }
  }
  var start = caret;
  while (start > 0 && caret - start <= _longestPick) {
    if (_boundsPick(text.codeUnitAt(start - 1))) break;
    start--;
  }
  if (start < caret && caret - start <= _longestPick) {
    final mark = text[start];
    final query = text.substring(start + 1, caret);
    if (mark == r'$' && !query.contains(r'$')) {
      return (mark: mark, start: start, query: query);
    }
    if (mark == '#') {
      return (mark: mark, start: start, query: query);
    }
    if (commands &&
        mark == '/' &&
        !query.contains('/') &&
        text.substring(0, start).trim().isEmpty) {
      return (mark: mark, start: start, query: query);
    }
  }
  return switch (mentionQueryIn(value)) {
    (:final start, :final query) => (mark: '@', start: start, query: query),
    null => null,
  };
}

/// How much you may type after a `$`, a `#` or a `/` while its list is
/// open: a path's worth.
const _longestPick = 240;

/// The characters a word ends at: a space, a tab and a line's end.
final _spaces = {0x20, 0x09, 0x0A, 0x0D};

/// Whether a pick's mark may stand after [unit]: a space, a line's start or
/// a chip's or an image's mark.
bool _boundsPick(int unit) =>
    _spaces.contains(unit) || isMentionMark(unit) || isImageMark(unit);

/// What a `#` path is typed as: in `#"` and the quote that closes it where
/// it holds a space, as a draft writes a file's chip, else after `#`.
String _typedPath(String path) =>
    path.contains(RegExp(r'\s')) ? '#"$path' : '#$path';

/// The command a message starts with, whole, as its agent takes one there:
/// `/config`'s and `/model opus`' `config` and `model`.
final _wholeCommand = RegExp(r'^\s*/([A-Za-z0-9][\w:.-]*)(?=\s|$)');

/// The command a box's [words] start with, whole, typed or a pick written
/// out ([MentionMarks.writtenOut]), that its agent's terminal keeps, as
/// [lists] name them (shortcuts/p2 A; n2): Send sends nothing while it does.
/// One kept only alone, as Codex's `/goal`, goes once words follow it
/// (A573). Until the lists come, those the agent's card does
/// ([cardCommands]), which wait for nobody (L699). Null for none.
String? keptCommandIn(String words, ChatShortcuts? lists) {
  final command = _wholeCommand.firstMatch(words);
  if (command == null) return null;
  final name = command[1]!;
  if (lists == null) return cardCommands.contains(name) ? name : null;
  final alone = words.substring(command.end).trim().isEmpty;
  return lists.keeps(name, alone: alone) ? name : null;
}

/// The commands an agent's card does, by name, while its [lists] are still
/// on their way; those they name once they're there.
Set<String> cardCommandsOf(ChatShortcuts? lists) => lists?.card ?? cardCommands;

/// The commands Ruddr does itself, in the agent's card.
const cardCommands = {'model', 'effort'};

/// Where a skill or a command comes from, as its row says it at its end
/// (design page 39's `.ml-r .s`; the coordinator's answer 5 on A175): the
/// agent's own skill as its program's, its own command "built in", yours,
/// the project's, a plugin's by its name, your account's and your admin's.
String sourceOf(
  Shortcut shortcut,
  AgentDescriptor agent, {
  required bool command,
}) => switch (shortcut.source) {
  ShortcutSource.agent => command ? 'built in' : "${agent.program}'s",
  ShortcutSource.user => 'yours',
  ShortcutSource.project => 'this project',
  ShortcutSource.plugin => shortcut.plugin ?? "a plugin's",
  ShortcutSource.synced => "your account's",
  ShortcutSource.admin => "your admin's",
  ShortcutSource.unknown => '',
};

/// The rows `$` or `/` lists of [shortcuts], [agent]'s skills or commands
/// ([command]), each whose name holds [query], as @'s list reads it
/// ([looseMatch]), what you typed in bold; under the agent's heading, with
/// "as it lists them" at its end but on the phone (design page 39, 1, 2;
/// `#phone-s`).
List<Listed> shortcutRows(
  List<Shortcut> shortcuts,
  AgentDescriptor agent,
  String query, {
  required bool command,
  required bool phone,
}) {
  final heading = (
    title: "${agent.program}'s ${command ? 'commands' : 'skills'}",
    note: phone ? null : 'as it lists them',
  );
  return [
    for (final shortcut in shortcuts)
      if (query.isEmpty || !looseMatch(shortcut.name, query).isCollapsed)
        PickListed(
          heading: heading,
          glyph: command ? ListGlyph.command : ListGlyph.skill,
          words: shortcut.name,
          bold: looseMatch(shortcut.name, query),
          about: shortcut.description,
          source: sourceOf(shortcut, agent, command: command),
          mono: command,
          chip: ShortcutChip(
            command ? ChipKind.command : ChipKind.skill,
            shortcut.name,
          ),
        ),
  ];
}

/// The row `$` lists while no chat answers the words yet (design page 39,
/// `#lists-project`): the skills come with the chat you pick, and nothing
/// picks it.
PickListed waitingSkillsRow({required bool below}) => PickListed(
  heading: const (title: 'Skills', note: null),
  glyph: ListGlyph.skill,
  words: 'They come with the chat that answers',
  about: '${below ? 'Pick it below. ' : ''}# and @ work now.',
  off: true,
);

/// The line where `/`'s list would open while the words start with
/// [command], typed whole, which [agent]'s terminal keeps (design page 39,
/// `#menus-t`; n2): it's for the agent's terminal, and Send sends nothing
/// until you change it.
PickListed keptCommandRow(String command, AgentDescriptor agent) => PickListed(
  heading: (title: '', note: null),
  glyph: ListGlyph.terminal,
  words: "$command is for ${agent.program}'s terminal",
  about: 'Open its terminal to run it. Send sends nothing until you change it.',
);

/// How many files `#` lists at the most, past which typing more finds the
/// one you want.
const _mostFiles = 50;

/// The rows `#` lists of a project's [paths], its worktree's files, each
/// whose path holds [query], as @'s list reads it: those whose name holds
/// it first, each its path in the mono type, what you typed in bold, and
/// its extension at its end (the coordinator's answer 3 on A175); under
/// Files and the project's [name], with it on the phone. A pick's chip is
/// its absolute path, the worktree's, [root], joined with its own (A175's
/// ruling), which its chip shows from the worktree that holds it
/// ([shortPathOf]).
List<Listed> projectFileRows(
  Iterable<String> paths,
  String query, {
  required String name,
  required bool phone,
  required String root,
}) {
  final heading = phone
      ? (title: 'Files · $name', note: null)
      : (title: 'Files', note: name);
  final named = <PickListed>[];
  final rest = <PickListed>[];
  for (final path in paths) {
    final bold = looseMatch(path, query);
    if (query.isNotEmpty && bold.isCollapsed) continue;
    final row = PickListed(
      heading: heading,
      glyph: ListGlyph.file,
      words: path,
      bold: bold,
      source: _extensionOf(path),
      mono: true,
      chip: ShortcutChip(ChipKind.file, '$root/$path'),
    );
    final cut = path.lastIndexOf('/') + 1;
    (query.isEmpty || bold.start >= cut ? named : rest).add(row);
  }
  return [...named, ...rest].take(_mostFiles).toList();
}

/// The rows `#` lists of [entries], what a folder on the machine holds,
/// each whose name holds [query]: its folders, each a row that goes into
/// it, then its files, each its path, what you typed in bold, and its
/// extension at its end; under Files, on this machine (design page 39,
/// `#menus-fa`; n4). A file's chip is its whole path, as the server
/// expanded its `~` (S252), the one way a file's chip goes (A175).
List<Listed> machineFileRows(
  List<FilesEntry> entries,
  String query, {
  required bool phone,
}) {
  final heading = phone
      ? (title: 'Files · on this machine', note: null)
      : (title: 'Files', note: 'on this machine');
  return [
    for (final entry in entries)
      if (switch (looseMatch(entry.name, query)) {
        final inName when query.isEmpty || !inName.isCollapsed => true,
        _ => false,
      })
        PickListed(
          heading: heading,
          glyph: entry.folder ? ListGlyph.folder : ListGlyph.file,
          words: entry.folder ? '${entry.path}/' : entry.path,
          bold: switch (looseMatch(entry.name, query)) {
            final inName when !inName.isCollapsed => TextRange(
              start: entry.path.length - entry.name.length + inName.start,
              end: entry.path.length - entry.name.length + inName.end,
            ),
            _ => TextRange.empty,
          },
          source: entry.folder ? '' : _extensionOf(entry.name),
          mono: true,
          chip: switch (entry.full) {
            final full? when !entry.folder => ShortcutChip(ChipKind.file, full),
            _ => null,
          },
          into: entry.folder ? '${entry.path}/' : null,
        ),
  ].take(_mostFiles).toList();
}

/// [path]'s extension, `md` for `docs/x.md`; none for a name with none,
/// and for one that only starts with a dot.
String _extensionOf(String path) {
  final name = path.substring(path.lastIndexOf('/') + 1);
  final dot = name.lastIndexOf('.');
  return dot <= 0 ? '' : name.substring(dot + 1);
}

/// The folder a `#` path from `~/` or `/` lists, up to its last `/`, and
/// what you typed after it; null for a path from neither.
({String folder, String query})? machinePathOf(String query) {
  if (!query.startsWith('~/') && !query.startsWith('/')) return null;
  final cut = query.lastIndexOf('/') + 1;
  return (folder: query.substring(0, cut), query: query.substring(cut));
}

/// Whether [chip] goes to the agent as its chip, where [lists], what the
/// box lists for it, has it, the words that go [before] it given: a file
/// always; a skill the agent lists; a command the agent lists, where the
/// box offers commands, with nothing before it, as the agent takes one at
/// the message's start alone. One with no match goes as its words, muted in
/// the field (design page 39, `#lists-codex`). Null while the agent's lists
/// are on their way, which Send waits for: never a guess.
bool? chipListed(
  ShortcutChip chip,
  BoxLists? lists,
  AsyncValue<ChatShortcuts>? shortcuts,
  String before,
) {
  if (chip.kind == ChipKind.file) return true;
  if (lists?.agent == null) return false;
  if (chip.kind == ChipKind.command &&
      (!lists!.commands || before.trim().isNotEmpty)) {
    return false;
  }
  return switch (shortcuts) {
    AsyncValue(value: final known?) => known.lists(chip.kind, chip.value),
    AsyncValue(hasError: true) => false,
    _ => null,
  };
}

/// The list a box whose field [controller] holds opens (mentions.md, *@
/// names another agent*; shortcuts.md, *The box's four lists*), for its
/// place's [MessageBox]: it shows over the box while what you type after an
/// @, a `$`, a `/` or a `#` finds anything, and grows from it as a popover
/// does and folds back into it as it closes (motion.md, *Sheets, menus and
/// popovers*). ↑ and ↓ move through it, Enter or Tab picks, as a click or
/// a tap does, and Escape closes it and keeps what you typed. A pick takes
/// the mark and what you typed after it for its chip, a space after it; a
/// folder's row goes into the folder. @ lists the team of the chat the
/// box's words are for first ([MentionsFor]); `$`, `/` and `#` list what
/// [lists] says; null for a box of none ([BoxLists.none]), where no mark
/// opens a list, @ neither. While the words start with a command the
/// agent's terminal keeps, typed whole, it says so in the list's place. It
/// shows only while the box's field has [focus], so that a box in a view
/// that doesn't take input, such as a chat's preview, shows none. Each pick
/// is an edit of yours, which it tells [edited].
BoxPicker useBoxPicker(
  BuildContext context,
  WidgetRef ref,
  ComposerText controller,
  FocusNode focus, {
  BoxLists? lists,
  VoidCallback? edited,
}) {
  final marks = ref.read(mentionMarksProvider);
  final none = lists == null;
  final commands = lists?.commands ?? false;
  BoxQuery? typed() =>
      none ? null : boxQueryIn(controller.value, commands: commands);
  final input = useMemoized(() => Listenable.merge([controller, focus]), [
    controller,
    focus,
  ]);
  final at = useListenableSelector(
    input,
    () => focus.hasFocus ? typed() : null,
  );
  final agentOf = lists?.agent;
  final shortcuts = agentOf == null
      ? null
      : ref.watch(shortcutsProvider(agentOf)).value;
  // The command the words start with that the agent's terminal keeps, and
  // where its / stands in them, or its chip.
  String? keeps() => commands
      ? keptCommandIn(marks.writtenOut(controller.text), shortcuts)
      : null;
  final kept = useListenableSelector(
    input,
    () => switch (focus.hasFocus ? keeps() : null) {
      final name? => (name: name, at: controller.text.indexOf(RegExp(r'\S'))),
      null => null,
    },
  );
  // The mark Escape closed the list of, while you type after it; and the
  // kept command whose line it closed, while the terminal keeps it.
  final dismissed = useState<int?>(null);
  final keptDismissed = useState<String?>(null);
  useEffect(() {
    void heard() {
      final start = dismissed.value;
      if (start != null && typed()?.start != start) dismissed.value = null;
      if (keptDismissed.value case final command? when keeps() != command) {
        keptDismissed.value = null;
      }
    }

    controller.addListener(heard);
    return () => controller.removeListener(heard);
  }, [controller, none, commands, shortcuts]);
  final phone = FormFactor.of(context) == FormFactor.phone;
  final agent = shortcuts == null
      ? null
      : ref.watch(agentProvider(shortcuts.agent));
  final open = at != null && dismissed.value != at.start;
  // The rows for [at], what you type after a mark: as it's drawn, [see]
  // watching what they come from, and as a key comes, which goes by the
  // words the box holds then, whatever it last drew (L699).
  List<Listed> rowsFor(BoxQuery at, _See see) => switch (at.mark) {
    r'$' when agentOf == null => [
      waitingSkillsRow(below: lists?.answersBelow ?? false),
    ],
    r'$' => switch ((shortcuts, agent)) {
      (final known?, final agent?) => shortcutRows(
        known.skills,
        agent,
        at.query,
        command: false,
        phone: phone,
      ),
      _ => const [],
    },
    '/' => switch ((shortcuts, agent)) {
      (final known?, final agent?) => shortcutRows(
        known.commands,
        agent,
        at.query,
        command: true,
        phone: phone,
      ),
      _ => const [],
    },
    '#' => _fileRows(see, lists!, at.query, phone: phone),
    _ => _mentionRows(context, see, at.query),
  };
  final List<Listed> found;
  final keptLine =
      kept != null && agent != null && !shortcuts!.card.contains(kept.name);
  if (keptLine) {
    found = keptDismissed.value == kept.name
        ? const []
        : [keptCommandRow(kept.name, agent)];
  } else if (!open) {
    found = const [];
  } else {
    found = rowsFor(at, ref.watch);
  }
  // Where the mark it lists for stands in the words while it shows, the
  // kept command's / or what you type after's mark, and as it folds back,
  // where it last stood, whatever you type or click meanwhile: the list
  // stands at it (A281).
  final mark = useRef<int?>(null);
  if (found.isNotEmpty) mark.value = keptLine ? kept.at : at?.start;
  // The row picked by the keys or the pointer, while you type the same.
  final chosen = useState((start: -1, query: '', index: 0));
  int selectedOf(List<Listed> rows, BoxQuery? at) =>
      !rows.any((row) => row is! PickListed || row.picks)
      ? -1
      : at != null &&
            chosen.value.start == at.start &&
            chosen.value.query == at.query
      ? math.min(chosen.value.index, rows.length - 1)
      : 0;
  final selected = selectedOf(found, open ? at : null);

  final portal = useMemoized(OverlayPortalController.new);
  final motion = Motion.of(context);
  final growth = useAnimationController(duration: motion.short);
  growth.duration = motion.short;
  final growing = useMemoized(() => Motion.curved(growth), [growth]);
  useEffect(() => growing.dispose, [growing]);
  // What it last showed, which it folds back with.
  final shown = useRef<List<Listed>>(const []);
  final shows = found.isNotEmpty;
  // What you type after the mark is semibold while it shows; the field
  // builds after this, with it.
  controller.mentioning = switch (at) {
    final at? when shows && open => TextRange(
      start: at.start,
      end: controller.selection.baseOffset,
    ),
    _ => null,
  };
  if (shows) shown.value = found;
  // What floats comes and goes once the frame that changed it is built, as
  // the portal takes no change while the tree builds.
  void after(VoidCallback change) =>
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) change();
      });
  useEffect(() {
    // Its fold's end hides it, then and there, or, for a fold that takes no
    // time, as under reduced motion, which ends while the box builds, once
    // the frame is built: the list is gone from that frame already
    // ([BoxPicker.around]).
    void heard(AnimationStatus status) {
      if (!status.isDismissed || !portal.isShowing) return;
      if (SchedulerBinding.instance.schedulerPhase ==
          SchedulerPhase.persistentCallbacks) {
        after(() {
          if (growth.isDismissed && portal.isShowing) portal.hide();
        });
      } else {
        portal.hide();
      }
    }

    growth.addStatusListener(heard);
    return () => growth.removeStatusListener(heard);
  }, [growth]);
  useEffect(() {
    if (shows) {
      after(() {
        if (!portal.isShowing) portal.show();
      });
      growth.forward();
    } else {
      growth.reverse();
      // A reverse that takes no time doesn't report it ended.
      if (growth.isDismissed) {
        after(() {
          if (growth.isDismissed && portal.isShowing) portal.hide();
        });
      }
    }
    return null;
  }, [shows]);

  void pick(Listed row) {
    final value = controller.value;
    final at = typed();
    if (at == null) return;
    final caret = value.selection.baseOffset;
    final BoxChip chip;
    switch (row) {
      case AgentListed(:final found):
        chip = found.row.mention;
      case PickListed(:final into?):
        // Into the folder, as `#` lists it then.
        final path = _typedPath(into);
        controller.value = TextEditingValue(
          text: value.text.replaceRange(at.start, caret, path),
          selection: TextSelection.collapsed(offset: at.start + path.length),
        );
        edited?.call();
        return;
      case PickListed(chip: final pick?):
        chip = pick;
      case PickListed():
        return;
    }
    final mark = marks.markOf(chip);
    final spaced = caret < value.text.length && value.text[caret] == ' ';
    controller.value = TextEditingValue(
      text: value.text.replaceRange(at.start, caret, spaced ? mark : '$mark '),
      selection: TextSelection.collapsed(offset: at.start + mark.length + 1),
    );
    edited?.call();
  }

  void choose(int index) {
    final at = typed();
    if (at == null) return;
    chosen.value = (start: at.start, query: at.query, index: index);
  }

  // The rows as a key comes, and which of them Enter picks: this frame's,
  // but where the words changed since, theirs.
  ({List<Listed> rows, int selected}) now() {
    final now = typed();
    if (keptLine || now == at) {
      return (rows: found, selected: selectedOf(found, open ? at : null));
    }
    final rows = now == null || dismissed.value == now.start
        ? const <Listed>[]
        : rowsFor(now, ref.read);
    return (rows: rows, selected: selectedOf(rows, now));
  }

  return BoxPicker._(
    now: now,
    found: found,
    shown: shown.value,
    selected: selected,
    portal: portal,
    growing: growing,
    focus: focus,
    mark: () => mark.value,
    pick: pick,
    choose: choose,
    close: () {
      if (keptLine) {
        keptDismissed.value = kept.name;
      } else if (typed() case final at?) {
        dismissed.value = at.start;
      }
    },
    composing: () => controller.value.composing.isValid,
  );
}

/// The agents @ lists for what you typed after it, [query]: the team of the
/// chat the box's words are for first ([MentionsFor]), that chat leading it
/// in a page's or a decision's note, then every chat.
List<Listed> _mentionRows(BuildContext context, _See see, String query) {
  final chats = see(chatsProvider).value ?? const <Chat>[];
  final rows = mentionablesFor(
    switch (MentionsFor.among(context, () => see(openChatIdProvider))) {
      final chat? => chats.where((each) => each.id == chat).firstOrNull,
      null => null,
    },
    chats,
    see(clockProvider).now(),
    agents: see(agentsProvider).value ?? Agents.none,
    note: MentionsFor.noteAt(context),
  );
  return [for (final found in findMentions(rows, query)) AgentListed(found)];
}

/// The files `#` lists for what you typed after it, [query]: a path from
/// `~/` or `/` lists that folder on the machine; else the project's files
/// [lists] names, once they're read.
List<Listed> _fileRows(
  _See see,
  BoxLists lists,
  String query, {
  required bool phone,
}) {
  if (machinePathOf(query) case (:final folder, query: final typed)) {
    return switch (see(machineFolderProvider(folder)).value) {
      final entries? => machineFileRows(entries, typed, phone: phone),
      null => const [],
    };
  }
  final files = lists.files;
  if (files == null) return const [];
  final at = see(boxFilesProvider(files));
  if (at == null) return const [];
  final tree = see(filesTreeProvider(at)).value;
  if (tree == null) return const [];
  final name =
      see(
        projectsProvider,
      ).value?.where((each) => each.id == files.project).firstOrNull?.name ??
      '';
  return projectFileRows(
    tree.filePaths,
    query,
    name: name,
    phone: phone,
    root: at.worktree,
  );
}

/// How a list's rows read what they come from: watching it as they're
/// drawn, or reading it once as a key comes.
typedef _See = T Function<T>(ProviderListenable<T> from);

/// The list a box opens ([useBoxPicker]), as it stands.
final class BoxPicker {
  BoxPicker._({
    required this._now,
    required this.found,
    required this._shown,
    required this.selected,
    required this._portal,
    required this._growing,
    required this._focus,
    required this._mark,
    required this._pick,
    required this._choose,
    required this._close,
    required this._composing,
  });

  /// The rows for the words the box holds now, and which of them Enter
  /// picks, whether they're drawn yet or not; none while it is closed.
  final ({List<Listed> rows, int selected}) Function() _now;

  /// The rows it shows; none while it is closed.
  final List<Listed> found;

  /// Which of them Enter picks; none where nothing picks, as for the line
  /// a command its agent's terminal keeps shows.
  final int selected;

  final List<Listed> _shown;
  final OverlayPortalController _portal;
  final Animation<double> _growing;

  /// The box's field's, whose words it lists for.
  final FocusNode _focus;

  /// Where the mark it lists for stands in the words, as it last did.
  final int? Function() _mark;

  final void Function(Listed) _pick;
  final void Function(int) _choose;
  final VoidCallback _close;

  /// Whether an input method composes a word in the field, whose keys are
  /// its own.
  final bool Function() _composing;

  /// What it does with [event] while it is open, by the words in the box as
  /// it comes, which it may not have drawn yet (L699): ↑ and ↓ move, Enter and
  /// Tab pick, Escape closes; null for a key it leaves to the field, Ctrl+Tab
  /// the window's among them (A370), and
  /// for every key while it is closed, or while an input method composes a
  /// word, whose Enter ends that word as it does where no list shows. While
  /// nothing in it picks, as the line a command its agent's terminal keeps
  /// shows, Escape alone is its own.
  KeyEventResult? key(KeyEvent event) {
    if (_composing()) return null;
    final (:rows, :selected) = _now();
    if (rows.isEmpty) return null;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.escape) {
      if (event is KeyDownEvent) _close();
      return KeyEventResult.handled;
    }
    if (selected < 0) return null;
    if (key == LogicalKeyboardKey.tab &&
        HardwareKeyboard.instance.isControlPressed) {
      return null;
    }
    final keys = {
      LogicalKeyboardKey.arrowDown,
      LogicalKeyboardKey.arrowUp,
      LogicalKeyboardKey.enter,
      LogicalKeyboardKey.numpadEnter,
      LogicalKeyboardKey.tab,
    };
    if (!keys.contains(key)) return null;
    if (event is KeyUpEvent) return KeyEventResult.handled;
    if (key == LogicalKeyboardKey.arrowDown) {
      _choose(math.min(selected + 1, rows.length - 1));
    } else if (key == LogicalKeyboardKey.arrowUp) {
      _choose(math.max(selected - 1, 0));
    } else if (event is KeyDownEvent) {
      _pick(rows[selected]);
    }
    return KeyEventResult.handled;
  }

  /// [box], with the list over it while it shows: as wide as the page has
  /// it on the desktop, and as the box on the phone, where it rises over
  /// the box as the keyboard shows. On the desktop it stands over the mark
  /// it lists for as it stands over a box whose words start with it: as if
  /// the box stood with its words' start on the mark, so that over a box of
  /// one line, the mark first, it stands over the box, and over a mark on a
  /// tall box's seventh line, at that line (the owner, 2026-12-09: "Why is
  /// the `@` mention showing far up on the note instead of where the cursor
  /// is?"; A281). Where there's no room over that line it stands under it
  /// (L166). Once it has folded back, nothing of it stays, from the frame in
  /// which it closed. A click or a tap on it goes by the gate of the view
  /// [context] is in, as the box does ([PointerGate.around]), so that none
  /// reaches a box on its way out.
  Widget around(BuildContext context, Widget box) {
    final phone = FormFactor.of(context) == FormFactor.phone;
    return Floating(
      controller: _portal,
      place: (floated) => FloatAbove(
        gap: 8,
        span: phone,
        top: MediaQuery.paddingOf(floated).top,
        orBelow: !phone,
      ),
      part: phone ? null : _atMark,
      growth: _growing,
      floating: (floated) => found.isEmpty && _growing.isDismissed
          ? const SizedBox.shrink()
          : PointerGate.around(
              context,
              TextFieldTapRegion(
                child: MentionList(
                  found: _shown,
                  selected: found.isEmpty ? -1 : selected,
                  width: phone ? double.infinity : MentionList.desktopWidth,
                  onPick: (index) => _pick(_shown[index]),
                  onRest: (index) {
                    if (found.isNotEmpty && selected >= 0) _choose(index);
                  },
                ),
              ),
            ),
      child: box,
    );
  }

  /// The box, [anchor], as if it stood with its words' start on the mark it
  /// lists for, down to the foot of the mark's line, in its own coordinates;
  /// none while its field or the mark can't be read.
  Rect? _atMark(RenderBox anchor) {
    final field = _focus.context
        ?.findAncestorStateOfType<EditableTextState>()
        ?.renderEditable;
    final start = _mark();
    if (field == null ||
        start == null ||
        field.text == null ||
        !field.hasSize) {
      return null;
    }
    // The caret before the mark, where it stands now, and before the words'
    // first letter, where it stands unscrolled.
    final mark = field.getLocalRectForCaret(
      TextPosition(offset: math.min(start, field.plainText.length)),
    );
    final scrolled = field.offset.pixels;
    final first =
        field.getLocalRectForCaret(const TextPosition(offset: 0)).topLeft +
        (field.maxLines == 1 ? Offset(scrolled, 0) : Offset(0, scrolled));
    final toBox = field.getTransformTo(anchor);
    final shift =
        MatrixUtils.transformPoint(toBox, mark.topLeft) -
        MatrixUtils.transformPoint(toBox, first);
    final foot = MatrixUtils.transformPoint(toBox, mark.bottomLeft).dy;
    return Rect.fromLTRB(
      shift.dx,
      shift.dy,
      shift.dx + anchor.size.width,
      math.max(shift.dy, foot),
    );
  }
}
