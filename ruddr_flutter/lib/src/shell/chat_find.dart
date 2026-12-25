import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart' show agentProvider;
import '../model/chat.dart';
import 'find_field.dart' show findsIn;
import 'needs_you.dart' show askWords, chatWaitsProvider;
import 'team.dart' show teamNameOf, teamsFound;

// A Find in a list of chats (shell.md, *One Find*; L642): as you type, the
// chats whose rows say your words show, each with its team, those archived
// under Archived; and a chat's number finds it.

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
