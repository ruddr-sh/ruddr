import 'dart:async';

import 'package:serverpod/serverpod.dart' show Uuid;

import '../agents/agent_service.dart';
import '../chats/chat_deletes.dart';
import '../chats/chat_list.dart';
import '../chats/pauses.dart';
import '../generated/protocol.dart';
import '../projects/project_archives.dart';
import '../projects/project_deletes.dart';
import '../projects/project_renames.dart';
import '../projects/project_service.dart';
import '../projects/repositories.dart';
import '../transcripts/team_calls.dart' show chatNumberOf;
import '../units/units.dart';
import 'team_service.dart';

/// Your housekeeping, done by an agent on your ask (S358; SPEC §20, Your
/// housekeeping, when you ask; agents-cli/p2 A, design page 46, house a):
/// `ruddr chat` renames, archives or deletes a chat, and lists the chats;
/// `ruddr project` makes a project, renames or recolours one, writes a note
/// on one, and archives, reopens or deletes one (S837). Each does what the
/// app's own Rename, Archive, Delete, New project, Colour and note do, through
/// the same services, from the agent's token, and prints the CLI's one line. Each change that
/// succeeded shows in the calling agent's chat as done on your ask, a line
/// the server records as it records a pause ([AgentService.keepHouseLine]);
/// one refused shows none. Your answers, an Allow and Post stay yours:
/// their calls still refuse an agent (§20, Only the app speaks for you).
///
/// A chat is named as `agent send` reaches one ([TeamService.chatReached]):
/// a name in the caller's team, or any chat by its number, `chat:12`; and
/// none, or its own name or number, is the caller's own. A project is
/// named by its name as the rail shows it, or by its folder, absolute or
/// under `~`.
final class Housekeeping {
  Housekeeping({
    required this.team,
    required this.agents,
    required this.pauses,
    required this.deletes,
    required this.list,
    required this.projects,
    required this.renames,
    required this.archives,
    required this.projectDeletes,
    this.units,
    void Function(String message)? log,
  }) : _log = log ?? ((_) {});

  final TeamService team;
  final AgentService agents;
  final Pauses pauses;
  final ChatDeletes deletes;

  /// The rail's rows, which `chat ls` lists.
  final ChatList list;
  final ProjectService projects;
  final ProjectRenames renames;

  /// A project's Archive, its Reopen and its Delete (S837).
  final ProjectArchives archives;
  final ProjectDeletes projectDeletes;

  /// The teams' units, whose member and reviewer a member's rename renames
  /// (S525). Without them, its rename renames its chat's name in its team
  /// alone.
  final Units? units;
  final void Function(String message) _log;

  /// `ruddr chat rename [<chat>]`: names the chat [named] [name], as the
  /// app's Rename does; a blank one clears it, and its agent's latest
  /// title shows again. A member is renamed in its team, by its
  /// coordinator alone ([_renameMember]). Prints `chat 12 · renamed`, or
  /// `chat 12 · unchanged` when the name it kept, as its store keeps
  /// names, is the one it had, which no line tells.
  ///
  /// Throws [AgentException]: `unauthorized` for a token of no live chat;
  /// `notFound` for a chat [named] reaches none of; `invalid` for a
  /// member's rename by any but its coordinator, or to a name its team
  /// can't give it ([TeamService.renameMember]).
  Future<String> renameChat(String token, String? named, String name) async {
    final caller = await team.callerOf(token);
    final chat = _chatOf(caller, named);
    if (chat.memberName != null) {
      return _renameMember(caller, chat, name.trim());
    }
    final chatId = chat.id!;
    final shown = await _shownOf(caller, chatId);
    final (:was, :took) = await agents.rename(chatId, name);
    if (took == was) return 'chat $chatId · unchanged';
    _log('chat ${caller.id} renamed chat $chatId on your ask');
    await _keptChat(
      caller,
      ChatItemKind.renamedChat,
      chatId,
      shown: shown,
      text: took ?? '',
    );
    return 'chat $chatId · renamed';
  }

  /// Renames [member] [name] in its team (S525; L232): by its
  /// coordinator alone, [caller], as the app leaves a member's name to it.
  /// Its old name names nothing from then on, as if it had started under
  /// the new one: its rows, its sends, its units neither landed nor
  /// dropped ([Units.renameMember]) and its team's settings go by [name].
  /// Two renames of it at once go one after the other
  /// ([TeamService.renameMember]).
  Future<String> _renameMember(Chat caller, Chat member, String name) async {
    final chatId = member.id!;
    if (member.coordinatorChatId != caller.id) {
      throw _invalid(
        'chat $chatId is ${member.memberName} in chat '
        '${member.coordinatorChatId}\'s team: only its coordinator renames it',
      );
    }
    final from = await team.renameMember(chatId, caller.id!, name, (
      from,
    ) async {
      if (units case final units?) {
        await units.renameMember(caller.id!, chatId, from, name);
      } else {
        await agents.renameMember(chatId, name);
      }
    });
    if (from == null) return 'chat $chatId · unchanged';
    _log('chat ${caller.id} renamed its member $from $name on your ask');
    // The name it showed, as a member shows its name in its team.
    await _keptChat(
      caller,
      ChatItemKind.renamedChat,
      chatId,
      shown: from,
      text: name,
    );
    return 'chat $chatId · renamed';
  }

  /// `ruddr chat archive [<chat>]`: archives the chat [named], as the
  /// app's Archive does: a coordinator's members with it, each pausing at
  /// its turn's end, the caller's own too, as this call answers once the
  /// pauses are under way. Prints `chat 12 · archived`, or
  /// `chat 12 · unchanged` for one archived already, which no line tells.
  ///
  /// Throws [AgentException] as [renameChat], and `running` for a chat on
  /// its way.
  Future<String> archiveChat(String token, String? named) async {
    final caller = await team.callerOf(token);
    final chatId = _chatOf(caller, named).id!;
    final shown = await _shownOf(caller, chatId);
    // One archived already changed nothing: no line of it.
    if (!await pauses.archive(chatId)) return 'chat $chatId · unchanged';
    _log('chat ${caller.id} archived chat $chatId on your ask');
    await _keptChat(caller, ChatItemKind.archivedChat, chatId, shown: shown);
    return 'chat $chatId · archived';
  }

  /// `ruddr chat delete <chat>`: deletes the chat [named], as the app's
  /// Delete does: Ruddr forgets it, a coordinator's members with it, its
  /// pages and decisions staying with the project. Prints
  /// `chat 12 · deleted`, and the members that went with it, as
  /// `chat 12 · deleted with chats 13, 14`.
  ///
  /// Throws [AgentException] as [renameChat]; `invalid` for the caller's
  /// own chat or its coordinator's, whose delete would end the caller's
  /// own agent in its call: those are the owner's, from the chat's menu;
  /// `running` while one of them is launching or coming back.
  Future<String> deleteChat(String token, String? named) async {
    final caller = await team.callerOf(token);
    final chat = _chatOf(caller, named);
    final chatId = chat.id!;
    if (chatId == caller.id) {
      throw _invalid(
        'that\'s your own chat: the owner deletes it from the chat\'s menu',
      );
    }
    if (chatId == caller.coordinatorChatId) {
      throw _invalid(
        'that\'s your coordinator\'s chat, and yours with it: the owner '
        'deletes it from the chat\'s menu',
      );
    }
    final shown = await _shownOf(caller, chatId);
    final gone = await deletes.delete(chatId);
    _log('chat ${caller.id} deleted chat $chatId on your ask');
    await _keptChat(caller, ChatItemKind.deletedChat, chatId, shown: shown);
    final members = [
      for (final each in gone)
        if (each != chatId) each,
    ]..sort();
    return [
      'chat $chatId · deleted',
      if (members.isNotEmpty) ' with chats ${members.join(', ')}',
    ].join();
  }

  /// `ruddr chat ls`: the chats the app's list holds, archived ones too, a
  /// line each: its number, name, project, how its agent stands and when it
  /// last had something for you, as
  /// `chat 12 · Payments · ruddr · idle · 2026-12-06 09:14`. Those not
  /// archived come first, the one that last had something for you first;
  /// then the archived ones, the latest archived first. `no chats` for
  /// none.
  ///
  /// Throws [AgentException] `unauthorized` for a token of no live chat.
  Future<String> chats(String token) async {
    await team.callerOf(token);
    await list.ready;
    final projectNames = {
      for (final project in await projects.list()) project.id: project.name,
    };
    DateTime newsOf(ChatListRow row) => row.newsAt ?? row.createdAt;
    final rows = list.rows;
    final open = [
      for (final row in rows)
        if (row.archivedAt == null) row,
    ]..sort((a, b) => newsOf(b).compareTo(newsOf(a)));
    final archived = [
      for (final row in rows)
        if (row.archivedAt != null) row,
    ]..sort((a, b) => b.archivedAt!.compareTo(a.archivedAt!));
    final lines = [
      for (final row in [...open, ...archived])
        if (agents.chat(row.chatId) case final chat?)
          [
            'chat ${row.chatId}',
            // A member by its name in its team (L232).
            _oneLine(list.shownNameOf(row.chatId)) ?? '(no name)',
            projectNames[row.projectId] ?? '(no project)',
            switch (row) {
              ChatListRow(archivedAt: _?) => 'archived',
              ChatListRow(pausing: true) => 'pausing',
              _ => team.standOf(chat),
            },
            _timeOf(newsOf(row)),
          ].join(' · '),
    ];
    return lines.isEmpty ? 'no chats' : lines.join('\n');
  }

  /// `ruddr project new <folder>`: the project of [folder], absolute or
  /// under `~`, as the app's New project makes it: named [name], its
  /// folder's when blank, with no colour. A folder a project holds already
  /// answers that project as it is. Prints `project 3 · made`, or
  /// `project 3 · there already`.
  ///
  /// Throws [AgentException] as [renameChat]; `invalid` for a folder
  /// that's relative; `notFound` for no folder there, which only the
  /// owner's confirm in the app makes (L243).
  Future<String> makeProject(String token, String folder, String name) async {
    final caller = await team.callerOf(token);
    var madeNow = false;
    final made = await projects.make(
      folder,
      name: name.trim(),
      made: () => madeNow = true,
    );
    if (!madeNow) return 'project ${made.id} · there already';
    _log('chat ${caller.id} made project ${made.id} on your ask');
    await agents.keepHouseLine(
      caller.id!,
      ChatItemKind.madeProject,
      toName: folder.trim(),
      text: name.trim(),
    );
    return 'project ${made.id} · made';
  }

  /// `ruddr project rename <project>`: renames project [named] to [name],
  /// as the app's Rename does: its folder takes the name, every agent of
  /// it pausing while it moves and resuming there. Answers once the
  /// rename is under way ([ProjectRenames.rename]'s `underWay`): the
  /// caller's own agent, when it runs in the project, pauses at its turn's
  /// end with the rest, which waiting on the rename's end would never
  /// reach. A rename that fails later takes back what moved, as the
  /// app's, and is logged. Prints `project 3 · renaming`, or
  /// `project 3 · unchanged` for its own folder's name again, which moves
  /// nothing. Its line comes once its name, as Projects keeps it, changed.
  ///
  /// Throws [AgentException] as [renameChat] and [ProjectRenames.rename]
  /// before it's under way; `notFound` for no project so named; `invalid`
  /// for a name two projects share.
  Future<String> renameProject(String token, String named, String name) async {
    final caller = await team.callerOf(token);
    final project = await _projectOf(named);
    final projectId = project.id;
    final underWay = Completer<void>();
    final rename = renames.rename(
      projectId,
      name,
      underWay: underWay.complete,
    );
    unawaited(
      rename.then<void>(
        // Its line once it renamed, as the app's rename ends, and only
        // when its name changed: none for its own name again.
        (renamed) async {
          if (!underWay.isCompleted || renamed.name == project.name) return;
          await agents.keepHouseLine(
            caller.id!,
            ChatItemKind.renamedProject,
            toName: project.name,
            text: renamed.name,
          );
        },
        onError: (Object error) {
          if (underWay.isCompleted) {
            _log('project $projectId\'s rename on your ask failed: $error');
          }
        },
      ),
    );
    await Future.any([underWay.future, rename]);
    // Its own name again changed nothing.
    if (!underWay.isCompleted) return 'project $projectId · unchanged';
    _log('chat ${caller.id} renames project $projectId on your ask');
    return 'project $projectId · renaming';
  }

  /// `ruddr project colour <project> <colour>`: gives project [named]
  /// [colour], `#rrggbb`, as the app's Colour does. Prints
  /// `project 3 · recoloured`, or `project 3 · unchanged` when the colour
  /// it keeps, as Projects keeps colours, is the one it had, which no line
  /// tells.
  ///
  /// Throws [AgentException] as [renameProject] does before its rename;
  /// `invalid` for a colour that isn't `#rrggbb`.
  Future<String> colourProject(
    String token,
    String named,
    String colour,
  ) async {
    final caller = await team.callerOf(token);
    final project = await _projectOf(named);
    final projectId = project.id;
    final recoloured = await projects.setColor(projectId, colour);
    if (recoloured.color == project.color) {
      return 'project $projectId · unchanged';
    }
    _log('chat ${caller.id} recoloured project $projectId on your ask');
    await agents.keepHouseLine(
      caller.id!,
      ChatItemKind.recolouredProject,
      toName: project.name,
      text: recoloured.color,
    );
    return 'project $projectId · recoloured';
  }

  /// `ruddr project archive <project>`: archives project [named] with its
  /// chats, as the app's Archive does, each pausing at its turn's end, the
  /// caller's own too. Prints `project 3 · archived`, or
  /// `project 3 · unchanged` for one archived already, which no line tells.
  ///
  /// Throws [AgentException] as [colourProject]; `running` as
  /// [ProjectArchives.archive].
  Future<String> archiveProject(String token, String named) => _put(
    token,
    named,
    ChatItemKind.archivedProject,
    archives.archive,
    'archived',
  );

  /// `ruddr project reopen <project>`: reopens project [named] with the chats
  /// its archive put away, as the app's Reopen does. Answers once each is
  /// back. Prints `project 3 · reopened`, or `project 3 · unchanged` for one
  /// that isn't archived.
  ///
  /// Throws [AgentException] as [archiveProject].
  Future<String> reopenProject(String token, String named) => _put(
    token,
    named,
    ChatItemKind.reopenedProject,
    archives.reopen,
    'reopened',
  );

  Future<String> _put(
    String token,
    String named,
    ChatItemKind kind,
    Future<bool> Function(int projectId) move,
    String moved,
  ) async {
    final caller = await team.callerOf(token);
    final ProjectView(:id, :name) = await _projectOf(named);
    if (!await move(id)) return 'project $id · unchanged';
    _log('chat ${caller.id} $moved project $id on your ask');
    await agents.keepHouseLine(caller.id!, kind, toName: name);
    return 'project $id · $moved';
  }

  /// `ruddr project delete <project>`: deletes project [named], as the app's
  /// Delete does: Ruddr forgets it with all it keeps of it, and touches no
  /// file of yours. Prints `project 3 · deleted`.
  ///
  /// Throws [AgentException] as [colourProject]; `invalid` for the project the
  /// caller's own chat is in, whose delete would end its agent in its call;
  /// `running` as [ProjectDeletes.delete].
  Future<String> deleteProject(String token, String named) async {
    final caller = await team.callerOf(token);
    final ProjectView(:id, :name) = await _projectOf(named);
    if (caller.projectId == id) {
      throw _invalid(
        '$name is your own chat\'s project: the owner deletes it from the '
        'project\'s menu',
      );
    }
    await projectDeletes.delete(id);
    _log('chat ${caller.id} deleted project $id on your ask');
    await agents.keepHouseLine(
      caller.id!,
      ChatItemKind.deletedProject,
      toName: name,
    );
    return 'project $id · deleted';
  }

  /// `ruddr project note <project>`: writes a new note of yours on project
  /// [named], as the app's notes are: its title the first line of
  /// [markdown] with words, its text the rest. Prints
  /// `project 3 · note written`.
  ///
  /// Throws [AgentException] as [colourProject]; `invalid` for a note with
  /// no words.
  Future<String> writeNote(String token, String named, String markdown) async {
    final caller = await team.callerOf(token);
    final project = await _projectOf(named);
    final projectId = project.id;
    // Its first line with words, trimmed.
    final title = markdown
        .split('\n')
        .map((line) => line.trim())
        .firstWhere((line) => line.isNotEmpty, orElse: () => '');
    if (title.isEmpty) throw _invalid('a note needs its words');
    final lines = markdown.split('\n');
    final text = lines
        .sublist(lines.indexWhere((line) => line.trim() == title) + 1)
        .join('\n')
        .trim();
    await projects.save(
      NoteView(
        id: const Uuid().v4(),
        projectId: projectId,
        title: title,
        text: text,
      ),
    );
    _log('chat ${caller.id} wrote a note on project $projectId on your ask');
    await agents.keepHouseLine(
      caller.id!,
      ChatItemKind.wroteNote,
      toName: project.name,
      text: title,
    );
    return 'project $projectId · note written';
  }

  /// Keeps [caller]'s line of what [kind] did to chat [chatId], [shown]
  /// as it showed just before ([_shownOf]); [text] the new name.
  Future<void> _keptChat(
    Chat caller,
    ChatItemKind kind,
    int chatId, {
    required String? shown,
    String? text,
  }) => agents.keepHouseLine(
    caller.id!,
    kind,
    toName: shown,
    toChatId: chatId,
    text: text,
  );

  /// The name chat [chatId] shows on the list now, for a line of
  /// [caller]'s, as the app names its row: a member by its name in its
  /// team, never its transcript's title (L232); else yours for it, else its
  /// agent's title, else none. None for [caller]'s own chat.
  Future<String?> _shownOf(Chat caller, int chatId) async {
    if (chatId == caller.id) return null;
    await list.ready;
    return list.shownNameOf(chatId);
  }

  /// The chat [named] reaches for [caller]: its own for none, its own name
  /// or its own number; else as `agent send` reaches one.
  Chat _chatOf(Chat caller, String? named) {
    final name = named?.trim() ?? '';
    if (name.isEmpty ||
        name == caller.memberName ||
        chatNumberOf(name) == caller.id) {
      return caller;
    }
    return team.chatReached(caller, name);
  }

  /// The project [named] names: the one of that folder, absolute or under
  /// `~`, or the one of that name.
  Future<ProjectView> _projectOf(String named) async {
    final name = named.trim();
    final all = await projects.list();
    final folder = Repositories.trimmed(
      Repositories.withHome(name, projects.home),
    );
    if (folder.startsWith('/')) {
      final real = await Repositories.realPath(folder);
      for (final project in all) {
        if (project.folder == folder || project.folder == real) return project;
      }
    }
    final byName = [
      for (final project in all)
        if (project.name == name) project,
    ];
    return switch (byName) {
      [final one] => one,
      [] => throw AgentException(
        kind: AgentErrorKind.notFound,
        message:
            'no project $name: name one as the rail does, or by its '
            'folder',
      ),
      _ => throw _invalid(
        'projects ${[for (final p in byName) p.id].join(', ')} are named '
        '$name: name one by its folder, '
        '${[for (final p in byName) p.folder].join(' or ')}',
      ),
    };
  }

  /// [text] on one line, or null for none.
  static String? _oneLine(String? text) {
    final line = text?.replaceAll(RegExp(r'\s+'), ' ').trim();
    return line == null || line.isEmpty ? null : line;
  }

  /// [at] in the server's local time, as `2026-12-06 09:14`.
  String _timeOf(DateTime at) {
    final local = at.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${local.year}-${two(local.month)}-${two(local.day)} '
        '${two(local.hour)}:${two(local.minute)}';
  }

  static AgentException _invalid(String message) =>
      AgentException(kind: AgentErrorKind.invalid, message: message);
}
