import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/agents.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/machine.dart';
import 'package:ruddr_flutter/src/model/role.dart';

import 'app.dart';
import 'limits_fixtures.dart';
import 'machine_fixtures.dart';
import 'picker_fixtures.dart';

/// Design page 112 (design/other-agents/handover.html; A458): a running
/// chat moved to another agent with its next message, at 14:20 on
/// Wednesday 23 December 2026. Design pages, kestrel's coordinator, stands
/// in the page's Module routing's place, among design page 12's rail.
abstract final class HandoverPage {
  /// When the page is drawn.
  static final now = DateTime(2026, 12, 23, 14, 20);

  /// Design pages' chat, which stands in Module routing's place.
  static final chat = PickerPage.designPages.id;

  /// When Second's week comes back: Sunday at 01:00.
  static final secondBack = DateTime(2026, 12, 27, 1);

  /// Claude's Main, the stored login, with room ([LimitsPin.main]).
  static const main = LimitsPin.main;

  /// Claude's Second, a token, with room ([LimitsPin.second]).
  static const second = LimitsPin.second;

  /// Claude's Second, a token, with no week left until [secondBack].
  static final secondOut = Subscription(
    vendor: AgentKind.claude,
    name: 'Second',
    id: 2,
    outUntil: secondBack,
    weekOutUntil: secondBack,
    weekOutWindow: RoomWindow.week,
  );

  /// Design pages at rest on [kind]'s agent, its [version], running
  /// [runsOn] on [subscription], none for an agent that takes none.
  static Chat designPagesOn(
    AgentKind kind, {
    required String version,
    required RunsOn runsOn,
    String? subscription,
  }) => PickerPage.on(kind, runsOn).copyWith(
    agentVersion: AgentVersion(runs: version),
    subscription: subscription,
  );

  /// [agents] as a server from S650 describes them: each takes a chat
  /// over, and gives one up ([AgentCan.takesOver]).
  static Agents takingOver(Agents agents) => Agents([
    for (final agent in agents.all)
      AgentDescriptor(
        kind: agent.kind,
        name: agent.name,
        program: agent.program,
        mark: agent.mark,
        can: {...agent.can, AgentCan.takesOver},
        compactsWhenIdle: agent.compactsWhenIdle,
        skillMark: agent.skillMark,
        commandMark: agent.commandMark,
        fileMark: agent.fileMark,
        here: agent.here,
        signedIn: agent.signedIn,
      ),
  ]);

  /// The four agents' models and efforts as their lists name them, no
  /// default of any known, as where none ran with nothing named (A526).
  static const noDefaults = [
    AgentModels(
      agent: AgentKind.claude,
      models: ['Haiku', 'Opus'],
      efforts: ['low', 'high', 'max'],
      listed: [
        ListedModel('Haiku', ['low', 'high', 'max']),
        ListedModel('Opus', ['low', 'high', 'max']),
        ListedModel('Haiku 4.5', []),
      ],
    ),
    AgentModels(
      agent: AgentKind.codex,
      models: ['luna', 'sol'],
      efforts: ['low', 'high', 'xhigh'],
      listed: [
        ListedModel('luna', ['low', 'high', 'xhigh']),
        ListedModel('sol', ['low', 'high', 'xhigh']),
      ],
    ),
    AgentModels(
      agent: AgentKind('grok'),
      models: ['Composer', '4.7 256k'],
      efforts: ['low', 'high'],
      listed: [
        ListedModel('Composer', ['low', 'high']),
        ListedModel('4.7 256k', ['low', 'high']),
      ],
    ),
    AgentModels(
      agent: AgentKind('antigravity'),
      models: ['Hydrogen', 'Helium'],
      efforts: ['low', 'medium', 'high'],
      listed: [
        ListedModel('Hydrogen', ['low', 'medium']),
        ListedModel('Helium', ['low', 'medium', 'high']),
      ],
    ),
  ];

  /// A backend at [now] with [chat] in Design pages' place, its thread
  /// design page 12's, its server's registry [agents], [subscriptions] as
  /// Claude's, your [roles], and Codex's own model and effort [codexOwn]
  /// in place of the fake's, or each agent's [models] in place of them all.
  static FakeBackend backend(
    Chat chat, {
    required Agents agents,
    List<Subscription> subscriptions = const [],
    List<Role> roles = FakeBackend.shippedRoles,
    required RunsOn? codexOwn,
    List<AgentModels>? models,
  }) {
    final backend = FakeBackend(
      chats: [chat, ...PickerPage.others],
      threads: {chat.id: PickerPage.thread},
      machine: ProvidersDrawn.machine.copyWith(subscriptions: subscriptions),
      roleFiles: roles,
      described: agents,
      clock: drawingClock(now),
    );
    backend.models = [
      for (final lists in models ?? backend.models)
        lists.agent == AgentKind.codex
            ? AgentModels(
                agent: lists.agent,
                models: lists.models,
                efforts: lists.efforts,
                ids: lists.ids,
                listed: lists.listed,
                own: codexOwn,
              )
            : lists,
    ];
    return backend;
  }
}
