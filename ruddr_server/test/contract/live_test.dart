import 'dart:convert';
import 'dart:io';

import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

import '../../tool/live/agents.dart';
import '../../tool/live/hooks.dart';
import '../../tool/live/probe_core.dart';
import '../../tool/live/session.dart';
import '../../tool/live/status_lines.dart';
import '../support/executables.dart' show writeExecutable;
import '../support/scratch_files.dart' show takeAway;
import 'support/kit.dart';
import 'support/trust_claude.dart';

/// The live tier's runner (S183; tool/contract_live.dart): it holds a live
/// run's recordings to its kit's shape, never its values, and writes the
/// kit stamped with the CLI's version. Run here on copies of the kits, a
/// live run's recordings given as a folder (`--recorded`).
void main() {
  /// A copy of the kits in a scratch folder, gone after the test or group,
  /// beside a `bin` whose claude says it's [version], and does nothing
  /// else.
  Future<Directory> kitsWith({required String version}) async {
    final scratch = await Directory.systemTemp.createTemp('live.');
    addTearDown(() => scratch.delete(recursive: true));
    final copied = await Process.run('cp', [
      '-r',
      Kit.kits,
      '${scratch.path}/kits',
    ]);
    if (copied.exitCode != 0) throw StateError('cp: ${copied.stderr}');
    writeExecutable(
      '${scratch.path}/bin/claude',
      '#!/bin/sh\n'
          '[ "\$1" = --version ] && echo "$version (Claude Code)" && exit 0\n'
          'exit 1\n',
    );
    return Directory('${scratch.path}/kits');
  }

  /// [folder] as a path relative to this test's own folder, the runner's.
  String relative(String folder) {
    final here = Directory.current.absolute.uri.pathSegments
        .where((part) => part.isNotEmpty)
        .toList();
    final there = Directory(
      folder,
    ).absolute.uri.pathSegments.where((part) => part.isNotEmpty).toList();
    var common = 0;
    while (common < here.length &&
        common < there.length &&
        here[common] == there[common]) {
      common++;
    }
    return [
      for (var up = common; up < here.length; up++) '..',
      ...there.skip(common),
    ].join('/');
  }

  /// A live run's recordings beside [kits], as Claude's kit there holds
  /// them, each line of its first turn's transcript as [line] makes it.
  Future<Directory> runOf(
    Directory kits, {
    required Map<String, Object?> Function(Map<String, Object?> line) line,
  }) async {
    final run = '${kits.parent.path}/run';
    final copied = await Process.run('cp', ['-r', '${kits.path}/claude', run]);
    if (copied.exitCode != 0) throw StateError('cp: ${copied.stderr}');
    final turn = File('$run/transcripts/turn.jsonl');
    await turn.writeAsString(
      [
        for (final text in await turn.readAsLines())
          if (text.isNotEmpty)
            '${jsonEncode(line((jsonDecode(text) as Map).cast()))}\n',
      ].join(),
    );
    return Directory(run);
  }

  /// What the runner made of the live run [arguments] name, its agents and
  /// options, on [kits]: its exit code and what it said. Its PATH starts
  /// with the `bin` beside [kits], as a folder relative to the runner's own.
  Future<({int code, List<String> said})> runner(
    Directory kits,
    List<String> arguments,
  ) async {
    final ran = await Process.run(
      Platform.resolvedExecutable,
      [
        'run',
        'tool/contract_live.dart',
        ...arguments,
        '--kits',
        kits.path,
      ],
      environment: {
        'PATH':
            '${relative('${kits.parent.path}/bin')}:'
            '${Platform.environment['PATH']}',
      },
    );
    return (
      code: ran.exitCode,
      said: const LineSplitter().convert('${ran.stdout}${ran.stderr}'),
    );
  }

  /// The line at which [recording], Claude's in [kits], says its first
  /// turn ended, from 1.
  int turnEndIn(Directory folder, String recording) =>
      File('${folder.path}/$recording').readAsLinesSync().indexWhere(
        (line) => line.contains('"subtype":"turn_duration"'),
      ) +
      1;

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

  group(
    'Given a copy of Claude\'s kit, a claude that says it\'s 2.1.999 first on the runner\'s PATH, in a folder relative to the runner\'s own, and a live run\'s recordings as its own, but each word of its first turn\'s reply, each id and each time another, and each reply holding an item of a kind its kit\'s never holds,',
    () {
      late Directory kits;
      late Directory run;

      setUpAll(() async {
        kits = await kitsWith(version: '2.1.999');
        final ids = <String, String>{};
        final id = RegExp(
          r'[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}|toolu_\w+|msg_\w+',
        );
        String other(String value) => value.replaceAllMapped(
          id,
          (match) => ids[match[0]!] ??= switch (match[0]!) {
            final was when was.startsWith('toolu_') =>
              'toolu_other${ids.length}',
            final was when was.startsWith('msg_') => 'msg_other${ids.length}',
            _ => '00000000-0000-4000-8000-${'${ids.length}'.padLeft(12, '0')}',
          },
        );
        Object? valuesOf(Object? value, [String? key]) => switch (value) {
          final Map map => {
            for (final MapEntry(:key, :value) in map.entries)
              '$key': valuesOf(value, '$key'),
          },
          final List list => [for (final item in list) valuesOf(item, key)],
          final String text when key == 'text' => '$text, said otherwise',
          final String time when key == 'timestamp' => DateTime.parse(
            time,
          ).add(const Duration(days: 1)).toIso8601String(),
          final String text => other(text),
          final int count when key == 'durationMs' => count + 1,
          _ => value,
        };
        run = await runOf(
          kits,
          line: (line) =>
              switch ((valuesOf(line) as Map).cast<String, Object?>()) {
                {
                      'type': 'assistant',
                      'message': {'content': final List content},
                    } &&
                    final reply =>
                  reply
                    ..['message'] = {
                      ...(reply['message']! as Map),
                      'content': [
                        ...content,
                        {'type': 'musing'},
                      ],
                    },
                final other => other,
              },
        );
      });

      group('when the runner runs on them,', () {
        late ({int code, List<String> said}) ran;
        late Map<String, Object?> stamped;

        setUpAll(() async {
          ran = await runner(kits, ['claude', '--recorded', run.path]);
          stamped =
              (loadYaml(
                        File('${kits.path}/claude/kit.yaml').readAsStringSync(),
                      )
                      as Map)
                  .cast();
        });

        test('then it passes, the suite with it.', () {
          expect(ran.code, 0, reason: ran.said.join('\n'));
        });

        test('then it notes the item, as what the model said.', () {
          expect(
            ran.said,
            contains(
              matches(
                RegExp(
                  r'^claude: transcripts/turn\.jsonl:\d+: '
                  r'message\.content\[type=musing\]: an item of a kind its '
                  r"kit's type=assistant lines hold none of: noted, as what "
                  r'the model said$',
                ),
              ),
            ),
          );
        });

        test('then the kit holds the run\'s first turn.', () {
          expect(
            File(
              '${kits.path}/claude/transcripts/turn.jsonl',
            ).readAsBytesSync(),
            File('${run.path}/transcripts/turn.jsonl').readAsBytesSync(),
          );
        });

        test(
          'then its kit is stamped 2.1.999, the run\'s first turn by it, and an earlier probe\'s transcript as it was.',
          () {
            final recordings = (stamped['recordings'] as Map)
                .cast<String, Map>();

            expect(
              (
                stamped['cli'],
                recordings['transcripts/turn.jsonl']?['cli'],
                recordings['transcripts/main.jsonl']?['cli'],
              ),
              (
                '2.1.999',
                '2.1.999',
                Kit.named('claude').recordings['transcripts/main.jsonl']?.cli,
              ),
            );
          },
        );
      });
    },
    tags: ['hc'],
  );

  group(
    'Given a copy of Claude\'s kit, its trust keys swapped, Allow\'s Enter and Deny\'s Down then Enter, '
    'and a claude that says it\'s 2.1.999 first on the runner\'s PATH, which draws its kit\'s trust dialog naming the folder it runs in where the kit\'s names /tmp/hc.core/work, its pointer on "No, exit", over "Yes, I trust this folder", '
    'and that moves its pointer by Down and Up, rests once Enter chose "Yes, I trust this folder", and exits 1 once it chose "No, exit",',
    () {
      late Directory kits;
      late String ranIn;

      setUpAll(() async {
        kits = await kitsWith(version: '2.1.999');
        await File(
          '${kits.path}/claude/keys/trust_allow.json',
        ).writeAsString('["enter"]\n');
        await File(
          '${kits.path}/claude/keys/trust_deny.json',
        ).writeAsString('["down","enter"]\n');
        ranIn = '${kits.parent.path}/ran';
        await trustClaude(
          kits.parent.path,
          version: '2.1.999',
          screen:
              Kit.named('claude').json('screens/trust.json')['text']! as String,
          drawnIn: '/tmp/hc.core/work',
        );
      });

      group('when the runner records its trust step alone,', () {
        late ({int code, List<String> said}) ran;
        late Map<String, Object?> stamped;
        late String screen;
        late List<String> folders;

        setUpAll(() async {
          ran = await runner(kits, ['claude', '--only', 'trust']);
          stamped =
              (loadYaml(
                        File('${kits.path}/claude/kit.yaml').readAsStringSync(),
                      )
                      as Map)
                  .cast();
          screen =
              (jsonDecode(
                        File(
                          '${kits.path}/claude/screens/trust.json',
                        ).readAsStringSync(),
                      )
                      as Map)['text']!
                  as String;
          folders = File(ranIn).readAsLinesSync();
        });

        test('then it passes, the suite with it.', () {
          expect(ran.code, 0, reason: ran.said.join('\n'));
        });

        test(
          'then its kit\'s trust screen is the one it drew as Allow\'s launch, naming the folder that launch ran in as /tmp/hc.core/work.',
          () {
            expect(
              (
                folders.length,
                screen.contains('/tmp/hc.core/work'),
                screen.contains(folders.first),
              ),
              (2, true, false),
            );
          },
        );

        test(
          'then Allow\'s keys are Down then Enter, and Deny\'s Enter, the keys it saw take.',
          () {
            expect(
              [
                File(
                  '${kits.path}/claude/keys/trust_allow.json',
                ).readAsStringSync(),
                File(
                  '${kits.path}/claude/keys/trust_deny.json',
                ).readAsStringSync(),
              ],
              ['["down","enter"]\n', '["enter"]\n'],
            );
          },
        );

        test(
          'then its trust recordings are stamped 2.1.999, and its CLI and its first turn as they were.',
          () {
            final recordings = (stamped['recordings'] as Map)
                .cast<String, Map>();
            final kit = Kit.named('claude');

            expect(
              (
                recordings['screens/trust.json']?['cli'],
                recordings['keys/trust_allow.json']?['cli'],
                recordings['keys/trust_deny.json']?['cli'],
                stamped['cli'],
                recordings['transcripts/turn.jsonl']?['cli'],
              ),
              (
                '2.1.999',
                '2.1.999',
                '2.1.999',
                kit.cli,
                kit.recordings['transcripts/turn.jsonl']?.cli,
              ),
            );
          },
        );
      });
    },
    tags: ['hc'],
  );

  group(
    'Given a copy of Grok\'s kit, a grok that says it\'s 2.0.22 first on the runner\'s PATH, '
    'and a live run\'s recordings as its kit holds them, but none of what its probes recorded apart from a live run: the dialogs\' screens of S430 and S499 and the notices\' stores of S429,',
    () {
      late Directory kits;
      late String run;
      late List<String> probes;

      setUpAll(() async {
        kits = await kitsWith(version: '2.1.999');
        writeExecutable(
          '${kits.parent.path}/bin/grok',
          '#!/bin/sh\n'
              '[ "\$1" = --version ] && echo 2.0.22 && exit 0\n'
              'exit 1\n',
        );
        run = '${kits.parent.path}/run';
        final copied = await Process.run('cp', [
          '-r',
          '${kits.path}/grok',
          run,
        ]);
        if (copied.exitCode != 0) throw StateError('cp: ${copied.stderr}');
        final apart = RegExp(
          r'^(screens/(command|delete|edit|long_command|two_lines)\.json'
          r'|history/notices(-failed)?/.*)$',
        );
        probes = [
          for (final file in Directory(run).listSync(recursive: true))
            if (file is File &&
                apart.hasMatch(file.path.substring(run.length + 1)))
              file.path.substring(run.length + 1),
        ]..sort();
        for (final path in probes) {
          await File('$run/$path').delete();
        }
      });

      group('when the runner takes them as its kit\'s new shape,', () {
        late ({int code, List<String> said}) ran;

        setUpAll(() async {
          ran = await runner(kits, ['grok', '--recorded', run, '--accept']);
        });

        test('then it passes, the suite with it.', () {
          expect(ran.code, 0, reason: ran.said.join('\n'));
        });

        test(
          'then the kit is the run\'s, stamped 2.0.22, and still lists each of its probes\' recordings, as they were (S505).',
          () {
            final kit = Kit.read(Directory('${kits.path}/grok'));

            expect(
              [
                kit.cli,
                for (final path in probes)
                  if (kit.recordings.containsKey(path) &&
                      File('${kits.path}/grok/$path').existsSync())
                    File('${kits.path}/grok/$path').readAsBytesSync(),
              ],
              [
                '2.0.22',
                for (final path in probes) Kit.named('grok').bytes(path),
              ],
            );
          },
        );
      });
    },
    tags: ['hc'],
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
