import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_client/local_server.dart' show answersAsRuddr, hereKeyIn;
import 'package:ruddr_client/paired_key.dart';
import 'package:ruddr_client/ruddr_client.dart';
import 'package:test/test.dart' show addTearDown;

import '../../../../ruddr_client/test/support/free_ports.dart';
import '../../agents/support/fake_terminals.dart';
import '../../chats/support/compaction_world.dart'
    show claudePrompt, claudeReply, claudeTurnEnd;
import '../../hc/support/fake_core.dart';
import '../../hc/support/waits.dart' show until;
import 'linux_pc.dart';

/// A [LinuxPc] with Ruddr installed, a device of yours paired with it, and
/// agents that hc's stand-in runs, through each update of its server (S871;
/// mechanics only). Its server serves on one port, as an installed one does.
///
/// Each agent says "Ready." as it starts, takes what's typed to it as Claude
/// does, answers "Done." and rests; what was typed is in [typed].
final class AgentPc {
  AgentPc._(this.pc, this.port, this._terminals);

  static Future<AgentPc> installed(String name) async {
    final core = await FakeHcCore.start();
    addTearDown(core.stop);
    final [port] = await freePorts(1);
    final pc = await LinuxPc.create(
      name,
      environment: {
        'HC_SOCKET': core.socketPath,
        'SERVERPOD_API_SERVER_PORT': '$port',
      },
    );
    pc.onPath('claude', 'echo "2.1.370 (Claude Code)"\n');
    final agentPc = AgentPc._(pc, port, FakeTerminals(core));
    agentPc._terminals
      ..onRun = agentPc._starts
      ..answeringSend = agentPc._takes
      ..onLabel = agentPc._hookReads;
    final ran = await pc.install(await pc.bundle('old'));
    if (ran.code != 0) throw StateError('the install failed: ${ran.err}');
    final client = Client('http://127.0.0.1:$port/')
      ..authKeyProvider = PairedKey(hereKeyIn(pc.data));
    agentPc._token = (await client.pairing.claimWithKeys(
      DevicePlatform.windows,
      null,
    )).token;
    client.close();
    return agentPc;
  }

  final LinuxPc pc;
  final int port;
  final FakeTerminals _terminals;
  late final String _token;

  /// What was typed to each agent and entered, in order, with its folder.
  final typed = <(String folder, String words)>[];

  /// Each answer an Allow? had, by its ask, in order.
  final answered = <(String ask, String answer)>[];

  /// The folder of each agent hc was asked to start, in order.
  final started = <String>[];

  final _tokens = <String, String>{};
  var _line = 0;

  /// A device of yours, which waits for an answer for as long as a slow
  /// machine takes. Closed by the test's end at the latest.
  Client device() {
    final client = Client(
      'http://127.0.0.1:$port/',
      connectionTimeout: const Duration(minutes: 2),
    )..authKeyProvider = PairedKey(_token);
    addTearDown(client.close);
    return client;
  }

  /// The folder [name] of your work, made where it isn't there.
  String folder(String name) =>
      (Directory('${pc.root}/work/$name')..createSync(recursive: true)).path;

  /// Starts an agent in the folder [name] and returns its chat, once the
  /// server has read what it said.
  Future<int> startAgent(String name) async {
    final client = device();
    final agent = await client.agents.launch(
      LaunchRequest(kind: AgentKind.claude, cwd: folder(name)),
    );
    await _untilRow(client, agent.chatId, (row) => row.latestMessage != null);
    return agent.chatId;
  }

  /// The agent in the folder [name] opens [markdown] as a decision of the
  /// topic [topic] that waits for you; returns its number.
  Future<int> opensDecision(
    String name, {
    required String topic,
    required String markdown,
  }) async {
    final token = _tokens[folder(name)]!;
    final client = Client('http://127.0.0.1:$port/')
      ..authKeyProvider = PairedKey(token);
    addTearDown(client.close);
    await client.decisions.open(
      token,
      topic,
      DecisionKind.one,
      true,
      null,
      markdown,
    );
    return pc.rows('SELECT max("id") AS "id" FROM "decision"').single['id']!
        as int;
  }

  /// The agent of chat [chatId], in the folder [name], asks to run [command],
  /// as its hook does, and waits at it, as hc says, until it's answered;
  /// returns the ask once your devices show it.
  Future<String> asksToRun(String name, int chatId, String command) async {
    final id = 'a${DateTime.now().microsecondsSinceEpoch}000';
    final terminal = _terminalIn(folder(name));
    _terminals
      ..status(terminal, 'blocked', kind: 'permission')
      ..label(terminal, {
        'ruddr.ask.$id': jsonEncode({'tool': 'Bash', 'what': command}),
      });
    await _untilRow(
      device(),
      chatId,
      (row) => row.pendingApprovals.isNotEmpty,
    );
    return id;
  }

  Future<void> _untilRow(
    Client client,
    int chatId,
    bool Function(ChatListRow row) shows,
  ) => client.chats
      .watchList()
      .expand((event) => [...?event.rows, ?event.row])
      .firstWhere((row) => row.chatId == chatId && shows(row));

  /// Waits until [words] were typed to the agent in the folder [name].
  Future<void> untilTyped(String name, String words) => until(
    () => typed.contains((folder(name), words)),
    what: '"$words" to be typed in $name',
  );

  /// Starts installing an update that adds a table to your data. Its server
  /// starts and takes calls, and can't say that it answers, as the port it
  /// serves on can't be written, until [saysItAnswers]. Returns the install,
  /// once that server answers.
  Future<Process> startUpdate() async {
    await File('${pc.data}/port').delete();
    await Directory(_inTheWay).create(recursive: true);
    final install = await pc.startInstall(
      await pc.bundle(
        'new',
        migration: 'CREATE TABLE "harbor" ("id" INTEGER PRIMARY KEY);',
      ),
    );
    await until(
      () => File('${pc.database}.way-back').existsSync(),
      what: 'the new server to keep the copy of your data',
    );
    await until(
      () => answersAsRuddr(Uri.parse('http://127.0.0.1:$port/')),
      what: 'the new server to take calls',
    );
    return install;
  }

  String get _inTheWay => '${pc.data}/port/in the way';

  /// The port can be written now, as [startUpdate]'s server would have it: it
  /// says that it answers, which ends the update.
  Future<void> saysItAnswers() async {
    await Directory('${pc.data}/port').delete(recursive: true);
    await File('${pc.data}/port').writeAsString('$port\n', flush: true);
  }

  /// The server ends where it stands, as one whose start fails; the one that
  /// comes back can write its port.
  Future<void> serverEnds() async {
    await Directory('${pc.data}/port').delete(recursive: true);
    await pc.systemd.run(['kill', '--signal=KILL']);
  }

  String _folderOf(String terminal) =>
      _terminals.records[terminal]!['cwd']! as String;

  String _terminalIn(String folder) => _terminals.records.entries
      .lastWhere((entry) => entry.value['cwd'] == folder)
      .key;

  File _transcriptOf(String terminal) =>
      File('${pc.root}/sessions/$terminal.jsonl');

  void _starts(String terminal) {
    final folder = _folderOf(terminal);
    started.add(folder);
    final (_, run) = _terminals.core.calls.lastWhere(
      (call) => call.$1 == 'terminal.run',
    );
    _tokens[folder] = (run['env']! as Map)['RUDDR_TOKEN'] as String;
    final transcript = _transcriptOf(terminal)
      ..parent.createSync(recursive: true);
    // Once hc has answered that it runs, as its session starts, told as its
    // hook tells it (hooks/on-session-start.sh).
    Timer.run(() {
      _says(transcript, 'Ready.');
      final session = 'session-$terminal';
      _terminals
        ..label(terminal, {
          'ruddr.s.$session': jsonEncode({
            'session_id': session,
            'transcript_path': transcript.path,
            'source': 'startup',
          }),
          'ruddr.started': session,
        })
        ..status(terminal, 'idle');
    });
  }

  void _takes(String terminal, String words) {
    typed.add((_folderOf(terminal), words));
    final transcript = _transcriptOf(terminal);
    _write(transcript, [
      claudePrompt('line-${_line++}', words, DateTime.now()),
    ]);
    _terminals.status(terminal, 'working');
    // Once hc has answered that it's typed.
    Timer.run(() {
      _says(transcript, 'Done.');
      final turn = _terminals.records[terminal]!['turn']! as int;
      _terminals.status(terminal, 'idle', turn: turn + 1);
    });
  }

  void _says(File transcript, String words) => _write(transcript, [
    claudeReply('line-${_line++}', words, DateTime.now(), tokens: 20000),
    claudeTurnEnd('line-${_line++}', DateTime.now()),
  ]);

  static void _write(File transcript, List<String> lines) =>
      transcript.writeAsStringSync(
        [for (final line in lines) '$line\n'].join(),
        mode: FileMode.append,
        flush: true,
      );

  /// The hook of an ask takes the reply the server labels it with, and clears
  /// both, as the real one does.
  void _hookReads(String terminal, Map<String, String> labels) {
    for (final MapEntry(:key, :value) in labels.entries) {
      if (!key.startsWith('ruddr.reply.') || value.isEmpty) continue;
      final id = key.substring('ruddr.reply.'.length);
      answered.add((id, value));
      Timer.run(
        () => _terminals
          ..label(terminal, {
            'ruddr.ack.$id': value,
            'ruddr.ask.$id': '',
            'ruddr.reply.$id': '',
          })
          ..status(terminal, 'working'),
      );
    }
  }
}
