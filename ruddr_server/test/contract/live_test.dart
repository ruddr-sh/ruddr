import 'dart:convert';
import 'dart:io';

import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:test/test.dart';

import '../../tool/live/agents.dart';
import '../../tool/live/hooks.dart';
import '../../tool/live/probe_core.dart';
import '../../tool/live/session.dart';
import '../../tool/live/status_lines.dart';
import '../support/executables.dart' show writeExecutable;
import '../support/scratch_files.dart' show takeAway;
import 'support/kit.dart';
import 'support/live_runs.dart';

/// The live tier's runner (S183; tool/contract_live.dart): it holds a live
/// run's recordings to its kit's shape, never its values, and writes the
/// kit stamped with the CLI's version. Run here on copies of the kits, a
/// live run's recordings given as a folder (`--recorded`); to its end, with
/// the suite it runs, in live_suite_test.dart.
void main() {
  group(
    'Given a copy of Claude\'s kit, and a live run\'s recordings as its own, but its first turn\'s end giving its duration as a string,',
    () {
      late Directory kits;
      late Directory run;
      late List<int> before;

      setUpAll(() async {
        kits = await kitsWith(version: '2.1.999');
        run = await runOf(
          kits,
          line: (line) => {
            for (final MapEntry(:key, :value) in line.entries)
              key: key == 'durationMs' ? '$value' : value,
          },
        );
        before = File(
          '${kits.path}/claude/transcripts/turn.jsonl',
        ).readAsBytesSync();
      });

      group('when the runner runs on them,', () {
        late ({int code, List<String> said}) ran;

        setUpAll(() async {
          ran = await runner(kits, ['claude', '--recorded', run.path]);
        });

        test(
          'then it fails, naming the recording, the line and the field.',
          () {
            expect(ran.code, 1);
            expect(
              ran.said,
              contains(
                'claude: transcripts/turn.jsonl:'
                '${turnEndIn(run, 'transcripts/turn.jsonl')}: durationMs: '
                'a string, where its kit\'s is a number',
              ),
            );
          },
        );

        test('then the kit is as it was.', () {
          expect(
            File(
              '${kits.path}/claude/transcripts/turn.jsonl',
            ).readAsBytesSync(),
            before,
          );
        });
      });
    },
  );

  group('Given a copy of the kits,', () {
    late Directory kits;

    setUpAll(() async {
      kits = await kitsWith(version: '2.1.999');
    });

    test(
      'when the runner records Codex\'s trust step alone, '
      'then it refuses with 64, saying Codex has no trust dialog of its own.',
      () async {
        final ran = await runner(kits, ['codex', '--only', 'trust']);

        expect(ran.code, 64);
        // Its line follows what `dart run` says as it builds.
        expect(
          ran.said,
          contains(
            endsWith(
              'codex: --only trust: it has no trust dialog of its own to record',
            ),
          ),
        );
      },
    );
  });

  group(
    'Given a claude resolved by its absolute path that draws its status line through its hooks\' statusline.sh as Claude does, naming claude-haiku-5-5 at low effort as it starts and the model each /model typed names,',
    () {
      late Directory scratch;
      late String cli;

      setUpAll(() async {
        scratch = await Directory.systemTemp.createTemp('live-lines.');
        writeExecutable(
          '${scratch.path}/bin/claude',
          '#!/bin/sh\n'
              '# Its status line: its input names the model and effort it\n'
              '# runs on; the agents\' CLI a stand-in that sends nothing.\n'
              'draw() {\n'
              '  printf \'{"model":{"id":"%s"},"effort":{"level":"low"}}\' "\$1" |\n'
              '    RUDDR_CLI=true "\$RUDDR_HOOKS/statusline.sh" >/dev/null\n'
              '}\n'
              'draw claude-haiku-5-5\n'
              'while IFS= read -r typed; do\n'
              '  typed=\$(printf \'%s\' "\$typed" | tr -d \'\\r\')\n'
              '  case "\$typed" in\n'
              '    \'/model \'*) draw "\${typed#/model }" ;;\n'
              '  esac\n'
              'done\n',
        );
        cli = Kit.resolve(
          'claude',
          path: '${scratch.path}/bin',
          home: '${scratch.path}/home',
        )!;
      });

      tearDownAll(() => takeAway(scratch));

      group(
        'when a scratch core launches it on a live run\'s hooks for Claude\'s kit, as a live run\'s session does, '
        'and /model claude-sonnet-5-5 is typed as a pick types it,',
        () {
          late Object? waited;
          late Map<String, Object?> labels;

          setUpAll(() async {
            final probe = await ProbeCore.startIn(
              owner: '${scratch.path}/home',
              cli: cli,
            );
            final gateway = HcGateway(
              socketPath: probe.core.socketPath,
              filter: const {'app': 'ruddr'},
            )..start();
            RunStatusLines? read;
            try {
              final run = await runHooks(
                Kit.named('claude'),
                '${Directory.current.path}/hooks',
                '${scratch.path}/hooks',
                '${scratch.path}/run',
                gateway,
              );
              read = run.lines;
              final terminal = await probe.run(
                sessionRecipe(
                  LiveAgent.claude,
                  run.hooks,
                  probe.work,
                  model: 'claude-haiku-5-5',
                  effort: 'low',
                ),
              );
              await probe.send(terminal, '/model claude-sonnet-5-5');
              waited = await untilPicked(
                probe,
                terminal,
                Kit.named('claude'),
                '/model claude-sonnet-5-5',
                picked: 'claude-sonnet-5-5',
              ).then<Object?>((_) => null, onError: (Object error) => error);
              labels = await probe.labels(terminal);
            } finally {
              await read?.close();
              await gateway.stop();
              await probe.stop();
            }
          });

          test('then the pick\'s wait sees its model, and ends.', () {
            expect(waited, isNull);
          });

          test(
            'then its terminal\'s labels name claude-sonnet-5-5 at low effort, as the server labels a terminal from its status line.',
            () {
              expect(
                (
                  labels[LaunchRecipe.modelLabel],
                  labels[LaunchRecipe.effortLabel],
                ),
                ('claude-sonnet-5-5', 'low'),
              );
            },
          );
        },
      );
    },
    tags: ['hc'],
  );

  group(
    'Given a terminal of a scratch core, the line its status line drew naming claude-sonnet-5-5 kept in a live run\'s folder, '
    'and a gateway that can\'t reach the core yet,',
    () {
      late Directory scratch;
      late ProbeCore probe;
      late String terminal;
      late Link socket;
      late HcGateway gateway;

      setUpAll(() async {
        scratch = await Directory.systemTemp.createTemp('live-lines.');
        probe = await ProbeCore.startIn(
          owner: '${scratch.path}/home',
          cli: '/bin/cat',
        );
        terminal = await shellIn(probe);
        await keepLine(
          '${scratch.path}/statuslines',
          terminal,
          utf8.encode(
            '{"model":{"id":"claude-sonnet-5-5"},"effort":{"level":"low"}}',
          ),
        );
        // Its socket a link made only once the gateway's first try failed.
        socket = Link('${scratch.path}/hc.sock');
        gateway = HcGateway(
          socketPath: socket.path,
          filter: const {'app': 'ruddr'},
        )..start();
        await gateway.firstTry;
      });

      tearDownAll(() async {
        await gateway.stop();
        await probe.stop();
        await scratch.delete(recursive: true);
      });

      group(
        'when the run\'s reader of its lines starts, the gateway then reaches the core, and the reader closes,',
        () {
          late String? model;

          setUpAll(() async {
            final read = await RunStatusLines.start(
              '${scratch.path}/statuslines',
              gateway,
            );
            final live = gateway.connectedChanges.firstWhere((live) => live);
            await socket.create(probe.core.socketPath);
            await live.timeout(const Duration(minutes: 1));
            await read.close();
            model = await probe.labelOf(terminal, LaunchRecipe.modelLabel);
          });

          test('then the terminal\'s labels name claude-sonnet-5-5.', () {
            expect(model, 'claude-sonnet-5-5');
          });
        },
      );
    },
    tags: ['hc'],
  );

  group(
    'Given a terminal of a scratch core, and a live run\'s reader of its status line\'s lines through a gateway of that core,',
    () {
      late Directory scratch;
      late ProbeCore probe;
      late String terminal;
      late HcGateway gateway;
      late RunStatusLines read;

      setUpAll(() async {
        scratch = await Directory.systemTemp.createTemp('live-lines.');
        probe = await ProbeCore.startIn(
          owner: '${scratch.path}/home',
          cli: '/bin/cat',
        );
        terminal = await shellIn(probe);
        gateway = HcGateway(
          socketPath: probe.core.socketPath,
          filter: const {'app': 'ruddr'},
        )..start();
        await gateway.firstTry;
        read = await RunStatusLines.start(
          '${scratch.path}/statuslines',
          gateway,
        );
      });

      tearDownAll(() async {
        await gateway.stop();
        await probe.stop();
        await scratch.delete(recursive: true);
      });

      group(
        'when a line it drew naming claude-sonnet-5-5, with a byte that isn\'t UTF-8 in its folder\'s name, is kept, and the reader closes,',
        () {
          late Object? closed;
          late String? model;

          setUpAll(() async {
            await keepLine('${scratch.path}/statuslines', terminal, [
              ...utf8.encode(
                '{"model":{"id":"claude-sonnet-5-5"},"effort":{"level":"low"},'
                '"workspace":{"current_dir":"/work/',
              ),
              0xff,
              ...utf8.encode('"}}'),
            ]);
            closed = await read.close().then<Object?>(
              (_) => null,
              onError: (Object error) => error,
            );
            model = await probe.labelOf(terminal, LaunchRecipe.modelLabel);
          });

          test(
            'then it closes, and the terminal\'s labels name claude-sonnet-5-5, as the server takes the line its hook read.',
            () {
              expect((closed, model), (null, 'claude-sonnet-5-5'));
            },
          );
        },
      );
    },
    tags: ['hc'],
  );
}

/// A terminal of [probe]'s core, labelled as the server's are, running
/// cat, which waits (mechanics only).
Future<String> shellIn(ProbeCore probe) async {
  final result =
      await probe.hc.call('terminal.run', {
            'argv': ['/bin/cat'],
            'cwd': probe.work,
            'labels': {'app': 'ruddr'},
          })
          as Map;
  return result['address'] as String;
}

/// Keeps [input], a line terminal [terminal]'s status line drew, in
/// [folder] as a live run's hooks keep each (recordingHooks): written
/// apart, then named for when it was drawn (mechanics only).
Future<void> keepLine(String folder, String terminal, List<int> input) async {
  await Directory(folder).create(recursive: true);
  final at = DateTime.now().microsecondsSinceEpoch * 1000;
  final part = File('$folder/.$at.part');
  await part.writeAsBytes([...utf8.encode('$terminal\n'), ...input]);
  await part.rename('$folder/$at$statusLineEnding');
}
