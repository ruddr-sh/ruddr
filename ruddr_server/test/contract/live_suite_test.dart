@Tags(['hc', 'suite'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

import '../support/executables.dart' show writeExecutable;
import 'support/kit.dart';
import 'support/live_runs.dart';
import 'support/trust_claude.dart';

/// The live tier's runner (S183; tool/contract_live.dart) to its end, on
/// copies of the kits: once a run's recordings hold to their kit, it runs
/// the contract suite on them, and every test that plays the kits, some on
/// scratch cores, then writes the kit. Each scenario runs that suite again,
/// 51 files, about 5 minutes: the nightly runs them, by themselves
/// (tool/ci/nightly.sh), and no land waits for them (S639).
void main() {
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
  );
}
