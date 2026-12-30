import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:hc_client/hc_client.dart';
import 'package:hc_client/testing.dart' show FakeHcCore, ScratchCore;
import 'package:ruddr_server/src/agents/agent_machine.dart' show AgentColumns;
import 'package:ruddr_server/src/agents/agent_service.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/process_reads.dart';
import 'package:ruddr_server/src/machine/system_reader.dart';
import 'package:ruddr_server/src/terminals/chat_terminals.dart';
import 'package:test/test.dart';

import '../../agents/support/fake_terminals.dart';
import '../../hc/support/server_gateway.dart';
import '../../hc/support/waits.dart';
import '../../integration/test_tools/serverpod_test_tools.dart';
import '../../machine/support/processes.dart' show LoopReads;
import '../../support/agent_state.dart';

/// A server's chats and their own terminals (S378), on a real hc core of
/// the test's own: its own `HC_SESSION` and XDG folders, started with a
/// clean environment and stopped after the test or group that made it
/// (AGENTS.md, hc); or on a fake one ([onFake]). Its chats are rows the
/// test writes before its server starts, each paused on a session of its
/// own, in a folder of the core's home.
final class TerminalsWorld {
  TerminalsWorld._(
    this._core,
    this._fake,
    this._socketPath,
    this.home,
    this._sessionBuilder,
  );

  /// A world whose server hasn't started.
  static Future<TerminalsWorld> make(TestSessionBuilder sessionBuilder) async {
    final core = await ScratchCore.start();
    addTearDown(core.stop);
    return TerminalsWorld._(
      core,
      null,
      core.socketPath,
      core.home,
      sessionBuilder,
    );
  }

  /// A world whose server hasn't started, on a fake hc whose waits for a
  /// terminal's next print the test answers ([fake]'s
  /// [FakeTerminals.waits]; S393), in a scratch home.
  static Future<TerminalsWorld> onFake(
    TestSessionBuilder sessionBuilder,
  ) async {
    final core = await FakeHcCore.start();
    addTearDown(core.stop);
    final home = await Directory.systemTemp.createTemp('terminals.');
    addTearDown(() => home.delete(recursive: true));
    return TerminalsWorld._(
      null,
      FakeTerminals(core),
      core.socketPath,
      home.path,
      sessionBuilder,
    );
  }

  final ScratchCore? _core;
  final FakeTerminals? _fake;
  final String _socketPath;

  /// The real core of a world [make] made.
  ScratchCore get core => _core!;

  /// The fake core's terminals of a world [onFake] made.
  FakeTerminals get fake => _fake!;

  /// The home its folders are in.
  final String home;
  final TestSessionBuilder _sessionBuilder;

  /// Its server's agents and their chats' terminals, from [serverStarts].
  late AgentService agents;
  late ChatTerminals terminals;

  /// What its servers said in their agents' log, in the order they said
  /// it.
  final logged = <String>[];

  /// The time its terminals' clock reads, which a test moves.
  DateTime now = DateTime.utc(2026, 12, 8, 9);

  /// The folders' sessions, numbered.
  static var _sessions = 0;

  /// The folder [name] in the core's home, made.
  Future<String> folder(String name) async =>
      (await Directory('$home/$name').create(recursive: true)).path;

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
  /// shell that runs [script] in the chat's folder, by default one that
  /// sleeps, labelled as a launch labels it, and with [labels] besides, as
  /// its session's hook adds, which the server takes up as the chat's live
  /// agent as it starts, as after a restart; returns its address (mechanics
  /// only).
  Future<String> agentRuns(
    Chat chat, {
    String script = 'sleep 600',
    Map<String, String> labels = const {},
  }) async {
    final gateway = serverGateway(_socketPath)..start();
    addTearDown(gateway.stop);
    await until(() => gateway.connected, what: 'hc connected');
    final agent = await gateway.run(
      argv: ['sh', '-c', script],
      cwd: chat.cwd,
      labels: {
        'app': 'ruddr',
        'ruddr.agent': chat.agentKind.name,
        'ruddr.chat': '${chat.id}',
        ...labels,
      },
    );
    await gateway.stop();
    return agent.address;
  }

  /// Runs a terminal in hc that isn't Ruddr's, as one of yours outside the
  /// app is: a shell that runs [script] in [folder], with none of the
  /// labels the server follows; returns it as hc started it (mechanics
  /// only).
  Future<HcTerminal> runsOutside(
    String folder, {
    required String script,
  }) async {
    final gateway = serverGateway(_socketPath)..start();
    addTearDown(gateway.stop);
    await until(() => gateway.connected, what: 'hc connected');
    final terminal = await gateway.run(
      argv: ['sh', '-c', script],
      cwd: folder,
      labels: {'app': 'yours'},
    );
    await gateway.stop();
    return terminal;
  }

  /// Starts its server: its agents read the chats and hc's terminals, and
  /// its chats' terminals follow them, on the clock [now] reads, each
  /// printing until it printed nothing for [quiet]; on a real core, what a
  /// chat's terminal left running ends with it, as the server ends it
  /// (S628), as [system] reads this machine's processes, its own reader by
  /// default. Stopped after the test or group that started it, or by
  /// [serverStops].
  Future<void> serverStarts({
    Duration quiet = const Duration(seconds: 5),
    SystemReader? system,
  }) async {
    final processes = _core == null
        ? null
        : system == null
        ? IsolateReads(SystemReader.here, log: logged.add)
        : LoopReads(system);
    final agents = this.agents = AgentService(
      gateway: serverGateway(_socketPath),
      hooksDirectory: '${Directory.current.path}/hooks',
      withSession: <T>(action) => action(_sessionBuilder.build()),
      home: home,
      // A real core's terminals run as this machine's processes, which
      // what they left running is read of (S628); a fake one's pids are
      // none of its.
      system: _core == null ? null : system ?? SystemReader.here(),
      processes: processes,
      log: logged.add,
    );
    final terminals = this.terminals = ChatTerminals(
      agents: agents,
      stopWait: const Duration(seconds: 5),
      quiet: quiet,
      now: () => now,
    )..start();
    _stops.add(() async {
      await terminals.close();
      await agents.close();
      processes?.close();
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

  /// Restarts the PC, as this server and hc's real core find it: the server
  /// stopped, each process of the scratch core ended at once by its pid, as
  /// a power cut ends them, and a core started again on what it kept, then
  /// the server.
  Future<void> pcRestarts() async {
    await serverStops();
    for (final process in _coresProcesses()) {
      Process.killPid(process, ProcessSignal.sigkill);
    }
    await until(
      () => _coresProcesses().isEmpty,
      what: "the scratch core's processes to end",
    );
    core.pid = (await core.hc(['server', 'start']))['pid'] as int?;
    await serverStarts();
  }

  /// The scratch core's processes, its holder's and its terminals' among
  /// them, by the state folder each was started with, no other core's.
  List<int> _coresProcesses() {
    final state = 'XDG_STATE_HOME=${Directory(home).parent.path}/';
    return [
      for (final entry in Directory('/proc').listSync())
        if (int.tryParse(entry.path.split('/').last) case final process?
            when process != pid && _startedWith(process, state))
          process,
    ];
  }

  static bool _startedWith(int process, String variable) {
    try {
      return String.fromCharCodes(
        File('/proc/$process/environ').readAsBytesSync(),
      ).split('\x00').any((each) => each.startsWith(variable));
    } on FileSystemException {
      // It ended meanwhile, or is another user's.
      return false;
    }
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

  /// Once hc answered a call the server sent after all it sent before, as
  /// it answers them in order: what the server asked hc so far, hc has
  /// (mechanics only).
  Future<void> hcCaughtUp() => agents.gateway.call('terminal.list', {});

  /// Has the shell of the terminal at [address] run [line], typed in as
  /// hc's `terminal.send` types it.
  Future<void> types(String address, String line) =>
      agents.gateway.send(address, line);
}

/// The labels of an agent's terminal on [session] since [at], in ms since
/// the epoch, as a server puts what its session's hook told, its transcript
/// named (mechanics only): one that names none is taken off (S848).
Map<String, String> onSession(String session, {required int at}) => {
  'ruddr.session': session,
  'ruddr.s.$session': jsonEncode({
    'path': '/scratch/$session.jsonl',
    'source': 'resume',
    'at': at,
  }),
};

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
