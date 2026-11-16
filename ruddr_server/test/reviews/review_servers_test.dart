import 'dart:io';

import 'package:ruddr_server/src/languages/languages.dart';
import 'package:ruddr_server/src/reviews/review_servers.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../languages/support/fake_languages.dart';

/// The reviews' language servers (S116; SPEC §27, D15): one for each
/// review and language, at most three at once, the least recently used
/// stopped first, by its pid, and a new one started only once those
/// stopping ended. Here the language is sled, served by the tests' fake
/// server.
void main() {
  late Directory scratch;
  late String log;

  setUp(() async {
    scratch = await Directory.systemTemp.createTemp('servers.');
    log = '${scratch.path}/server.log';
    addTearDown(() => scratch.delete(recursive: true));
  });

  /// [servers]' server of lib/sled.sled for [review], made or taken, asked
  /// for the file's tokens, and its pid.
  Future<int> tokensFor(ReviewServers servers, int review) async {
    final server = (await servers.of(
      review,
      'lib/sled.sled',
      root: scratch.path,
    ))!;
    final uri = Uri.file('${scratch.path}/lib/sled.sled').toString();
    await server.open(uri, 'fn brake(speed) {\n  return 1\n}\n');
    await server.tokensOf(uri);
    return server.pid!;
  }

  /// The pids of the fake's log lines that start with [word], in order.
  List<String> pidsLogged(String word) => [
    for (final line in serverLines(log))
      if (line.startsWith('$word ')) line.split(' ')[1],
  ];

  group(
    'Given the reviews\' servers of sled, at most three held, the fake server logging its starts and exits,',
    () {
      late ReviewServers servers;

      setUp(() {
        servers = ReviewServers(
          languages: Languages([sledLanguage(log)]),
          most: 3,
        );
        addTearDown(servers.close);
      });

      group(
        'when reviews 1, 2 and 3 each ask for lib/sled.sled\'s tokens, and review 1 once more, before review 4 does,',
        () {
          late Map<int, int> pids;
          late int againPid;

          setUp(() async {
            pids = {
              1: await tokensFor(servers, 1),
              2: await tokensFor(servers, 2),
              3: await tokensFor(servers, 3),
            };
            againPid = await tokensFor(servers, 1);
            pids[4] = await tokensFor(servers, 4);
            await until(
              () => pids.values.where(runs).length == 3,
              within: const Duration(seconds: 30),
            );
          });

          test(
            'then review 2\'s server, the least recently used, was stopped, told to exit.',
            () {
              expect(
                [runs(pids[2]!), pidsLogged('exit')],
                [
                  false,
                  ['${pids[2]}'],
                ],
              );
            },
          );

          test(
            'then reviews 1, 3 and 4 keep theirs, review 1 the one it had.',
            () {
              expect(
                [
                  againPid,
                  [runs(pids[1]!), runs(pids[3]!), runs(pids[4]!)],
                ],
                [
                  pids[1],
                  [true, true, true],
                ],
              );
            },
          );
        },
      );

      group(
        'when review 1\'s servers are stopped, having given lib/sled.sled\'s tokens,',
        () {
          late int pid;

          setUp(() async {
            pid = await tokensFor(servers, 1);
            await servers.stop(1);
          });

          test('then its server was told to exit, and ended.', () {
            expect(
              (runs(pid), serverLines(log).last),
              (false, 'exit $pid'),
            );
          });
        },
      );

      test(
        'when review 1 asks for README.md\'s server, '
        'then it has none, README.md having no language.',
        () async {
          expect(
            await servers.of(1, 'README.md', root: scratch.path),
            isNull,
          );
        },
      );
    },
  );

  group(
    'Given the reviews\' servers of sled, at most three held, the fake server deaf to shutdown, so each takes its client\'s wait for it to end, and reviews 1, 2 and 3 holding one each,',
    () {
      late ReviewServers servers;
      late List<int> pids;

      setUp(() async {
        servers = ReviewServers(
          languages: Languages([sledLanguage(log, deafToShutdown: true)]),
          most: 3,
        );
        addTearDown(servers.close);
        pids = [
          await tokensFor(servers, 1),
          await tokensFor(servers, 2),
          await tokensFor(servers, 3),
        ];
      });

      group('when review 4 asks for lib/sled.sled\'s tokens,', () {
        late int fourth;

        setUp(() async {
          fourth = await tokensFor(servers, 4);
          await until(
            () => !runs(pids.first),
            within: const Duration(seconds: 30),
          );
        });

        test(
          'then review 1\'s server, told to shut down, ended before review 4\'s started, never four at once.',
          () {
            final lines = serverLines(log);

            expect(
              lines.indexOf('exit ${pids.first}'),
              allOf(
                isNonNegative,
                lessThan(
                  lines.indexWhere((line) => line.startsWith('start $fourth ')),
                ),
              ),
            );
          },
        );
      });
    },
  );

  group(
    'Given the reviews\' servers of sled, one held at most, the fake server deaf to shutdown, and review 1 holding one,',
    () {
      late ReviewServers servers;
      late int pid;

      setUp(() async {
        servers = ReviewServers(
          languages: Languages([sledLanguage(log, deafToShutdown: true)]),
          most: 1,
        );
        addTearDown(servers.close);
        pid = await tokensFor(servers, 1);
      });

      test(
        'when review 2 takes its place and the servers close at once, '
        'then review 1\'s server had ended once they closed.',
        () async {
          final taken = servers.of(2, 'lib/sled.sled', root: scratch.path);
          await servers.close();
          final ran = runs(pid);
          await taken;

          expect(ran, isFalse);
        },
      );
    },
  );
}
