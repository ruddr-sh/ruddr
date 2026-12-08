import 'dart:async';
import 'dart:io';

import 'package:hc_client/hc_client.dart';
import 'package:hc_client/testing.dart' show ScratchCore;
import 'package:ruddr_server/src/agents/agent_machine.dart' show AgentColumns;
import 'package:ruddr_server/src/agents/agent_service.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/terminals/chat_terminals.dart';
import 'package:test/test.dart';

import '../../hc/support/server_gateway.dart';
import '../../hc/support/waits.dart';
import '../../integration/test_tools/serverpod_test_tools.dart';
import '../../support/agent_state.dart';

/// A server's chats and their own terminals (S378), on a real hc core of
/// the test's own: its own `HC_SESSION` and XDG folders, started with a
/// clean environment and stopped after the test or group that made it
/// (AGENTS.md, hc). Its chats are rows the test writes before its server
/// starts, each paused on a session of its own, in a folder of the core's
/// home.
final class TerminalsWorld {
  TerminalsWorld._(this.core, this._sessionBuilder);

  /// A world whose server hasn't started.
  static Future<TerminalsWorld> make(TestSessionBuilder sessionBuilder) async {
    final core = await ScratchCore.start();
    addTearDown(core.stop);
    return TerminalsWorld._(core, sessionBuilder);
  }

  final ScratchCore core;
  final TestSessionBuilder _sessionBuilder;

  /// Its server's agents and their chats' terminals, from [serverStarts].
  late AgentService agents;
  late ChatTerminals terminals;

  /// The time its terminals' clock reads, which a test moves.
  DateTime now = DateTime.utc(2026, 12, 8, 9);

  /// The folders' sessions, numbered.
  static var _sessions = 0;

  /// The folder [name] in the core's home, made.
  Future<String> folder(String name) async =>
      (await Directory('${core.home}/$name').create(recursive: true)).path;

  /// A project of [folder], named [name].
  Future<Project> project(String name, String folder) => Project.db.insertRow(
    _sessionBuilder.build(),
    Project(
      name: name,
      folder: folder,
      palette: ProjectPalette.blue,
      createdAt: DateTime.utc(2026, 12, 8, 8),
    ),
  );

  /// A chat's row in [folder] of [project], paused on a session of its
  /// own unless [paused] is false; a member of [coordinator]'s team when
  /// given.
  Future<Chat> chat(
    String folder, {
    required Project project,
    Chat? coordinator,
    bool paused = true,
  }) => Chat.db.insertRow(
    _sessionBuilder.build(),
    withState(
      Chat(
        agentKind: AgentKind.claude,
        cwd: folder,
        createdAt: DateTime.utc(2026, 12, 8, 8),
        projectId: project.id,
        coordinatorChatId: coordinator?.id,
        sessionId:
            '5f6a7b8c-1670-4a1a-8a1a-${'${++_sessions}'.padLeft(12, '0')}',
      ),
      AgentColumns(
        pausedAt: paused ? DateTime.utc(2026, 12, 8, 8, 30) : null,
      ),
    ),
  );

  /// Runs a stand-in of [chat]'s agent in hc before its server starts, a
  /// shell that sleeps, labelled as a launch labels it, which the server
  /// takes up as the chat's live agent as it starts, as after a restart;
  /// returns its address (mechanics only).
  Future<String> agentRuns(Chat chat) async {
    final gateway = serverGateway(core.socketPath)..start();
    addTearDown(gateway.stop);
    await until(() => gateway.connected, what: 'hc connected');
    final agent = await gateway.run(
      argv: ['sh', '-c', 'sleep 600'],
      cwd: chat.cwd,
      labels: {
        'app': 'ruddr',
        'ruddr.agent': chat.agentKind.name,
        'ruddr.chat': '${chat.id}',
      },
    );
    await gateway.stop();
    return agent.address;
  }

  /// Starts its server: its agents read the chats and hc's terminals, and
  /// its chats' terminals follow them, on the clock [now] reads. Stopped
  /// after the test or group that started it, or by [serverStops].
  Future<void> serverStarts() async {
    final agents = this.agents = AgentService(
      gateway: serverGateway(core.socketPath),
      hooksDirectory: '${Directory.current.path}/hooks',
      withSession: <T>(action) => action(_sessionBuilder.build()),
      home: core.home,
    );
    final terminals = this.terminals = ChatTerminals(
      agents: agents,
      stopWait: const Duration(seconds: 5),
      now: () => now,
    )..start();
    _stops.add(() async {
      await terminals.close();
      await agents.close();
    });
    addTearDown(serverStops);
    await agents.start();
    await agents.untilRead();
  }

  final _stops = <Future<void> Function()>[];

  /// Stops its server, as a restart's stop does: its terminals run on in
  /// hc.
  Future<void> serverStops() async {
    for (final stop in _stops.reversed.toList()) {
      await stop();
    }
    _stops.clear();
  }

  /// [terminals]'s stream, followed, cancelled after the test or group
  /// that opened it.
  TerminalsSeen watching(Stream<TerminalsEvent> terminals) {
    final seen = TerminalsSeen._(terminals);
    addTearDown(seen.close);
    return seen;
  }

  /// The terminal at [address] as hc holds it now; null for none.
  HcTerminal? inHc(String address) => agents.gateway.terminals[address];

  /// Has the shell of the terminal at [address] run [line], typed in as
  /// hc's `terminal.send` types it.
  Future<void> types(String address, String line) =>
      agents.gateway.send(address, line);
}

/// What a stream of a chat's or a project's terminals brought, as it
/// came.
final class TerminalsSeen {
  TerminalsSeen._(Stream<TerminalsEvent> stream) {
    _subscription = stream.listen(
      events.add,
      onError: (Object error) {
        this.error = error;
      },
    );
  }

  late final StreamSubscription<TerminalsEvent> _subscription;

  /// Its events, in order.
  final events = <TerminalsEvent>[];

  /// The error it ended with, if any.
  Object? error;

  /// The terminals it lists now: its last event's; empty before its first.
  List<ChatTerminal> get listed =>
      events.isEmpty ? const [] : events.last.terminals!;

  /// The terminal at [address], as it lists it now; null for none.
  ChatTerminal? at(String address) {
    for (final terminal in listed) {
      if (terminal.address == address) return terminal;
    }
    return null;
  }

  /// Waits until what it lists passes [holds], naming [what] it waited
  /// for.
  Future<void> until(
    bool Function(List<ChatTerminal> listed) holds, {
    required String what,
  }) => _until(() => events.isNotEmpty && holds(listed), what: what);

  Future<void> close() => _subscription.cancel();
}

/// [until], under a name of its own beside [TerminalsSeen.until].
const _until = until;
