@Timeout(Duration(minutes: 3))
library;

import 'dart:convert';
import 'dart:io';

import 'package:ruddr_client/src/cli/command.dart';
import 'package:ruddr_client/src/cli/runner.dart';
import 'package:ruddr_client/src/cli/usage.dart';
import 'package:test/test.dart';

import 'support/cli_harness.dart';

/// How an agent gives a call its text (S609), as the CLI names it: piped in,
/// unless its launch says its rule takes a text from a file alone, as
/// Codex's. Each agent reads its own way, in the help and in a refusal, and
/// no other's. All data is synthetic.
void main() {
  late CliHarness cli;

  setUpAll(() async {
    cli = await CliHarness.build();
  });

  tearDownAll(() async {
    await cli.close();
  });

  group("Given an agent whose launch says it gives a text in a file,", () {
    const inFiles = {'RUDDR_TEXT_WAY': 'file'};

    test(
      'when `ruddr unit ask --help` runs, '
      "then its form takes the text from a file, and names no here-document.",
      () async {
        final result = await cli.run(
          ['unit', 'ask', '--help'],
          replies: [],
          environment: inFiles,
        );

        expect(
          result['out'],
          'Usage:\n'
          '  ruddr unit ask <unit> [--block] --file <file>\n'
          '      Asks your coordinator the question you give, your default first;\n'
          "      with --block, one you can't go on without. Its answer comes as a\n"
          '      line.\n',
        );
      },
    );

    test(
      'when `ruddr decision open --help` runs, '
      "then its example shows the call, says the text under it is the file's, and has no line that ends a here-document.",
      () async {
        final result = await cli.run(
          ['decision', 'open', '--help'],
          replies: [],
          environment: inFiles,
        );

        expect(
          result['out'],
          contains(
            '        ruddr decision open --topic shell --waits --file <file>\n'
            '        with this in <file>:\n'
            "        # Where does the live app's window go?\n"
            "        It's a frameless WebView2 with its own title bar and size presets.\n"
            '        ## A. Docked, with Pop out {rec}\n'
            '        In the side panel, scaled to fit. Pop out gives it its own window.\n'
            '        ## B. Always its own window\n'
            '        Real size every time, snapped beside the app.\n'
            '  ruddr decision open --topic <topic> --check [--waits] [--answer Approve] --file <file>\n',
          ),
        );
      },
    );

    test(
      "when `ruddr unit answer` gives no text and the server refuses it, "
      'then the refusal names the call with a file.',
      () async {
        final result = await cli.run(
          ['unit', 'answer', 'S79'],
          replies: [
            {
              '__className__': 'AgentException',
              'kind': 'invalid',
              'message': "give the answer: unit answer S79 <<'MD'",
            },
          ],
          status: 400,
          environment: inFiles,
        );

        expect(
          result['out'],
          'refused: give the answer: unit answer S79 --file <file>\n',
        );
      },
    );
  });

  group('Given an agent whose launch says nothing of how it gives a text,', () {
    test(
      'when `ruddr unit ask --help` runs, '
      'then its form pipes the text in, and names no file.',
      () async {
        final result = await cli.run(['unit', 'ask', '--help'], replies: []);

        expect(
          result['out'],
          'Usage:\n'
          "  ruddr unit ask <unit> [--block] <<'MD'\n"
          '      Asks your coordinator the question you give, your default first;\n'
          "      with --block, one you can't go on without. Its answer comes as a\n"
          '      line.\n',
        );
      },
    );

    test(
      'when `ruddr unit answer` gives no text and the server refuses it, '
      'then the refusal names the call with its here-document.',
      () async {
        final result = await cli.run(
          ['unit', 'answer', 'S79'],
          replies: [
            {
              '__className__': 'AgentException',
              'kind': 'invalid',
              'message': "give the answer: unit answer S79 <<'MD'",
            },
          ],
          status: 400,
        );

        expect(
          result['out'],
          "refused: give the answer: unit answer S79 <<'MD'\n",
        );
      },
    );
  });

  group("Given an agent's folder holding text.md, \"They do.\",", () {
    late Directory folder;

    setUpAll(() async {
      folder = await Directory.systemTemp.createTemp('member.');
      addTearDown(() => folder.delete(recursive: true));
      await File('${folder.path}/text.md').writeAsString('They do.\n');
    });

    test(
      'when thread reply is called from that folder with --file text.md, '
      "then its request carries the file's text.",
      () async {
        final result = await cli.run(
          ['thread', 'reply', 't4', '--file', 'text.md'],
          replies: ['t4 · replied'],
          workingDirectory: folder.path,
        );

        expect(result, {
          'code': 0,
          'out': 't4 · replied\n',
          'err': '',
          'requests': [
            {
              'path': '/threads/reply',
              'body': {
                'token': 'test-token',
                'thread': 't4',
                'markdown': 'They do.',
              },
            },
          ],
        });
      },
    );

    test(
      'when chat rename is called from that folder with a chat and --file text.md, '
      "then its request names the chat with the file's text.",
      () async {
        final result = await cli.run(
          ['chat', 'rename', 'chat:12', '--file', 'text.md'],
          replies: ['chat 12 · renamed'],
          workingDirectory: folder.path,
        );

        expect(result, {
          'code': 0,
          'out': 'chat 12 · renamed\n',
          'err': '',
          'requests': [
            {
              'path': '/chats/renameByAgent',
              'body': {
                'token': 'test-token',
                'chat': 'chat:12',
                'name': 'They do.',
              },
            },
          ],
        });
      },
    );

    test(
      'when unit release, whose text is optional, is called from that folder with --file text.md, '
      "then its request carries the file's text as the ruling.",
      () async {
        final result = await cli.run(
          ['unit', 'release', 'S79', '--file', 'text.md'],
          replies: ['S79 · released'],
          workingDirectory: folder.path,
        );

        final body =
            ((result['requests']! as List).single as Map)['body'] as Map;
        expect(
          [body['units'], body['ruling']],
          [
            ['S79'],
            'They do.',
          ],
        );
      },
    );
  });

  group(
    "Given an agent's folder holding text.md, \"They do.\", and every call that takes a text,",
    () {
      /// Each call that takes a text, by its name, with what else it needs.
      const calls = {
        'agent start': ['reviewer'],
        'agent send': ['reviewer'],
        'agent deny': ['reviewer', 'a1'],
        'agent forward': ['reviewer', 'S79'],
        'agent compact': ['reviewer'],
        'chat rename': ['chat:12'],
        'decision open': ['--topic', 'shell', '--waits'],
        'decision patch': ['shell/p8', 'ctx'],
        'decision reply': ['shell/p8', 'n1'],
        'decision withdraw': ['shell/p8'],
        'note open': ['plan', '--on', 'review'],
        'note reply': ['plan/n1'],
        'note draft': ['plan/n1'],
        'project new': ['/work/harbor'],
        'project rename': ['harbor'],
        'project note': ['harbor'],
        'routine set': ['The inbox', '--cron', '0 8 * * *'],
        'rows add': ['calls.md'],
        'rows mark': ['r1', 'built'],
        'state set': ['now'],
        'state item': ['s79'],
        'state reply': ['s79', 'q1'],
        'thread open': ['--topic', 'plan'],
        'thread reply': ['t4'],
        'unit add': ['implementer'],
        'unit answer': ['S79'],
        'unit ask': ['S79'],
        'unit commit': <String>[],
        'unit done': ['S79', '--patch', 'S79.patch'],
        'unit findings': ['S79'],
        'unit land': ['S79'],
        'unit pass': ['S79'],
        'unit release': ['S79'],
      };

      late Directory folder;

      setUpAll(() async {
        folder = await Directory.systemTemp.createTemp('member.');
        addTearDown(() => folder.delete(recursive: true));
        await File('${folder.path}/text.md').writeAsString('They do.\n');
      });

      group(
        'when each is called from that folder with --file text.md, "Never this." piped in,',
        () {
          late Map<String, String> sent;

          setUpAll(() async {
            sent = {
              for (final MapEntry(key: call, value: needs) in calls.entries)
                call: jsonEncode(
                  (await cli.run(
                    [...call.split(' '), ...needs, '--file', 'text.md'],
                    replies: ['taken'],
                    input: 'Never this.\n',
                    workingDirectory: folder.path,
                  ))['requests'],
                ),
            };
          });

          test(
            "then each sends the file's text, and none the words piped in.",
            () {
              expect(
                {
                  for (final MapEntry(key: call, value: request)
                      in sent.entries)
                    call: [
                      request.contains('"They do."'),
                      request.contains('Never this.'),
                    ],
                },
                {
                  for (final call in calls.keys) call: [true, false],
                },
              );
            },
          );

          test('then no call that takes a file was left out.', () {
            final runner = RuddrCommandRunner(const {}, const Stream.empty());
            expect(sent.keys.toSet(), {
              for (final help in commandHelps)
                if (runner.commands[help.group]?.subcommands[help.name]
                    case final RuddrAction action when action.shape.text)
                  help.call,
            });
          });
        },
      );
    },
  );

  test(
    'Given a session from outside Ruddr, which comes in with no first message, '
    'when agent start brings it in with --file, '
    'then the call is refused as written wrong, and nothing is sent.',
    () async {
      final result = await cli.run(
        [
          ...['agent', 'start', 'reviewer', '--name', 'reviewer'],
          ...['--session', 't-124', '--file', 'task.md'],
        ],
        replies: [],
      );

      expect([result['code'], result['requests']], [2, isEmpty]);
    },
  );

  test(
    'Given a member named --scribe, as a member may be, '
    'when its coordinator calls chat rename with that name and pipes the new one in, '
    'then its request names the member.',
    () async {
      final result = await cli.run(
        ['chat', 'rename', '--scribe'],
        input: 'scribe\n',
        replies: ['chat 12 · renamed'],
      );

      expect(result, {
        'code': 0,
        'out': 'chat 12 · renamed\n',
        'err': '',
        'requests': [
          {
            'path': '/chats/renameByAgent',
            'body': {
              'token': 'test-token',
              'chat': '--scribe',
              'name': 'scribe',
            },
          },
        ],
      });
    },
  );

  test(
    'Given the commands whose help shows a text piped in, '
    'when each is asked whether it takes one from a file, '
    'then every one does (L702).',
    () {
      final runner = RuddrCommandRunner(const {}, const Stream.empty());
      final pipedAlone = [
        for (final help in commandHelps)
          if (help.text.contains("<<'MD'"))
            if (runner.commands[help.group]?.subcommands[help.name]
                case final RuddrAction action when !action.shape.text)
              help.call,
      ];

      expect(pipedAlone, isEmpty);
    },
  );
}
