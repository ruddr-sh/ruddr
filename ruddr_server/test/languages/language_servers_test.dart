import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/languages/language_server.dart';
import 'package:ruddr_server/src/languages/language_servers.dart';
import 'package:ruddr_server/src/languages/languages.dart';
import 'package:test/test.dart';

import '../units/support/unit_world.dart' show HeldTimers;
import 'support/fake_languages.dart';
import 'support/held_servers.dart';

/// The language servers Files and the reviews ask, one pool (S161;
/// review-speed/p1, 5): admitted at once, never waiting for a stop, one
/// over the cap while every one is busy; stopped by their quiet, a chat's
/// pause for those only it held, and Pause all; and each document's code
/// kept per folder, generation, path and version. The language is sled,
/// its servers in the test's hands unless named.
void main() {
  late Directory scratch;

  setUp(() async {
    scratch = await Directory.systemTemp.createTemp('servers.');
    addTearDown(() => scratch.delete(recursive: true));
  });

  /// Sled, served by nothing: the pool's servers are made by `serve`.
  final sled = Languages([sledLanguage('/dev/null')]);

  /// An ask of a.sled in [folder] of [pool] by [holder] that holds its
  /// server until [held] completes.
  Future<Object?> heldAsk(
    LanguageServers pool,
    String folder,
    Future<void> held, {
    String holder = 'chat:1',
  }) => pool.asking<void>(folder, 'a.sled', (_) => held, holder: holder);

  /// An ask of a.sled in [folder] of [pool] by [holder] that ends at once.
  Future<Object?> ask(
    LanguageServers pool,
    String folder, {
    String holder = 'chat:1',
  }) => pool.asking(folder, 'a.sled', (_) async => 'asked', holder: holder);

  group(
    'Given the pool of sled, at most two servers, each stop held unending, folders one and two asked and one asked again,',
    () {
      late HeldServers servers;
      late LanguageServers pool;

      setUp(() async {
        servers = HeldServers()..stopHeld = Completer<void>();
        pool = LanguageServers(languages: sled, most: 2, serve: servers.serve);
        addTearDown(() async {
          servers.stopHeld!.complete();
          await pool.close();
        });
        await ask(pool, 'one');
        await ask(pool, 'two');
        await ask(pool, 'one');
      });

      test(
        'when folder three is asked, '
        'then two\'s server, the least recently used, is stopping, and three\'s answered beside it, one running on.',
        () async {
          final answer = await ask(pool, 'three');

          expect(
            [answer, servers.running, servers.made[1].stopped],
            [
              'asked',
              ['one', 'three'],
              true,
            ],
          );
        },
      );
    },
  );

  group(
    'Given the pool of sled, at most two servers, and an ask under way in folders one and two each,',
    () {
      late HeldServers servers;
      late LanguageServers pool;
      late Completer<void> one;
      late Completer<void> two;

      setUp(() {
        servers = HeldServers();
        pool = LanguageServers(languages: sled, most: 2, serve: servers.serve);
        addTearDown(pool.close);
        one = Completer<void>();
        two = Completer<void>();
        addTearDown(() {
          if (!one.isCompleted) one.complete();
          if (!two.isCompleted) two.complete();
        });
        unawaited(heldAsk(pool, 'one', one.future));
        unawaited(heldAsk(pool, 'two', two.future));
      });

      test(
        'when folder three is asked, '
        'then its server starts one over the cap, and answers, none stopping.',
        () async {
          final answer = await ask(pool, 'three');

          expect(
            [answer, servers.running],
            [
              'asked',
              ['one', 'two', 'three'],
            ],
          );
        },
      );

      group(
        'when folder three holds an ask under way too, and folder four is asked, and one\'s ask ends,',
        () {
          late List<String> beforeOne;
          late Object? answer;

          setUp(() async {
            final third = Completer<void>();
            addTearDown(third.complete);
            unawaited(heldAsk(pool, 'three', third.future));
            final four = ask(pool, 'four');
            await pumpEventQueue();
            beforeOne = servers.roots;
            one.complete();
            answer = await four;
          });

          test('then four\'s server wasn\'t made before one\'s ask ended.', () {
            expect(beforeOne, ['one', 'two', 'three']);
          });

          test(
            'then four\'s answered, one\'s server, the first idle, stopped for it.',
            () {
              expect(
                [answer, servers.running],
                [
                  'asked',
                  ['two', 'three', 'four'],
                ],
              );
            },
          );
        },
      );
    },
  );

  group(
    'Given the pool of sled, its quiet in the test\'s hands, and folder one\'s server asked once,',
    () {
      late HeldServers servers;
      late LanguageServers pool;
      late List<void Function()> quiets;

      setUp(() async {
        servers = HeldServers();
        quiets = [];
        final timers = HeldTimers();
        pool = LanguageServers(
          languages: sled,
          serve: servers.serve,
          timer: (after, then) {
            final timer = timers.create(after, then);
            quiets.add(() {
              if (timer.isActive) timers.fire();
            });
            return timer;
          },
        );
        addTearDown(pool.close);
        await ask(pool, 'one');
      });

      test(
        'when its quiet ends, '
        'then its server stopped.',
        () {
          quiets.last();

          expect(servers.running, isEmpty);
        },
      );

      test(
        'when folder one is asked again, and the quiet of its first ask then ends, '
        'then its server runs on, the quiet called off.',
        () async {
          final first = quiets.last;
          await ask(pool, 'one');
          first();

          expect(servers.running, ['one']);
        },
      );

      test(
        'when its quiet ends just as folder one is asked again, '
        'then the ask is answered by a server started again.',
        () async {
          quiets.last();
          final answer = await ask(pool, 'one');

          expect(
            [answer, servers.roots, servers.running],
            [
              'asked',
              ['one', 'one'],
              ['one'],
            ],
          );
        },
      );
    },
  );

  group(
    'Given the pool of sled, folder one\'s server asked by chat 1 and by Files there, folder two\'s by chat 1 alone, and folder three\'s by chat 2,',
    () {
      late HeldServers servers;
      late LanguageServers pool;

      setUp(() async {
        servers = HeldServers();
        pool = LanguageServers(languages: sled, serve: servers.serve);
        addTearDown(pool.close);
        await ask(pool, 'one', holder: 'chat:1');
        await ask(pool, 'one', holder: 'files:one');
        await ask(pool, 'two', holder: 'chat:1');
        await ask(pool, 'three', holder: 'chat:2');
      });

      test(
        'when chat 1 pauses, '
        'then folder two\'s server stops at once, one\'s and three\'s running on.',
        () async {
          await pool.pause('chat:1');

          expect(servers.running, ['one', 'three']);
        },
      );

      test(
        'when chat 1 pauses, and Machine asks which servers run, '
        'then one\'s and three\'s, by their pids, each with the folder it serves.',
        () async {
          await pool.pause('chat:1');

          expect(pool.running, {1: 'one', 3: 'three'});
        },
      );

      test(
        'when Files leaves folder one, '
        'then folder one\'s server runs on, none stopping for it.',
        () {
          pool.release('files:one');

          expect(servers.running, ['one', 'two', 'three']);
        },
      );

      test(
        'when Files leaves folder one, and chat 1 pauses, '
        'then folder one\'s server stops at once too.',
        () async {
          pool.release('files:one');
          await pool.pause('chat:1');

          expect(servers.running, ['three']);
        },
      );

      group('when Pause all holds,', () {
        late Object? answer;

        setUp(() async {
          await pool.pauseAll();
          answer = await ask(pool, 'four');
        });

        test('then every server stopped.', () {
          expect(servers.running, isEmpty);
        });

        test('then an ask answers nothing, no server starting for it.', () {
          expect(
            [answer, servers.roots],
            [
              null,
              ['one', 'two', 'three'],
            ],
          );
        });
      });

      test(
        'when Pause all holds, followed by Resume all, and folder four is asked, '
        'then its server starts and answers.',
        () async {
          await pool.pauseAll();
          pool.resumeAll();

          final answer = await ask(pool, 'four');

          expect(
            [answer, servers.running],
            [
              'asked',
              ['four'],
            ],
          );
        },
      );
    },
  );

  group(
    'Given the pool of sled served by the fake server, logging its starts and exits, and folder one\'s server up, an ask of it answered,',
    () {
      late String log;
      late LanguageServers pool;
      late int pid;

      setUp(() async {
        log = '${scratch.path}/server.log';
        pool = LanguageServers(languages: Languages([sledLanguage(log)]));
        addTearDown(pool.close);
        final uri = Uri.file('${scratch.path}/a.sled').toString();
        pid = (await pool.asking(scratch.path, 'a.sled', (server) async {
          await server.open(uri, 'fn brake() {}\n');
          return server.pid!;
        }, holder: 'chat:1'))!;
      });

      test(
        'when Pause all holds, '
        'then its process ended, by its pid, once the pause did.',
        () async {
          await pool.pauseAll();

          expect(runs(pid), isFalse);
        },
      );
    },
  );

  group(
    'Given the pool of sled keeping code worth three reads of one token each, with a.sled\'s and b.sled\'s code read in folder one, one keyword token each, '
    'and a.sled\'s asked again since,',
    () {
      late LanguageServers pool;
      late List<String> read;

      /// [path]'s code in folder one at v1, as the pool keeps it, else read
      /// now: [tokens] keyword tokens, one a line, as long as its name.
      Future<CodeRead?> codeAt(String path, {required int tokens}) =>
          pool.codeOf(
            'one',
            path,
            'v1',
            read: (_) async {
              read.add(path);
              return (
                tokens: [
                  for (var line = 0; line < tokens; line++)
                    CodeToken(
                      line: line,
                      start: 0,
                      length: path.length,
                      type: 'keyword',
                    ),
                ],
                symbols: const <CodeSymbol>[],
                lacks: const <CodePart>{},
              );
            },
          );

      List<Object> tokensOf(CodeRead? code) => [
        for (final token in code?.tokens ?? const <CodeToken>[])
          [token.line, token.start, token.length, token.type],
      ];

      setUp(() async {
        pool = LanguageServers(
          languages: sled,
          serve: HeldServers().serve,
          mostRead:
              3 * (LanguageServers.readWorth + LanguageServers.tokenWorth),
        );
        addTearDown(pool.close);
        read = [];
        await codeAt('a.sled', tokens: 1);
        await codeAt('b.sled', tokens: 1);
        await codeAt('a.sled', tokens: 1);
      });

      group(
        'when c.sled\'s code of two keyword tokens is read, '
        'and then a.sled\'s and b.sled\'s are asked again,',
        () {
          late CodeRead? b;

          setUp(() async {
            await codeAt('c.sled', tokens: 2);
            read.clear();
            await codeAt('a.sled', tokens: 1);
            b = await codeAt('b.sled', tokens: 1);
          });

          test(
            'then b.sled\'s, the least recently asked, is read again, and a.sled\'s is told from memory.',
            () {
              expect(read, ['b.sled']);
            },
          );

          test('then b.sled\'s code read again is its one keyword token.', () {
            expect(tokensOf(b), [
              [0, 0, 6, 'keyword'],
            ]);
          });
        },
      );
    },
  );

  test(
    'Given the pool of sled keeping code worth two reads of no tokens, '
    'and a.sled\'s code read in folder one at v1, v2 and v3, none of them holding a token or a symbol, '
    'when v1 is asked again, '
    'then it\'s read again.',
    () async {
      final pool = LanguageServers(
        languages: sled,
        serve: HeldServers().serve,
        mostRead: 2 * LanguageServers.readWorth,
      );
      addTearDown(pool.close);
      const none = (
        tokens: <CodeToken>[],
        symbols: <CodeSymbol>[],
        lacks: <CodePart>{},
      );
      for (final version in ['v1', 'v2', 'v3']) {
        await pool.codeOf('one', 'a.sled', version, read: (_) async => none);
      }
      var read = false;

      await pool.codeOf(
        'one',
        'a.sled',
        'v1',
        read: (_) async {
          read = true;
          return none;
        },
      );

      expect(read, isTrue);
    },
  );

  group(
    'Given the pool of sled keeping code worth one read of one token, with a.sled\'s code asked in folder one, its read held, '
    'and then b.sled\'s read, one keyword token each,',
    () {
      late LanguageServers pool;
      late Completer<CodeRead?> held;
      late Future<CodeRead?> a;
      const keyword = (
        tokens: [CodeToken(line: 0, start: 0, length: 1, type: 'keyword')],
        symbols: <CodeSymbol>[],
        lacks: <CodePart>{},
      );

      setUp(() async {
        pool = LanguageServers(
          languages: sled,
          serve: HeldServers().serve,
          mostRead: LanguageServers.readWorth + LanguageServers.tokenWorth,
        );
        addTearDown(pool.close);
        held = Completer();
        a = pool.codeOf('one', 'a.sled', 'v1', read: (_) => held.future);
        await pool.codeOf('one', 'b.sled', 'v1', read: (_) async => keyword);
      });

      test(
        'when a.sled\'s read ends, and then b.sled\'s and a.sled\'s are asked again, '
        'then a.sled\'s, the least recently asked, is read again, and b.sled\'s is told from memory.',
        () async {
          held.complete(keyword);
          await a;
          final read = <String>[];
          for (final path in ['b.sled', 'a.sled']) {
            await pool.codeOf(
              'one',
              path,
              'v1',
              read: (_) async {
                read.add(path);
                return keyword;
              },
            );
          }

          expect(read, ['a.sled']);
        },
      );
    },
  );

  group(
    'Given the pool of sled, and a.sled\'s code read in folder one at version v1, its package configuration sled.lock beside it,',
    () {
      late HeldServers servers;
      late LanguageServers pool;
      late String folder;

      /// a.sled's code at [version], read by its server when none is kept.
      Future<CodeRead?> codeAt(String version) => pool.codeOf(
        folder,
        'a.sled',
        version,
        read: (_) => pool.asking<CodeRead?>(
          folder,
          'a.sled',
          (server) => server.reading(
            'file://$folder/a.sled',
            'fn brake() {}\n',
            () async => (
              tokens: await server.tokensOf('file://$folder/a.sled'),
              symbols: const <CodeSymbol>[],
              lacks: const <CodePart>{},
            ),
          ),
          holder: 'chat:1',
        ),
      );

      /// How many times a.sled's server read it.
      int reads() => (servers.made.single).reads.length;

      setUp(() async {
        folder = scratch.path;
        await File('$folder/sled.lock').writeAsString('locked\n');
        servers = HeldServers();
        pool = LanguageServers(
          languages: Languages([
            sledLanguage('/dev/null').copyWith(configuration: ['sled.lock']),
          ]),
          serve: servers.serve,
        );
        addTearDown(pool.close);
        await codeAt('v1');
      });

      test(
        'when it\'s asked again at v1, '
        'then it\'s read from memory, its server reading it once.',
        () async {
          await codeAt('v1');

          expect(reads(), 1);
        },
      );

      test(
        'when it\'s asked at v2, '
        'then its server reads it again.',
        () async {
          await codeAt('v2');

          expect(reads(), 2);
        },
      );

      test(
        'when folder one moved, and it\'s asked again at v1, '
        'then its server reads it again.',
        () async {
          pool.moved(folder);
          await codeAt('v1');

          expect(reads(), 2);
        },
      );

      test(
        'when sled.lock is written, and it\'s asked again at v1, '
        'then its server reads it again.',
        () async {
          await File('$folder/sled.lock').writeAsString('locked again\n');
          await File('$folder/sled.lock').setLastModified(
            DateTime.now().add(const Duration(seconds: 1)),
          );
          await codeAt('v1');

          expect(reads(), 2);
        },
      );

      test(
        'when another folder moved, and it\'s asked again at v1, '
        'then it\'s read from memory.',
        () async {
          pool.moved('${folder}2');
          await codeAt('v1');

          expect(reads(), 1);
        },
      );
    },
  );

  group(
    'Given the pool of sled, and a.sled\'s code at v1 asked in folder one by an asker current as it asks, its read held before its server\'s turn,',
    () {
      late HeldServers servers;
      late LanguageServers pool;
      late Completer<void> turn;
      late bool firstCurrent;
      late Future<CodeRead?> first;

      setUp(() {
        servers = HeldServers();
        pool = LanguageServers(languages: sled, serve: servers.serve);
        addTearDown(pool.close);
        turn = Completer<void>();
        firstCurrent = true;
        first = pool.codeOf(
          'one',
          'a.sled',
          'v1',
          current: () => firstCurrent,
          read: (current) async {
            await turn.future;
            return pool.asking<CodeRead?>(
              'one',
              'a.sled',
              (server) => server.reading(
                'file://one/a.sled',
                'fn brake() {}\n',
                () async => (
                  tokens: await server.tokensOf('file://one/a.sled'),
                  symbols: const <CodeSymbol>[],
                  lacks: const <CodePart>{},
                ),
                current: current,
              ),
              holder: 'chat:1',
            );
          },
        );
      });

      test(
        'when that asker moves on, another asker current asks the same code, and the server\'s turn comes, '
        'then the other\'s code has its tokens, read once: a read is current while any of its askers is.',
        () async {
          firstCurrent = false;
          final second = pool.codeOf(
            'one',
            'a.sled',
            'v1',
            current: () => true,
            read: (_) => throw StateError('a.sled read again'),
          );
          turn.complete();
          final code = await second;
          await first;

          expect(
            [code?.tokens.length, servers.made.single.reads],
            [
              1,
              ['file://one/a.sled'],
            ],
          );
        },
      );

      test(
        'when that asker moves on and the server\'s turn comes, none other asking, '
        'then it answers none, its server reading nothing.',
        () async {
          firstCurrent = false;
          turn.complete();
          final code = await first;

          expect([code, servers.made.single.reads], [null, isEmpty]);
        },
      );
    },
  );

  test(
    'Given a pool serving only sled, '
    'when README.md is queried, '
    'then it answers nothing without creating a server.',
    () async {
      final servers = HeldServers();
      final pool = LanguageServers(languages: sled, serve: servers.serve);
      addTearDown(pool.close);

      final answer = await pool.asking(
        'one',
        'README.md',
        (_) async => 'unexpected language',
        holder: 'chat:1',
      );

      expect([answer, servers.roots], [null, isEmpty]);
    },
  );

  group(
    'Given a pool with one server allowed and two folders already queried, with the evicted server still stopping,',
    () {
      late HeldServers servers;
      late LanguageServers pool;

      setUp(() async {
        servers = HeldServers()..stopHeld = Completer<void>();
        pool = LanguageServers(languages: sled, most: 1, serve: servers.serve);
        addTearDown(() async {
          if (!servers.stopHeld!.isCompleted) servers.stopHeld!.complete();
          await pool.close();
        });
        await ask(pool, 'one');
        await ask(pool, 'two');
      });

      group('when the pool closes before the pending stops finish,', () {
        late bool closedBeforeStops;
        late List<bool> ended;

        setUp(() async {
          var closed = false;
          final closing = pool.close().then((_) => closed = true);
          await pumpEventQueue();
          closedBeforeStops = closed;
          servers.stopHeld!.complete();
          await closing;
          ended = [for (final server in servers.made) server.ended];
        });

        test('then closing waits for the stops already under way.', () {
          expect(closedBeforeStops, isFalse);
        });

        test('then every server has ended when closing completes.', () {
          expect(ended, [true, true]);
        });
      });
    },
  );
}
