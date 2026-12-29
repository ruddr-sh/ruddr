import 'package:flutter/widgets.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart'
    show agentProvider, drawnChats, projectsProvider;
import '../model/chat.dart';
import '../model/project.dart';
import '../widgets/buttons.dart';
import 'chat_draws.dart' show placedChats;
import 'chat_list.dart';
import 'chat_menu.dart' show archivedIn;
import 'find_field.dart';
import 'needs_you.dart' show askWords, chatWaitsProvider;
import 'new_chat.dart' show draftRowsProvider;
import 'project_decisions.dart' show NoneFound;
import 'projects_rail.dart' show projectsFound;
import 'rail_choices.dart';
import 'team.dart' show teamNameOf, teamsFound;

// The Find over the lists of chats and of projects (shell.md, *One Find*;
// L642, L646), one on both devices: Home's on the phone, in its app bar, and
// the rail's on the desktop, in its head's place. As you type, the chats
// whose rows say your words show, each with its team, those archived under
// Archived, whatever the lens and the filter show; and a chat's number
// finds it. In Projects, the projects whose names hold them.

/// What the Find looks for in Chats, and in Projects, each keeping its own
/// words as you go from one to the other on the phone (L391).
final chatsFindProvider = NotifierProvider<FindText, String>(FindText.new);
final projectsFindProvider = NotifierProvider<FindText, String>(FindText.new);

/// The chats Chats lists, and through its Focus lens or not: as its filter
/// and its lens show them; and while [find] looks, those it found among
/// every chat, as All shows them, the lens and the filter standing as you
/// had them until it closes (L646). With the rows of the new chats you left
/// with words in their boxes.
///
/// They're read as they're placed, each row reading its own (A507); while
/// Find looks, as they draw, since it looks in what their rows say.
({List<Chat> chats, bool focus}) chatsListed(WidgetRef ref, String find) {
  final looks = find.trim().isNotEmpty;
  final chats = [
    ...looks ? ref.watch(drawnChats).chats : ref.watch(placedChats).chats,
    ...ref.watch(draftRowsProvider),
  ];
  if (looks) return (chats: chatsFound(ref, chats, find), focus: false);
  final choices = ref.watch(railChoicesProvider);
  return (
    chats: listedIn(
      chats,
      projects: false,
      project: null,
      choices: choices,
      needing: ref.watch(neededThoughHiddenProvider),
    ),
    focus: choices.lens == ChatsLens.focus,
  );
}

/// The rows Chats shows for [find] while it looks, down the list: each chat
/// found where its list lists it, grouped by project where All is, then
/// those under Archived.
List<Chat> rowsFound(WidgetRef ref, String find) {
  final drafts = ref.watch(draftRowsProvider);
  final (:chats, focus: _) = chatsListed(ref, find);
  final (:listed, parts: _) = rowsListed(
    ref,
    chats,
    waits: ref.watch(
      chatWaitsProvider.select((all) => ListedWaits.of(all, focus: false)),
    ),
    focus: false,
    isDraft: (chat) => drafts.any((draft) => draft.id == chat.id),
  );
  final grouped = ref.watch(railChoicesProvider.select((rail) => rail.grouped));
  return [
    ...grouped ? byProject(listed).expand((run) => run) : listed,
    ...archivedIn(chats),
  ];
}

/// The Find's field over Chats, or over [projects], with how many show for
/// it while it looks: in Chats, the rows its list shows, those under Archived
/// too (L642).
class ListFind extends ConsumerWidget {
  const ListFind({
    super.key,
    required this.projects,
    this.focusNode,
    this.onClose,
    this.onLook,
  });

  /// Whether it finds in Projects.
  final bool projects;

  /// The node its words take the keys on; its own unless given.
  final FocusNode? focusNode;

  /// Closes it, for the rail's ([FindField.onClose]).
  final VoidCallback? onClose;

  /// Told as you type in it.
  final VoidCallback? onLook;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = projects ? projectsFindProvider : chatsFindProvider;
    final find = ref.watch(provider);
    final int? found;
    if (find.trim().isEmpty) {
      found = null;
    } else if (projects) {
      found = ref.watch(
        projectsProvider.select(
          (projects) =>
              projectsFound(projects.value ?? const <Project>[], find).length,
        ),
      );
    } else {
      found = rowsFound(ref, find).length;
    }
    return FindField(
      // Each view's own field, with its own words.
      key: ValueKey(projects),
      hint: 'Find',
      text: find,
      onChanged: (words) {
        ref.read(provider.notifier).look(words);
        onLook?.call();
      },
      found: found,
      maxWidth: double.infinity,
      focusNode: focusNode,
      onClose: onClose,
    );
  }
}

/// The first row when Find in Chats has no matching chat.
class ChatFindEmpty extends ConsumerWidget {
  const ChatFindEmpty({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Wrap(
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      const NoneFound('Nothing found'),
      Button(
        label: FindField.clearLabel,
        look: ButtonLook.ghost,
        small: true,
        onPressed: () => ref.read(chatsFindProvider.notifier).look(''),
      ),
    ],
  );
}

/// [chats] as a Find narrows them to those looking for [find], each with its
/// team around it ([teamsFound]): a chat whose row says it, its name, its
/// role, its project or its last line, or its name in its team; and the one
/// it numbers ([_numbers]). All of them while it looks for nothing.
List<Chat> chatsFound(WidgetRef ref, List<Chat> chats, String find) {
  if (find.trim().isEmpty) return chats;
  final waits = ref.watch(chatWaitsProvider);
  // Its row's line, as the row takes it: what its team asks you while that
  // holds its turn, else its latest.
  String? lineOf(Chat chat) => switch (waits[chat.id]?.turn) {
    final need? => askWords(
      need,
      chat,
      ref.watch(agentProvider(need.chat.kind)),
    ),
    null => chat.latest,
  };
  return teamsFound(
    chats,
    (chat) =>
        findsIn(find, [...namesOf(chat, chats), chat.project, ?lineOf(chat)]) ||
        _numbers(find, chat),
  );
}

/// What [chat] goes by among [chats]: its name, its name in its team, and
/// its role.
List<String> namesOf(Chat chat, List<Chat> chats) => [
  chat.name,
  if (chat.memberName case final name?)
    name
  else if (chat.coordinator case final id?)
    teamNameOf(chat, chats.where((each) => each.id == id).firstOrNull),
  ?chat.role,
];

/// A number alone, or as a chat is written by its number, `chat 26` or
/// `chat:26`; or `#26`, an issue's.
final _number = RegExp(r'^(?:chat[ :]|(#))?([0-9]+)$', caseSensitive: false);

/// Whether [find] is [chat]'s number, as `42` or `chat 42`; or, as `#42`,
/// the number of an issue it was started on, which its head names.
bool _numbers(String find, Chat chat) {
  final match = _number.firstMatch(find.trim());
  final number = int.tryParse(match?[2] ?? '');
  if (number == null) return false;
  return match![1] == null
      ? chat.id.value == number
      : chat.issues.contains(number);
}
