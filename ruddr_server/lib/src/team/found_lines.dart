import '../agents/agent_programs.dart' show programOf;
import '../generated/protocol.dart';

/// What `ruddr agent found` prints (S565; agents.md, *A coordinator brings
/// in its project's sessions on your ask*): the caller's project's Bring
/// in, a heading per repository, `<name> (<folder>)`, and under it a line
/// per session, `<id> · <agent> · <where> · <how it runs> · <title>`, its
/// agent by the name `--agent` takes and where it runs only when known;
/// for a caller in no project, that it lists none, and why.
String foundLines({
  required bool inProject,
  required List<FoundRepository> repositories,
}) {
  if (!inProject) {
    return 'no sessions: you run in no project, and only a project\'s '
        'sessions come in';
  }
  if (repositories.isEmpty) {
    return 'no sessions: your project\'s Bring in lists none';
  }
  return [
    for (final repository in repositories) ...[
      '${repository.name} (${repository.folder})',
      for (final agent in repository.agents) '  ${_sessionLine(agent)}',
    ],
  ].join('\n');
}

/// [agent]'s line in [foundLines].
String _sessionLine(FoundAgent agent) => [
  agent.session,
  agent.kind.name,
  ?_whereOf(agent),
  switch (agent.state) {
    SessionState.runningIdle => 'idle',
    SessionState.runningBusy => 'busy',
    SessionState.open => 'open elsewhere',
    SessionState.notRunning => 'not running',
    SessionState.unknown => 'unknown',
  },
  agent.title ?? 'no title',
].join(' · ');

/// Where [agent] runs, or Orca keeps it, as Bring in's row names it: by
/// its place's name when one is known, as `Orca: radar`; none when it
/// runs nowhere the server can tell.
String? _whereOf(FoundAgent agent) {
  final named = agent.placeName;
  return switch (agent.where ?? agent.place) {
    FoundPlace.herdr => named == null ? 'herdr' : 'herdr: $named',
    FoundPlace.orca => named == null ? 'Orca' : 'Orca: $named',
    FoundPlace.terminal => 'a terminal',
    FoundPlace.unknown || null => null,
    // Its agent's own desktop app: FoundPlace.desktop, or the place its
    // program names its app by from before S180 (AgentProgram.appPlace),
    // each by its agent's name, as its descriptor gives it.
    _ => '${programOf(agent.kind)?.name ?? agent.kind.name} Desktop',
  };
}

/// What `ruddr agent bring` prints (S565): [start] for the session told by
/// [shown], as `brought in <shown>, chat <id>`,
/// `<shown> is in already, chat <id>` or `replayed <shown>, chat <id>`,
/// and, after a `:`, how it's coming, or that it came in at rest
/// ([restsLine]).
String broughtLine(BringInStart start, String shown) {
  final chat = start.chatId;
  if (start.outcome == BringInOutcome.broughtIn && start.coming == null) {
    return restsLine(shown, chat);
  }
  final line = switch (start.outcome) {
    BringInOutcome.alreadyIn => '$shown is in already, chat $chat',
    BringInOutcome.replayed => 'replayed $shown, chat $chat',
    BringInOutcome.broughtIn ||
    BringInOutcome.unknown => 'brought in $shown, chat $chat',
  };
  final coming = switch (start.coming) {
    ComingIn.loading => 'loading',
    ComingIn.stopping => 'stopping it where it runs',
    ComingIn.afterTurn => 'once its turn there ends',
    ComingIn.onceClosed => 'once you close it there',
    ComingIn.afterCoordinator || ComingIn.unknown || null => null,
  };
  return coming == null ? line : '$line: $coming';
}

/// What `ruddr agent bring`, and `ruddr agent start --session`, print for a
/// session that ran nowhere (S944): [name]'s chat [chatId] has its history,
/// its agent yet to start.
String restsLine(String name, int chatId) =>
    'brought in $name, chat $chatId: at rest until its first message';
