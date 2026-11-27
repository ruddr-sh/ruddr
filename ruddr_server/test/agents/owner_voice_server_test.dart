@Timeout(Duration(minutes: 3))
library;

import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../machine/support/fake_accounts.dart';
import '../server_start_test.dart' show StartedServer;

/// Each call that speaks or answers for the owner, made by a script on
/// ruddr_client against the server given first, with ids no chat or
/// decision has, as an agent's own script would on the app's client: a
/// message, keys, a launch's first task, an Allow, a decision's note and
/// answer, a page's note and write, how and when a page's notes go and a
/// waiting one's delete (S81) and edit (S136), a question on the state, a new project and
/// a project's colour (S106), a watch of a chat's live terminal, which
/// shows whatever its agent saw (S142), and a note posted as an issue
/// (S150). Then a launch
/// with no task and a read of the server's changes (S90), which speak for
/// no one. One line each:
/// `<call> ok`, or `<call> <kind>: <message>` for a refusal.
const ownerCalls = r'''
import 'package:ruddr_client/ruddr_client.dart';

Future<void> main(List<String> args) async {
  final client = Client(args.first);
  Future<void> call(String name, Future<Object?> Function() run) async {
    try {
      await run();
      print('$name ok');
    } on AgentException catch (error) {
      print('$name ${error.kind.name}: ${error.message}');
    } on Object catch (error) {
      print('$name failed: ${error.runtimeType}');
    }
  }

  try {
    await call('agents.send', () => client.agents.send('t-s71', 'Hi'));
    await call(
      'agents.sendToChat',
      () => client.agents.sendToChat(999999, 'Hi'),
    );
    await call('agents.keys', () => client.agents.keys('t-s71', 'enter'));
    await call('agents.interrupt', () => client.agents.interrupt('t-s71'));
    await call(
      'agents.launch with a task',
      () => client.agents.launch(
        LaunchRequest(kind: AgentKind.claude, cwd: '/s71-none', task: 'Hi'),
      ),
    );
    await call(
      'approvals.answer',
      () => client.approvals.answer('a-s71', true),
    );
    await call(
      'decisions.note',
      () => client.decisions.note(999999, 1, 'q', 'Hi'),
    );
    await call(
      'decisions.answer',
      () => client.decisions.answer(999999, 1, ['A'], null),
    );
    await call(
      'pages.note',
      () => client.pages.note(999999, 1, 'body', 'div', null, 'Hi'),
    );
    await call('pages.write', () => client.pages.write(999999, 'n1', 'Hi'));
    await call(
      'pages.setNotes',
      () => client.pages.setNotes(999999, PageNotes.atOnce),
    );
    await call('pages.sendNotes', () => client.pages.sendNotes(999999));
    await call('pages.delete', () => client.pages.delete(999999, 'n1'));
    await call(
      'pages.edit',
      () => client.pages.edit(999999, 'n1', 'Hi'),
    );
    await call(
      'pages.resolveNote',
      () => client.pages.resolveNote(999999, 'n1'),
    );
    await call(
      'decisions.delete',
      () => client.decisions.delete(999999, 'n1'),
    );
    await call(
      'decisions.edit',
      () => client.decisions.edit(999999, 'n1', 'Hi'),
    );
    await call('chats.seen', () => client.chats.seen(999999));
    // Reset now spends one of Codex's account's resets (S145).
    await call('machine.resetCodex', () => client.machine.resetCodex());
    // And by the agent's kind (S180).
    await call(
      'machine.resetUsage',
      () => client.machine.resetUsage(AgentKind.codex),
    );
    await call('state.ask', () => client.state.ask(999999, 'build', 'Hi'));
    await call(
      'projects.make',
      () => client.projects.make('/s71-none', 'none', color: '#2f6fcf'),
    );
    await call(
      'projects.setColor',
      () => client.projects.setColor(999999, '#2f6fcf'),
    );
    await call(
      'agents.pick',
      () => client.agents.pick(999999, 'Opus', 'high'),
    );
    await call(
      'agents.terminal',
      () => client.agents.terminal(999999, Stream<int>.empty()).first,
    );
    await call(
      'agents.resumeInterrupted',
      () => client.agents.resumeInterrupted(999999),
    );
    await call(
      'agents.resumeAllInterrupted',
      () => client.agents.resumeAllInterrupted(),
    );
    await call('agents.updateAll', () => client.agents.updateAll());
    await call(
      'notes.postIssue',
      () => client.notes.postIssue(
        '0b7f6a1e-2c3d-4e5f-8a9b-0c1d2e3f4a99',
        'Hi',
        'Hi',
      ),
    );
    await call(
      'agents.launch with no task',
      () => client.agents.launch(
        LaunchRequest(kind: AgentKind.claude, cwd: '/s71-none'),
      ),
    );
    await call('changes.list', () => client.changes.list());
  } finally {
    client.close();
  }
}
''';

/// The calls [ownerCalls] makes that speak for the owner, in its order.
const spoken = [
  'agents.send',
  'agents.sendToChat',
  'agents.keys',
  'agents.interrupt',
  'agents.launch with a task',
  'approvals.answer',
  'decisions.note',
  'decisions.answer',
  'pages.note',
  'pages.write',
  'pages.setNotes',
  'pages.sendNotes',
  'pages.delete',
  'pages.edit',
  'pages.resolveNote',
  'decisions.delete',
  'decisions.edit',
  'chats.seen',
  'machine.resetCodex',
  'machine.resetUsage',
  'state.ask',
  'projects.make',
  'projects.setColor',
  'agents.pick',
  'agents.terminal',
  'agents.resumeInterrupted',
  'agents.resumeAllInterrupted',
  'agents.updateAll',
  'notes.postIssue',
];

/// Only the app speaks for the owner (SPEC §20, Only the app speaks for
/// you): against the server on the port it bound, each call that speaks or
/// answers for the owner is refused to a process carrying `RUDDR_AGENT`,
/// the connection's peer on this machine, and goes on for the app's.
void main() {
  final client = '${Directory.current.parent.path}/ruddr_client';
  late StartedServer server;
  late FakeAccounts accounts;
  late String script;

  setUpAll(() async {
    final core = await FakeHcCore.start();
    addTearDown(core.stop);
    // Codex is its stand-in: Reset now never reaches a real account.
    accounts = await FakeAccounts.start();
    server = await StartedServer.start(
      environment: {
        'HC_SOCKET': core.socketPath,
        'RUDDR_CODEX': await accounts.codexProgram(),
      },
    );
    addTearDown(server.stop);
    await until(() => core.connections > 0);
    final folder = await Directory.systemTemp.createTemp('owner.');
    addTearDown(() => folder.delete(recursive: true));
    script = '${folder.path}/owner_calls.dart';
    await File(script).writeAsString(ownerCalls);
  });

  /// [ownerCalls]' lines, run in a process whose environment is
  /// [environment] alone, by call.
  Future<Map<String, String>> callsWith(Map<String, String> environment) async {
    final result = await Process.run(
      Platform.resolvedExecutable,
      [
        '--packages=$client/.dart_tool/package_config.json',
        script,
        'http://127.0.0.1:${server.port}/',
      ],
      environment: environment,
      includeParentEnvironment: false,
      stdoutEncoding: utf8,
    );
    if (result.exitCode != 0) {
      throw StateError('The calls failed: ${result.stderr}');
    }
    return {
      for (final line in (result.stdout as String).trim().split('\n'))
        for (final name in [
          ...spoken,
          'agents.launch with no task',
          'changes.list',
        ])
          if (line.startsWith('$name ')) name: line.substring(name.length + 1),
    };
  }

  group(
    'Given the server, when a process carrying RUDDR_AGENT=1, an agent\'s, makes each call that speaks for the owner, a launch with no task and a read of the server\'s changes,',
    () {
      late Map<String, String> answers;

      setUpAll(() async {
        answers = await callsWith({'RUDDR_AGENT': '1'});
      });

      test(
        'then each call that speaks for the owner is refused as the owner\'s voice, naming `ruddr agent send chat:<n>`.',
        () {
          expect(
            {for (final name in spoken) name: answers[name]},
            {
              for (final name in spoken)
                name:
                    'unauthorized: that\'s the owner\'s voice: use '
                    '`ruddr agent send chat:<n>`',
            },
          );
        },
      );

      test(
        'then its launch with no task goes on, refused only for its folder.',
        () {
          expect(
            answers['agents.launch with no task'],
            'invalid: no folder at /s71-none',
          );
        },
      );

      test('then its read of the server\'s changes goes on.', () {
        expect(answers['changes.list'], 'ok');
      });
    },
  );

  group(
    'Given the server, with Codex\'s account holding no reset and its week 80% used, when a process with no agent\'s marker, as the app, makes the same calls,',
    () {
      late Map<String, String> answers;

      setUpAll(() async {
        await accounts.codexHolds(
          rateLimits: {
            'primary': codexWindow(
              used: 80,
              minutes: 10080,
              resetsAt: DateTime.utc(2026, 11, 15),
            ),
          },
          resetsLeft: 0,
        );
        answers = await callsWith({});
      });

      test('then none is refused as the owner\'s voice.', () {
        expect(
          [
            for (final name in spoken)
              if (answers[name]?.contains('owner\'s voice') ?? true) name,
          ],
          isEmpty,
        );
      });

      test(
        'then its launch with a task goes on, refused only for its folder.',
        () {
          expect(
            answers['agents.launch with a task'],
            'invalid: no folder at /s71-none',
          );
        },
      );

      test(
        'then its Reset now goes on, refused only as Codex\'s account holds no reset.',
        () {
          expect(
            answers['machine.resetCodex'],
            'invalid: Codex\'s account has no resets left',
          );
        },
      );

      test(
        'then its Reset now of the agent of kind codex goes on, refused only as Codex\'s account holds no reset.',
        () {
          expect(
            answers['machine.resetUsage'],
            'invalid: Codex\'s account has no resets left',
          );
        },
      );
    },
  );
}
