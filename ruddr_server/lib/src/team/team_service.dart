import 'dart:async';

import '../agents/agent_machine.dart'
    show
        Archive,
        Asker,
        Launched,
        PauseCause,
        Paused,
        Pausing,
        Refusal,
        Refused;
import '../agents/agent_moves.dart' show AgentMovedEvent;
import '../agents/agent_programs.dart' show agentNames, programOf;
import '../agents/agent_service.dart';
import '../agents/agent_views.dart' show noStatusWords;
import '../agents/found_agents.dart';
import '../agents/no_effort.dart';
import '../chats/compactions.dart';
import '../chats/picks.dart';
import '../generated/protocol.dart';
import '../machine/subscriptions.dart' show Subscriptions;
import '../refusals.dart';
import '../roles/roles.dart';
import '../said_duration.dart';
import '../serial.dart' show KeyedSerial;
import '../transcripts/team_calls.dart'
    show chatNumberOf, freshAtRestLine, freshLine, startWaitsLine;
import 'not_started_lines.dart';
import 'worktrees.dart';

/// The agents' team, as the agents' CLI drives it (SPEC §19, §20): a
/// coordinator starts members in roles, messages them and stops them, and
/// a member messages its coordinator and its siblings.
///
/// The caller is the chat whose token a call carries, while its agent is
/// live. A member's coordinator is the chat whose token started it, and
/// teams are one level: a member starts none. Names resolve in the
/// caller's team.
final class TeamService {
  TeamService({
    required this.agents,
    Worktrees? worktrees,
    void Function(String message)? log,
  }) : worktrees = worktrees ?? Worktrees(),
       _log = log ?? ((_) {});

  final AgentService agents;
  final Worktrees worktrees;
  final void Function(String message) _log;

  /// The picks of what an agent runs on, the owner's card's (S85), which
  /// [pick] goes through; set once they're made, after the team.
  Picks? picks;

  /// What compacts a member at `agent compact` (S165), once `run` has made
  /// it, after the team.
  Compactor? compactor;

  /// Bring in's list (S100), which [foundOf] and [bringFound] read; set
  /// once it's made, after the team, and never on a server that reads no
  /// agents' homes.
  FoundAgents? found;

  /// The members of a team New team started that couldn't start, told to
  /// their coordinators (L698).
  final notStarted = NotStartedLines();

  /// The name a member gives its coordinator.
  static const coordinator = 'coordinator';

  /// The names starts are taking now, by coordinator chat: a start still
  /// pending holds its name (§20, Names).
  final _starting = <int, Set<String>>{};

  /// The renames of each member, by its chat, one at a time (S525).
  final _renames = KeyedSerial<int>('member renames');

  /// The coordinators whose pause is being asked, its members' first
  /// (§21, A coordinator's pause), which start no more members ([_pausing]).
  final _closed = <int>{};

  /// Each team's starts settling, by coordinator chat: completed once the
  /// last pending one ends.
  final _settled = <int, Completer<void>>{};

  /// Refuses new starts from [coordinatorChatId] (§21, A coordinator's
  /// pause) and completes once those it accepted have ended, each started
  /// or failed. Once its record has its pause, that refuses them
  /// ([_pausing]), and [openStarts] ends this.
  Future<void> closeStarts(int coordinatorChatId) {
    _closed.add(coordinatorChatId);
    if (_starting[coordinatorChatId]?.isEmpty ?? true) return Future.value();
    return (_settled[coordinatorChatId] ??= Completer<void>()).future;
  }

  /// Refuses starts from [coordinatorChatId] no more for a pause being
  /// asked: from here its record says.
  void openStarts(int coordinatorChatId) => _closed.remove(coordinatorChatId);

  /// Whether coordinator [team] pauses, or its pause is being asked: it
  /// starts and brings in no more members (§21). Its record says so, after
  /// a restart too (S685). Pause all isn't its own pause, and closes none
  /// of its starts.
  bool _pausing(int team) =>
      _closed.contains(team) ||
      switch (agents.recordOf(team)?.stand) {
        Pausing(:final cause) => cause != PauseCause.pauseAll,
        _ => false,
      };

  /// Starts a member of the caller's team, as [startMember] does, and
  /// returns its name.
  Future<String> start(
    String token, {
    required String role,
    required String task,
    String? name,
    String? worktree,
    String? model,
    String? effort,
  }) async => (await startMember(
    token,
    role: role,
    task: task,
    name: name,
    worktree: worktree,
    model: model,
    effort: effort,
  )).name;

  /// Starts a member of the caller's team in [role], on the role's agent,
  /// else, where that one isn't on this machine, on its coordinator's own
  /// (A652; [AgentsHere]), with [model] and [effort], by their names in its
  /// agent's lists, each the role's when not given (L351), or its agent's own
  /// where that isn't the role's, with [task] as its first message, the
  /// caller's mail as [send] types one (S120), in the caller's folder or in
  /// the worktree of [worktree]. Its name is [name],
  /// else the role, numbered when taken (`implementer-2`); a member that
  /// ended under it leaves the team for Archived once this one is in
  /// ([settleNames]). Returns it, the member's chat, and, for one not on its
  /// role's agent, what it runs on and why ([besides]). While Pause all
  /// stands it waits for Resume all, as every start an agent asks does
  /// (S696; §21; [AgentService.heldByAll]), its worktree made.
  ///
  /// Throws [AgentException]: `unauthorized` for a [token] of no live
  /// chat; `invalid` for a member as caller, or one in no project (S353),
  /// no task, a name that isn't an hc name, `coordinator`, a name taken in
  /// the team, a role there's none of, a model or effort its agent's lists
  /// don't have, as `agent pick`
  /// refuses them ([AgentService.checkRunsOn]), before anything starts, or
  /// a branch [Worktrees.add] refuses; and what a launch throws.
  Future<({String name, int chatId, String? besides})> startMember(
    String token, {
    required String role,
    required String task,
    String? name,
    String? worktree,
    String? model,
    String? effort,
  }) async {
    final caller = await _caller(token);
    if (caller.chat.coordinatorChatId != null) {
      throw _invalid('a member starts no members: ask your coordinator');
    }
    // A team runs in a project (S353; agents.md, *A team runs in a
    // project*).
    if (agents.inNoProject(caller.chat.id!)) {
      throw _invalid(
        'you run in no project, and a team runs in a project: you start '
        'no members',
      );
    }
    if (task.trim().isEmpty) {
      throw _invalid('give the task: agent start $role <<\'MD\'');
    }
    if (name != null) _checkName(name);
    final team = caller.chat.id!;
    if (_pausing(team)) {
      throw AgentException(
        kind: AgentErrorKind.stopped,
        message: 'you are pausing: you start no more members',
      );
    }
    // From here to the reservation nothing is awaited: two starts with
    // one name make one member.
    final taken = _takenIn(team);
    final String chosen;
    if (name != null) {
      if (taken.contains(name)) {
        throw _invalid('$name is taken in your team: name another');
      }
      chosen = name;
    } else {
      chosen = _numbered(role, taken);
    }
    final starting = _starting[team] ??= {};
    starting.add(chosen);
    try {
      final roles = agents.roles;
      if (roles == null) throw _invalid('this server keeps no roles');
      // The team's project's own role when it has one, else yours (S101).
      final file = await roles.read(
        role,
        project: await _templatesOf(caller.chat),
      );
      // Its role's agent, else its coordinator's, which runs here, where the
      // role's isn't: the role's model and effort are its own agent's alone.
      final here = agents.here;
      await here?.look?.call();
      final named = file.role.agent;
      final onRoles = here == null || here.has(named);
      final kind = onRoles ? named : caller.chat.agentKind;
      // Its own model and effort, in any case (L702), checked against its
      // agent's lists before its worktree or its launch: an effort alone
      // against the role's model.
      final on = await agents.asWritten(kind, model: model, effort: effort);
      if (on.model != null || on.effort != null) {
        await agents.checkRunsOn(
          kind,
          model: on.model ?? (onRoles ? file.role.model : null),
          effort: on.effort,
        );
      }
      final cwd = worktree == null
          ? caller.chat.cwd
          : await worktrees.add(caller.chat.cwd, worktree);
      final member = await agents.launchMember(
        LaunchRequest(
          kind: kind,
          cwd: cwd,
          model: on.model,
          effort: on.effort,
          role: role,
          task: task,
        ),
        coordinatorChatId: team,
        name: chosen,
        parent: caller.agent.id,
        // Your coordinator's words, as `agent send` types them (S120).
        asMail: true,
        by: Asker.agent,
      );
      return (
        name: chosen,
        chatId: member.chatId,
        besides: onRoles
            ? null
            : 'on ${programOf(kind)?.name ?? kind.name}: '
                  '${here.notHere(named)}',
      );
    } finally {
      starting.remove(chosen);
      if (starting.isEmpty) {
        _starting.remove(team);
        _settled.remove(team)?.complete();
      }
    }
  }

  /// Brings [session], of [kind], in as a member of the caller's team
  /// (S54), named [name] and recorded in [role]: it resumes in its own
  /// folder, as its transcript names it, with no first message, and with
  /// [stop] a Claude session that runs is stopped there first. Again, as
  /// often as it's asked: the caller's member [name] holding [session] is
  /// already in, or replayed when its launch got stuck. A member that
  /// ended under [name] leaves the team for Archived once this one is in
  /// ([settleNames]). Returns what it did, the member's name and its chat.
  /// While Pause all stands it waits for Resume all, as [startMember]'s
  /// does, its session left where it is till then (S696).
  ///
  /// Throws [AgentException]: `unauthorized` for a [token] of no live
  /// chat; `invalid` for a member as caller, or one in no project (S353),
  /// a name that isn't an hc name,
  /// `coordinator`, or a name taken in the team, a role that isn't
  /// lowercase letters, digits and `-`, or a session whose folder is
  /// another project's than the caller's (S67); `notFound` for a session
  /// whose transcript names no folder; and what a bring-in throws.
  Future<({BringInOutcome outcome, String name, int chatId})> bringInMember(
    String token, {
    required String role,
    required String name,
    required String session,
    required AgentKind kind,
    bool stop = false,
  }) async {
    final caller = await _caller(token);
    if (caller.chat.coordinatorChatId != null) {
      throw _invalid('a member brings in no members: ask your coordinator');
    }
    // A team runs in a project (S353; agents.md, *A team runs in a
    // project*).
    if (agents.inNoProject(caller.chat.id!)) {
      throw _invalid(
        'you run in no project, and a team runs in a project: you bring in '
        'no members',
      );
    }
    if (!_role.hasMatch(role)) {
      throw _invalid('a role is lowercase letters, digits and -, not $role');
    }
    _checkName(name);
    final team = caller.chat.id!;
    if (_pausing(team)) {
      throw AgentException(
        kind: AgentErrorKind.stopped,
        message: 'you are pausing: you bring in no more members',
      );
    }
    final holder = agents.chats.values
        .where((chat) => chat.sessionId == session)
        .firstOrNull;
    final again =
        holder?.coordinatorChatId == team && holder?.memberName == name;
    // From here to the reservation nothing is awaited: two bring-ins with
    // one name make one member.
    if (!again && _takenIn(team).contains(name)) {
      throw _invalid('$name is taken in your team: name another');
    }
    final starting = _starting[team] ??= {};
    starting.add(name);
    try {
      final folder =
          holder?.cwd ?? await agents.outside?.folderOf(kind, session);
      if (folder == null) {
        throw _notFound(
          name,
          why:
              'no ${kind.name} session $session whose transcript names its '
              'folder',
        );
      }
      // A member comes from its coordinator's project only (S67).
      if (!await agents.inProjectOf(team, folder)) {
        throw _invalid(
          'session $session runs in $folder, another project\'s: a member '
          'comes from your project only. The owner brings it in as a chat '
          'of its own, with the app\'s Bring in',
        );
      }
      final brought = await agents.bringInMember(
        LaunchRequest(kind: kind, cwd: folder, session: session, stop: stop),
        coordinatorChatId: team,
        name: name,
        role: role,
        parent: caller.agent.id,
        by: Asker.agent,
      );
      await _tookName(team, name, brought.agent.chatId);
      return (
        outcome: brought.outcome,
        name: name,
        chatId: brought.agent.chatId,
      );
    } finally {
      starting.remove(name);
      if (starting.isEmpty) {
        _starting.remove(team);
        _settled.remove(team)?.complete();
      }
    }
  }

  /// Brings [request]'s session in, the app's way, as a member of the chat
  /// you dropped it onto, [LaunchRequest.coordinatorChatId] (S100;
  /// agents.md, p6 A): from that chat's project only (S67), named in its
  /// team after the name you gave it, else its title as its agent titles
  /// it (S197), else its first message, as an hc name, numbered when it's
  /// taken (`review-pages`, `review-pages-2`),
  /// with no role. It answers once its chat stands, as
  /// [AgentService.beginBringIn] does, and comes in once that chat's agent
  /// is in; a member that ended under its name leaves the team for
  /// Archived then ([settleNames]). A repeat comes to the member the
  /// session is already.
  ///
  /// Throws [AgentException]: `notFound` for no such chat; `invalid` for a
  /// member's chat, or one in no project (S353), or a session whose folder
  /// is another project's; and what a bring-in throws.
  Future<BringInStart> bringInDropped(LaunchRequest request) async {
    await agents.untilRead();
    final team = request.coordinatorChatId!;
    final coordinator = agents.chat(team);
    if (coordinator == null) {
      throw AgentException(
        kind: AgentErrorKind.notFound,
        message: 'no chat $team',
      );
    }
    if (coordinator.coordinatorChatId != null) {
      throw refusal(
        AgentErrorKind.invalid,
        'chat $team is a member of chat ${coordinator.coordinatorChatId}\'s '
        'team: drop it onto that one, or bring it in alone',
        says:
            'This team\'s coordinator is in another team. Drop it onto that one, or bring it in alone.',
      );
    }
    // A team runs in a project (S353; agents.md, *A team runs in a
    // project*).
    if (agents.inNoProject(team)) {
      throw refusal(
        AgentErrorKind.invalid,
        'chat $team runs in no project, and a team runs in a project: '
        'bring it in alone',
        says:
            'This chat is in no project, and a team runs in one. Bring the session in alone.',
      );
    }
    if (_pausing(team)) {
      throw refusal(
        AgentErrorKind.stopped,
        'chat $team is pausing: it takes no more members',
        says: 'This team is pausing, so it takes no more members now.',
      );
    }
    // A member comes from its coordinator's project only (S67).
    if (!await agents.inProjectOf(team, request.cwd)) {
      throw refusal(
        AgentErrorKind.invalid,
        '${request.cwd} is another project\'s than chat $team\'s: a member '
        'comes from its coordinator\'s project only. Bring it in alone',
        says:
            'This session is from another project than the team. Bring it in alone.',
      );
    }
    // A repeat is the member the session is already, by its name, so it
    // comes to that one (§8.5, Again, safely).
    final holder = agents.chats.values
        .where((chat) => chat.sessionId == request.session)
        .firstOrNull;
    final again = holder?.coordinatorChatId == team ? holder?.memberName : null;
    final shown = await _shownNameOf(request);
    // From here to the reservation nothing is awaited: two bring-ins with
    // one name make two members.
    final name = again ?? _numbered(_nameFrom(shown), _takenIn(team));
    final starting = _starting[team] ??= {};
    starting.add(name);
    try {
      final start = await agents.beginBringIn(request, memberName: name);
      await _tookName(team, name, start.chatId);
      return start;
    } finally {
      starting.remove(name);
      if (starting.isEmpty) {
        _starting.remove(team);
        _settled.remove(team)?.complete();
      }
    }
  }

  /// What the caller's project's Bring in shows (S565; agents.md, *A
  /// coordinator brings in its project's sessions on your ask*), for
  /// `ruddr agent found`: the repositories Bring in's list gives with the
  /// caller's project, each with its sessions, once a read that begins now
  /// ended ([FoundAgents.listRead]), as the app's Bring in shows them then.
  /// A repository of another project, or of none yet, is left out, so no
  /// other project's sessions reach an agent.
  /// [inProject] is false, and the list empty, for a caller in no project
  /// (S353), which has no project's sessions.
  ///
  /// Throws [AgentException]: `unauthorized` for a [token] of no live
  /// chat; `invalid` for a member as caller; `notFound` on a server that
  /// reads no agents' homes.
  Future<({bool inProject, List<FoundRepository> repositories})> foundOf(
    String token,
  ) async {
    final caller = await _caller(token);
    if (caller.chat.coordinatorChatId != null) {
      throw _invalid('a member lists no sessions: ask your coordinator');
    }
    return _foundFor(caller.chat);
  }

  /// [foundOf]'s list for [caller], its chat.
  Future<({bool inProject, List<FoundRepository> repositories})> _foundFor(
    Chat caller,
  ) async {
    final found = this.found;
    if (found == null) {
      throw AgentException(
        kind: AgentErrorKind.notFound,
        message: 'this server reads no agents\' sessions',
      );
    }
    final project = caller.projectId;
    if (project == null || agents.inNoProject(caller.id!)) {
      return (inProject: false, repositories: const <FoundRepository>[]);
    }
    return (
      inProject: true,
      repositories: [
        for (final repository in await found.listRead())
          if (repository.projectId == project) repository,
      ],
    );
  }

  /// Brings [session] in as a chat of its own, on the owner's ask (S565;
  /// agents.md, *A coordinator brings in its project's sessions on your
  /// ask*), for `ruddr agent bring`: one [foundOf] lists, the way the
  /// app's Bring in brings it ([AgentService.beginBringIn]), with its
  /// agent, its folder and its face's seed as listed, named [name] when
  /// given, else as its agent titles it. It answers once its chat stands,
  /// with how it's coming: a Claude session that runs is stopped there
  /// once idle, and a Codex one comes in once nothing holds it. Returns
  /// that, and the name it's told by: [name], else its title, else its id.
  /// While Pause all stands it waits, as [bringInMember]'s does (S696).
  ///
  /// Throws [AgentException]: `unauthorized` for a [token] of no live
  /// chat; `invalid` for a member as caller, one in no project (S353), or
  /// a session a chat of its project holds, which it names; `notFound` for
  /// any other session the caller's project's Bring in doesn't list, as one
  /// of another project's, held or not, or whose folder went; and what a
  /// bring-in throws.
  Future<({BringInStart start, String shown})> bringFound(
    String token,
    String session, {
    String? name,
  }) async {
    final caller = await _caller(token);
    if (caller.chat.coordinatorChatId != null) {
      throw _invalid('a member brings in no sessions: ask your coordinator');
    }
    final (:inProject, :repositories) = await _foundFor(caller.chat);
    if (!inProject) {
      throw _invalid(
        'you run in no project, and only a project\'s sessions come in: you '
        'bring in none',
      );
    }
    final listed = [
      for (final repository in repositories)
        for (final agent in repository.agents)
          if (agent.session == session) agent,
    ].firstOrNull;
    if (listed == null) {
      // One a chat of the caller's project holds, as Bring in leaves it
      // out, is that chat's; any other is none of its project's, so no
      // other project's chat is named.
      final holder = agents.holderOf(session);
      if (holder != null && holder.projectId == caller.chat.projectId) {
        throw _invalid('session $session is chat ${holder.id}\'s already');
      }
      throw AgentException(
        kind: AgentErrorKind.notFound,
        message:
            'no session $session in your project\'s Bring in: '
            '`ruddr agent found` lists them',
      );
    }
    final given = name?.trim();
    final named = given == null || given.isEmpty ? null : given;
    final start = await agents.beginBringIn(
      LaunchRequest(
        kind: listed.kind,
        cwd: listed.folder,
        session: listed.session,
        avatarSeed: listed.avatarSeed,
        name: named,
      ),
      by: Asker.agent,
    );
    return (start: start, shown: named ?? listed.title ?? session);
  }

  /// The name [request]'s session shows in Bring in: the one you gave it,
  /// else its title, else its first message (S197), as its agent's home
  /// holds them; none for a session it can't find there.
  Future<String?> _shownNameOf(LaunchRequest request) async {
    if (request.name case final given? when given.trim().isNotEmpty) {
      return given;
    }
    final session = request.session;
    if (session == null) return null;
    final found = await agents.outside?.find(
      request.kind,
      request.cwd,
      session,
    );
    return found?.title ?? found?.firstMessage;
  }

  /// [given], a name you gave a session, as a member's name in its team:
  /// lowercase, each run of anything but `a-z 0-9 _ -` one `-`, within
  /// hc's 32 characters; `member` for none left.
  static String _nameFrom(String? given) {
    final name = (given ?? '')
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9_-]+'), '-')
        .replaceAll(RegExp('-{2,}'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    final cut = name.length > 32 ? name.substring(0, 32) : name;
    final trimmed = cut.replaceAll(RegExp(r'-+$'), '');
    return trimmed.isEmpty || trimmed == coordinator ? 'member' : trimmed;
  }

  /// A role a session comes in recorded in: lowercase letters, digits and
  /// `-`.
  static final _role = RegExp(r'^[a-z0-9][a-z0-9-]*$');

  /// Types [text] into the agent of the caller's team member [name], or
  /// of any chat named by its number, as `chat:5` (S68), as from the
  /// caller's terminal, named as from there (§9.4), so the agent there reads
  /// whom it's from. A paused one resumes for it, and it waits
  /// on disk until that one is ready (§21), as it does while its agent waits
  /// on you, on an Allow? or a question, until you answered (S916). Returns
  /// the chat it went to.
  ///
  /// Throws [AgentException]: `unauthorized` as [start]; `notFound` for a
  /// name no one in the team has, or a number no chat has; `invalid` for
  /// no text, or the caller's own name or number; `stopped` for one whose
  /// agent has ended.
  Future<int> send(String token, String name, String text) async {
    final caller = await _caller(token);
    if (text.trim().isEmpty) {
      throw _invalid("give the message: agent send $name <<'MD'");
    }
    final target = chatReached(caller.chat, name);
    // Ended: its row's end and pause its record's (S169), whether its
    // terminal runs hc's word, as the fleet has it (AgentWire's rule). One
    // Pause all met on its way takes it once it's resumed (S696).
    final agent = agents.agentOf(target.id!);
    final row = agents.rowOf(target.id!);
    if (row?.pausedAt == null &&
        !(row?.inPauseAll ?? false) &&
        (row?.endedAt != null || agent == null || !agent.live)) {
      throw AgentException(
        kind: AgentErrorKind.stopped,
        message: '$name has ended',
      );
    }
    try {
      await agents.sendToChat(target.id!, text, caller: caller.agent.id);
      return target.id!;
    } on AgentException catch (error) {
      throw switch (error.kind) {
        AgentErrorKind.stopped => AgentException(
          kind: AgentErrorKind.stopped,
          message: '$name has ended',
        ),
        _ => error,
      };
    }
  }

  /// The caller's team: a coordinator's members, or a member's coordinator,
  /// as `coordinator`, and its siblings. The newest of each name, ended
  /// ones too, the oldest first.
  Future<List<TeamMemberView>> list(String token) async {
    final caller = await _caller(token);
    final coordinatorId = caller.chat.coordinatorChatId;
    final coordinatorChat = coordinatorId == null
        ? null
        : agents.chat(coordinatorId);
    return [
      if (coordinatorChat != null) await _viewOf(coordinatorChat, coordinator),
      for (final member in _newestByName(coordinatorId ?? caller.chat.id!))
        if (member.id != caller.chat.id)
          await _viewOf(member, member.memberName!),
    ];
  }

  /// `ruddr agent peek`: the caller's member [name] as `ls` shows it, and
  /// its terminal's screen now as text, as the screen view reads it (L350;
  /// SPEC §20; agents-cli/p1 5), so no agent reaches into hc.
  ///
  /// Throws [AgentException]: `unauthorized` as [start]; `invalid` for a
  /// member as caller; `notFound` for a name none of its members has;
  /// `stopped` for one with no live terminal, paused or ended; and what
  /// [AgentService.screen] throws.
  Future<({TeamMemberView member, String screen})> peek(
    String token,
    String name,
  ) async {
    final caller = await _caller(token);
    if (caller.chat.coordinatorChatId != null) {
      throw _invalid('only your coordinator peeks at members');
    }
    final chat = _memberNamed(caller.chat.id!, name);
    if (chat == null) throw _notFound(name);
    final member = await _viewOf(chat, name);
    final agent = agents.agentOf(chat.id!);
    if (agent == null ||
        !agent.live ||
        member.state == 'paused' ||
        member.state == 'ended') {
      throw AgentException(
        kind: AgentErrorKind.stopped,
        message: '$name is ${member.state}: it has no terminal to peek at',
      );
    }
    return (member: member, screen: await agents.screen(agent.id));
  }

  /// Stops the caller's member [name], as Stop does: its terminal ends and
  /// goes, its chat stays. Returns false for one whose agent had ended.
  ///
  /// Throws [AgentException]: `unauthorized` as [start]; `invalid` for a
  /// member as caller; `notFound` for a name none of its members has.
  Future<bool> stop(String token, String name) async {
    final caller = await _caller(token);
    if (caller.chat.coordinatorChatId != null) {
      throw _invalid('only your coordinator stops members');
    }
    final member = _memberNamed(caller.chat.id!, name);
    if (member == null) throw _notFound(name);
    // Its end its record's (S169); the terminal it stops hc's, as the
    // fleet has it: a stop stays hc's word (AgentWire's rule).
    final agent = agents.agentOf(member.id!);
    if (agents.rowOf(member.id!)?.endedAt != null ||
        agent == null ||
        !agent.live) {
      return false;
    }
    await agents.stop(agent.id);
    return true;
  }

  /// Detaches the caller's member [name] (S67; SPEC §8.5, Detach): its chat
  /// becomes a chat of its own, out of the team, in its own folder's
  /// project, its agent going on as it runs ([AgentService.detach]).
  /// Returns the CLI's line, as `detached review, chat 18`.
  ///
  /// Throws [AgentException]: `unauthorized` as [start]; `invalid` for a
  /// member as caller; `notFound` for a name none of its members has.
  Future<String> detach(String token, String name) async {
    final caller = await _caller(token);
    if (caller.chat.coordinatorChatId != null) {
      throw _invalid('only your coordinator detaches members');
    }
    final member = _memberNamed(caller.chat.id!, name);
    if (member == null) throw _notFound(name);
    final chat = await agents.detach(member.id!);
    return 'detached $name, chat ${chat.id}';
  }

  /// `ruddr agent fresh`: starts the caller's member [name] fresh (S101;
  /// agents.md, Start fresh), as [AgentService.startFresh] does: a new
  /// session in its chat, from its role's instructions alone. Returns the
  /// CLI's line, as `started review fresh, chat 18`; for one whose own
  /// work runs on, `review starts fresh once its shells end, chat 18`
  /// (L445); and for one with none running while Pause all stands, that it
  /// waits for Resume all (S696).
  ///
  /// Throws [AgentException]: `unauthorized` for a [token] of no live
  /// chat; `invalid` for a member as caller; `notFound` for no member
  /// [name]; and what [AgentService.startFresh] throws.
  Future<String> fresh(String token, String name) async {
    final caller = await _caller(token);
    if (caller.chat.coordinatorChatId != null) {
      throw _invalid('only your coordinator starts members fresh');
    }
    final member = _memberNamed(caller.chat.id!, name);
    if (member == null) throw _notFound(name);
    final agent = await agents.startFresh(member.id!, by: Asker.agent);
    if (agents.heldByAll(member.id!)) {
      return startWaitsLine(name, member.id!, fresh: true);
    }
    if (agent.freshAtRest ?? false) return freshAtRestLine(name, member.id!);
    return freshLine(name, member.id!);
  }

  /// `ruddr agent compact`: compacts the caller's member [name] at its
  /// turn's end, keeping [focus] (S165; Compactor.compactMember): what
  /// comes for it once its `/compact` is typed goes in after it (S296). No
  /// agent compacts itself (S175; rollback/p1 A): its coordinator judges
  /// when, knowing what comes next for it, so a call naming none, as the
  /// caller's own was, is refused with the form to use. Returns the CLI's
  /// line, as `review compacts at its turn's end, chat 18`.
  ///
  /// Throws [AgentException]: `unauthorized` as [start]; `invalid` for a
  /// member as caller, or no [name]; `notFound` for no member [name];
  /// `unavailable` for a server with nothing to compact; and what
  /// Compactor.compactMember throws.
  Future<String> compact(String token, String? name, String focus) async {
    final caller = await _caller(token);
    if (caller.chat.coordinatorChatId != null) {
      throw _invalid(
        'only your coordinator compacts members, by name: '
        '`ruddr agent compact <name>`',
      );
    }
    if (name == null) {
      throw _invalid(
        'no agent compacts itself: name your member, '
        '`ruddr agent compact <name>`',
      );
    }
    final member = _memberNamed(caller.chat.id!, name);
    if (member == null) throw _notFound(name);
    final compactor =
        this.compactor ??
        (throw AgentException(
          kind: AgentErrorKind.unavailable,
          message: 'this server compacts no agents',
        ));
    await compactor.compactMember(member.id!, focus: focus);
    return '$name compacts at its turn\'s end, chat ${member.id}';
  }

  /// `ruddr agent role`: gives the caller's member [name] [role] (S133;
  /// AgentService.setRole), which its agent takes as it relaunches at its
  /// next idle moment, or as it resumes when paused. Returns the CLI's
  /// line, as `parser takes reviewer at its next idle moment, chat 18`, or
  /// `parser is in reviewer already, chat 18` for the role it runs in.
  ///
  /// Throws [AgentException]: `invalid` for a caller that's a member, or a
  /// role its project and you don't have; `notFound` for no member [name];
  /// and what AgentService.setRole throws.
  Future<String> role(String token, String name, String role) async {
    final caller = await _caller(token);
    if (caller.chat.coordinatorChatId != null) {
      throw _invalid('only your coordinator gives members a role');
    }
    final member = _memberNamed(caller.chat.id!, name);
    if (member == null) throw _notFound(name);
    await agents.setRole(member.id!, role, by: Asker.agent);
    return agents.rowOf(member.id!)?.takesRole == null
        ? '$name is in $role already, chat ${member.id}'
        : '$name takes $role at its next idle moment, chat ${member.id}';
  }

  /// `ruddr agent pick`: has the caller's member [name] run on [model], by
  /// its name in its agent's list (config/models.yaml), at [effort], each
  /// in any case (L702; [AgentService.asWritten]), or
  /// with none given at the effort it's picked for or runs at (L213), or
  /// at none for a model that takes none (S324). It goes through [picks],
  /// as the owner's pick on its card does: an idle agent switches at once,
  /// a working one at its turn's end, a paused one at its resume, and
  /// every resume keeps it. Returns the CLI's line, as `reviewer runs on
  /// sol · xhigh from its next idle moment, chat 18`, its model alone for
  /// one that takes no effort.
  ///
  /// Throws [AgentException]: `invalid` for a caller that's a member, or a
  /// member whose effort isn't known and none given; `notFound` for no
  /// member [name]; and what [Picks.pick] throws, `invalid` for a model or
  /// effort its agent's lists don't have, naming the lists.
  Future<String> pick(
    String token,
    String name,
    String model, {
    String? effort,
  }) async {
    final caller = await _caller(token);
    if (caller.chat.coordinatorChatId != null) {
      throw _invalid('only your coordinator picks what members run on');
    }
    final member = _memberNamed(caller.chat.id!, name);
    if (member == null) throw _notFound(name);
    final chatId = member.id!;
    final on = await agents.asWritten(
      member.agentKind,
      model: model,
      effort: effort,
    );
    final named = on.model!;
    final takesNone =
        agents.models?.takesNoEffort(member.agentKind, named) ?? false;
    // At the effort it runs at, once that's read (S987).
    if (on.effort == null && !takesNone) await agents.ranOnRead(chatId);
    final at =
        on.effort ??
        (takesNone ? noEffort : null) ??
        agents.pickWaiting(chatId)?.effort ??
        agents.runsOnOf(chatId)?.effort;
    if (at == null) {
      throw _invalid('$name runs at no effort known yet: give its effort');
    }
    final picks = this.picks;
    if (picks == null) throw _invalid('this server takes no picks');
    await picks.pick(chatId, model: named, effort: at, by: Asker.agent);
    return '$name runs on ${runsOnWords(named, at)} from its next idle '
        'moment, chat $chatId';
  }

  /// `ruddr agent pick --subscription`: moves the caller's member [name]
  /// to [subscription], by its name as Machine lists it, at its next rest
  /// (S221; subscriptions.md, Pin a subscription: "A team member's
  /// subscription is the coordinator's to move"), through the same pick
  /// as the owner's on its card ([AgentService.pickSubscription]), its
  /// line saying it was the coordinator's. Returns the CLI's line, as
  /// `reviewer moves to Second at its next rest, chat 18`.
  ///
  /// Throws [AgentException]: `invalid` for a caller that's a member;
  /// `notFound` for no member [name], or no subscription so named, naming
  /// those there are; and what [AgentService.pickSubscription] throws,
  /// `invalid` for one with no week left, with when it resets, and for a
  /// member the owner pinned elsewhere (S777).
  Future<String> pickSubscription(
    String token,
    String name,
    String subscription,
  ) async {
    final member = await _memberPicked(token, name);
    final id = _subscriptionNamed(subscription, member);
    await agents.pickSubscription(member.id!, id, by: coordinatorBy);
    return '$name moves to $subscription at its next rest, chat ${member.id}';
  }

  /// `ruddr agent pick --subscription --pin` (S777): moves the caller's
  /// member [name] to [subscription] as [pickSubscription] does, and pins
  /// it there, as the owner's pin on its card does: each of that one's
  /// limits waits for its reset, and no rule moves it. One there already is
  /// only pinned. Returns the CLI's line, as `reviewer moves to Second at
  /// its next rest, pinned there, chat 18`, `reviewer is pinned to Second,
  /// chat 18`, or, where the owner's own pin holds it there and stays
  /// theirs, `reviewer is pinned to Second already, by the owner, chat 18`.
  ///
  /// Throws [AgentException]: what [pickSubscription] throws, and `invalid`
  /// for a member whose coordinator's pin the owner took off, which only
  /// they pin again.
  Future<String> pinSubscription(
    String token,
    String name,
    String subscription,
  ) async {
    final member = await _memberPicked(token, name);
    final chatId = member.id!;
    final id = _subscriptionNamed(subscription, member);
    await agents.pickSubscription(chatId, id, by: coordinatorBy, pin: true);
    if (agents.subscriptionPickOf(chatId) != null) {
      return '$name moves to $subscription at its next rest, pinned there, '
          'chat $chatId';
    }
    final theirs = agents.chat(chatId)?.pinnedBy == null;
    return '$name is pinned to $subscription'
        '${theirs ? ' already, by the owner' : ''}, chat $chatId';
  }

  /// `ruddr agent pick --no-pin` (S777): unpins the caller's member [name]
  /// from the subscription it's pinned to, moving nothing: the rules decide
  /// for it again. Returns the CLI's line, as `reviewer is unpinned from
  /// Second, chat 18`, or `reviewer has no pin, chat 18`.
  ///
  /// Throws [AgentException]: `invalid` for a caller that's a member, and
  /// for the owner's own pin, which only they take off; `notFound` for no
  /// member [name].
  Future<String> unpinSubscription(String token, String name) async {
    final chatId = (await _memberPicked(token, name)).id!;
    if (agents.chat(chatId)?.pinnedAt == null) {
      return '$name has no pin, chat $chatId';
    }
    final from =
        agents.subscriptionPickOf(chatId) ?? agents.subscriptionNameOf(chatId);
    await agents.pinSubscription(chatId, pinned: false, by: coordinatorBy);
    return '$name is unpinned from $from, chat $chatId';
  }

  /// The caller's member [name], for its coordinator to pick what it runs
  /// on; refused to a member.
  Future<Chat> _memberPicked(String token, String name) async {
    final caller = await _caller(token);
    if (caller.chat.coordinatorChatId != null) {
      throw _invalid('only your coordinator picks what members run on');
    }
    return _memberNamed(caller.chat.id!, name) ?? (throw _notFound(name));
  }

  /// The id of [subscription], by its name as Machine lists it, among
  /// [member]'s own agent's (S319), null for Main's; refused, naming those
  /// there are, for no such one.
  int? _subscriptionNamed(String subscription, Chat member) {
    final others =
        agents.subscriptions?.of(member.agentKind) ??
        const <AgentSubscription>[];
    if (subscription == Subscriptions.main) return null;
    final named = others.where((other) => other.name == subscription);
    if (named.isEmpty) {
      final names = [Subscriptions.main, for (final o in others) o.name];
      throw _notFound(
        subscription,
        why: 'no subscription $subscription: there are ${names.join(', ')}',
      );
    }
    return named.single.id;
  }

  /// `ruddr agent pick --agent`: moves the caller's member [name] to
  /// [agent], by its kind's name, `codex`, with its next message (S650;
  /// other-agents.md, *A chat moves to another agent*), as the owner's pick
  /// on its card does ([AgentService.pickAgent]), in the role it has: its
  /// unit, its lane and its reviewer stay. A [model] or an [effort] left
  /// out is the server's: what that agent kept when the member had it,
  /// else what a new chat of it starts on, unnamed while nobody knows it.
  /// Its own agent takes the pick back. Picked while the member is on its way
  /// to another agent, it goes there instead, or stays with the one it was
  /// leaving (S746). Returns the CLI's line, as
  /// `reviewer moves to Codex · sol · high with its next message, chat 18`,
  /// `reviewer moves to Codex · sol · high instead, chat 18` or `reviewer
  /// stays with Claude, chat 18`.
  ///
  /// Throws [AgentException]: `invalid` for a caller that's a member, an
  /// agent Ruddr runs none of, or a model or an effort its lists don't
  /// have; `notFound` for no member [name]; and what
  /// [AgentService.pickAgent] throws, `invalid` for a member the owner
  /// pinned to a subscription (S780).
  Future<String> pickAgent(
    String token,
    String name,
    String agent, {
    String? model,
    String? effort,
  }) async {
    final caller = await _caller(token);
    if (caller.chat.coordinatorChatId != null) {
      throw _invalid('only your coordinator picks what members run on');
    }
    final member = _memberNamed(caller.chat.id!, name);
    if (member == null) throw _notFound(name);
    final chatId = member.id!;
    final coming = agents.recordOf(chatId)?.stillMoving;
    final kind = AgentKind.values
        .where((each) => each.name == agent && each != AgentKind.unknown)
        .firstOrNull;
    if (kind == null) {
      final kinds = [
        for (final each in AgentKind.values)
          if (each != AgentKind.unknown) each.name,
      ];
      throw _invalid('no agent $agent: there are ${kinds.join(', ')}');
    }
    final asked = await agents.asWritten(kind, model: model, effort: effort);
    await agents.pickAgent(
      chatId,
      NextAgent(
        agentKind: kind,
        model: asked.model,
        effort: asked.effort,
        role: member.role,
      ),
      by: Asker.agent,
    );
    final next = agents.nextAgentOf(chatId);
    if (next == null || kind == coming?.left) {
      final stays = coming == null || kind == coming.left;
      return '$name ${stays ? 'stays with' : 'moves to'} '
          '${AgentService.programNameOf(kind)}, chat $chatId';
    }
    // What it names of the two, each as far as it's known (A526).
    final on = [
      AgentService.programNameOf(kind),
      if (next.runsOn case final on?)
        runsOnWords(on.model, on.effort)
      else ...[
        ?next.model,
        ?next.effort,
      ],
    ].join(' · ');
    return '$name moves to $on '
        '${coming == null ? 'with its next message' : 'instead'}, '
        'chat $chatId';
  }

  /// Who a coordinator's pick for its member was by, as its line names it.
  static const coordinatorBy = 'coordinator';

  /// Starts [template]'s team in [cwd] (S101; agents.md, Templates), as
  /// New team does: its coordinator, then each member as its member, all
  /// idle, each in its role, on its role's agent, model and effort unless
  /// the template gives its own, and one whose agent isn't on this machine on
  /// one that is, on that one's own (A652; [AgentsHere.on]). A member is
  /// named as the template names
  /// it, else after its role, numbered when taken (`implementer-2`). The
  /// roles are the project's own that holds [cwd] when it has them, else
  /// yours, each read before anything starts. Each chat takes the face its
  /// agent's [TeamTemplateAgent.avatarSeed] gives, the one New team's sheet
  /// showed it with, and the coordinator's chat [name] (S108), as a session
  /// coming in takes its own (S100); without them, a drawn face, and the
  /// name its agent gives it. Returns the coordinator's agent; the rest go on
  /// past a member that doesn't start, which its coordinator is told, with
  /// why ([notStarted]; L698).
  ///
  /// Throws [AgentException] `invalid` for a folder of a chat in no
  /// project (S353), a coordinator with neither a
  /// role nor an agent, a member's name that isn't an hc name, or is
  /// `coordinator` or taken in the template, a role there's none of; and
  /// what the coordinator's launch throws.
  Future<AgentView> startTeam(
    String cwd,
    TeamTemplate template, {
    String? name,
  }) async {
    await agents.untilRead();
    // A team runs in a project (S353; agents.md, *A team runs in a
    // project*), as New team in a chat in no project would start one in
    // that chat's folder.
    if (agents.folderInNoProject(cwd)) {
      throw _invalid(
        '$cwd is a folder of a chat in no project, and a team runs in a '
        'project: start it in one',
      );
    }
    final roles = agents.roles;
    if (roles == null) throw _invalid('this server keeps no roles');
    final project = await agents.templatesFor(cwd);
    final lead = template.coordinator;
    if (lead.role case final role?) await roles.read(role, project: project);
    final leadKind = await roles.agentOf(lead, project: project);
    if (leadKind == null) {
      throw _invalid(
        'the coordinator runs on $agentNames: give it a role '
        'or an agent',
      );
    }
    await agents.here?.look?.call();
    // What an agent named [kind] starts on here, with the template's model and
    // effort where that's its own agent.
    ({AgentKind kind, String? model, String? effort}) onHere(
      AgentKind kind,
      TeamTemplateAgent agent,
    ) => switch (agents.here?.on(kind)) {
      final other? when other != kind => (
        kind: other,
        model: null,
        effort: null,
      ),
      _ => (kind: kind, model: agent.model, effort: agent.effort),
    };
    // Each member's name, and its role read, before anything starts.
    final taken = <String>{};
    final members =
        <({String name, AgentKind kind, TeamTemplateAgent agent})>[];
    for (final member in template.members) {
      final role = member.role;
      if (role == null) throw _invalid('each member has a role');
      // Whatever agent it's given: one whose role's file is gone would have
      // the team start without it (A569).
      await roles.read(role, project: project);
      final given = member.name;
      if (given != null) {
        _checkName(given);
        if (taken.contains(given)) {
          throw _invalid('$given is in the template twice: name another');
        }
      }
      final name = given ?? _numbered(role, {...taken, ..._namedIn(template)});
      taken.add(name);
      members.add((
        name: name,
        kind: (await roles.agentOf(member, project: project))!,
        agent: member,
      ));
    }
    final leadOn = onHere(leadKind, lead);
    final coordinator = await agents.launch(
      LaunchRequest(
        kind: leadOn.kind,
        cwd: cwd,
        role: lead.role,
        model: leadOn.model,
        effort: leadOn.effort,
        avatarSeed: lead.avatarSeed,
        name: name,
      ),
    );
    for (final (:name, :kind, :agent) in members) {
      final on = onHere(kind, agent);
      try {
        await agents.launchMember(
          LaunchRequest(
            kind: on.kind,
            cwd: cwd,
            role: agent.role,
            model: on.model,
            effort: on.effort,
            avatarSeed: agent.avatarSeed,
          ),
          coordinatorChatId: coordinator.chatId,
          name: name,
          parent: coordinator.id,
        );
      } on Object catch (error) {
        _log(
          'could not start $name in chat ${coordinator.chatId}\'s team: '
          '$error',
        );
        // One whose launch hc didn't answer keeps its chat: hc may have run
        // it, and its record says how it ends.
        if (_memberNamed(coordinator.chatId, name) != null) continue;
        notStarted.tell(
          coordinator.chatId,
          name: name,
          role: agent.role!,
          why: error is AgentException ? error.message : '$error',
        );
      }
    }
    return coordinator;
  }

  /// The names [template] gives its members, and `coordinator`.
  static Set<String> _namedIn(TeamTemplate template) => {
    coordinator,
    for (final member in template.members) ?member.name,
  };

  /// Chat [coordinatorChatId]'s team as a template named [name] (S101;
  /// agents.md, Save as a template): its coordinator's role and what it
  /// runs on, then each member that hasn't ended, with a role, by its name,
  /// its role and what it runs on, oldest first.
  ///
  /// Throws [AgentException]: `notFound` for no such chat; `invalid` for a
  /// member's chat.
  Future<TeamTemplate> templateOf(int coordinatorChatId, String name) async {
    await agents.untilRead();
    final lead = agents.chat(coordinatorChatId);
    if (lead == null) {
      throw AgentException(
        kind: AgentErrorKind.notFound,
        message: 'no chat $coordinatorChatId',
      );
    }
    if (lead.coordinatorChatId != null) {
      throw refusal(
        AgentErrorKind.invalid,
        'chat $coordinatorChatId is a member of chat '
        '${lead.coordinatorChatId}\'s team: save that one',
        says: 'This chat is in a team. Save its coordinator\'s team instead.',
      );
    }
    // What each runs on, once that's read (S987).
    await Future.wait([
      agents.ranOnRead(coordinatorChatId),
      for (final member in membersOf(coordinatorChatId))
        agents.ranOnRead(member.id!),
    ]);
    TeamTemplateAgent agentOf(Chat chat, {String? name}) {
      final runs = agents.runsOnOf(chat.id!);
      return TeamTemplateAgent(
        name: name,
        role: chat.role,
        agent: chat.agentKind,
        model: runs?.model ?? chat.model,
        effort: runs?.effort ?? chat.effort,
      );
    }

    return TeamTemplate(
      name: name,
      coordinator: agentOf(agents.chat(coordinatorChatId) ?? lead),
      members: [
        for (final member in membersOf(
          coordinatorChatId,
        )..sort((a, b) => a.id!.compareTo(b.id!)))
          if (agents.recordOf(member.id!)?.endedAt == null &&
              member.role != null)
            agentOf(member, name: member.memberName),
      ],
      about: '',
    );
  }

  /// The project's folder of [chat], whose own roles a member it starts
  /// takes (S101); null for none.
  Future<String?> _templatesOf(Chat chat) async {
    final project = chat.projectId;
    return project == null ? null : agents.templatesOf(project);
  }

  /// The worktree of [branch] beside the caller's repository, made when
  /// missing ([Worktrees.add]).
  Future<String> addWorktree(String token, String branch) async {
    final caller = await _caller(token);
    return worktrees.add(caller.chat.cwd, branch);
  }

  /// The chat a team line of [chatId]'s names (§19), from the chat its
  /// call printed it acted on, [printed]: for a start
  /// ([ChatItemKind.startedAgent]) or a fresh start
  /// ([ChatItemKind.freshAgent]; S178), a member of [chatId]'s; for a send
  /// ([ChatItemKind.toAgent]), one of [chatId]'s team, its coordinator
  /// too, but not [chatId] itself. Null for any other chat.
  int? lineTarget(int chatId, ChatItemKind kind, int printed) {
    final chat = agents.chat(chatId);
    final target = agents.chat(printed);
    if (chat == null || target == null || printed == chatId) return null;
    final team = chat.coordinatorChatId ?? chatId;
    final inTeam = switch (kind) {
      ChatItemKind.startedAgent ||
      ChatItemKind.freshAgent => target.coordinatorChatId == chatId,
      ChatItemKind.toAgent =>
        target.coordinatorChatId == team || printed == team,
      _ => false,
    };
    return inTeam ? printed : null;
  }

  /// The caller of another verb of the agents' CLI, such as `ruddr
  /// decision`, as this team's own calls find it ([_caller]). Throws
  /// [AgentException] `unauthorized` for a [token] of no live chat.
  Future<Chat> callerOf(String token) async => (await _caller(token)).chat;

  /// The chat one of whose launches [token] was given to, while its agent
  /// is live, and that agent: an ended chat's agent never runs, so its
  /// tokens work no more (§20).
  Future<({Chat chat, AgentView agent})> _caller(String token) async {
    if (token.isEmpty) throw _unauthorized();
    await agents.untilRead();
    final chat = agents.chatOfToken(token);
    if (chat == null) throw _unauthorized();
    final agent = agents.agentOf(chat.id!);
    if (agent == null || !agent.live) throw _unauthorized();
    return (chat: chat, agent: agent);
  }

  /// The chat [name] names for [caller], as `agent send` reaches it: the
  /// team's member, sibling or coordinator so named ([chatNamed]), or any
  /// chat by its number, as `chat:5` (S68); for `ruddr wake rest` too
  /// (S157).
  ///
  /// Throws [AgentException] `notFound` for a name no one in the team has,
  /// or a number no chat has; `invalid` for the caller's own.
  Chat chatReached(Chat caller, String name) => switch (chatNumberOf(name)) {
    final number? => _chatNumbered(caller, name, number),
    null => _resolve(caller, name),
  };

  /// The chat of [caller]'s team named [name], as `agent send` finds it,
  /// for another verb of the agents' CLI, such as `ruddr state set --who`.
  /// Throws [AgentException] `notFound` for a name no one in the team has,
  /// `invalid` for the caller's own.
  Chat chatNamed(Chat caller, String name) => _resolve(caller, name);

  /// The chat of [caller]'s team named [name]: its coordinator for
  /// `coordinator`, else its member or sibling, the newest of that name.
  Chat _resolve(Chat caller, String name) {
    final coordinatorId = caller.coordinatorChatId;
    if (name == coordinator) {
      final chat = coordinatorId == null ? null : agents.chat(coordinatorId);
      if (chat == null) {
        throw _notFound(name, why: 'you have no coordinator: you are one');
      }
      return chat;
    }
    if (caller.memberName == name) throw _invalid('$name is you');
    return _memberNamed(coordinatorId ?? caller.id!, name) ??
        (throw _notFound(name));
  }

  /// The chat [number], which [caller] names [name], as `chat:5`: any chat
  /// of the owner's but the caller's own (S68).
  Chat _chatNumbered(Chat caller, String name, int number) {
    if (number == caller.id) throw _invalid('$name is you');
    return agents.chat(number) ??
        (throw _notFound(name, why: 'no chat $number'));
  }

  /// [team]'s member named [name], the newest, live ones first; of those
  /// [among] takes, when given.
  Chat? _memberNamed(
    int team,
    String name, {
    bool Function(Chat member)? among,
  }) {
    final named = _oldestFirst([
      for (final member in agents.membersNamed(team, name))
        if (among?.call(member) ?? true) member,
    ]);
    return named
            .where((member) => agents.recordOf(member.id!)?.endedAt == null)
            .lastOrNull ??
        named.lastOrNull;
  }

  /// [team]'s members, the oldest first.
  List<Chat> membersOf(int team) => _oldestFirst(agents.membersOf(team));

  static List<Chat> _oldestFirst(List<Chat> chats) =>
      chats..sort((a, b) => a.createdAt.compareTo(b.createdAt));

  /// [team]'s members, the newest of each name, the oldest first.
  List<Chat> _newestByName(int team) {
    final byName = <String, Chat>{};
    for (final member in membersOf(team)) {
      byName.remove(member.memberName);
      byName[member.memberName!] = member;
    }
    return byName.values.toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
  }

  /// The names [team] holds: its members' that [_holds], the starts
  /// pending, and `coordinator`.
  Set<String> _takenIn(int team) => {
    coordinator,
    for (final member in membersOf(team))
      if (_holds(member)) ?member.memberName,
    ...?_starting[team],
  };

  /// Whether [member] holds its name in its team: its chat hasn't ended,
  /// or its terminal never came, since hc may still run a start whose
  /// answer it lost (S11): that name is free once its fate is known.
  bool _holds(Chat member) {
    final row = agents.rowOf(member.id!);
    return row == null || row.endedAt == null || row.hcAddress == null;
  }

  /// Takes [team]'s other chats named [name] out of it, now that chat
  /// [keep] has the name (S256): a name is one chat's in its team, so a
  /// send, a unit and the team's strip reach that one alone. Each that
  /// ended, whose name was free ([_holds]), goes to Archived as Archive
  /// takes it there, then leaves the team as Detach takes it out
  /// ([AgentService.detach]), its history and session kept, so it can be
  /// reopened from Archived. In that order, one a stop cuts short is
  /// still in the team, where the next start's [settleNames] finds it. One
  /// that can't is logged, and stays.
  Future<void> _leaveName(int team, String name, {required int keep}) async {
    for (final member in membersOf(team)) {
      if (member.memberName != name || member.id == keep || _holds(member)) {
        continue;
      }
      final chatId = member.id!;
      try {
        // One archived already stays so.
        if (await agents.ask(chatId, const Archive()) case Refused(
          :final reason,
          kind: != Refusal.shares,
        )) {
          _log('chat $chatId stays in chat $team\'s team: $reason');
          continue;
        }
        await agents.detach(chatId);
        _log(
          'chat $chatId left chat $team\'s team for Archived: '
          '$name is chat $keep\'s',
        );
      } on Object catch (error) {
        _log('could not take chat $chatId out of chat $team\'s team: $error');
      }
    }
  }

  /// Renames member chat [chatId] of coordinator chat [teamId]'s team
  /// [name] by [rename] (S525), as a start under that name takes it
  /// (`agent start --name`): a name of 1 to 32 of a-z 0-9 - _, that no
  /// other member of the team holds ([_holds]), nor one starting, nor the
  /// coordinator, held for it from here until [rename] is done. A chat's
  /// renames go one at a time, each given the name the one before it left
  /// it, [rename]'s `from`, read once the one before it is done. Once
  /// [rename] is done, the members that ended under [name] leave the team
  /// for Archived ([_leaveName]), as a start's join takes them out.
  /// Returns the name it went by, or null for one that went by [name]
  /// already.
  ///
  /// Throws [AgentException]: `notFound` for a chat that isn't a member of
  /// that team; `invalid` for a name that isn't one, or one the team
  /// holds, saying who holds it.
  Future<String?> renameMember(
    int chatId,
    int teamId,
    String name,
    Future<void> Function(String from) rename,
  ) => _renames.run(chatId, () async {
    final member = agents.chat(chatId);
    final from = member?.memberName;
    if (member == null || member.coordinatorChatId != teamId || from == null) {
      throw _notFound(
        'chat $chatId',
        why: 'chat $chatId is no member of your team',
      );
    }
    if (from == name) return null;
    _checkName(name);
    // From here to the reservation nothing is awaited: a start under the
    // name meanwhile finds it taken.
    if (name == coordinator) {
      throw _invalid('$name is your team\'s coordinator: name another');
    }
    if (_starting[teamId]?.contains(name) ?? false) {
      throw _invalid('$name is starting in your team: name another');
    }
    for (final holder in membersOf(teamId)) {
      if (holder.id != chatId && holder.memberName == name && _holds(holder)) {
        throw _invalid(
          '$name is chat ${holder.id}\'s in your team: name another',
        );
      }
    }
    final starting = _starting[teamId] ??= {};
    starting.add(name);
    try {
      await rename(from);
    } finally {
      starting.remove(name);
      if (starting.isEmpty) {
        _starting.remove(teamId);
        _settled.remove(teamId)?.complete();
      }
    }
    await _leaveName(teamId, name, keep: chatId);
    return from;
  });

  /// Keeps each name of each team one chat's (S256): a member takes its
  /// name from the members that ended under it ([_leaveName]) once a
  /// launch of its record joins, as hc answers it (SPEC §8.5; [Launched]),
  /// whichever way it came: a start, a bring-in or a drop, a launch whose
  /// answer hc lost and later told, or a bring-in a restart took up; or as it
  /// comes in at rest, with no launch to join ([_tookName]; S944). One
  /// whose agent never joined, as one refused, one that ended before hc's
  /// answer or one waiting where it runs, takes nothing, and
  /// the member that held the name keeps its place. And once, as the
  /// server starts, a team from before that holds a name twice keeps it
  /// with the member [_memberNamed] finds among those that ran ([_ran]).
  /// It acts once the server's state is whole ([AgentService.ready]), hc's
  /// first snapshot in, however late.
  Future<void> settleNames() async {
    _joins ??= agents.followWhole(agents.moved, _onMoved);
    try {
      await agents.ready;
    } on Object catch (error) {
      // Stopped first.
      _log('could not settle the teams\' names: $error');
      return;
    }
    final teams = {
      for (final chat in agents.chats.values) ?chat.coordinatorChatId,
    };
    for (final team in teams) {
      final names = {for (final member in membersOf(team)) ?member.memberName};
      for (final name in names) {
        if (_memberNamed(team, name, among: _ran) case final kept?) {
          await _leaveName(team, name, keep: kept.id!);
        }
      }
    }
  }

  /// The moves [settleNames] follows for each member's join.
  StreamSubscription<AgentMovedEvent>? _joins;

  /// A launch of a member's record joined, its terminal live where it had
  /// none: the member takes its name ([settleNames]). hc's report of a
  /// terminal alone never does.
  void _onMoved(AgentMovedEvent event) {
    if (event.move is! Launched ||
        event.before.liveTerminal != null ||
        event.moved.record.liveTerminal == null) {
      return;
    }
    final chat = agents.chat(event.chatId);
    final team = chat?.coordinatorChatId;
    final name = chat?.memberName;
    if (team == null || name == null) return;
    unawaited(_leaveName(team, name, keep: event.chatId));
  }

  /// [team]'s member [name], chat [chatId], takes that name as its session
  /// came in at rest (S944): no launch of it joins to tell so ([_onMoved]).
  Future<void> _tookName(int team, String name, int chatId) async {
    if (agents.asleep(chatId)) await _leaveName(team, name, keep: chatId);
  }

  /// Whether [member]'s agent ran: its record holds a terminal, as a join
  /// gives it and a pause or an end keeps it; or it ran where its session came
  /// in from, at rest here since (S944). One whose agent never joined has
  /// none, and hc's report alone gives none.
  bool _ran(Chat member) => switch (agents.recordOf(member.id!)) {
    final record? => record.hadTerminal || record.cameAtRest,
    null => false,
  };

  /// [role], else `role-2`, `role-3`…, the first not [taken], within hc's
  /// 32 characters.
  static String _numbered(String role, Set<String> taken) {
    if (!taken.contains(role)) return role;
    for (var n = 2; ; n++) {
      final suffix = '-$n';
      final stem = role.length + suffix.length > 32
          ? role.substring(0, 32 - suffix.length)
          : role;
      final name = '$stem$suffix';
      if (!taken.contains(name)) return name;
    }
  }

  static void _checkName(String name) {
    if (!Roles.namePattern.hasMatch(name)) {
      throw _invalid('a name is 1 to 32 of a-z 0-9 - _, not $name');
    }
  }

  /// [chat]'s member as `ls` shows it, its state as [standOf] says.
  Future<TeamMemberView> _viewOf(Chat chat, String name) async {
    final status = agents.agentOf(chat.id!)?.status;
    final state = standOf(chat);
    // What it runs on, where there is more than one to run on, as its
    // card's row shows it (S777).
    final chooses =
        state != 'ended' &&
        (agents.subscriptions?.of(chat.agentKind).isNotEmpty ?? false);
    final on = chooses ? agents.subscriptionNameOf(chat.id!) : null;
    // One paused goes on with the one picked for it: [on] is that one.
    final next = chooses ? agents.subscriptionPickOf(chat.id!) : null;
    return TeamMemberView(
      name: name,
      chatId: chat.id!,
      role: chat.role,
      agentKind: chat.agentKind,
      state: state,
      message: switch (state) {
        'ended' || 'paused' => null,
        'stopped' =>
          await agents.whyNotBack(chat.id!) ?? noStatusWords(agents.startLimit),
        'starting' => _startWords(chat.id!),
        _ => status?.message,
      },
      roleFile: await _roleFileShown(chat),
      subscription: on,
      subscriptionPick: next == on ? null : next,
      pinnedAt: chooses ? chat.pinnedAt : null,
      pinnedBy: chooses ? chat.pinnedBy : null,
    );
  }

  /// How long chat [chatId]'s agent has been starting, as `agent ls` says it
  /// once it's more than a moment (S677): `for 45s`.
  String? _startWords(int chatId) {
    final lasted = agents.startingForOf(chatId);
    return lasted == null || lasted < const Duration(seconds: 5)
        ? null
        : 'for ${saidDuration(lasted)}';
  }

  /// How [chat]'s agent stands, as `agent ls` and `chat ls` (S358) say
  /// it: paused or ended as its record has it (S344, S169), or ended once
  /// hc says its terminal exited; else hc's word on it, starting before
  /// its first, and stopped once hc told nothing of its start for as long
  /// as one is given, as its row says (S604, S677), or as it couldn't come
  /// back (S770).
  String standOf(Chat chat) {
    final agent = agents.agentOf(chat.id!);
    final record = agents.recordOf(chat.id!);
    final status = agent?.status;
    // Its program ended as it was to come back (S770).
    if (record?.endedComingBack ?? false) return 'stopped';
    // At rest with no process, it reads as it did before (S783).
    if (record?.asleep ?? false) return 'idle';
    if (record?.stand is Paused) return 'paused';
    if (record?.endedAt != null || (agent != null && !agent.live)) {
      return 'ended';
    }
    if (status == null) {
      return agents.stopOf(chat.id!) == AgentStop.noStatus
          ? 'stopped'
          : 'starting';
    }
    return status.state == AgentState.unknown ? status.word : status.state.name;
  }

  /// [chat]'s role's file as `ruddr agent ls` names it (agents-cli/p1 2),
  /// the one its launch reads; null with no role, or one whose file can't
  /// be read, which is logged.
  Future<String?> _roleFileShown(Chat chat) async {
    try {
      final role = (await agents.roleFileOf(chat))?.role;
      return role == null
          ? null
          : Roles.shownPath(role.place ?? TemplatePlace.yours, role.name);
    } on AgentException catch (error) {
      _log('chat ${chat.id}\'s role file: ${error.message}');
      return null;
    }
  }

  static AgentException _invalid(String message) =>
      AgentException(kind: AgentErrorKind.invalid, message: message);

  static AgentException _notFound(String name, {String? why}) => AgentException(
    kind: AgentErrorKind.notFound,
    message: why ?? 'no $name in your team',
  );

  static AgentException _unauthorized() => AgentException(
    kind: AgentErrorKind.unauthorized,
    message:
        'this call carries no token of a live chat: only an agent the app '
        'started can call',
  );
}
