@Timeout(Duration(minutes: 3))
library;

import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/agents/outside_sessions.dart';
import 'package:test/test.dart';

import '../agents/support/fake_terminals.dart';
import '../agents/support/outside_homes.dart' show OutsideProcess;
import '../decisions/support/ask_hook.dart';
import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../server_start_test.dart' show StartedServer;
import '../support/executables.dart' show writeExecutable;
import '../support/held_programs.dart';
import '../support/kernel_programs.dart';
import '../units/support/unit_world.dart' show quietTeam;
import 'support/team_support.dart' show gitRepository;

/// Where the live app's window goes: options A, the recommendation, and B.
const window =
    "# Where does the live app's window go?\n"
    "It's a frameless WebView2 with its own title bar and size presets.\n"
    '## A. Docked, with Pop out {rec}\n'
    'In the side panel, scaled to fit.\n'
    '## B. Always its own window\n'
    'Real size every time, snapped beside the app.';

/// The app's note, as a script on ruddr_client: the newest decision
/// `<topic>/<code>` from the decisions' stream, then decisions.note on it at
/// v1, with the images whose files follow (S84). Its arguments: the server,
/// the topic, the code, the pin, the text, then each image's file.
const appNote = r'''
import 'dart:io';
import 'dart:typed_data';

import 'package:ruddr_client/paired_key.dart';
import 'package:ruddr_client/ruddr_client.dart';

Future<void> main(List<String> args) async {
  final [server, topic, code, pin, text, ...files] = args;
  // The app's calls carry its token (S269).
  final client = Client(server)
    ..authKeyProvider = PairedKey(Platform.environment['APP_TOKEN']);
  try {
    final snapshot = await client.decisions.watch().first;
    final row = snapshot.decisions!.lastWhere(
      (row) => row.topic == topic && row.code == code,
    );
    await client.decisions.note(
      row.id!,
      1,
      pin,
      text,
      images: [
        for (final file in files)
          ChatImage(
            name: file.substring(file.lastIndexOf('/') + 1),
            bytes: ByteData.sublistView(File(file).readAsBytesSync()),
          ),
      ],
    );
  } finally {
    client.close();
  }
}
''';

/// The app's read of the newest decision `<topic>/<code>`'s row, as a
/// script on ruddr_client: it prints the row's id, the version you saw and
/// whether a reply is unseen. Its arguments: the server, the topic, the
/// code.
const appRow = r'''
import 'dart:io';

import 'package:ruddr_client/paired_key.dart';
import 'package:ruddr_client/ruddr_client.dart';

Future<void> main(List<String> args) async {
  final [server, topic, code] = args;
  final client = Client(server)
    ..authKeyProvider = PairedKey(Platform.environment['APP_TOKEN']);
  try {
    final snapshot = await client.decisions.watch().first;
    final row = snapshot.decisions!.lastWhere(
      (row) => row.topic == topic && row.code == code,
    );
    print('${row.id} ${row.seenVersion} ${row.replyUnseen}');
  } finally {
    client.close();
  }
}
''';

/// The app's question on a block, as a script on ruddr_client: state.ask
/// on chat `<chat>`'s block `<block>`. Its arguments: the server, the
/// chat, the block, the text.
const appAsk = r'''
import 'dart:io';

import 'package:ruddr_client/paired_key.dart';
import 'package:ruddr_client/ruddr_client.dart';

Future<void> main(List<String> args) async {
  final [server, chat, block, text] = args;
  // The app's calls carry its token (S269).
  final client = Client(server)
    ..authKeyProvider = PairedKey(Platform.environment['APP_TOKEN']);
  try {
    await client.state.ask(int.parse(chat), block, text);
  } finally {
    client.close();
  }
}
''';

/// `ruddr_client/bin/ruddr.dart`, the agents' CLI (SPEC §20), against the
/// server on the port it bound, with a fake hc core: each call carries the
/// agent's RUDDR_TOKEN, prints one line, and exits 0, or 1 when refused.
/// `decision show` prints a version back, and `decision list` a line per
/// decision.
void main() {
  final client = '${Directory.current.parent.path}/ruddr_client';
  late FakeHcCore core;
  late FakeTerminals terminals;
  late StartedServer server;
  late String cliProgram;
  late String appNoteProgram;
  late String appRowProgram;
  late String appAskProgram;

  setUpAll(() async {
    core = await FakeHcCore.start();
    addTearDown(core.stop);
    terminals = FakeTerminals(core);
    server = await StartedServer.start(
      environment: {'HC_SOCKET': core.socketPath},
      agents: {'claude'},
    );
    addTearDown(server.stop);
    // Its agents load their sessions from the homes the server reads.
    terminals.outside = OutsideSessions(
      homes: {
        AgentKind.claude: '${server.home}/.claude',
        AgentKind.codex: '${server.home}/.codex',
      },
    );
    await until(() => core.connections > 0);
  });

  setUpAll(() async {
    final folder = await Directory.systemTemp.createTemp('app.');
    addTearDown(() => folder.delete(recursive: true));
    final scripts = {
      'app_note': appNote,
      'app_row': appRow,
      'app_ask': appAsk,
    };
    for (final MapEntry(key: name, value: source) in scripts.entries) {
      await File('${folder.path}/$name.dart').writeAsString(source);
    }
    // The CLI and the app's scripts, compiled once, not again at each call
    // (S447, S486).
    Future<String> compiled(String script) => kernelProgram(
      script,
      packages: '$client/.dart_tool/package_config.json',
      folder: folder.path,
    );
    [
      cliProgram,
      appNoteProgram,
      appRowProgram,
      appAskProgram,
    ] = await Future.wait([
      heldProgram(
        '$client/bin/ruddr.dart',
        packages: '$client/.dart_tool/package_config.json',
      ),
      for (final name in scripts.keys) compiled('${folder.path}/$name.dart'),
    ]);
  });

  /// Runs the CLI with [args] and [token], piping in [input], in
  /// [workingDirectory] if given.
  Future<ProcessResult> ruddr(
    List<String> args, {
    String? token,
    String input = '',
    String? workingDirectory,
  }) async {
    final process = await Process.start(
      Platform.resolvedExecutable,
      [
        '--packages=$client/.dart_tool/package_config.json',
        cliProgram,
        ...args,
      ],
      environment: {
        'RUDDR_SERVER': 'http://127.0.0.1:${server.port}/',
        'RUDDR_TOKEN': ?token,
      },
      includeParentEnvironment: false,
      workingDirectory: workingDirectory,
    );
    process.stdin.write(input);
    await process.stdin.close();
    final out = process.stdout.transform(utf8.decoder).join();
    final err = process.stderr.transform(utf8.decoder).join();
    return ProcessResult(
      process.pid,
      await untilDone(process.exitCode, '`ruddr ${args.join(' ')}` to exit'),
      await untilDone(out, "`ruddr ${args.join(' ')}`'s output"),
      await untilDone(err, "`ruddr ${args.join(' ')}`'s errors"),
    );
  }

  /// The token the agent the server launched last got.
  String lastLaunchedTokenOf() =>
      (core.calls.lastWhere((call) => call.$1 == 'terminal.run').$2['env']
              as Map)['RUDDR_TOKEN']
          as String;

  /// Has the server launch Claude in [cwd], else in a scratch folder of
  /// its own, so in a project of its own, and returns the token its agent
  /// got.
  Future<String> launchedToken({String? cwd}) async {
    final folder = cwd == null
        ? await Directory.systemTemp.createTemp('work.')
        : Directory(cwd);
    if (cwd == null) addTearDown(() => folder.delete(recursive: true));
    final http = HttpClient();
    addTearDown(() => http.close(force: true));
    final request = await http.post('127.0.0.1', server.port, '/agents/launch');
    request.headers
      ..contentType = ContentType.json
      ..set(HttpHeaders.authorizationHeader, 'Bearer ${await server.appToken}');
    request.write(
      jsonEncode({
        'request': {'kind': 'claude', 'cwd': folder.path},
      }),
    );
    final response = await request.close();
    final body = await response.transform(utf8.decoder).join();
    if (response.statusCode != HttpStatus.ok) {
      throw StateError('The launch answered ${response.statusCode}: $body');
    }
    return lastLaunchedTokenOf();
  }

  /// The chat of the agent the server launched last.
  int lastLaunchedChat() => int.parse(
    (core.calls.lastWhere((call) => call.$1 == 'terminal.run').$2['labels']
            as Map)['ruddr.chat']
        as String,
  );

  /// The chat [printed] names, as `brought in builder, chat 12: …` does.
  int chatIn(Object? printed) =>
      int.parse(RegExp('chat ([0-9]+)').firstMatch('$printed')![1]!);

  /// The newest page of chat [chatId]'s history, as the app reads it, as
  /// JSON.
  Future<Map<String, Object?>> pageOf(int chatId) async {
    final http = HttpClient();
    addTearDown(() => http.close(force: true));
    final request = await http.post('127.0.0.1', server.port, '/chat/page');
    request.headers
      ..contentType = ContentType.json
      ..set(HttpHeaders.authorizationHeader, 'Bearer ${await server.appToken}');
    request.write(jsonEncode({'chatId': chatId}));
    final response = await request.close();
    final body = await response.transform(utf8.decoder).join();
    if (response.statusCode != HttpStatus.ok) {
      throw StateError('The page answered ${response.statusCode}: $body');
    }
    return jsonDecode(body) as Map<String, Object?>;
  }

  /// Asks [text] on chat [chatId]'s block [block], as the app does, with
  /// its token: only the app speaks for you (SPEC §20, S269).
  Future<void> askAsTheApp(int chatId, String block, String text) async {
    final result = await Process.run(
      Platform.resolvedExecutable,
      [
        '--packages=$client/.dart_tool/package_config.json',
        appAskProgram,
        'http://127.0.0.1:${server.port}/',
        '$chatId',
        block,
        text,
      ],
      environment: {'APP_TOKEN': await server.appToken},
      includeParentEnvironment: false,
    );
    if (result.exitCode != 0) {
      throw StateError('The question failed: ${result.stderr}');
    }
  }

  /// The newest decision [topic]/[code]'s row as the app reads it, through
  /// ruddr_client: its id, the version you saw and whether a reply is
  /// unseen.
  Future<({int id, int seenVersion, bool replyUnseen})> rowAsTheApp(
    String topic,
    String code,
  ) async {
    final result = await Process.run(
      Platform.resolvedExecutable,
      [
        '--packages=$client/.dart_tool/package_config.json',
        appRowProgram,
        'http://127.0.0.1:${server.port}/',
        topic,
        code,
      ],
      environment: {'APP_TOKEN': await server.appToken},
    );
    if (result.exitCode != 0) {
      throw StateError('The app\'s read failed: ${result.stderr}');
    }
    final [id, seen, unseen] = (result.stdout as String).trim().split(' ');
    return (
      id: int.parse(id),
      seenVersion: int.parse(seen),
      replyUnseen: unseen == 'true',
    );
  }

  /// Notes [text] on [pin] of the newest decision [topic]/[code] at v1,
  /// with the images in [files] (S84), as the app does, through
  /// ruddr_client.
  Future<void> noteAsTheApp(
    String topic,
    String code,
    String pin,
    String text, {
    List<String> files = const [],
  }) async {
    // The app's process, with its token (SPEC §20, S269).
    final result = await Process.run(
      Platform.resolvedExecutable,
      [
        '--packages=$client/.dart_tool/package_config.json',
        appNoteProgram,
        'http://127.0.0.1:${server.port}/',
        topic,
        code,
        pin,
        text,
        ...files,
      ],
      environment: {'APP_TOKEN': await server.appToken},
      includeParentEnvironment: false,
    );
    if (result.exitCode != 0) {
      throw StateError('The app\'s note failed: ${result.stderr}');
    }
  }

  /// Runs the CLI with [args] as [ruddr] does, and returns what it
  /// printed; a setup's step that's refused fails with its words
  /// (mechanics only).
  Future<String> ruddrOk(
    List<String> args, {
    required String token,
    String input = '',
  }) async {
    final ran = await ruddr(args, token: token, input: input);
    if (ran.exitCode != 0) {
      throw StateError(
        '`ruddr ${args.join(' ')}` exited ${ran.exitCode}: '
        '${ran.stdout}${ran.stderr}',
      );
    }
    return ran.stdout as String;
  }

  /// A coordinator the server launched in a git repository of its own,
  /// whose HEAD its units' patches apply on, with Claude's implementer and
  /// reviewer roles, its team taking [settings] as its team.yaml, gone
  /// after the group, and its server-implementer and server-reviewer,
  /// started with `agent start`: their tokens (mechanics only).
  Future<({String coordinator, String implementer, String reviewer})> unitTeam(
    String settings,
  ) async {
    final teamYaml = File('${server.folder}/team.yaml');
    await teamYaml.writeAsString(settings);
    addTearDown(() async {
      if (await teamYaml.exists()) await teamYaml.delete();
    });
    final folder = await gitRepository();
    // Its project's roles, which `agent start` starts them in.
    for (final role in ['implementer', 'reviewer']) {
      final file = File('$folder/.agents/roles/$role.md');
      await file.parent.create(recursive: true);
      await file.writeAsString('---\nagent: claude\n---\nWork the units.\n');
    }
    final coordinator = await launchedToken(cwd: folder);
    final members = <String>[];
    for (final (role, name) in [
      ('implementer', 'server-implementer'),
      ('reviewer', 'server-reviewer'),
    ]) {
      await ruddrOk(
        ['agent', 'start', role, '--name', name],
        token: coordinator,
        input: 'Work the units.\n',
      );
      members.add(lastLaunchedTokenOf());
    }
    return (
      coordinator: coordinator,
      implementer: members[0],
      reviewer: members[1],
    );
  }

  /// Adds unit [name] for [team]'s server-implementer with `unit add`, and
  /// takes it through `unit next`, `unit done` and `unit findings` to its
  /// review round [round], in the reviewer's hand: each round's patch adds
  /// a file of its own, and each round before [round] goes back with a
  /// blocker that says how the owner meets it (mechanics only).
  Future<void> inReviewByCli(
    ({String coordinator, String implementer, String reviewer}) team,
    String name, {
    required int round,
  }) async {
    await ruddrOk(
      ['unit', 'add', 'server-implementer'],
      token: team.coordinator,
      input: '- **$name. Notes**\n\nKeep the notes.\n',
    );
    await ruddrOk(['unit', 'next'], token: team.implementer);
    final patches = await Directory.systemTemp.createTemp('patches.');
    addTearDown(() => patches.delete(recursive: true));
    for (var n = 1; n <= round; n++) {
      final file = '${name.toLowerCase()}-round-$n.txt';
      final patch = File('${patches.path}/$name-$n.patch');
      await patch.writeAsString(
        'diff --git a/$file b/$file\n'
        'new file mode 100644\n'
        '--- /dev/null\n'
        '+++ b/$file\n'
        '@@ -0,0 +1 @@\n'
        '+$name round $n\n',
      );
      await ruddrOk(
        ['unit', 'done', name, '--patch', patch.path],
        token: team.implementer,
        input: 'Round $n.\n',
      );
      await ruddrOk(['unit', 'next'], token: team.reviewer);
      if (n < round) {
        await ruddrOk(
          ['unit', 'findings', name],
          token: team.reviewer,
          input: 'blocker: round $n. meets: the owner sees round $n.\n',
        );
      }
    }
  }

  group('Given a chat the server launched, and the token its agent got,', () {
    late String token;

    setUpAll(() async {
      token = await launchedToken();
    });

    group('when its agent lists its team,', () {
      late ProcessResult listed;

      setUpAll(() async {
        listed = await ruddr(['agent', 'ls'], token: token);
      });

      test('then it prints that it has no members.', () {
        expect(listed.stdout, 'no members\n', reason: '${listed.stderr}');
      });

      test('then it exits 0.', () {
        expect(listed.exitCode, 0);
      });
    });

    group('when its agent sends "Hi" to a name none in its team has,', () {
      late ProcessResult sent;

      setUpAll(() async {
        sent = await ruddr(
          ['agent', 'send', 'designer'],
          token: token,
          input: 'Hi\n',
        );
      });

      test('then it prints the refusal.', () {
        expect(
          sent.stdout,
          'refused: no designer in your team\n',
          reason: '${sent.stderr}',
        );
      });

      test('then it exits 1.', () {
        expect(sent.exitCode, 1);
      });
    });

    test(
      'when a call carries a token no launch gave, '
      'then it is refused, and exits 1.',
      () async {
        final result = await ruddr(['agent', 'ls'], token: 'made-up');

        expect(
          (result.stdout, result.exitCode),
          (
            'refused: this call carries no token of a live chat: only an '
                'agent the app started can call\n',
            1,
          ),
        );
      },
    );
  });

  group(
    'Given a chat the server launched, and the token its agent got (S372),',
    () {
      late String token;

      setUpAll(() async {
        token = await launchedToken();
      });

      group(
        "when its agent writes state.md's rows from a table whose first rule names the desktop and the phone, then lists them,",
        () {
          late String added;
          late ProcessResult listed;

          setUpAll(() async {
            added = await ruddrOk(
              ['rows', 'add', 'state.md'],
              token: token,
              input:
                  '| Section | Rule | Place |\n'
                  '|---|---|---|\n'
                  '| Strip | Headline under the head | desktop, phone |\n'
                  '| Read | The read line glides | |\n',
            );
            listed = await ruddr(['rows', 'ls', 'state.md'], token: token);
          });

          test('then the add prints its three rows.', () {
            expect(added, 'state.md · 3 rows · #1 to #3\n');
          });

          test(
            'then the list prints them back in their order, a row per place, and exits 0.',
            () {
              expect(
                (listed.stdout, listed.exitCode),
                (
                  'state.md#1 · open · Strip: Headline under the head · '
                      'desktop\n'
                      'state.md#2 · open · Strip: Headline under the head · '
                      'phone\n'
                      'state.md#3 · open · Read: The read line glides\n',
                  0,
                ),
                reason: '${listed.stderr}',
              );
            },
          );
        },
      );
    },
  );

  group(
    'Given a chat the server launched, with no units, and the token its agent got,',
    () {
      late String token;

      setUpAll(() async {
        token = await launchedToken();
      });

      group('when its agent asks for unit S1 (S79),', () {
        late ProcessResult shown;

        setUpAll(() async {
          shown = await ruddr(['unit', 'show', 'S1'], token: token);
        });

        test('then it prints that its team has none.', () {
          expect(
            shown.stdout,
            'refused: no unit S1 in your team\n',
            reason: '${shown.stderr}',
          );
        });

        test('then it exits 1.', () {
          expect(shown.exitCode, 1);
        });
      });

      test(
        'when its agent opens cloud/p1, waiting, and releases S1 with --decision cloud/p1 and a ruling piped in (L205), '
        "then the release prints that cloud/p1 waits on the owner's answer, and exits 1.",
        () async {
          await ruddr(
            ['decision', 'open', '--topic', 'cloud', '--waits'],
            token: token,
            input:
                '# Once the cloud took the code, is it checked again?\n'
                '## A. Nothing checks it again\n'
                '## B. The coordinator checks it again\n',
          );

          final released = await ruddr(
            ['unit', 'release', 'S1', '--decision', 'cloud/p1'],
            token: token,
            input: 'Nothing checks it again.\n',
          );

          expect(
            (released.stdout, released.exitCode),
            (
              "refused: cloud/p1 isn't settled: it waits on the owner's "
                  'answer\n',
              1,
            ),
          );
        },
      );
    },
  );

  group(
    'Given a chat the server launched, with no thread, and the token its agent got,',
    () {
      late String token;

      setUpAll(() async {
        token = await launchedToken();
      });

      group(
        'when its agent opens thread "Parser" with its first message, replies in it, and resolves it (S94),',
        () {
          late List<ProcessResult> calls;

          setUpAll(() async {
            calls = [
              await ruddr(
                ['thread', 'open', '--topic', 'Parser'],
                token: token,
                input: 'The parser is done.\n',
              ),
              await ruddr(
                ['thread', 'reply', 't1'],
                token: token,
                input: 'Its tests pass.\n',
              ),
              await ruddr(['thread', 'resolve', 't1'], token: token),
            ];
          });

          test('then each prints its line.', () {
            expect(
              [for (final call in calls) call.stdout],
              ['t1 · Parser\n', 't1 · replied\n', 't1 · resolved\n'],
              reason: [for (final call in calls) call.stderr].join(),
            );
          });

          test('then each exits 0.', () {
            expect([for (final call in calls) call.exitCode], [0, 0, 0]);
          });
        },
      );
    },
  );

  group('Given a chat the server launched, and the token its agent got,', () {
    late String token;

    setUpAll(() async {
      token = await launchedToken();
    });

    group(
      'when its agent opens "Where does the live app\'s window go?" in topic shell, waiting, its Markdown piped in,',
      () {
        late ProcessResult opened;

        setUpAll(() async {
          opened = await ruddr(
            ['decision', 'open', '--topic', 'shell', '--waits'],
            token: token,
            input: '$window\n',
          );
        });

        test(
          "then it prints \"shell/p1 · waiting · v1 · on their screen now: don't retell it\".",
          () {
            expect(
              opened.stdout,
              "shell/p1 · waiting · v1 · on their screen now: don't retell it\n",
              reason: '${opened.stderr}',
            );
          },
        );

        test('then it exits 0.', () {
          expect(opened.exitCode, 0);
        });
      },
    );

    test(
      'when its agent opens "Can I merge the picker branch into main?" in topic merge, a check waited for with --answer Approve, and shows it, '
      'then the show says its answer is Approve, and both exit 0.',
      () async {
        final opened = await ruddr(
          [
            'decision',
            'open',
            '--topic',
            'merge',
            '--check',
            '--waits',
            '--answer',
            'Approve',
          ],
          token: token,
          input: '# Can I merge the picker branch into main?\n',
        );
        final shown = await ruddr([
          'decision',
          'show',
          'merge/c1',
        ], token: token);

        expect(
          (
            (shown.stdout as String).split('\n').first,
            opened.exitCode,
            shown.exitCode,
          ),
          ('merge/c1 · waiting · on the owner · answer Approve · v1', 0, 0),
        );
      },
    );
  });

  group(
    'Given a chat the server launched, with shell/p1 "Where does the live app\'s window go?" open, waiting,',
    () {
      late String token;

      setUpAll(() async {
        token = await launchedToken();
        final opened = await ruddr(
          ['decision', 'open', '--topic', 'shell', '--waits'],
          token: token,
          input: '$window\n',
        );
        if (opened.exitCode != 0) throw StateError('${opened.stdout}');
      });

      test(
        'when its agent shows shell/p1 at version 1, '
        'then it prints its id, its state, whom it waits on and its version, then the Markdown as sent, and exits 0.',
        () async {
          final shown = await ruddr([
            'decision',
            'show',
            'shell/p1',
            '--version',
            '1',
          ], token: token);

          expect(
            (shown.stdout, shown.exitCode),
            ('shell/p1 · waiting · on the owner · v1\n$window\n', 0),
          );
        },
      );

      test(
        'when its agent lists the open decisions, '
        'then it prints shell/p1\'s line, and exits 0.',
        () async {
          final listed = await ruddr([
            'decision',
            'list',
            '--open',
          ], token: token);

          expect(
            (listed.stdout, listed.exitCode),
            (
              "shell/p1 · waiting · Where does the live app's window go?\n",
              0,
            ),
          );
        },
      );

      test(
        'when its agent finds "pop out", '
        'then it prints shell/p1, and exits 0.',
        () async {
          final found = await ruddr([
            'decision',
            'find',
            'pop',
            'out',
          ], token: token);

          expect((found.stdout, found.exitCode), ('shell/p1\n', 0));
        },
      );

      test(
        'when its agent shows shell/p1 at version 2, '
        'then it prints that it is not found, and exits 1.',
        () async {
          final shown = await ruddr([
            'decision',
            'show',
            'shell/p1',
            '--version',
            '2',
          ], token: token);

          expect(
            (shown.stdout, shown.exitCode),
            (
              'refused: shell/p1 has no v2\n',
              1,
            ),
          );
        },
      );
    },
  );

  group('Given a chat the server launched, and the token its agent got,', () {
    late String token;

    setUpAll(() async {
      token = await launchedToken();
    });

    test(
      'when its agent opens one in topic "Shell", '
      'then it prints the refusal, and exits 1.',
      () async {
        final opened = await ruddr(
          ['decision', 'open', '--topic', 'Shell', '--waits'],
          token: token,
          input: '$window\n',
        );

        expect(
          (opened.stdout, opened.exitCode),
          (
            'refused: topic "Shell": a topic is lowercase letters, digits and '
                '-\n',
            1,
          ),
        );
      },
    );

    test(
      'when its agent opens one with both --several and --check, '
      'then it prints its usage, and exits 2.',
      () async {
        final opened = await ruddr(
          [
            'decision',
            'open',
            '--topic',
            'shell',
            '--several',
            '--check',
          ],
          token: token,
          input: '$window\n',
        );

        expect(
          (opened.exitCode, (opened.stderr as String).startsWith('Usage:')),
          (2, true),
        );
      },
    );
  });

  group(
    'Given a chat the server launched, with shell/p1 "Where does the live app\'s window go?" open, waiting,',
    () {
      late String token;

      setUp(() async {
        token = await launchedToken();
        final opened = await ruddr(
          ['decision', 'open', '--topic', 'shell', '--waits'],
          token: token,
          input: '$window\n',
        );
        if (opened.exitCode != 0) throw StateError('${opened.stdout}');
      });

      test(
        'when its agent patches block A, its Markdown piped in, '
        'then it prints "shell/p1 · v2 · block A", and exits 0.',
        () async {
          final patched = await ruddr(
            ['decision', 'patch', 'shell/p1', 'A'],
            token: token,
            input: '## A. Docked, with Expand {rec}\n',
          );

          expect(
            (patched.stdout, patched.exitCode),
            (
              'shell/p1 · v2 · block A\n',
              0,
            ),
          );
        },
      );

      test(
        'when its agent captures out/a.desktop.2560.light.png, a path from its folder, '
        'then it prints "1 capture: a × desktop × 2560 × light · b has none at desktop · 2560 · light", '
        'and exits 0.',
        () async {
          final folder = await Directory.systemTemp.createTemp('work.');
          addTearDown(() => folder.delete(recursive: true));
          await Directory('${folder.path}/out').create();
          await File(
            '${folder.path}/out/a.desktop.2560.light.png',
          ).writeAsBytes(
            [137, 80, 78, 71, 13, 10, 26, 10],
          );

          final captured = await ruddr(
            ['decision', 'capture', 'shell/p1', 'out/a.desktop.2560.light.png'],
            token: token,
            workingDirectory: folder.path,
          );

          expect(
            (captured.stdout, captured.exitCode),
            (
              '1 capture: a × desktop × 2560 × light '
                  '· b has none at desktop · 2560 · light\n',
              0,
            ),
          );
        },
      );

      test(
        'when its agent settles it on A, '
        'then it prints "shell/p1 · settled on A · 0 captures kept, 0 deleted", and exits 0.',
        () async {
          final settled = await ruddr([
            'decision',
            'settle',
            'shell/p1',
            'A',
          ], token: token);

          expect(
            (settled.stdout, settled.exitCode),
            (
              'shell/p1 · settled on A · 0 captures kept, 0 deleted\n',
              0,
            ),
          );
        },
      );

      test(
        'when its agent withdraws it, "Opened twice: shell/p2 asks the same." piped in, '
        'then it prints "shell/p1 · withdrawn", and exits 0.',
        () async {
          final withdrawn = await ruddr(
            ['decision', 'withdraw', 'shell/p1'],
            token: token,
            input: 'Opened twice: shell/p2 asks the same.\n',
          );

          expect(
            (withdrawn.stdout, withdrawn.exitCode),
            ('shell/p1 · withdrawn\n', 0),
          );
        },
      );

      test(
        'when its agent waits for it, '
        'then it prints "shell/p1 · waiting · in Needs you", and exits 0.',
        () async {
          final waited = await ruddr([
            'decision',
            'wait',
            'shell/p1',
          ], token: token);

          expect(
            (waited.stdout, waited.exitCode),
            (
              'shell/p1 · waiting · in Needs you\n',
              0,
            ),
          );
        },
      );

      test(
        'when its agent links "main", '
        'then it prints the refusal, and exits 1.',
        () async {
          final linked = await ruddr([
            'decision',
            'link',
            'shell/p1',
            'main',
          ], token: token);

          expect(
            (linked.stdout, linked.exitCode),
            (
              'refused: "main" is no commit: one is 7 to 40 hex digits\n',
              1,
            ),
          );
        },
      );

      test(
        'when its agent captures nothing, '
        'then it prints its usage, and exits 2.',
        () async {
          final captured = await ruddr([
            'decision',
            'capture',
            'shell/p1',
          ], token: token);

          expect(
            (
              captured.exitCode,
              (captured.stderr as String).startsWith('Usage:'),
            ),
            (2, true),
          );
        },
      );
    },
  );

  group(
    'Given a chat the server launched, hc refusing what is typed into its agent, as for a blocked one, '
    'with shell/p1 "Where does the live app\'s window go?" open, waiting, '
    'and your note "Too small" on A, which hc doesn\'t take,',
    () {
      late String token;

      setUp(() async {
        terminals.refuseSend = 'blocked';
        addTearDown(() => terminals.refuseSend = null);
        token = await launchedToken();
        final opened = await ruddr(
          ['decision', 'open', '--topic', 'shell', '--waits'],
          token: token,
          input: '$window\n',
        );
        if (opened.exitCode != 0) throw StateError('${opened.stdout}');
        await noteAsTheApp('shell', 'p1', 'A', 'Too small');
      });

      test(
        'when its agent replies to n1, its Markdown piped in, '
        'then it prints "n2", and exits 0.',
        () async {
          final replied = await ruddr(
            ['decision', 'reply', 'shell/p1', 'n1'],
            token: token,
            input: 'Made it bigger in v2.\n',
          );

          expect((replied.stdout, replied.exitCode), ('n2\n', 0));
        },
      );

      test(
        'when its agent replies to n2, '
        'then it prints the refusal, and exits 1.',
        () async {
          final replied = await ruddr(
            ['decision', 'reply', 'shell/p1', 'n2'],
            token: token,
            input: 'Made it bigger in v2.\n',
          );

          expect(
            (replied.stdout, replied.exitCode),
            ('refused: shell/p1 has no note or answer n2\n', 1),
          );
        },
      );

      test(
        'when its agent replies with no note named, '
        'then it prints its usage, and exits 2.',
        () async {
          final replied = await ruddr(
            ['decision', 'reply', 'shell/p1'],
            token: token,
            input: 'Made it bigger in v2.\n',
          );

          expect(
            (
              replied.exitCode,
              (replied.stderr as String).startsWith('Usage:'),
            ),
            (2, true),
          );
        },
      );
    },
  );

  group(
    'Given a chat the server launched, with shell/p1 "Where does the live app\'s window go?" open, waiting,',
    () {
      late int chatId;

      setUp(() async {
        final token = await launchedToken();
        chatId = lastLaunchedChat();
        final opened = await ruddr(
          ['decision', 'open', '--topic', 'shell', '--waits'],
          token: token,
          input: '$window\n',
        );
        if (opened.exitCode != 0) throw StateError('${opened.stdout}');
      });

      test(
        'when you note "Too small" on A, and its agent rests, '
        'then the server types it into its agent, in a ruddr-watch block.',
        () async {
          final terminal = terminals.records.entries
              .singleWhere(
                (record) =>
                    (record.value['labels'] as Map)['ruddr.chat'] == '$chatId',
              )
              .key;
          terminals.status(terminal, 'idle');
          List<Object?> typed() => [
            for (final (method, params) in core.calls)
              if (method == 'terminal.send' && params['terminal'] == terminal)
                params['text'],
          ];
          await noteAsTheApp('shell', 'p1', 'A', 'Too small');
          await until(() => typed().isNotEmpty);

          expect(typed(), [
            '<ruddr-watch>\n'
                'shell/p1 note n1 on A · “Too small”\n'
                '</ruddr-watch>',
          ]);
        },
      );

      test(
        'when you note "Too small" on A, '
        'then its chat\'s page holds the decision\'s card and the note\'s line.',
        () async {
          await noteAsTheApp('shell', 'p1', 'A', 'Too small');
          final page = await pageOf(chatId);

          expect(
            [
              for (final item in page['items']! as List) (item as Map)['kind'],
            ],
            ['decisionCard', 'decisionLine'],
          );
        },
      );
    },
  );

  group(
    'Given a chat the server launched, its agent idle, and the token its agent got,',
    () {
      late String token;

      setUpAll(() async {
        token = await launchedToken();
        final chatId = lastLaunchedChat();
        final terminal = terminals.records.entries
            .singleWhere(
              (record) =>
                  (record.value['labels'] as Map)['ruddr.chat'] == '$chatId',
            )
            .key;
        terminals.status(terminal, 'idle');
      });

      test(
        'when its agent compacts itself, naming none, with the focus "S175 in hand." piped in (S175), '
        'then it prints the refusal, which names the form a coordinator compacts its member with, and exits 1.',
        () async {
          final compacted = await ruddr(
            ['agent', 'compact'],
            token: token,
            input: 'S175 in hand.\n',
          );

          expect(
            (compacted.stdout, compacted.exitCode),
            (
              'refused: no agent compacts itself: name your member, '
                  '`ruddr agent compact <name>`\n',
              1,
            ),
            reason: '${compacted.stderr}',
          );
        },
      );
    },
  );

  test(
    'Given no RUDDR_TOKEN, '
    'when the CLI is called, '
    'then it refuses without asking the server, and exits 1.',
    () async {
      final calls = core.callsButStatus.length;
      final result = await ruddr(['agent', 'ls']);

      expect(
        (result.stdout, result.exitCode, core.callsButStatus.length),
        (
          'refused: no RUDDR_TOKEN: only an agent the app started can '
              'call\n',
          1,
          calls,
        ),
      );
    },
  );

  group(
    'Given the owner\'s shell, with no RUDDR_TOKEN, '
    'and a server whose chats\' state no one opened,',
    () {
      /// [day] as `ruddr savings` names it: `2026-11-12`.
      String dayOf(DateTime day) =>
          '${day.year}-${'${day.month}'.padLeft(2, '0')}-'
          '${'${day.day}'.padLeft(2, '0')}';

      test(
        'when the owner runs `ruddr savings`, '
        'then it prints that the state was never opened in the last 7 days, '
        'and exits 0.',
        () async {
          final today = DateTime.now();
          final read = await ruddr(['savings']);

          expect(
            (read.stdout, read.exitCode),
            (
              '${dayOf(DateTime(today.year, today.month, today.day - 6))} to '
                  '${dayOf(today)}: where things stand never opened\n',
              0,
            ),
          );
        },
      );

      test(
        'when the owner runs `ruddr savings --days 0`, '
        'then it prints the server\'s refusal, and exits 1.',
        () async {
          final read = await ruddr(['savings', '--days', '0']);

          expect(
            (read.stdout, read.exitCode),
            (
              'refused: savings reads 1 to 366 days, the year the log keeps: '
                  'not 0\n',
              1,
            ),
          );
        },
      );
    },
  );

  group(
    'Given a chat the server launched, the token its agent got, '
    'and its hooks with the agents\' CLI on their PATH,',
    () {
      late String token;
      late AskHook hook;

      setUpAll(() async {
        token = await launchedToken();
        hook = await AskHook.withCli([
          Platform.resolvedExecutable,
          '--packages=$client/.dart_tool/package_config.json',
          cliProgram,
        ]);
      });

      group(
        'when its Claude asks "Should the button be red or blue?", headed "Button color", '
        'with AskUserQuestion,',
        () {
          late AskHookRun run;
          late ProcessResult shown;

          setUpAll(() async {
            run = await hook.run(
              {
                'questions': [
                  {
                    'question': 'Should the button be red or blue?',
                    'header': 'Button color',
                    'options': [
                      {
                        'label': 'Red',
                        'description': 'Warm, and it stands out.',
                        'preview': '+-----+\n| Red |\n+-----+',
                      },
                      {'label': 'Blue', 'description': 'Calm.'},
                    ],
                    'multiSelect': false,
                  },
                ],
              },
              environment: {
                'RUDDR_AGENT': '1',
                'RUDDR_HOOKS': hook.hooks,
                'RUDDR_TOKEN': token,
                'RUDDR_SERVER': 'http://127.0.0.1:${server.port}/',
              },
            );
            shown = await ruddr([
              'decision',
              'show',
              'button-color/p1',
            ], token: token);
          });

          test(
            'then its hook denies the call with the server\'s words, naming button-color/p1.',
            () {
              expect(jsonDecode(run.stdout), {
                'hookSpecificOutput': {
                  'hookEventName': 'PreToolUse',
                  'permissionDecision': 'deny',
                  'permissionDecisionReason':
                      'The owner answers in Ruddr: your question is the '
                      'decision button-color/p1, waiting in Needs you. Its '
                      'answer comes typed into your chat, a line of a '
                      '`<ruddr-watch>` message. Ask nothing again, neither in '
                      'prose nor with AskUserQuestion.',
                },
              });
            },
          );

          test(
            'then button-color/p1 waits for your answer, its question and options as Claude gave them.',
            () {
              expect(
                shown.stdout,
                'button-color/p1 · waiting · on the owner · v1\n'
                '# Should the button be red or blue?\n'
                '## A. Red\n'
                'Warm, and it stands out.\n'
                '\n'
                '```\n'
                '+-----+\n'
                '| Red |\n'
                '+-----+\n'
                '```\n'
                '## B. Blue\n'
                'Calm.\n',
              );
            },
          );
        },
      );
    },
  );

  group(
    'Given a chat the server launched, the token its agent got, and Claude\'s status line in its terminal, through the agents\' CLI, under a PATH with neither GNU date nor jq,',
    () {
      late String token;
      late String terminal;
      late String cli;

      setUpAll(() async {
        token = await launchedToken();
        terminal = terminals.records.keys.last;
        final folder = await Directory.systemTemp.createTemp('status-line.');
        addTearDown(() => folder.delete(recursive: true));
        cli = '${folder.path}/ruddr';
        writeExecutable(
          cli,
          '#!/bin/sh\n'
          'exec ${Platform.resolvedExecutable} '
          '--packages=$client/.dart_tool/package_config.json '
          '$cliProgram "\$@"\n',
        );
      });

      group(
        'when Claude draws its line with its week 36% used, on claude-haiku-5-5 at low (S268),',
        () {
          late int before;
          late int after;
          late Map<String, String> labels;

          setUpAll(() async {
            before = DateTime.now().millisecondsSinceEpoch ~/ 1000;
            final process = await Process.start(
              '/bin/sh',
              ['hooks/statusline.sh'],
              environment: {
                'PATH': '/nowhere',
                'HOME': '/nowhere',
                'RUDDR_AGENT': '1',
                'RUDDR_TOKEN': token,
                'HC_TERMINAL_ID': terminal,
                'RUDDR_SERVER': 'http://127.0.0.1:${server.port}/',
                'RUDDR_CLI': cli,
              },
              includeParentEnvironment: false,
            );
            process.stdin.write(
              jsonEncode({
                'model': {'id': 'claude-haiku-5-5'},
                'effort': {'level': 'low'},
                'rate_limits': {
                  'seven_day': {'used_percentage': 36, 'resets_at': 1795132800},
                },
              }),
            );
            await process.stdin.close();
            await process.stdout.drain<void>();
            await process.exitCode;
            after = DateTime.now().millisecondsSinceEpoch ~/ 1000;
            labels = (terminals.records[terminal]!['labels'] as Map)
                .cast<String, String>();
          });

          test(
            'then the server labels its terminal with its week, at a second of the server\'s own while the line ran.',
            () {
              final limits = jsonDecode(labels['ruddr.limits']!) as Map;

              expect(limits['seven_day'], {
                'used_percentage': 36,
                'resets_at': 1795132800,
              });
              expect(limits['at'], inInclusiveRange(before, after));
            },
          );

          test(
            'then the server labels its terminal with that model and effort.',
            () {
              expect(
                [labels['ruddr.model'], labels['ruddr.effort']],
                ['claude-haiku-5-5', 'low'],
              );
            },
          );
        },
      );
    },
  );

  group('Given a chat the server launched, and the token its agent got,', () {
    late String token;

    setUpAll(() async {
      token = await launchedToken();
    });

    test(
      'when its agent sets s24 titled "S24 · Pause one agent" from "Through the gate, in review", '
      "then it prints \"s24 · v1 · on their screen now: don't retell it\", and exits 0.",
      () async {
        final set = await ruddr(
          ['state', 'set', 's24', '--title', 'S24 · Pause one agent'],
          token: token,
          input: 'Through the gate, in review\n',
        );

        expect(
          (set.stdout, set.exitCode),
          (
            "s24 · v1 · on their screen now: don't retell it\n",
            0,
          ),
        );
      },
    );

    test(
      'when its agent sets s25 with --who parser, a name none in its team has, before its --title, '
      'then it prints the refusal, and exits 1.',
      () async {
        final set = await ruddr(
          [
            'state',
            'set',
            's25',
            '--who',
            'parser',
            '--title',
            'S25 · Projects and notes',
          ],
          token: token,
          input: 'Approved · lands after S24\n',
        );

        expect(
          (set.stdout, set.exitCode),
          ('refused: no parser in your team\n', 1),
        );
      },
    );

    test(
      'when its agent sets s24 with --title and no title after it, '
      'then it prints its usage, and exits 2.',
      () async {
        final set = await ruddr(
          ['state', 'set', 's24', '--title'],
          token: token,
          input: 'Through the gate, in review\n',
        );

        expect(
          (set.exitCode, (set.stderr as String).startsWith('Usage:')),
          (2, true),
        );
      },
    );
  });

  group(
    'Given a chat the server launched whose agent set s24, "S24 · Pause one agent", with a detail, then its headline,',
    () {
      late String token;

      setUpAll(() async {
        token = await launchedToken();
        await ruddr(
          ['state', 'set', 's24', '--title', 'S24 · Pause one agent'],
          token: token,
          input: 'Through the gate, in review\nThe server-reviewer has it.\n',
        );
        await ruddr(
          ['state', 'set', 'now'],
          token: token,
          input: 'Landing round 2\n',
        );
      });

      test(
        'when its agent shows its state, '
        'then it prints the headline, then s24 with its line and detail, and exits 0.',
        () async {
          final shown = await ruddr(['state', 'show'], token: token);

          expect(
            (shown.stdout, shown.exitCode),
            (
              'now · Landing round 2\n'
                  's24 · S24 · Pause one agent · Through the gate, in review\n'
                  'The server-reviewer has it.\n',
              0,
            ),
          );
        },
      );
    },
  );

  group(
    'Given a chat the server launched whose agent set s23, "S23 and A23",',
    () {
      late String token;

      setUpAll(() async {
        token = await launchedToken();
        await ruddr(
          ['state', 'set', 's23', '--title', 'S23 and A23'],
          token: token,
          input: 'Through the gate, in review\n',
        );
      });

      test(
        'when its agent drops s23 with "S23 and A23 · landed as a7e19eb", unquoted, '
        'then it prints "s23 · dropped", and exits 0.',
        () async {
          final dropped = await ruddr([
            'state',
            'drop',
            's23',
            'S23',
            'and',
            'A23',
            '·',
            'landed',
            'as',
            'a7e19eb',
          ], token: token);

          expect(
            (dropped.stdout, dropped.exitCode),
            ('s23 · dropped\n', 0),
          );
        },
      );
    },
  );

  group(
    'Given a chat the server launched, and the token its agent got, for its items,',
    () {
      late String token;

      setUpAll(() async {
        token = await launchedToken();
      });

      test(
        'when its agent puts conflict in progress as the feature "Conflict resolution" from "The reviewer is re-reviewing the two fixes", '
        'then it prints "conflict · v1", and exits 0.',
        () async {
          final item = await ruddr(
            ['state', 'item', 'conflict', '--feature', 'Conflict resolution'],
            token: token,
            input: 'The reviewer is re-reviewing the two fixes\n',
          );

          expect((item.stdout, item.exitCode), ('conflict · v1\n', 0));
        },
      );

      test(
        'when its agent puts batch in progress as the feature "Batch uploads" at Review, '
        'then it prints its usage, and exits 2: an item has no step.',
        () async {
          final item = await ruddr(
            [
              'state',
              'item',
              'batch',
              '--feature',
              'Batch uploads',
              '--at',
              'Review',
            ],
            token: token,
            input: 'Server half built\n',
          );

          expect(
            (item.exitCode, (item.stderr as String).startsWith('Usage:')),
            (2, true),
          );
        },
      );

      test(
        'when its agent puts batch in progress as the feature "Batch uploads" of the steps Build,Review, '
        'then it prints its usage, and exits 2: an item has no steps.',
        () async {
          final item = await ruddr(
            [
              'state',
              'item',
              'batch',
              '--feature',
              'Batch uploads',
              '--steps',
              'Build,Review',
            ],
            token: token,
            input: 'Server half built\n',
          );

          expect(
            (item.exitCode, (item.stderr as String).startsWith('Usage:')),
            (2, true),
          );
        },
      );

      test(
        'when its agent puts schema up next as the feature "Schema export", After batch uploads unquoted, '
        'then it prints "schema · next", and exits 0.',
        () async {
          final next = await ruddr([
            'state',
            'next',
            'schema',
            '--feature',
            'Schema export',
            'After',
            'batch',
            'uploads',
          ], token: token);

          expect((next.stdout, next.exitCode), ('schema · next\n', 0));
        },
      );

      test(
        'when its agent sets the fact release, "Released", to "0.9.2 on pub.dev", '
        'then it prints "release · v1", and exits 0.',
        () async {
          final fact = await ruddr([
            'state',
            'fact',
            'release',
            'Released',
            '0.9.2 on pub.dev',
          ], token: token);

          expect((fact.stdout, fact.exitCode), ('release · v1\n', 0));
        },
      );

      test(
        'when its agent flags ci, "Windows CI is twice as slow", with "Since Monday\'s runner image", '
        'then it prints that flags are retired, and exits 1 (state-r3/p4 A).',
        () async {
          final flag = await ruddr([
            'state',
            'flag',
            'ci',
            'Windows CI is twice as slow',
            "Since Monday's runner image",
          ], token: token);

          expect(
            (flag.stdout, flag.exitCode),
            (
              'refused: flags are retired: an edge the owner would meet in '
                  'normal use becomes a unit at its land, and any other stays in '
                  "its unit's record\n",
              1,
            ),
          );
        },
      );

      test(
        'when its agent puts crash in progress with both --fix and --feature, '
        'then it prints its usage, and exits 2.',
        () async {
          final item = await ruddr(
            [
              'state',
              'item',
              'crash',
              '--fix',
              'Crash on an empty table',
              '--feature',
              'Crash on an empty table',
            ],
            token: token,
            input: 'Building\n',
          );

          expect(
            (item.exitCode, (item.stderr as String).startsWith('Usage:')),
            (2, true),
          );
        },
      );
    },
  );

  group(
    'Given a chat the server launched whose agent put retry in progress as the fix "Retry backoff caps at 30 s" and set the fact ci, "Windows CI", to "Twice as slow",',
    () {
      late String token;

      setUpAll(() async {
        token = await launchedToken();
        await ruddr(
          ['state', 'item', 'retry', '--fix', 'Retry backoff caps at 30 s'],
          token: token,
          input: 'Capped, with its test\n',
        );
        await ruddr([
          'state',
          'fact',
          'ci',
          'Windows CI',
          'Twice as slow',
        ], token: token);
      });

      test(
        'when its agent marks retry done with "Merged to main", '
        'then it prints "retry · done", and exits 0.',
        () async {
          final done = await ruddr([
            'state',
            'done',
            'retry',
            'Merged to main',
          ], token: token);

          expect((done.stdout, done.exitCode), ('retry · done\n', 0));
        },
      );

      test(
        'when its agent drops ci with no line, '
        'then it prints "ci · dropped", and exits 0.',
        () async {
          final dropped = await ruddr([
            'state',
            'drop',
            'ci',
          ], token: token);

          expect((dropped.stdout, dropped.exitCode), ('ci · dropped\n', 0));
        },
      );
    },
  );

  group(
    'Given a chat the server launched whose agent set s24, "S24 · Pause one agent", and your question q1 "How far is the review?" on it from the app,',
    () {
      late String token;

      setUpAll(() async {
        token = await launchedToken();
        final chatId = lastLaunchedChat();
        await ruddr(
          ['state', 'set', 's24', '--title', 'S24 · Pause one agent'],
          token: token,
          input: 'Through the gate, in review\n',
        );
        await askAsTheApp(chatId, 's24', 'How far is the review?');
      });

      test(
        'when its agent answers q1 with "Round 3, with the pause tests.", '
        'then it prints "s24 · q2", and exits 0.',
        () async {
          final replied = await ruddr(
            ['state', 'reply', 's24', 'q1'],
            token: token,
            input: 'Round 3, with the pause tests.\n',
          );

          expect((replied.stdout, replied.exitCode), ('s24 · q2\n', 0));
        },
      );
    },
  );

  group(
    'Given a chat the server launched whose shell/p1 "Where does the live app\'s window go?" has a reply to your note that you haven\'t seen,',
    () {
      late int decisionId;

      setUpAll(() async {
        final token = await launchedToken();
        await ruddr(
          ['decision', 'open', '--topic', 'shell', '--waits'],
          token: token,
          input: '$window\n',
        );
        await noteAsTheApp('shell', 'p1', 'A', 'Too small');
        await ruddr(
          ['decision', 'reply', 'shell/p1', 'n1'],
          token: token,
          input: 'Made it bigger.\n',
        );
        decisionId = (await rowAsTheApp('shell', 'p1')).id;
      });

      group(
        'when an app built before the version you saw marks it seen, its call holding the decision\'s id alone,',
        () {
          late int status;
          late ({int id, int seenVersion, bool replyUnseen}) row;

          setUpAll(() async {
            final http = HttpClient();
            addTearDown(() => http.close(force: true));
            final request = await http.post(
              '127.0.0.1',
              server.port,
              '/decisions/seen',
            );
            request.headers
              ..contentType = ContentType.json
              ..set(
                HttpHeaders.authorizationHeader,
                'Bearer ${await server.appToken}',
              );
            request.write(jsonEncode({'decisionId': decisionId}));
            final response = await request.close();
            await response.drain<void>();
            status = response.statusCode;
            row = await rowAsTheApp('shell', 'p1');
          });

          test('then the server answers it.', () {
            expect(status, HttpStatus.ok);
          });

          test(
            'then its reply mark clears, its version seen staying 0.',
            () {
              expect([row.replyUnseen, row.seenVersion], [false, 0]);
            },
          );
        },
      );
    },
  );

  test(
    'Given a command line the CLI has no verb for, '
    'when it is called, '
    'then it says the command is unknown, prints the top list, and exits 2.',
    () async {
      final result = await ruddr(['agent', 'pause', 'x'], token: 'any');

      expect(
        (
          result.exitCode,
          (result.stderr as String).startsWith(
            'Unknown command: agent pause\nUsage: ruddr <group> <command> …',
          ),
        ),
        (2, true),
      );
    },
  );

  group(
    'Given a chat the server launched in the git repository "app", which holds design/index.html, its section d declaring the state card,',
    () {
      late String repository;
      late String token;

      setUp(() async {
        repository = await gitRepository(name: 'app');
        await Directory('$repository/design').create();
        await File('$repository/design/index.html').writeAsString(
          '<section id="d" data-states="card"><p>Drawn</p></section>',
        );
        token = await launchedToken(cwd: repository);
      });

      test(
        'when its agent runs `page open design/index.html --topic design` in its folder, '
        'then it prints "design · page · v1", that it links no kit (S208), and exits 0.',
        () async {
          final opened = await ruddr(
            ['page', 'open', 'design/index.html', '--topic', 'design'],
            token: token,
            workingDirectory: repository,
          );

          expect(
            (opened.stdout, opened.exitCode),
            (
              'design · page · v1 · links no kit: '
                  '`ruddr page new` starts one with it\n',
              0,
            ),
          );
        },
      );

      test(
        'when its agent runs `page new lands` in its folder, '
        'then it prints the path of lands.html in the repository\'s .ruddr/pages/, and exits 0 (S208, S305).',
        () async {
          final started = await ruddr(
            ['page', 'new', 'lands'],
            token: token,
            workingDirectory: repository,
          );

          expect(
            (started.stdout, started.exitCode),
            ('$repository/.ruddr/pages/lands.html\n', 0),
          );
        },
      );

      group('and the page open on "design",', () {
        setUp(() async {
          final opened = await ruddr(
            ['page', 'open', 'design/index.html', '--topic', 'design'],
            token: token,
            workingDirectory: repository,
          );
          if (opened.exitCode != 0) throw StateError('${opened.stdout}');
        });

        test(
          'when its agent opens a question on it at "#d-card" on "#rules", waiting, '
          "then it prints \"design/p1 · waiting · v1 · on their screen now: don't retell it\", and exits 0.",
          () async {
            final opened = await ruddr(
              [
                'decision',
                'open',
                '--topic',
                'design',
                '--waits',
                '--at',
                '#d-card',
                '--on',
                '#rules',
              ],
              token: token,
              input: '$window\n',
            );

            expect(
              (opened.stdout, opened.exitCode),
              (
                "design/p1 · waiting · v1 · on their screen now: don't retell it\n",
                0,
              ),
            );
          },
        );

        test(
          'when its agent publishes it, '
          "then it prints \"design · v2 · on their screen now: don't retell it\", and exits 0.",
          () async {
            final published = await ruddr(
              ['page', 'publish', 'design'],
              token: token,
            );

            expect(
              (published.stdout, published.exitCode),
              ("design · v2 · on their screen now: don't retell it\n", 0),
            );
          },
        );

        test(
          'when its agent drops it, '
          'then it prints "design · dropped", and exits 0.',
          () async {
            final dropped = await ruddr([
              'page',
              'drop',
              'design',
            ], token: token);

            expect(
              (dropped.stdout, dropped.exitCode),
              ('design · dropped\n', 0),
            );
          },
        );

        test(
          'when its agent resolves design/n1, which no note is, '
          'then it prints the refusal, and exits 1.',
          () async {
            final resolved = await ruddr(
              ['note', 'resolve', 'design/n1'],
              token: token,
            );

            expect(
              (resolved.stdout, resolved.exitCode),
              ('refused: no note design/n1\n', 1),
            );
          },
        );
      });
    },
  );

  group(
    'Given a coordinator the server launched, and a Claude session of the folder "server-work" in its own, so of its project, in the server\'s home, run nowhere,',
    () {
      late Directory work;
      late String token;
      late String session;
      var sessions = 0;

      /// Runs the session at rest in a process of its own, as a terminal's
      /// Claude records it in the server's home.
      Future<void> runsThere() async {
        final process = await OutsideProcess.start();
        final record = File(
          '${server.home}/.claude/sessions/${process.pid}.json',
        );
        await record.create(recursive: true);
        addTearDown(record.delete);
        await record.writeAsString(
          jsonEncode({
            'pid': process.pid,
            'sessionId': session,
            'procStart': process.procStart,
            'kind': 'interactive',
            'status': 'idle',
          }),
        );
      }

      setUp(() async {
        work = await Directory.systemTemp.createTemp('work.');
        addTearDown(() => work.delete(recursive: true));
        token = await launchedToken(cwd: work.path);
        final folder = await Directory('${work.path}/server-work').create();
        session = '5e55e540-c11c-4a1a-8a1a-${'${++sessions}'.padLeft(12, '0')}';
        final projects = Directory(
          '${server.home}/.claude/projects/'
          '${folder.path.replaceAll(RegExp('[^A-Za-z0-9]'), '-')}',
        );
        await projects.create(recursive: true);
        await File('${projects.path}/$session.jsonl').writeAsString(
          '${jsonEncode({
            'type': 'user',
            'uuid': '$session-u1',
            'timestamp': '2026-11-10T08:00:01.000Z',
            'cwd': folder.path,
            'sessionId': session,
            'message': {'role': 'user', 'content': 'Build the server'},
          })}\n',
        );
        addTearDown(() => projects.delete(recursive: true));
      });

      test(
        'when its agent runs `agent start implementer --name server-implementer --session <id>`, '
        'then it prints that it brought server-implementer in, with its chat, at rest until its first message, and exits 0.',
        () async {
          final brought = await ruddr([
            'agent',
            'start',
            'implementer',
            '--name',
            'server-implementer',
            '--session',
            session,
          ], token: token);

          expect(
            (brought.stdout, brought.exitCode),
            (
              'brought in server-implementer, chat ${chatIn(brought.stdout)}: '
                  'at rest until its first message\n',
              0,
            ),
          );
        },
      );

      test(
        'when the session runs in a terminal, its agent brings it in with --stop, and the member\'s agent has yet to load it, '
        'then it prints that server-implementer is starting, with its chat, and exits 0.',
        () async {
          await runsThere();
          terminals
            ..nextLoads = false
            ..onRun = (terminal) => terminals.status(terminal, 'idle');
          addTearDown(() => terminals.onRun = null);

          final brought = await ruddr([
            'agent',
            'start',
            'implementer',
            '--name',
            'server-implementer',
            '--session',
            session,
            '--stop',
          ], token: token);

          expect(
            (brought.stdout, brought.exitCode),
            ('starting server-implementer, chat ${lastLaunchedChat()}\n', 0),
          );
        },
      );

      test(
        'when the session runs in a terminal, its agent brings it in with --stop, and the member\'s agent asks whether you trust its folder, '
        'then it prints that server-implementer is starting, with its chat, and exits 0.',
        () async {
          await runsThere();
          terminals
            ..nextLoads = false
            ..onRun = (terminal) =>
                terminals.status(terminal, 'blocked', kind: 'permission');
          addTearDown(() => terminals.onRun = null);

          final brought = await ruddr([
            'agent',
            'start',
            'implementer',
            '--name',
            'server-implementer',
            '--session',
            session,
            '--stop',
          ], token: token);

          expect(
            (brought.stdout, brought.exitCode),
            ('starting server-implementer, chat ${lastLaunchedChat()}\n', 0),
          );
        },
      );

      test(
        'when the session runs in a terminal, its agent brings it in with --stop, and the member\'s agent ends as it loads it, '
        'then it prints that server-implementer is starting, with its chat, and exits 0.',
        () async {
          await runsThere();
          terminals
            ..nextLoads = false
            ..onRun = terminals.exit;
          addTearDown(() => terminals.onRun = null);

          final brought = await ruddr([
            'agent',
            'start',
            'implementer',
            '--name',
            'server-implementer',
            '--session',
            session,
            '--stop',
          ], token: token);

          expect(
            (brought.stdout, brought.exitCode),
            ('starting server-implementer, chat ${lastLaunchedChat()}\n', 0),
          );
        },
      );

      test(
        'when its agent brings the session in twice, '
        'then the second prints that server-implementer is in already, and exits 0.',
        () async {
          final args = [
            'agent',
            'start',
            'implementer',
            '--name',
            'server-implementer',
            '--session',
            session,
          ];
          final first = await ruddr(args, token: token);
          final chat = chatIn(first.stdout);

          final again = await ruddr(args, token: token);

          expect(
            (again.stdout, again.exitCode),
            ('server-implementer is in already, chat $chat\n', 0),
          );
        },
      );

      test(
        'when its agent brings the session in as server-implementer and runs `agent detach server-implementer`, '
        'then it prints that it detached server-implementer, with its chat, and exits 0.',
        () async {
          final brought = await ruddr([
            'agent',
            'start',
            'implementer',
            '--name',
            'server-implementer',
            '--session',
            session,
          ], token: token);
          final chat = chatIn(brought.stdout);

          final detached = await ruddr([
            'agent',
            'detach',
            'server-implementer',
          ], token: token);

          expect(
            (detached.stdout, detached.exitCode),
            ('detached server-implementer, chat $chat\n', 0),
          );
        },
      );

      test(
        'when its agent runs `agent found`, '
        'then it prints its project\'s heading over the session\'s line, its agent, how it runs and its title, and exits 0.',
        () async {
          final found = await ruddr(['agent', 'found'], token: token);

          expect(
            (found.stdout, found.exitCode),
            (
              '${work.path.split('/').last} (${work.path})\n'
                  '  $session · claude · not running · Build the server\n',
              0,
            ),
          );
        },
      );

      test(
        'when its agent runs `agent bring <id> --name builder` (S565), '
        'then it prints that it brought in builder, with its chat, at rest until its first message, and exits 0.',
        () async {
          final brought = await ruddr([
            'agent',
            'bring',
            session,
            '--name',
            'builder',
          ], token: token);

          expect(
            (brought.stdout, brought.exitCode),
            (
              'brought in builder, chat ${chatIn(brought.stdout)}: '
                  'at rest until its first message\n',
              0,
            ),
          );
        },
      );

      test(
        'when its agent runs `agent bring <id>` twice, '
        'then the second is refused, the session that chat\'s already, and exits 1.',
        () async {
          final brought = await ruddr(
            ['agent', 'bring', session],
            token: token,
          );
          final chat = chatIn(brought.stdout);

          final again = await ruddr(['agent', 'bring', session], token: token);

          expect(
            (again.stdout, again.exitCode),
            ('refused: session $session is chat $chat\'s already\n', 1),
          );
        },
      );

      test(
        'when its agent brings the session in with no --name, '
        'then it prints its usage, and exits 2.',
        () async {
          final brought = await ruddr([
            'agent',
            'start',
            'implementer',
            '--session',
            session,
          ], token: token);

          expect(
            (
              brought.exitCode,
              (brought.stderr as String).startsWith('Usage:'),
            ),
            (2, true),
          );
        },
      );
    },
  );

  group('Given a coordinator the server launched, with no members,', () {
    late String token;

    setUpAll(() async {
      token = await launchedToken();
    });

    test(
      'when its agent runs `agent deny implementer a1` with no reason, '
      'then it prints how to give the reason, and exits 1.',
      () async {
        final denied = await ruddr([
          'agent',
          'deny',
          'implementer',
          'a1',
        ], token: token);

        expect(
          (denied.stdout, denied.exitCode),
          (
            "refused: give the reason: agent deny implementer a1 <<'MD'\n",
            1,
          ),
        );
      },
    );

    test(
      'when its agent runs `agent send chat:<n>` to another chat the server launched, '
      'then it prints that it sent to that chat, and exits 0.',
      () async {
        await launchedToken();
        final other = lastLaunchedChat();

        final sent = await ruddr(
          ['agent', 'send', 'chat:$other'],
          token: token,
          input: 'Sync with me\n',
        );

        expect(
          (sent.stdout, sent.exitCode),
          ('sent to chat:$other, chat $other\n', 0),
        );
      },
    );

    test(
      'when its agent runs `agent forward implementer a1` with a note, '
      'then it prints that it has no implementer, and exits 1.',
      () async {
        final forwarded = await ruddr(
          ['agent', 'forward', 'implementer', 'a1'],
          token: token,
          input: 'Yours to allow.\n',
        );

        expect(
          (forwarded.stdout, forwarded.exitCode),
          ('refused: no implementer in your team\n', 1),
        );
      },
    );
  });

  group(
    'Given a coordinator the server launched in a repository, its server-implementer and server-reviewer, a standard lane that the reviewer reviews, and S1 in its second review (S310),',
    () {
      late ({String coordinator, String implementer, String reviewer}) team;

      setUpAll(() async {
        team = await unitTeam(
          'lanes:\n'
          '  light: { review: coordinator }\n'
          '  standard: { review: reviewer }\n'
          'members:\n'
          '  server-implementer: { lane: standard, reviewer: server-reviewer }\n'
          'compact:\n'
          '  reviewer: never\n'
          '  implementer: never\n'
          'stall: never\n',
        );
        await inReviewByCli(team, 'S1', round: 2);
      });

      group(
        'when the reviewer runs `unit findings S1` with a blocker that says nothing of how it holds, then with one that says meets:,',
        () {
          late ProcessResult refused;
          late ProcessResult given;

          setUpAll(() async {
            refused = await ruddr(
              ['unit', 'findings', 'S1'],
              token: team.reviewer,
              input: 'blocker: notes.txt:2 drops the line. meets:\n',
            );
            given = await ruddr(
              ['unit', 'findings', 'S1'],
              token: team.reviewer,
              input:
                  'blocker: notes.txt:2 drops the line. meets: the owner '
                  'sends two notes at once.\n',
            );
          });

          test('then the first prints the rule, and exits 1.', () {
            expect(
              (refused.stdout, refused.exitCode),
              (
                "refused: round 2's blocker 1 says neither how the owner "
                    'meets it (meets:) nor the fix it broke (regression:), as '
                    'a blocker does from round 2 (team/p15 A): say one, or '
                    'make it a flag, which rides the pass\n',
                1,
              ),
            );
          });

          test(
            'then the second prints that its findings went to server-implementer, and exits 0.',
            () {
              expect(
                (given.stdout, given.exitCode),
                ('S1 · findings to server-implementer, round 2\n', 0),
                reason: '${given.stderr}',
              );
            },
          );
        },
      );
    },
  );

  group(
    'Given S1 ready for its first review through the CLI,',
    () {
      late ({String coordinator, String implementer, String reviewer}) team;

      setUp(() async {
        team = await unitTeam(quietTeam);
        await inReviewByCli(team, 'S1', round: 1);
      });

      test(
        'when the reviewer runs `unit pass S1` with a Leaves: line for the phone half and no follow-up unit, '
        'then the CLI refuses the pass and names what was left without a unit.',
        () async {
          final pass = await ruddr(
            ['unit', 'pass', 'S1'],
            token: team.reviewer,
            input: 'Leaves: the phone half\n',
          );

          expect(
            (pass.exitCode, pass.stdout),
            (
              1,
              'refused: S1 leaves "the phone half" to no unit of the team: '
                  "name the unit that takes it, one of the team's not "
                  'dropped; Leaves: none when nothing is left\n',
            ),
          );
        },
      );
    },
  );

  group(
    'Given a coordinator the server launched in a repository, its server-implementer and server-reviewer, a standard lane that the reviewer reviews, and S1 in its first review (S310),',
    () {
      late ({String coordinator, String implementer, String reviewer}) team;

      setUpAll(() async {
        team = await unitTeam(
          'lanes:\n'
          '  light: { review: coordinator }\n'
          '  standard: { review: reviewer }\n'
          'members:\n'
          '  server-implementer: { lane: standard, reviewer: server-reviewer }\n'
          'compact:\n'
          '  reviewer: never\n'
          '  implementer: never\n'
          'stall: never\n',
        );
        await inReviewByCli(team, 'S1', round: 1);
      });

      group(
        'when the reviewer runs `unit pass S1` with a note of a nit and a flag, and the coordinator runs `unit show S1`,',
        () {
          late ProcessResult passed;
          late ProcessResult shown;

          setUpAll(() async {
            passed = await ruddr(
              ['unit', 'pass', 'S1'],
              token: team.reviewer,
              input:
                  "nit: a comment's typo.\n"
                  'flag: a restart between two writes.\n',
            );
            shown = await ruddr([
              'unit',
              'show',
              'S1',
            ], token: team.coordinator);
          });

          test('then the pass prints its round, and exits 0.', () {
            expect(
              (passed.stdout, passed.exitCode),
              ('S1 · passed, round 1\n', 0),
              reason: '${passed.stderr}',
            );
          });

          test(
            'then the show lists the note on its pass step, its flag on the line under its nit.',
            () {
              final lines = (shown.stdout as String).split('\n');
              final at = lines.indexWhere(
                (line) => line.endsWith(
                  "passed by server-reviewer, round 1: nit: a comment's "
                  'typo.',
                ),
              );
              expect(lines.sublist(at + 1, at + 2), [
                '    flag: a restart between two writes.',
              ], reason: shown.stdout as String);
            },
          );
        },
      );
    },
  );

  group(
    'Given a coordinator the server launched in a repository, its server-implementer and server-reviewer, a standard lane that the reviewer reviews, and S1 in its fourth review (S310),',
    () {
      late ({String coordinator, String implementer, String reviewer}) team;

      setUpAll(() async {
        team = await unitTeam(
          'lanes:\n'
          '  light: { review: coordinator }\n'
          '  standard: { review: reviewer }\n'
          'members:\n'
          '  server-implementer: { lane: standard, reviewer: server-reviewer }\n'
          'compact:\n'
          '  reviewer: never\n'
          '  implementer: never\n'
          'stall: never\n',
        );
        await inReviewByCli(team, 'S1', round: 4);
      });

      test(
        'when the reviewer runs `unit findings S1` with a blocker that says meets:, '
        'then it prints that S1 is parked at its coordinator, to land with its flags or split, and exits 0.',
        () async {
          final parked = await ruddr(
            ['unit', 'findings', 'S1'],
            token: team.reviewer,
            input:
                'blocker: notes.txt:2 drops the line. meets: the owner sends '
                'two notes at once.\n',
          );

          expect(
            (parked.stdout, parked.exitCode),
            (
              'S1 · parked at its coordinator, round 4: land it with its '
                  'flags, or split it\n',
              0,
            ),
            reason: '${parked.stderr}',
          );
        },
      );
    },
  );
}
