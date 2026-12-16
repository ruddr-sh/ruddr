import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/backend/wire.dart' as mapping;
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

import 'fixtures.dart';

/// Chats as the server lists them, each through the wire's mapping (L232):
/// kestrel's Design pages and its team, whose chats the server keeps titled
/// by a member's first prompt or by its transcript's title, and Payments,
/// a chat in no team. Their lines are made up.
abstract final class MemberNames {
  /// When the chats were made.
  static final at = DateTime(2026, 11, 6, 19, 20);

  /// [row] as the app takes it from the server, in kestrel.
  static Chat chatOf(wire.ChatListRow row) =>
      mapping.chatOf(row, project: Projects.kestrel);

  /// A row of the server's for chat [id], named [name], its folder
  /// kestrel's.
  static wire.ChatListRow row({
    required int id,
    required String name,
    required String seed,
    String? memberName,
    int? coordinator,
    List<wire.TeamMember>? members,
  }) => wire.ChatListRow(
    chatId: id,
    name: name,
    avatarSeed: seed,
    cwd: Projects.kestrel.folder,
    projectId: Projects.kestrel.id.value,
    agentKind: wire.AgentKind.claude,
    agentId: 't$id',
    pendingApprovals: [],
    createdAt: at,
    latestMessage: 'Ready.',
    latestMessageAt: at,
    memberName: memberName,
    coordinatorChatId: coordinator,
    members: members,
  );

  /// [backend]'s chats, with Design pages' thread [thread].
  static FakeBackend backend(
    List<Chat> chats, {
    List<ThreadItem> thread = const [],
  }) => FakeBackend(chats: chats, threads: {const ChatId(3): thread});

  /// Design pages' agent's word, its words [text].
  static AgentMessage says(String text) =>
      AgentMessage(id: 'says', at: at, messageId: 'says', text: text);
}
