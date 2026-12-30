import 'dart:convert';

import 'package:ruddr_server/src/chats/chat_deletes.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/projects/project_deletes.dart';
import 'package:ruddr_server/src/team/housekeeping.dart';

import '../../hc/support/waits.dart';
import '../../integration/test_tools/serverpod_test_tools.dart';
import '../../projects/support/rename_world.dart';
import '../../transcripts/support/fixtures.dart' show appendLines;
import 'team_support.dart' as team;

/// Your housekeeping, done by an agent on your ask (S358), as `run` wires
/// it: on a rename world's services, with project [RenameWorld.folder]
/// made, its chats' Delete with the decisions it keeps images for, and the
/// team's roles. Stopped after the test or group that started it.
final class HouseWorld {
  HouseWorld._(this.rename, this.house);

  /// Starts the services with the project [project], named as its folder,
  /// before any chat runs there.
  static Future<HouseWorld> start(
    TestSessionBuilder builder, {
    required String project,
  }) async {
    final world = await RenameWorld.start(
      builder,
      name: project,
      roles: await team.teamRoles(),
      decisions: true,
    );
    final chats = world.chats;
    final deletes = ChatDeletes(
      agents: chats.agents,
      list: chats.list,
      transcripts: chats.transcripts,
      decisions: chats.decisions!,
    );
    final house = Housekeeping(
      team: chats.team,
      agents: chats.agents,
      pauses: chats.pauses,
      deletes: deletes,
      list: chats.list,
      projects: world.projects,
      renames: world.renames,
      archives: world.archives,
      projectDeletes: ProjectDeletes(
        projects: world.projects,
        agents: chats.agents,
        chats: deletes,
        decisions: chats.decisions!,
        log: chats.logLines.add,
      ),
      log: chats.logLines.add,
    );
    return HouseWorld._(world, house);
  }

  final RenameWorld rename;
  final Housekeeping house;

  /// The lines of your housekeeping chat [chatId]'s newest page holds,
  /// oldest first: each one's kind, the chat, project or folder its call
  /// named, the chat it changed, and its text.
  Future<List<HouseLineHeld>> houseLinesOf(int chatId) async => [
    for (final item in (await rename.chats.streams.page(chatId)).items)
      if (houseKinds.contains(item.kind)) heldOf(item),
  ];

  /// Names [agent]'s chat [name], as your Rename does, and waits for the
  /// list to show it.
  Future<void> named(AgentView agent, String name) async {
    await rename.chats.agents.rename(agent.chatId, name);
    await until(
      () => rename.chats.list.rowOf(agent.chatId)?.name == name,
      what: 'chat ${agent.chatId} named $name on the list',
    );
  }

  /// Writes Claude's title [title] for [agent]'s chat in its transcript,
  /// that of [session], and waits for its row to read it.
  Future<void> titled(
    AgentView agent, {
    required String session,
    required String title,
  }) async {
    final cwd = rename.chats.agents.chat(agent.chatId)!.cwd;
    await appendLines('${rename.claudeFolderOf(cwd)}/$session.jsonl', [
      jsonEncode({'type': 'ai-title', 'aiTitle': title}),
    ]);
    await until(
      () => rename.chats.list.rowOf(agent.chatId)?.name == title,
      what: 'chat ${agent.chatId} titled $title on the list',
    );
  }

  /// The token [agent]'s launch carries, as its CLI's calls do.
  String tokenOf(AgentView agent) =>
      team.tokenOf(rename.chats.core, agent.chatId);

  /// Launches Claude in the project's folder, idle after a turn that
  /// ended, reporting [session].
  Future<AgentView> coordinator(String session) =>
      rename.claude(session: session, model: 'claude-haiku-5-5', effort: 'low');

  /// Starts [coordinator]'s member in [role], idle after its task's turn,
  /// reporting [session].
  Future<AgentView> member(
    AgentView coordinator, {
    required String role,
    required String session,
  }) => rename.member(
    coordinator,
    role: role,
    task: 'Look at the parser',
    session: session,
  );
}

/// What a line of your housekeeping holds: its kind, the chat, project or
/// folder its call named, the chat it changed, and its text.
typedef HouseLineHeld = (ChatItemKind, String?, int?, String?);

/// [line]'s kind, the name its call gave, the chat it changed and its text.
HouseLineHeld heldOf(ChatItem line) =>
    (line.kind, line.toName, line.toChatId, line.text);

/// The kinds of your housekeeping's lines (S358).
const houseKinds = {
  ChatItemKind.renamedChat,
  ChatItemKind.archivedChat,
  ChatItemKind.deletedChat,
  ChatItemKind.madeProject,
  ChatItemKind.renamedProject,
  ChatItemKind.recolouredProject,
  ChatItemKind.archivedProject,
  ChatItemKind.reopenedProject,
  ChatItemKind.deletedProject,
  ChatItemKind.wroteNote,
};
