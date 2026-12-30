import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../github/support/fake_github.dart';
import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../machine/support/fake_accounts.dart';
import '../server_start_test.dart' show StartedServer;
import '../support/kernel_programs.dart';

/// Each call that speaks or answers for the owner, made by a script on
/// ruddr_client against the server given first, with ids no chat or
/// decision has, carrying the token `APP_TOKEN` names, if any (S269), as an
/// agent's own script would on the app's client, or the app itself: a
/// message, keys, a launch's first task, an Allow, a decision's note and
/// answer, a page's note and write, how and when a page's notes go and a
/// waiting one's delete (S81) and edit (S136), a question on the state, a new project and
/// a project's colour (S106), a watch of a chat's live terminal, which
/// shows whatever its agent saw (S142), and a note posted as an issue
/// (S150), a phone's push target and a code that pairs another device
/// (S269), a restart from the Mac app's build (S309), this machine's
/// account's watch, sign-in, its cancel and sign-out (S418), its plan's
/// read and a link to the site (S419), an agent's answer you report to
/// Ruddr's makers (S581), an add to this machine, an agent's own sign-in
/// and its cancel (S580), and your star for Ruddr, whether it's asked and
/// the ask's end (S642). Then a launch with no task and a
/// read of the server's changes (S90), which speak for no one. One line
/// each:
/// `<call> ok`, or `<call> <kind>: <message>` for a refusal.
const ownerCalls = r'''
import 'dart:io';

import 'package:ruddr_client/paired_key.dart';
import 'package:ruddr_client/ruddr_client.dart';

Future<void> main(List<String> args) async {
  final client = Client(args.first)
    ..authKeyProvider = PairedKey(Platform.environment['APP_TOKEN']);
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
    await call(
      'pages.setNotesLine',
      () => client.pages.setNotesLine(999999, 'Hi'),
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
    await call('reviews.reopen', () => client.reviews.reopen(999999));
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
      'devices.register',
      () => client.devices.register(DevicePlatform.android, 'phone-s269'),
    );
    await call('pairing.code', () => client.pairing.code());
    await call('machine.restart', () => client.machine.restart());
    await call('machine.add', () => client.machine.add('s71-none'));
    await call(
      'machine.signInAgent',
      () => client.machine.signInAgent(AgentKind.unknown),
    );
    await call(
      'machine.cancelAgentSignIn',
      () => client.machine.cancelAgentSignIn(),
    );
    await call('account.watch', () => client.account.watch().first);
    await call('account.signIn', () => client.account.signIn());
    await call('account.cancelSignIn', () => client.account.cancelSignIn());
    await call('account.signOut', () => client.account.signOut());
    await call('account.readPlan', () => client.account.readPlan());
    await call(
      'account.siteLink',
      () => client.account.siteLink(SiteLinkPage.account),
    );
    await call(
      'feedback.answer',
      () => client.feedback.answer(
        AnsweredWrong(quote: 'An answer.', words: '', agent: AgentKind.claude),
      ),
    );
    await call('star.watch', () => client.star.watch().first);
    await call('star.give', () => client.star.give());
    await call('star.close', () => client.star.close());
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
  'pages.setNotesLine',
  'pages.sendNotes',
  'pages.delete',
  'pages.edit',
  'pages.resolveNote',
  'reviews.reopen',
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
  'devices.register',
  'pairing.code',
  'machine.restart',
  'machine.add',
  'machine.signInAgent',
  'machine.cancelAgentSignIn',
  'account.watch',
  'account.signIn',
  'account.cancelSignIn',
  'account.signOut',
  'account.readPlan',
  'account.siteLink',
  'feedback.answer',
  'star.watch',
  'star.give',
  'star.close',
];

/// The calls [ownerCalls] makes whose classes take a token at Serverpod's
/// dispatch, before the method's own check runs (S446; SPEC §15): with no
/// token, or one the server doesn't take, Serverpod refuses them with a
/// bare 401, no words; and so the launch with no task and the read of the
/// server's changes, the agents' class and the changes' being yours alone.
const gated = {
  'agents.send',
  'agents.sendToChat',
  'agents.keys',
  'agents.interrupt',
  'agents.launch with a task',
  'decisions.note',
  'decisions.answer',
  'pages.note',
  'pages.write',
  'pages.setNotes',
  'pages.setNotesLine',
  'pages.sendNotes',
  'pages.delete',
  'pages.edit',
  'pages.resolveNote',
  'reviews.reopen',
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
  'machine.restart',
  'feedback.answer',
  'machine.add',
  'machine.signInAgent',
  'machine.cancelAgentSignIn',
  'star.watch',
  'star.give',
  'star.close',
};

/// What the script prints of Serverpod's bare 401.
const refusedBare = 'failed: ServerpodClientUnauthorized';

/// Only the app speaks for the owner (SPEC §20, Only the app speaks for
/// you; S269): against the server on the port it bound, each call that
/// speaks or answers for the owner goes on only with the token of the app
/// paired with it, and is refused without it, an agent's process's or any
/// other's.
void main() {
  final client = '${Directory.current.parent.path}/ruddr_client';
  late StartedServer server;
  late FakeAccounts accounts;
  late String program;

  setUpAll(() async {
    final core = await FakeHcCore.start();
    addTearDown(core.stop);
    // Codex is its stand-in: Reset now never reaches a real account.
    accounts = await FakeAccounts.start();
    // Ruddr's cloud is one that answers 503 to every call (S418): your
    // app's sign-in never reaches the real one.
    final cloud = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => cloud.close(force: true));
    cloud.listen((request) async {
      await request.drain<void>();
      request.response.statusCode = HttpStatus.serviceUnavailable;
      await request.response.close();
    });
    // gh is a stand-in with no login: your app's star never reaches GitHub.
    final gh = await FakeGh.make(token: null);
    server = await StartedServer.start(
      environment: {
        'HC_SOCKET': core.socketPath,
        'RUDDR_GH': gh.path,
        'RUDDR_CODEX': await accounts.codexProgram(),
        'RUDDR_CLOUD': 'http://127.0.0.1:${cloud.port}/',
      },
      agents: {'claude'},
    );
    addTearDown(server.stop);
    await until(() => core.connections > 0);
    final folder = await Directory.systemTemp.createTemp('owner.');
    addTearDown(() => folder.delete(recursive: true));
    final source = '${folder.path}/owner_calls.dart';
    await File(source).writeAsString(ownerCalls);
    program = await kernelProgram(
      source,
      packages: '$client/.dart_tool/package_config.json',
      folder: folder.path,
    );
  });

  /// [ownerCalls]' lines, run in a process whose environment is
  /// [environment] alone, by call.
  Future<Map<String, String>> callsWith(Map<String, String> environment) async {
    final result = await Process.run(
      Platform.resolvedExecutable,
      [
        '--packages=$client/.dart_tool/package_config.json',
        program,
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

  /// Each owner's call's line in [answers], by call.
  Map<String, String?> spokenIn(Map<String, String> answers) => {
    for (final name in spoken) name: answers[name],
  };

  /// Each call that speaks for the owner refused: one of [gated] bare, by
  /// Serverpod (S446), any other by its own check, with [words].
  Map<String, String> refusedAll(String words) => {
    for (final name in spoken)
      name: gated.contains(name) ? refusedBare : 'unauthorized: $words',
  };

  group(
    'Given the server with your app paired, when a process carrying RUDDR_AGENT=1, an agent\'s, with no token, makes each call that speaks for the owner, a launch with no task and a read of the server\'s changes,',
    () {
      late Map<String, String> answers;

      setUpAll(() async {
        await server.appToken;
        answers = await callsWith({'RUDDR_AGENT': '1'});
      });

      test(
        'then each call that speaks for the owner is refused, bare where its class takes a token (S446), else saying this app is older than its server.',
        () {
          expect(
            spokenIn(answers),
            refusedAll(
              'this app is older than its server: update it to answer as you',
            ),
          );
        },
      );

      test(
        'then its launch with no task is refused bare, the agents\' class being yours alone (S446).',
        () {
          expect(answers['agents.launch with no task'], refusedBare);
        },
      );

      test(
        'then its read of the server\'s changes is refused bare, the changes\' class being yours alone (S446).',
        () {
          expect(answers['changes.list'], refusedBare);
        },
      );
    },
  );

  group(
    'Given the server with your app paired, when a process with no agent\'s marker and no token, as an app from before pairing, makes the same calls,',
    () {
      late Map<String, String> answers;

      setUpAll(() async {
        await server.appToken;
        answers = await callsWith({});
      });

      test(
        'then each call that speaks for the owner is refused, bare where its class takes a token (S446), else saying this app is older than its server.',
        () {
          expect(
            spokenIn(answers),
            refusedAll(
              'this app is older than its server: update it to answer as you',
            ),
          );
        },
      );
    },
  );

  group(
    'Given the server with your app paired, when a process carrying RUDDR_AGENT=1 and a token no app was given makes the same calls,',
    () {
      late Map<String, String> answers;

      setUpAll(() async {
        await server.appToken;
        answers = await callsWith({
          'RUDDR_AGENT': '1',
          'APP_TOKEN': 'bm8tYXBwLXdhcy1naXZlbi10aGlzLXRva2VuLWV2ZXIh',
        });
      });

      test(
        'then each call that speaks for the owner is refused, bare where its class takes a token (S446), else as the owner\'s voice, naming `ruddr agent send chat:<n>`.',
        () {
          expect(
            spokenIn(answers),
            refusedAll(
              'that\'s the owner\'s voice: use `ruddr agent send chat:<n>`',
            ),
          );
        },
      );
    },
  );

  group(
    'Given the server with your app paired, and Codex\'s account holding no reset and its week 80% used, when your app makes the same calls with its token,',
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
        answers = await callsWith({'APP_TOKEN': await server.appToken});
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

      test(
        'then its add to this machine goes on, refused only as what it names is neither hc nor an agent\'s own program (S580).',
        () {
          expect(
            answers['machine.add'],
            'invalid: Ruddr adds hc and the agents\' own programs alone, and '
            's71-none is neither',
          );
        },
      );

      test('then its phone\'s push target is registered.', () {
        expect(answers['devices.register'], 'ok');
      });

      test(
        'then its sign-in goes on, refused only as Ruddr\'s cloud can\'t be reached (S418).',
        () {
          expect(
            answers['account.signIn'],
            'unavailable: Ruddr\'s cloud can\'t be reached: try again',
          );
        },
      );
    },
  );
}
