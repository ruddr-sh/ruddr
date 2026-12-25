import 'package:clock/clock.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/machine.dart';
import 'package:ruddr_flutter/src/model/pause_all.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

import 'fixtures.dart';
import 'pause_all_fixtures.dart';

/// Design page 119's agents (`design/shell/pause.html`), on a server that
/// stops each at its step (S699, S700): the shell page's 16 in 8 chats
/// ([PauseAllPage]), five of them each at work on its step, and 47 in 16,
/// made up, six of them at work.
abstract final class PauseStepsPage {
  /// When Pause all is pulled: 18:42.
  static final drawnAt = PauseAllPage.drawnAt;

  /// When the machine restarted on the page's `#desk-back`.
  static final restartedAt = DateTime(2026, 11, 6, 18, 51);

  /// Since when an agent is on a step that reads [seconds] as the sheet
  /// opens, once Pause all is held for its second.
  static DateTime reads(int seconds) =>
      drawnAt.add(Duration(seconds: 1 - seconds));

  /// A command, [line], since when it [reads].
  static LiveStep runs(String line, {required int reads}) => StepCall(
    ToolCall(
      id: line,
      at: PauseStepsPage.reads(reads),
      name: 'Bash',
      kind: ToolKind.run,
      summary: line,
      summaryCode: true,
      running: true,
    ),
    since: PauseStepsPage.reads(reads),
  );

  /// The step each of the page's five is on, by its chat.
  static final steps = {
    const ChatId(21): runs('flutter test test/search', reads: 24),
    const ChatId(31): runs('dart test', reads: 41),
    const ChatId(41): StepThinking(since: reads(3)),
    const ChatId(42): StepCall(
      ToolCall(
        id: 'edit',
        at: reads(2),
        name: 'Edit',
        kind: ToolKind.edit,
        summary: 'lib/count_page.dart',
        files: const ['lib/count_page.dart'],
        running: true,
      ),
      since: reads(2),
    ),
    const ChatId(51): runs('gh issue list --label bug', reads: 5),
  };

  /// [PauseAllPage.running], each of its five at work on its [steps].
  static final running = [
    for (final chat in PauseAllPage.running)
      chat.copyWith(step: steps[chat.id]),
  ];

  /// The page's agents at rest, and all of them paused by Pause all.
  static final atRest = PauseAllPage.atRest;
  static final paused = PauseAllPage.paused;

  /// The agents back on `#desk-back`: Search with its implementer and its
  /// reviewer, Home, Observações, Contagens and Design pages.
  static final back = {
    ChatState.search.id,
    const ChatId(22),
    const ChatId(23),
    ChatState.home.id,
    ChatState.observacoes.id,
    ChatState.contagens.id,
    ChatState.designPages.id,
  };

  /// A chat of [project]'s, at rest unless it's on a [step], made up.
  static Chat _chat(int id, String name, Project project, {LiveStep? step}) =>
      Chat(
        id: ChatId(id),
        name: name,
        project: project.name,
        projectId: project.id,
        palette: project.palette,
        folder: project.folder,
        latest: 'Its change is in.',
        latestAt: drawnAt.subtract(Duration(minutes: id)),
        seed: 'p$id',
        agentId: 't$id',
        state: step == null ? AgentState.idle : AgentState.working,
        word: step == null ? 'idle' : 'working',
        step: step,
      );

  /// [chat] and its team, [names], those on [steps] at work.
  static List<Chat> _team(
    Chat chat,
    List<String> names, {
    Map<String, LiveStep> steps = const {},
  }) {
    final members = [
      for (final (index, name) in names.indexed)
        TeamState.member(
          id: chat.id.value * 100 + index,
          name: name,
          of: chat,
          kind: AgentKind.claude,
          seed: 'p${chat.id.value}m$index',
          agentId: 't${chat.id.value * 100 + index}',
          state: steps[name] == null ? AgentState.idle : AgentState.working,
          word: steps[name] == null ? 'idle' : 'working',
        ).copyWith(step: steps[name]),
    ];
    return [
      TeamState.teamOf(chat, members).copyWith(
        agentId: chat.agentId,
        state: chat.state,
        word: chat.word,
        step: chat.step,
      ),
      ...members,
    ];
  }

  /// `#desk-many`'s 47 agents in 16 chats, a team of 26 among them, six at
  /// work.
  static final many = [
    ..._team(
      _chat(201, 'Release train', Projects.kestrel),
      const [
        'navigator',
        'server-reviewer',
        'app-reviewer',
        'server-implementer',
        'app-implementer',
        'light-implementer',
        'platform-implementer',
        'server-implementer-2',
        'app-implementer-2',
        'app-implementer-3',
        'server-reviewer-2',
        'public-implementer',
        'stores-implementer',
        'windows-implementer',
        'desktop-implementer',
        'app-implementer-4',
        'app-reviewer-claude',
        'server-reviewer-claude',
        'server-reviewer-claude-2',
        'app-reviewer-claude-2',
        'navigator-claude',
        'server-reviewer-claude-3',
        'app-reviewer-claude-3',
        'lands-implementer',
        'app-reviewer-claude-4',
        'server-implementer-3',
      ],
      steps: {
        'navigator-claude': StepThinking(since: reads(8)),
        'server-implementer-3': runs('dart analyze', reads: 11),
        'public-implementer': StepWorking(since: reads(9)),
        'windows-implementer': runs('git diff main', reads: 6),
        'light-implementer': runs('flutter test test/shell', reads: 95),
        'platform-implementer': runs('dart test test/service', reads: 640),
      },
    ),
    _chat(202, 'Terminal client', Projects.kestrel),
    _chat(203, 'Storage cleaner', Projects.kestrel),
    ..._team(_chat(204, 'Payments', Projects.kestrel), const [
      'cloud-implementer',
      'cloud-reviewer',
      'cloud-reviewer-claude',
    ]),
    _chat(205, 'Marketing', Projects.kestrel),
    _chat(206, 'Councilor', Projects.kestrel),
    _chat(207, 'Layouts', Projects.larch),
    ..._team(_chat(208, 'Seedlings', Projects.larch), const [
      'reviewer',
      'core',
    ]),
    _chat(209, 'Blog article', Projects.pebbleSync),
    _chat(210, 'Account linking', Projects.basalt),
    _chat(211, 'Demo on the cloud', Projects.basalt),
    _chat(212, 'Slow queries', Projects.basalt),
    _chat(213, 'Migrations', Projects.basalt),
    _chat(214, 'Upgrade guide', Projects.basalt),
    _chat(215, 'Colheita', Projects.fieldNotebook),
    _chat(216, 'Mapas', Projects.fieldNotebook),
  ];

  /// What the server tells with no pause standing, its switch on, as it is
  /// until you turn it off.
  static const told = PauseAllTold(resumesAfterRestart: true);

  /// [told], from a server that can also compact large contexts before
  /// their agents stop (S708).
  static const toldCompacts = PauseAllTold(
    resumesAfterRestart: true,
    compactFirst: false,
  );

  /// [chats], two of their agents over 150k: Search's coordinator at 212k,
  /// at rest on the page, and Retry fix's tester at 180k, at work.
  static List<Chat> twoLarge(List<Chat> chats) => [
    for (final chat in chats)
      if (chat.id == ChatState.search.id)
        chat.copyWith(
          context: const AgentContext(tokens: 212000, window: 600000),
        )
      else if (chat.id == const ChatId(31))
        chat.copyWith(
          context: const AgentContext(tokens: 180000, window: 600000),
        )
      else
        chat,
  ];

  /// A server with [chats] that stops each agent at its step, on a PC with
  /// WSL, telling the time by [clock], and [told] of Pause all.
  static FakeBackend backend(
    List<Chat> chats,
    Clock clock, {
    PauseAllTold told = told,
  }) => FakeBackend(
    chats: chats,
    projects: Projects.all,
    clock: clock,
    machine: const Machine(vm: 'WSL', name: 'Desk'),
    pauseAllTold: told,
  );

  /// A server as [backend]'s that can also compact first ([toldCompacts]).
  static FakeBackend compacting(List<Chat> chats, Clock clock) =>
      backend(chats, clock, told: toldCompacts);
}
