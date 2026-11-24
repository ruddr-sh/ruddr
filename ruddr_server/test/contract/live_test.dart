import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

import 'support/kit.dart';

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
    final claude = File('${scratch.path}/bin/claude');
    await claude.create(recursive: true);
    await claude.writeAsString(
      '#!/bin/sh\n'
      '[ "\$1" = --version ] && echo "$version (Claude Code)" && exit 0\n'
      'exit 1\n',
    );
    await Process.run('chmod', ['+x', claude.path]);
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

  /// What the runner made of [run], Claude's live run's recordings, on
  /// [kits]: its exit code and what it said. Its PATH starts with the
  /// `bin` beside [kits], as a folder relative to the runner's own.
  Future<({int code, List<String> said})> runner(
    Directory run,
    Directory kits,
  ) async {
    final ran = await Process.run(
      Platform.resolvedExecutable,
      [
        'run',
        'tool/contract_live.dart',
        'claude',
        '--recorded',
        run.path,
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
          ran = await runner(run, kits);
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
          ran = await runner(run, kits);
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
}
