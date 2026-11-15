import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/role.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

import 'app.dart';
import 'fixtures.dart';

/// Design page 17's roles and team templates (agents.md, *Templates*; A
/// team, Roles and teams): herdr's own reviewer, on Codex astra at xhigh,
/// in place of yours; yours everywhere, coordinator, implementer, reviewer
/// and navigator; herdr's Build team of seven and your Small team of
/// three; and Design pages' two reviewers, who run in herdr's reviewer.
/// The names and what each runs on are the page's.
abstract final class TemplatesPage {
  /// herdr's own roles' folder, in its repository.
  static final herdrRoles = '${Projects.herdr.folder}/.agents/roles';

  /// Your roles' folder, in Ruddr's.
  static const yourRoles = '${FakeBackend.ruddrFolder}/roles';

  /// herdr's own reviewer, as the page draws it.
  static final reviewer = Role(
    name: 'reviewer',
    agent: AgentKind.codex,
    model: 'astra',
    effort: 'xhigh',
    place: TemplatePlace.project,
    path: '$herdrRoles/reviewer.md',
  );

  /// Its instructions, the page's.
  static const reviewerBody =
      '# Reviewer\n'
      '\n'
      'You review a unit’s patch against its brief, in the worktree it’s '
      'staged in.\n'
      'Findings, not rewrites: each blocker with its file and line, how it '
      'fails,\n'
      'and the smallest repro you can give.\n'
      '\n'
      'From a unit’s third review on, say for each blocker whether it '
      'repeats what\n'
      'an earlier round fixed.';

  /// Your roles everywhere.
  static const yours = [
    Role(
      name: 'coordinator',
      agent: AgentKind.claude,
      model: 'Opus',
      effort: 'max',
      place: TemplatePlace.yours,
      path: '$yourRoles/coordinator.md',
    ),
    Role(
      name: 'implementer',
      agent: AgentKind.claude,
      model: 'Opus',
      effort: 'high',
      place: TemplatePlace.yours,
      path: '$yourRoles/implementer.md',
    ),
    Role(
      name: 'navigator',
      agent: AgentKind.codex,
      model: 'terra',
      effort: 'high',
      place: TemplatePlace.yours,
      path: '$yourRoles/navigator.md',
    ),
    Role(
      name: 'reviewer',
      agent: AgentKind.codex,
      model: 'sol',
      effort: 'high',
      place: TemplatePlace.yours,
      path: '$yourRoles/reviewer.md',
    ),
  ];

  /// herdr's Build team: its coordinator and six members, each in its
  /// role, the implementers on what the page draws them on.
  static const buildTeam = TeamTemplate(
    name: 'build-team',
    coordinator: TeamAgent(role: 'coordinator'),
    members: [
      TeamAgent(
        name: 'app-implementer',
        role: 'implementer',
        model: 'Opus',
        effort: 'max',
      ),
      TeamAgent(
        name: 'server-implementer',
        role: 'implementer',
        model: 'Opus',
        effort: 'xhigh',
      ),
      TeamAgent(name: 'app-reviewer', role: 'reviewer'),
      TeamAgent(name: 'server-reviewer', role: 'reviewer'),
      TeamAgent(name: 'light-implementer', role: 'implementer'),
      TeamAgent(name: 'navigator', role: 'navigator'),
    ],
    about: 'The app and the server, each implemented and reviewed.',
  );

  /// Your Small team: a coordinator, an implementer and a reviewer.
  static const smallTeam = TeamTemplate(
    name: 'small-team',
    coordinator: TeamAgent(role: 'coordinator'),
    members: [
      TeamAgent(role: 'implementer'),
      TeamAgent(role: 'reviewer'),
    ],
  );

  /// Design pages' reviewers, who run in herdr's reviewer.
  static final appReviewer = _reviewer(
    id: 40,
    name: 'app-reviewer',
    seed: 'a3kd',
  );
  static final serverReviewer = _reviewer(
    id: 41,
    name: 'server-reviewer',
    seed: 'a6sr',
  );

  static Chat _reviewer({
    required int id,
    required String name,
    required String seed,
  }) => Chat(
    id: ChatId(id),
    name: name,
    project: Projects.herdr.name,
    projectId: Projects.herdr.id,
    palette: Projects.herdr.palette,
    folder: Projects.herdr.folder,
    kind: AgentKind.codex,
    seed: seed,
    latestAt: DateTime(2026, 11, 6, 14, 20),
    coordinator: ChatState.designPages.id,
    memberName: name,
    role: 'reviewer',
  );

  /// The page's chats: the shell's at rest, Design pages with its two
  /// reviewers.
  static final chats = [
    for (final chat in ChatState.atRest)
      chat.id == ChatState.designPages.id
          ? chat.copyWith(
              members: const [
                Member(chat: ChatId(40), name: 'app-reviewer'),
                Member(chat: ChatId(41), name: 'server-reviewer'),
              ],
            )
          : chat,
    appReviewer,
    serverReviewer,
  ];

  /// The page's backend: its chats, or [chats] when given, its roles and
  /// their instructions, and its team templates, herdr's with [herdrRoles]
  /// and [herdrTeams] after its own, Basalt upkeep's [serverpodRoles]
  /// and [bodies] for any of them, on the page's clock.
  static FakeBackend backend({
    List<Chat>? chats,
    List<Role> herdrRoles = const [],
    List<TeamTemplate> herdrTeams = const [],
    List<Role> serverpodRoles = const [],
    Map<String, String> bodies = const {},
  }) => FakeBackend(
    chats: chats ?? TemplatesPage.chats,
    roleFiles: yours,
    projectRoles: {
      Projects.herdr.id: [reviewer, ...herdrRoles],
      if (serverpodRoles.isNotEmpty) Projects.serverpod.id: serverpodRoles,
    },
    roleBodies: {reviewer.path!: reviewerBody, ...bodies},
    teamFiles: [
      smallTeam.copyWith(
        place: TemplatePlace.yours,
        path: '${FakeBackend.ruddrFolder}/teams/small-team.md',
      ),
    ],
    projectTeams: {
      Projects.herdr.id: [
        buildTeam.copyWith(
          place: TemplatePlace.project,
          path: '${Projects.herdr.folder}/.agents/teams/build-team.md',
        ),
        ...herdrTeams,
      ],
    },
    clock: drawingClock(AgentsPage.drawnAt),
  );
}

/// Design page 17's chats (agents.md, *A chat's menu*, *Archived chats*):
/// Triage, Basalt upkeep's Codex agent at rest, whose menu the page
/// opens; Retry backoff archived 10 minutes before the rows were drawn,
/// Probe Claude's resume the day before, and Brief, round 3 with its two
/// members 5 days before, the latest first; and the rail's other chats as
/// the shell's state has them. The names are the page's, the threads made
/// up.
abstract final class AgentsPage {
  /// When the page's rows were drawn, as the shell's state's are.
  static final drawnAt = ChatState.drawnAt;

  /// When Triage started fresh, and Retry backoff was archived: 10 minutes
  /// before.
  static final tenMinutesAgo = DateTime(2026, 11, 6, 14, 21);

  /// Triage, a Codex agent at rest in its terminal.
  static final triage = Chat(
    id: ChatState.triage.id,
    name: ChatState.triage.name,
    project: ChatState.triage.project,
    projectId: ChatState.triage.projectId,
    palette: ChatState.triage.palette,
    folder: ChatState.triage.folder,
    kind: AgentKind.codex,
    agentId: 't14',
    hadTerminal: true,
    latest: ChatState.triage.latest,
    latestAt: ChatState.triage.latestAt,
    seed: ChatState.triage.seed,
  );

  /// Triage's thread as the page draws it.
  static final triageThread = <ThreadItem>[
    AgentMessage(
      id: 'triage-1',
      at: DateTime(2026, 11, 6, 13, 52),
      messageId: 'triage-1',
      text:
          'Batch 3 of 4: 12 issues carded, each with its labels; nothing '
          'posted.',
    ),
    YourMessage(
      id: 'triage-2',
      at: DateTime(2026, 11, 6, 13, 53),
      text: 'Thanks, that closes batch 3.',
    ),
    AgentMessage(
      id: 'triage-3',
      at: DateTime(2026, 11, 6, 13, 55),
      messageId: 'triage-3',
      text: 'Its cards are on the Triage page. Batch 4 waits for you.',
    ),
  ];

  /// Retry backoff, archived 10 minutes ago, its agent paused with it.
  static final retryBackoff = Chat(
    id: const ChatId(30),
    name: 'Retry backoff',
    project: Projects.pebbleSync.name,
    projectId: Projects.pebbleSync.id,
    palette: Projects.pebbleSync.palette,
    folder: Projects.pebbleSync.folder,
    hadTerminal: true,
    pausedAt: tenMinutesAgo,
    archivedAt: tenMinutesAgo,
    latest: 'The backoff caps at 30 s; its test fails without it.',
    latestAt: DateTime(2026, 11, 6, 13, 43),
    seed: '252m',
  );

  /// Retry backoff's thread as the page draws it.
  static final retryBackoffThread = <ThreadItem>[
    AgentMessage(
      id: 'backoff-1',
      at: DateTime(2026, 11, 6, 13, 41),
      messageId: 'backoff-1',
      text: 'The backoff caps at 30 s now; its test fails without the cap.',
    ),
    YourMessage(
      id: 'backoff-2',
      at: DateTime(2026, 11, 6, 13, 42),
      text: "Good, that's all it needed.",
    ),
    AgentMessage(
      id: 'backoff-3',
      at: DateTime(2026, 11, 6, 13, 43),
      messageId: 'backoff-3',
      text: 'Nothing else is open here.',
    ),
  ];

  /// Probe Claude's resume, archived the day before.
  static final probe = Chat(
    id: const ChatId(31),
    name: "Probe Claude's resume",
    project: Projects.herdr.name,
    projectId: Projects.herdr.id,
    palette: Projects.herdr.palette,
    folder: Projects.herdr.folder,
    hadTerminal: true,
    pausedAt: DateTime(2026, 11, 5, 16, 10),
    archivedAt: DateTime(2026, 11, 5, 16, 10),
    latest: 'Resumed on its own model and effort.',
    latestAt: DateTime(2026, 11, 5, 16, 8),
    seed: 'a8pb',
  );

  /// Brief, round 3, archived 5 days before with its two members.
  static final brief = briefWith(const [
    Member(chat: ChatId(33), name: 'implementer'),
    Member(chat: ChatId(34), name: 'reviewer'),
  ]);

  /// Brief, round 3 as the coordinator of [members].
  static Chat briefWith(List<Member> members) => Chat(
    id: const ChatId(32),
    name: 'Brief, round 3',
    project: Projects.herdr.name,
    projectId: Projects.herdr.id,
    palette: Projects.herdr.palette,
    folder: Projects.herdr.folder,
    hadTerminal: true,
    pausedAt: DateTime(2026, 11, 1, 11),
    archivedAt: DateTime(2026, 11, 1, 11),
    latest: 'Round 3 settled; its 2 members archived with it.',
    latestAt: DateTime(2026, 11, 1, 10, 58),
    seed: 'a2rc',
    members: members,
  );

  /// Brief, round 3's two members, paused with it.
  static final briefImplementer = TeamState.member(
    id: 33,
    name: 'implementer',
    title: 'Round 3 notes',
    of: brief,
    kind: AgentKind.claude,
    seed: 'a9pe',
  ).copyWith(pausedAt: DateTime(2026, 11, 1, 11));
  static final briefReviewer = TeamState.member(
    id: 34,
    name: 'reviewer',
    title: 'Round 3 review',
    of: brief,
    kind: AgentKind.codex,
    seed: 'a3kd',
  ).copyWith(pausedAt: DateTime(2026, 11, 1, 11));

  /// The archived, the latest first.
  static final archived = [retryBackoff, probe, brief];

  /// Every chat as the page draws its rail: the shell's at rest, Triage
  /// its Codex agent, and the archived with Brief, round 3's members.
  static final chats = [
    for (final chat in ChatState.atRest) chat.id == triage.id ? triage : chat,
    ...archived,
    briefImplementer,
    briefReviewer,
  ];

  /// Every chat's thread the page draws.
  static final threads = {
    triage.id: triageThread,
    retryBackoff.id: retryBackoffThread,
  };

  /// The page's backend: its chats and threads, on the page's clock.
  static FakeBackend backend({List<Chat>? chats}) => FakeBackend(
    chats: chats ?? AgentsPage.chats,
    threads: threads,
    clock: drawingClock(drawnAt),
  );
}
