import 'dart:io';

import 'package:hc_client/hc_client.dart';
import 'package:test/test.dart';

import '../hc/support/server_gateway.dart';
import '../hc/support/waits.dart';
import 'support/core_starts.dart';
import 'support/scratch_session.dart';

/// The jump to the hc Ruddr is tested with, from 0.1.18 (S602), on
/// GitHub's runner alone, as `hc update` never runs on a machine of yours
/// (AGENTS.md, hc). Its runner is the one RUNNER_ENVIRONMENT names
/// `github-hosted`, which a job's tests keep as GitHub set it, where they
/// read GITHUB_ACTIONS as false (jobStepsEnvironment). It runs a core of
/// 0.1.18, started as the server starts one, with terminals of the
/// server's printing and the server's gateway following them, updated
/// through the shipped start's clean login shell
/// (`start-core.sh --update`). The update to 0.1.19 or later takes its
/// updater's environment once (hc's CHANGELOG, 0.1.19), so through that
/// shell a terminal run after it takes none of its caller's. It prints
/// what the update said and when it ended, when the gateway's resync came,
/// and what that terminal gets; an update that fails stops it there.
void main() {
  group(
    'Given a scratch session whose core is hc 0.1.18, started as the server starts one, two terminals of the server\'s numbering a line every tenth of a second, and the server\'s gateway following them,',
    () {
      late ScratchSession session;
      late String hc;
      late HcGateway gateway;
      late List<String> printing;

      setUpAll(() async {
        final folder = await Directory.systemTemp.createTemp('s602-jump.');
        addTearDown(() => folder.delete(recursive: true));
        hc = await _fetched(folder.path, '0.1.18', _linux0118);
        session = await ScratchSession.make(hc: hc);
        addTearDown(session.stop);
        await _ran(shippedStart, [
          '--without-unit',
          hc,
          '/bin/sh',
          ScratchSession.session,
        ], session.environment);
        gateway = serverGateway(session.socketPath)..start();
        addTearDown(gateway.stop);
        await until(() => gateway.connected, what: 'the gateway connected');
        printing = [
          for (final _ in [1, 2])
            (await gateway.run(
              argv: [
                'sh',
                '-c',
                r'i=0; while :; do i=$((i + 1)); echo "line $i"; sleep 0.1; done',
              ],
              cwd: session.root,
              labels: const {'app': 'ruddr'},
            )).address,
        ];
        for (final address in printing) {
          await _printedPast(gateway, address, 20);
        }
      });

      group(
        'when hc is updated to the version config/hc.txt names through the shipped start, by a caller whose environment holds S602_UPDATER, and a terminal is run after it,',
        () {
          late String version;
          late ProcessResult updated;
          late HcResync resync;
          late String? coreVersion;
          late Map<String, int> atResync;
          late Map<String, HcScreen> output;
          late Set<String> variables;

          setUpAll(() async {
            version = _testedVersion();
            final jump = Stopwatch();
            final resynced = next<HcResync>(
              gateway,
            ).then((it) => (resync: it, after: jump.elapsed));
            jump.start();
            updated = await Process.run(
              shippedStart,
              ['--update', version, hc, '/bin/sh', ScratchSession.session],
              environment: {...session.environment, 'S602_UPDATER': '1'},
              includeParentEnvironment: false,
            );
            // What the update said, how long the jump took and what a
            // terminal gets after it are this test's record, in its run's
            // log on GitHub, where it alone runs.
            // ignore: avoid_print
            print(
              'S602: the update to $version ended with ${updated.exitCode} '
              'after ${jump.elapsed}; it printed: ${updated.stdout}; '
              'and said: ${updated.stderr}',
            );
            // hc's update restarts no core when it fails, so no resync
            // comes: what it said is the failure.
            if (updated.exitCode != 0) {
              resynced.ignore();
              throw StateError(
                'the update to $version ended with ${updated.exitCode}: '
                '${updated.stderr}',
              );
            }
            final jumped = await resynced;
            resync = jumped.resync;
            // ignore: avoid_print
            print(
              'S602: hc 0.1.18 to $version: the gateway\'s resync came '
              '${jumped.after} after the update\'s start',
            );
            coreVersion = await session.coreVersion();
            atResync = {
              for (final address in printing)
                address: _lastLine((await gateway.read(address)).text),
            };
            // What each printed after the jump, read with all before it.
            for (final address in printing) {
              await _printedPast(gateway, address, atResync[address]! + 10);
            }
            output = {
              for (final address in printing)
                address: await gateway.read(address, lines: 100000),
            };
            final told = '${session.root}/after.env';
            await gateway.run(
              argv: [
                'sh',
                '-c',
                r'env > "$0.part" && mv "$0.part" "$0"; exec sleep 600',
                told,
              ],
              cwd: session.root,
            );
            await until(
              () => File(told).existsSync(),
              what: 'what the terminal run after it got',
            );
            variables = {
              for (final line in await File(told).readAsLines())
                if (line.indexOf('=') case final at when at > 0)
                  line.substring(0, at),
            };
            // ignore: avoid_print
            print(
              'S602: a terminal run after the jump gets '
              '${(variables.toList()..sort()).join(' ')}',
            );
          });

          test(
            'then the update ends with 0, and the core says it is that version.',
            () {
              expect([updated.exitCode, coreVersion], [0, version]);
            },
          );

          test(
            'then the server\'s gateway caught up: hc\'s resync holds both terminals, live.',
            () {
              expect(
                [
                  for (final address in printing)
                    resync.terminals[address]?.live,
                ],
                [true, true],
              );
            },
          );

          test(
            'then each terminal\'s output is whole, every line from the first in order, past the jump.',
            () {
              expect(
                [
                  for (final address in printing)
                    [
                      output[address]!.complete,
                      _linesIn(output[address]!.text),
                    ],
                ],
                [
                  for (final address in printing)
                    [
                      true,
                      allOf(
                        _numberedFromOne,
                        hasLength(greaterThan(atResync[address]!)),
                      ),
                    ],
                ],
              );
            },
          );

          test(
            'then the terminal run after it gets none of the updater\'s variables.',
            () {
              expect(variables.contains('S602_UPDATER'), isFalse);
            },
          );
        },
      );
    },
    testOn: 'linux',
    skip: Platform.environment['RUNNER_ENVIRONMENT'] == 'github-hosted'
        ? false
        : 'hc update runs on GitHub\'s runner alone, never on a machine of yours (S602)',
  );
}

/// hc 0.1.18's sha256 for Linux on x86-64, GitHub's runner, as its
/// manifest gives it (releases.herdr.dev/core/0.1.18/manifest.json).
const _linux0118 =
    '5b2f97cb4b2a9d7a6b2cc5942628203ed9fbb7cc0c2b4b09ad8a6f5648e246b7';

/// The version config/hc.txt names.
String _testedVersion() => File('config/hc.txt')
    .readAsLinesSync()
    .firstWhere((line) => line.startsWith('version '))
    .substring('version '.length)
    .trim();

/// The hc [version] in [folder], as tool/hc_fetch.sh gives it, its archive
/// checked against [sum]; returns its path (mechanics only).
Future<String> _fetched(String folder, String version, String sum) async {
  final fetched = await Process.run('tool/hc_fetch.sh', [
    folder,
    version,
    sum,
  ]);
  if (fetched.exitCode != 0) {
    throw StateError('hc_fetch.sh failed: ${fetched.stderr}');
  }
  return '${fetched.stdout}'.trim();
}

/// Runs [command] with [arguments] in [environment] alone, throwing what
/// it said when it fails (mechanics only).
Future<void> _ran(
  String command,
  List<String> arguments,
  Map<String, String> environment,
) async {
  final ran = await Process.run(
    command,
    arguments,
    environment: environment,
    includeParentEnvironment: false,
  );
  if (ran.exitCode != 0) {
    throw StateError('$command ${arguments.join(' ')} failed: ${ran.stderr}');
  }
}

/// Once the terminal at [address] shows a line numbered past [line]
/// (mechanics only).
Future<void> _printedPast(HcGateway gateway, String address, int line) => until(
  () async => _lastLine((await gateway.read(address)).text) > line,
  what: '$address past line $line',
);

/// The number of the last line [text] shows, 0 for none.
int _lastLine(String text) {
  final numbers = _linesIn(text);
  return numbers.isEmpty ? 0 : numbers.last;
}

/// The numbers of the lines `line <n>` [text] shows, in order.
List<int> _linesIn(String text) => [
  for (final match in RegExp(r'^line (\d+)$', multiLine: true).allMatches(
    text,
  ))
    int.parse(match.group(1)!),
];

/// Numbers that go 1, 2, 3, … with none missing.
final _numberedFromOne = predicate<List<int>>(
  (numbers) => numbers.indexed.every((entry) => entry.$2 == entry.$1 + 1),
  'numbered from 1, none missing',
);
