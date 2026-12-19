@Timeout(Duration(minutes: 2))
library;

import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/languages/language_server.dart';
import 'package:ruddr_server/src/languages/languages.dart';
import 'package:ruddr_server/src/languages/lsp_client.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import 'support/fake_languages.dart';

/// The server's language server client (S116; SPEC §27, D15): JSON-RPC 2.0
/// over a server's stdin and stdout, framed by Content-Length, against a
/// fake server, a Dart script that speaks LSP on its own; then a language
/// server over it, as a review asks it, started again after a death.
void main() {
  group('Given the fake server, started by the client in a scratch folder,', () {
    late Directory folder;
    late String log;
    late LspClient client;

    setUp(() async {
      folder = await Directory.systemTemp.createTemp('lsp.');
      addTearDown(() => folder.delete(recursive: true));
      log = '${folder.path}/server.log';
      client = await LspClient.start(fakeServerCommand(log), root: folder.path);
      addTearDown(client.stop);
    });

    test(
      'when it has started, '
      'then it answered the server\'s ask for its configuration with nothing, and took its capabilities.',
      () {
        expect(
          [serverLines(log).first, client.capabilities['hoverProvider']],
          ['start ${client.pid} ${folder.path}/ configured [null]', true],
        );
      },
    );

    test(
      'when it asks the server to echo a text of 120,000 characters, accented and with emoji, written back in three parts a moment apart, '
      'then the answer is that text whole.',
      () async {
        final text = List.filled(20000, 'ação🛷').join();

        final answer = await client.request('test/split', {'text': text});

        expect(answer, {'text': text});
      },
    );

    test(
      'when it makes two calls at once, the first answered 300 ms after the second, '
      'then each gets its own answer, the second first.',
      () async {
        final answered = <int>[];
        final slow = client.request('test/wait', {'ms': 300});
        final quick = client.request('test/wait', {'ms': 0});
        unawaited(slow.then((_) => answered.add(300)));
        unawaited(quick.then((_) => answered.add(0)));

        final answers = await Future.wait([slow, quick]);

        expect(
          [answers, answered],
          [
            [
              {'waited': 300},
              {'waited': 0},
            ],
            [0, 300],
          ],
        );
      },
    );

    test(
      'when a call\'s deadline of 200 ms passes a second before its answer, and it makes another, '
      'then the first fails naming its method and deadline, and the second is answered.',
      () async {
        Object? failed;
        try {
          await client.request(
            'test/wait',
            {'ms': 1000},
            const Duration(milliseconds: 200),
          );
        } on LspException catch (error) {
          failed = error.message;
        }
        final next = await client.request('test/echo', {'after': true});

        expect(
          [failed, next],
          [
            'test/wait had no answer within 200 ms',
            {'after': true},
          ],
        );
      },
    );

    test(
      'when the server dies while a call waits, '
      'then the call fails as the server ended, and the client takes no more.',
      () async {
        final waiting = client.request('test/wait', {'ms': 5000});
        unawaited(client.request('test/die').then((_) {}, onError: (_) {}));
        Object? failed;
        try {
          await waiting;
        } on LspException catch (error) {
          failed = error.message;
        }

        expect(
          [failed, client.ended],
          [startsWith('the language server ended'), true],
        );
      },
    );
  });

  group(
    'Given a language server of sled, the fake\'s language, over a scratch folder, its lib/sled.sled open holding "brake", which holds "bleed" and calls "slow", then "slow",',
    () {
      const text =
          'fn brake(speed) {\n'
          '  fn bleed() {\n'
          '    return 1\n'
          '  }\n'
          '  return slow(speed)\n'
          '}\n'
          'fn slow(grip) {\n'
          '  // gently\n'
          '  return "slow"\n'
          '}\n';
      late Directory folder;
      late String log;
      late String uri;
      late LspLanguageServer server;

      setUp(() async {
        folder = await Directory.systemTemp.createTemp('lsp.');
        addTearDown(() => folder.delete(recursive: true));
        log = '${folder.path}/server.log';
        uri = Uri.file('${folder.path}/lib/sled.sled').toString();
        server = LspLanguageServer(sledLanguage(log), root: folder.path);
        addTearDown(server.stop);
        await server.open(uri, text);
      });

      test(
        'when its tokens are asked, '
        'then each comes by its line, start and length, with its type\'s and modifiers\' names in the server\'s legend.',
        () async {
          final tokens = await server.tokensOf(uri);

          expect(
            [
              for (final token in tokens)
                if (token.line == 0 || token.line == 7 || token.line == 8)
                  (
                    token.line,
                    token.start,
                    token.length,
                    token.type,
                    token.modifiers.join(' '),
                  ),
            ],
            [
              (0, 0, 2, 'keyword', ''),
              (0, 3, 5, 'function', 'declaration'),
              (0, 9, 5, 'variable', ''),
              (7, 2, 9, 'comment', ''),
              (8, 2, 6, 'keyword', ''),
              (8, 9, 6, 'string', ''),
            ],
          );
        },
      );

      test(
        'when its symbols are asked, '
        'then "brake" holds "bleed", and "slow" follows, each with its whole span and its name\'s.',
        () async {
          final symbols = await server.symbolsOf(uri);

          expect(
            [
              for (final symbol in [...symbols, ...symbols.first.children])
                (
                  symbol.name,
                  symbol.kind,
                  symbol.range.start.line,
                  symbol.range.end.line,
                  symbol.selection.start,
                ),
            ],
            [
              ('brake', 12, 0, 5, (line: 0, character: 3)),
              ('slow', 12, 6, 9, (line: 6, character: 3)),
              ('bleed', 12, 1, 3, (line: 1, character: 5)),
            ],
          );
        },
      );

      test(
        'when where "slow" is defined is asked at its call in "brake", '
        'then it is "slow"\'s name in the same document.',
        () async {
          final places = await server.definitionAt(uri, (
            line: 4,
            character: 10,
          ));

          expect(places, [
            (
              uri: uri,
              range: (
                start: (line: 6, character: 3),
                end: (line: 6, character: 7),
              ),
            ),
          ]);
        },
      );

      test(
        'when a hover is asked on "slow"\'s call, '
        'then it says `fn slow` in Markdown.',
        () async {
          final hover = await server.hoverAt(uri, (line: 4, character: 10));

          expect(hover, '```sled\nfn slow\n```');
        },
      );

      test(
        'when its server, having given its tokens, dies, killed by its pid, and its tokens are asked again, '
        'then a server of its own pid gives them, the document opened in it again.',
        () async {
          await server.tokensOf(uri);
          final first = server.pid!;
          Process.killPid(first);
          await until(() => server.pid == null);

          final tokens = await server.tokensOf(uri);
          final second = server.pid!;

          expect(
            [
              second != first,
              tokens.length,
              serverLines(
                log,
              ).where((line) => line.startsWith('open ')).toList(),
            ],
            [
              true,
              16,
              ['open $first $uri 1', 'open $second $uri 1'],
            ],
          );
        },
      );

      test(
        'when it is stopped, '
        'then its server\'s process ends, and a call after it fails.',
        () async {
          final pid = server.pid!;

          await server.stop();
          Object? failed;
          try {
            await server.tokensOf(uri);
          } on LspException catch (error) {
            failed = error.message;
          }

          expect(
            [runs(pid), serverLines(log).last, failed],
            [false, 'exit $pid', 'sled\'s language server was stopped'],
          );
        },
      );
    },
  );

  test(
    'Given a language server of sled whose server analyzes each document it opens for 300 ms in the background, reporting its work, as Dart\'s does one of a project new to it, '
    'when lib/sled.sled is opened and its tokens asked at once, '
    'then they are the document\'s, its analysis waited for.',
    () async {
      final folder = await Directory.systemTemp.createTemp('lsp.');
      addTearDown(() => folder.delete(recursive: true));
      final server = LspLanguageServer(
        sledLanguage(
          '${folder.path}/server.log',
          analyzes: const Duration(milliseconds: 300),
        ),
        root: folder.path,
      );
      addTearDown(server.stop);
      final uri = Uri.file('${folder.path}/lib/sled.sled').toString();

      await server.open(uri, 'fn slow(grip) {\n  return 1\n}\n');
      final tokens = await server.tokensOf(uri);

      expect(
        [
          for (final token in tokens)
            (token.line, token.start, token.length, token.type),
        ],
        [
          (0, 0, 2, 'keyword'),
          (0, 3, 4, 'function'),
          (0, 8, 4, 'variable'),
          (1, 2, 6, 'keyword'),
          (1, 9, 1, 'number'),
        ],
      );
    },
  );

  test(
    'Given a language server of sled whose server analyzes each document it opens for 300 ms in the background, reporting its work, as Dart\'s does one of a project new to it, '
    'when two readers open lib/sled.sled at once, and the second asks for its tokens as its open ends, '
    'then they are the document\'s, the first open\'s analysis waited for.',
    () async {
      final folder = await Directory.systemTemp.createTemp('lsp.');
      addTearDown(() => folder.delete(recursive: true));
      final server = LspLanguageServer(
        sledLanguage(
          '${folder.path}/server.log',
          analyzes: const Duration(milliseconds: 300),
        ),
        root: folder.path,
      );
      addTearDown(server.stop);
      final uri = Uri.file('${folder.path}/lib/sled.sled').toString();
      const text = 'fn slow(grip) {\n  return 1\n}\n';

      final first = server.open(uri, text);
      final tokens = await server
          .open(uri, text)
          .then((_) => server.tokensOf(uri));
      await first;

      expect(
        [
          for (final token in tokens)
            (token.line, token.start, token.length, token.type),
        ],
        [
          (0, 0, 2, 'keyword'),
          (0, 3, 4, 'function'),
          (0, 8, 4, 'variable'),
          (1, 2, 6, 'keyword'),
          (1, 9, 1, 'number'),
        ],
      );
    },
  );

  test(
    'Given a language server of sled whose language says its server reports each document\'s analysis, as Dart\'s does, and whose server begins it 800 ms after the open, as a busy machine\'s Dart server can, and ends it 300 ms later, '
    'when lib/sled.sled is opened and its tokens asked at once, '
    'then they are the document\'s, its late analysis waited for (L464).',
    () async {
      final folder = await Directory.systemTemp.createTemp('lsp.');
      addTearDown(() => folder.delete(recursive: true));
      final server = LspLanguageServer(
        sledLanguage(
          '${folder.path}/server.log',
          analyzes: const Duration(milliseconds: 300),
          beginsAfter: const Duration(milliseconds: 800),
          reportsAnalysis: true,
        ),
        root: folder.path,
      );
      addTearDown(server.stop);
      final uri = Uri.file('${folder.path}/lib/sled.sled').toString();

      await server.open(uri, 'fn slow(grip) {\n  return 1\n}\n');
      final tokens = await server.tokensOf(uri);

      expect(
        [
          for (final token in tokens)
            (token.line, token.start, token.length, token.type),
        ],
        [
          (0, 0, 2, 'keyword'),
          (0, 3, 4, 'function'),
          (0, 8, 4, 'variable'),
          (1, 2, 6, 'keyword'),
          (1, 9, 1, 'number'),
        ],
      );
    },
  );

  test(
    'Given a language server of sled whose language says its server reports each document\'s analysis, as Dart\'s does, and whose server begins each one 800 ms after its open and ends it 300 ms later, '
    'when lib/a.sled is opened, and after it lib/b.sled holding "let speed = 1234", whose tokens are asked at once, '
    'then they are b\'s, a number among them, the first open\'s late analysis leaving the second\'s waited for too (L464).',
    () async {
      final folder = await Directory.systemTemp.createTemp('lsp.');
      addTearDown(() => folder.delete(recursive: true));
      final server = LspLanguageServer(
        sledLanguage(
          '${folder.path}/server.log',
          analyzes: const Duration(milliseconds: 300),
          beginsAfter: const Duration(milliseconds: 800),
          reportsAnalysis: true,
        ),
        root: folder.path,
      );
      addTearDown(server.stop);
      final a = Uri.file('${folder.path}/lib/a.sled').toString();
      final b = Uri.file('${folder.path}/lib/b.sled').toString();

      await server.open(a, 'fn slow(grip) {\n  return 1\n}\n');
      await server.open(b, 'let speed = 1234\n');
      final tokens = await server.tokensOf(b);

      expect(
        [for (final token in tokens) token.type],
        ['keyword', 'variable', 'number'],
      );
    },
  );

  test(
    'Given the fake server, started by the client as one that reports each document\'s analysis, which analyzes each for 800 ms in one analysis, as Dart\'s does, its analysis of lib/a.sled under way, '
    'when lib/b.sled is opened and its analysis settled, '
    'then b\'s tokens are given, the analysis under way at its open waited for to its end (L464).',
    () async {
      final folder = await Directory.systemTemp.createTemp('lsp.');
      addTearDown(() => folder.delete(recursive: true));
      final client = await LspClient.start(
        fakeServerCommand(
          '${folder.path}/server.log',
          analyzes: const Duration(milliseconds: 800),
          oneAnalysis: true,
        ),
        root: folder.path,
        reportsAnalysis: true,
      );
      addTearDown(client.stop);
      final a = Uri.file('${folder.path}/lib/a.sled').toString();
      final b = Uri.file('${folder.path}/lib/b.sled').toString();
      // Answered once the analysis of a began, its begin reported first.
      await client.request('test/analyze', {'uri': a});

      final since = client.begun;
      client.notify('textDocument/didOpen', {
        'textDocument': {
          'uri': b,
          'languageId': 'sled',
          'version': 1,
          'text': 'let speed = 1234\n',
        },
      });
      await client.settled(since);
      final tokens = await client.request('textDocument/semanticTokens/full', {
        'textDocument': {'uri': b},
      });

      expect(tokens, {'data': isNotEmpty});
    },
  );

  test(
    'Given a language server of sled whose server analyzes each document it opens in the background until the file "analyzed" is there, reporting its work, '
    'when one reader reads the tokens of lib/sled.sled holding "let speed = 1234", and a second, while the first\'s analysis is held, those of it holding "let speed = \\"old\\"", '
    'then each gets its own text\'s: a number, then a string.',
    () async {
      final folder = await Directory.systemTemp.createTemp('lsp.');
      addTearDown(() => folder.delete(recursive: true));
      final log = '${folder.path}/server.log';
      final analyzed = File('${folder.path}/analyzed');
      final server = LspLanguageServer(
        sledLanguage(log, analyzes: Duration.zero, analysisGate: analyzed.path),
        root: folder.path,
      );
      addTearDown(server.stop);
      final uri = Uri.file('${folder.path}/lib/sled.sled').toString();
      List<String> typesIn(List<CodeToken>? tokens) => [
        for (final token in tokens!) token.type,
      ];

      final first = server.reading(
        uri,
        'let speed = 1234\n',
        () => server.tokensOf(uri),
      );
      await until(
        () => serverLines(log).any((line) => line.startsWith('open ')),
      );
      final second = server.reading(
        uri,
        'let speed = "old"\n',
        () => server.tokensOf(uri),
      );
      // A call the server answers after the second reader began, the first's
      // analysis still held: whatever the second could send has reached it.
      await server.tokensOf(
        Uri.file('${folder.path}/lib/other.sled').toString(),
      );
      await analyzed.writeAsString('');

      expect(
        [typesIn(await first), typesIn(await second)],
        [
          ['keyword', 'variable', 'number'],
          ['keyword', 'variable', 'string'],
        ],
      );
    },
  );

  group('Given a scratch folder, its servers the fake one,', () {
    late Directory folder;
    late String log;

    setUp(() async {
      folder = await Directory.systemTemp.createTemp('lsp.');
      addTearDown(() => folder.delete(recursive: true));
      log = '${folder.path}/server.log';
    });

    /// The settings the server was told, each as its JSON, in their order.
    List<String> settingsTold() => [
      for (final line in serverLines(log))
        if (line.startsWith('settings '))
          line.substring(line.indexOf(' ', 'settings '.length) + 1),
    ];

    test(
      'when a language server of JSON reads the symbols of data.json, '
      'then its server is told once, as it starts, that a file\'s symbols stop at 5,000, and that it checks files, as it does told nothing.',
      () async {
        final server = LspLanguageServer(
          Languages.json.copyWith(command: fakeServerCommand(log)),
          root: folder.path,
        );
        addTearDown(server.stop);

        final uri = Uri.file('${folder.path}/data.json').toString();
        // The server answers in the order it's told: what it was told
        // before the symbols' ask has reached it.
        await server.reading(uri, '{"sled": 1}\n', () => server.symbolsOf(uri));

        expect(settingsTold(), [
          '{"json":{"resultLimit":5000,"validate":{"enable":true}}}',
        ]);
      },
    );

    test(
      'when a language server of sled reads the symbols of lib/sled.sled, '
      'then its server is told no settings.',
      () async {
        final server = LspLanguageServer(sledLanguage(log), root: folder.path);
        addTearDown(server.stop);

        final uri = Uri.file('${folder.path}/lib/sled.sled').toString();
        final symbols = await server.reading(
          uri,
          'fn slow(grip) {\n  return 1\n}\n',
          () => server.symbolsOf(uri),
        );

        expect(
          [symbols?.map((symbol) => symbol.name), settingsTold()],
          [
            ['slow'],
            isEmpty,
          ],
        );
      },
    );
  });
}
