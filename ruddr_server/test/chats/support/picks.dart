import 'package:ruddr_server/src/generated/protocol.dart';

import '../../team/support/team_support.dart' show Teammate, tokenOf;
import 'chat_world.dart';

/// The skill [name] picked where [words] name it, as a box sends its chip
/// (mechanics only).
MessageChip skillPicked(String words, String name) =>
    _picked(MessageChipKind.skill, words, name);

/// The file at [path] picked where [words] name it, as a box sends its chip
/// (mechanics only).
MessageChip filePicked(String words, String path) =>
    _picked(MessageChipKind.file, words, path);

/// The command [name] picked where [words] name it, as a box sends its chip
/// (mechanics only).
MessageChip commandPicked(String words, String name) =>
    _picked(MessageChipKind.command, words, name);

MessageChip _picked(MessageChipKind kind, String words, String value) {
  final start = words.indexOf(value);
  if (start < 0) throw ArgumentError('"$words" names no $value');
  return MessageChip(
    kind: kind,
    start: start,
    end: start + value.length,
    value: value,
  );
}

/// A chat of [kind] in [world], in [cwd] when given, its agent idle, and its
/// token (mechanics only).
Future<Teammate> idleChatOf(
  ChatWorld world,
  AgentKind kind, {
  String? cwd,
}) async {
  final agent = await world.launch(kind: kind, cwd: cwd);
  world.terminals.status(agent.id, 'idle');
  return (
    agent: agent,
    chatId: agent.chatId,
    token: tokenOf(world.core, agent.chatId),
  );
}
