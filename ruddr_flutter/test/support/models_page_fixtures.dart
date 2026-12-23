import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/agents.dart';
import 'package:ruddr_flutter/src/model/chat.dart';

import 'agents.dart' show withGrok;
import 'fixtures.dart';

/// Design page 97 v4's Model and effort (`design/small/round2.html#model`):
/// the shell page's rows at rest, Search open, each on the agent, the model
/// and the effort the page names for it, Claude's or Codex's.
abstract final class ModelsPage {
  /// Every chat as the page draws it: Retry fix on Claude's Sonnet 5.5 ·
  /// high, Search, Design pages and Home on Opus 5.5 · xhigh, Observações
  /// and Contagens on Codex's GPT-6.3 Astra · high, Triage on Haiku 4.5 ·
  /// low and Cadernos on GPT-6.3 Astra · medium.
  static final chats = [
    for (final chat in ChatState.atRest)
      switch (chat.id) {
        ChatId(value: 1) => on(
          chat,
          AgentKind.claude,
          const RunsOn('Sonnet 5.5', 'high'),
        ),
        ChatId(value: 4 || 5) => on(
          chat,
          AgentKind.codex,
          const RunsOn('GPT-6.3 Astra', 'high'),
        ),
        ChatId(value: 6) => on(
          chat,
          AgentKind.claude,
          const RunsOn('Haiku 4.5', 'low'),
        ),
        ChatId(value: 7) => on(
          chat,
          AgentKind.codex,
          const RunsOn('GPT-6.3 Astra', 'medium'),
        ),
        _ => on(chat, AgentKind.claude, const RunsOn('Opus 5.5', 'xhigh')),
      },
  ];

  /// [chats], but Triage on Grok's Grok 4.7 · high and Cadernos on
  /// Antigravity's Gemini 3.5 Pro · high: a chat on each of the four
  /// agents.
  static final onEveryAgent = [
    for (final chat in chats)
      switch (chat.id) {
        ChatId(value: 6) => on(
          chat,
          const AgentKind('grok'),
          const RunsOn('Grok 4.7', 'high'),
        ),
        ChatId(value: 7) => on(
          chat,
          const AgentKind('antigravity'),
          const RunsOn('Gemini 3.5 Pro', 'high'),
        ),
        _ => chat,
      },
  ];

  /// A backend with [chats] and Search's thread, its server describing
  /// [described]: Claude and Codex unless given.
  static FakeBackend backend(
    List<Chat> chats, {
    Agents described = FakeAgents.all,
  }) => FakeBackend(
    chats: chats,
    threads: {ChatState.search.id: ChatState.searchThread},
    described: described,
  );

  /// A backend with [onEveryAgent], its server describing Claude, Codex,
  /// Antigravity and Grok.
  static FakeBackend onEveryAgentBackend() =>
      backend(onEveryAgent, described: withGrok);

  /// [chat] on [kind]'s agent, running [runsOn], as it is otherwise.
  static Chat on(Chat chat, AgentKind kind, RunsOn? runsOn) => Chat(
    id: chat.id,
    name: chat.name,
    project: chat.project,
    projectId: chat.projectId,
    palette: chat.palette,
    folder: chat.folder,
    approvals: chat.approvals,
    state: chat.state,
    running: chat.running,
    kind: kind,
    runsOn: runsOn,
    latest: chat.latest,
    latestAt: chat.latestAt,
    seed: chat.seed,
  );
}
