import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:ruddr_server/src/agents/agent_programs.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

import '../support/executables.dart' show writeExecutable;
import 'support/kit.dart';

/// What a kit holds to (S179; other-agents.md, Contract tests): a recording
/// changed by one byte fails the check that reads it, naming it; a kit
/// older than the installed CLI makes its live run due; a check its agent
/// doesn't support shows skipped, with its kit's reason, every check of
/// the suite's; and what a role's skills-off reaches, its descriptor says
/// as its kit does (S386).
void main() {
  /// The events of `dart test --reporter json` running [file], on the kits
  /// in [kits] when given, as `RUDDR_CONTRACT_KITS` names them.
  Future<List<Map<String, Object?>>> reported(
    String file, {
    String? kits,
    String? name,
  }) async {
    final ran = await Process.run(
      Platform.resolvedExecutable,
      [
        'test',
        '--reporter',
        'json',
        if (name != null) ...['--plain-name', name],
        file,
      ],
      environment: {'RUDDR_CONTRACT_KITS': ?kits},
    );
    return [
      for (final line in const LineSplitter().convert('${ran.stdout}'))
        if (line.startsWith('{')) (jsonDecode(line) as Map).cast(),
    ];
  }

  /// A copy of [name]'s kit in a scratch folder, gone after the test or
  /// group: its kit.yaml with [stamp] as its CLI version and [version] as
  /// how the CLI says its own, when given.
  Future<Directory> copyOf(
    String name, {
    String? stamp,
    List<String>? version,
  }) async {
    final scratch = await Directory.systemTemp.createTemp('kit.');
    addTearDown(() => scratch.delete(recursive: true));
    final copied = await Process.run('cp', [
      '-r',
      '${Kit.kits}/$name',
      scratch.path,
    ]);
    if (copied.exitCode != 0) throw StateError('cp: ${copied.stderr}');
    final folder = Directory('${scratch.path}/$name');
    final yaml = File('${folder.path}/kit.yaml');
    var text = await yaml.readAsString();
    if (stamp != null) {
      text = text.replaceFirst(
        RegExp(r'^cli: .*$', multiLine: true),
        'cli: $stamp',
      );
    }
    if (version != null) {
      text = text.replaceFirst(
        RegExp(r'^version: .*$', multiLine: true),
        'version: [${version.join(', ')}]',
      );
    }
    await yaml.writeAsString(text);
    return folder;
  }

  group(
    'Given a copy of Claude\'s kit whose main transcript has one byte changed,',
    () {
      late Kit kit;

      setUpAll(() async {
        final folder = await copyOf('claude');
        final main = File('${folder.path}/transcripts/main.jsonl');
        final bytes = await main.readAsBytes();
        bytes[bytes.length ~/ 2] ^= 1;
        await main.writeAsBytes(bytes);
        kit = Kit.read(folder);
      });

      test(
        'when a check reads it, '
        'then it fails, naming the recording.',
        () {
          expect(
            () => kit.lines('transcripts/main.jsonl'),
            throwsA(
              isA<KitException>().having(
                (error) => error.message,
                'message',
                '${kit.folder}/transcripts/main.jsonl isn\'t as recorded: '
                    'its SHA-256 differs from its kit\'s',
              ),
            ),
          );
        },
      );
    },
  );

  test(
    'Given a copy of Codex\'s kit stamped 0.169.0, and an installed CLI that says it\'s 0.170.1, '
    'when its live run is looked at, '
    'then it\'s due, naming both versions.',
    () async {
      final kit = Kit.read(
        await copyOf(
          'codex',
          stamp: '0.169.0',
          version: ['sh', '-c', '"echo codex-cli 0.170.1"'],
        ),
      );

      expect(
        kit.liveRunDue(),
        'live run due: its kit is from 0.169.0, and 0.170.1 is installed',
      );
    },
  );

  test(
    'Given a copy of Codex\'s kit stamped 0.169.0, and an installed CLI that says it\'s 0.169.0, '
    'when its live run is looked at, '
    'then it isn\'t due.',
    () async {
      final kit = Kit.read(
        await copyOf(
          'codex',
          stamp: '0.169.0',
          version: ['sh', '-c', '"echo codex-cli 0.169.0"'],
        ),
      );

      expect(kit.liveRunDue(), isNull);
    },
  );

  /// A scratch folder, gone after the test.
  Future<String> scratchFolder() async {
    final scratch = await Directory.systemTemp.createTemp('installed.');
    addTearDown(() => scratch.delete(recursive: true));
    return scratch.path;
  }

  /// A codex in [folder] that says it's [version].
  Future<void> codexIn(String folder, String version) async {
    writeExecutable('$folder/codex', '#!/bin/sh\necho codex-cli $version\n');
  }

  test(
    'Given a project whose node_modules/.bin holds a codex, and a home whose .local/bin holds another, '
    'when Codex\'s CLI is resolved from the project on the PATH ./node_modules/.bin:/usr/bin:/bin, '
    'then it\'s the project\'s, by its absolute path.',
    () async {
      final scratch = await scratchFolder();
      await codexIn('$scratch/project/node_modules/.bin', '0.170.1');
      await codexIn('$scratch/home/.local/bin', '0.171.2');

      final cli = Kit.resolve(
        'codex',
        path: './node_modules/.bin:/usr/bin:/bin',
        from: '$scratch/project',
        home: '$scratch/home',
      );

      expect(cli, '$scratch/project/node_modules/.bin/codex');
    },
  );

  test(
    'Given a home whose .local/bin holds a codex, '
    'when Codex\'s CLI is resolved on the PATH /usr/bin:/bin, '
    'then it\'s the home\'s.',
    () async {
      final home = await scratchFolder();
      await codexIn('$home/.local/bin', '0.170.1');

      final cli = Kit.resolve('codex', path: '/usr/bin:/bin', home: home);

      expect(cli, '$home/.local/bin/codex');
    },
  );

  test(
    'Given a copy of Codex\'s kit, a project\'s codex that says it\'s 0.170.1, and a home whose .local/bin holds one that says it\'s 0.171.2, '
    'when its installed version is read by the project\'s codex, '
    'then it\'s 0.170.1.',
    () async {
      final kit = Kit.read(await copyOf('codex'));
      final scratch = await scratchFolder();
      await codexIn('$scratch/project/node_modules/.bin', '0.170.1');
      await codexIn('$scratch/home/.local/bin', '0.171.2');

      final installed = kit.installed(
        cli: '$scratch/project/node_modules/.bin/codex',
        home: '$scratch/home',
      );

      expect(installed, '0.170.1');
    },
  );

  /// An agy in [folder] that says it's [version], and leaves a file `ran`
  /// beside it each time it runs.
  Future<String> agyIn(String folder, String version) async {
    return writeExecutable(
      '$folder/agy',
      '#!/bin/sh\ntouch "\$(dirname "\$0")/ran"\necho $version\n',
    ).path;
  }

  group(
    'Given a copy of Antigravity\'s kit, whose CLI updates itself, and an agy that says it\'s 1.5.20,',
    () {
      late Kit kit;
      late String scratch;
      late String agy;

      setUp(() async {
        kit = Kit.read(await copyOf('antigravity'));
        scratch = await scratchFolder();
        agy = await agyIn('$scratch/bin', '1.5.20');
      });

      test(
        'when its installed version is read by that agy, in no home of its live run\'s, '
        'then none is read, and that agy never ran.',
        () {
          final installed = kit.installed(cli: agy);

          expect(
            [installed, File('$scratch/bin/ran').existsSync()],
            [null, false],
          );
        },
      );

      test(
        'when its installed version is read by that agy, in a home its live run made, '
        'then it\'s 1.5.20.',
        () {
          final installed = kit.installed(cli: agy, home: '$scratch/home');

          expect(installed, '1.5.20');
        },
      );
    },
  );

  group(
    'Given Codex\'s kit, which says Codex has no ask tool,',
    () {
      late List<Map<String, Object?>> events;

      setUpAll(() async {
        events = await reported(
          'test/contract/codex_test.dart',
          name: 'then each question opens a decision of its own',
        );
      });

      test(
        'when the suite runs on it, '
        'then its question check shows skipped, with its kit\'s reason.',
        () {
          expect(
            [
              for (final event in events)
                if (event case {
                  'type': 'testStart',
                  'test': {
                    'name': final String name,
                    'metadata': {
                      'skip': final bool skip,
                      'skipReason': final String? reason,
                    },
                  },
                } when name.contains('opens a decision'))
                  (skip, reason),
            ],
            [
              (
                true,
                'the agent doesn\'t support it: '
                    'Codex has no ask tool: a question comes in its words',
              ),
            ],
          );
        },
      );
    },
  );

  /// [folder], a kit's copy, its kit.yaml saying the agent doesn't
  /// support [unsupported]'s checks, each for its reason, its recordings
  /// whose paths in [folder] [without] matches gone, and listed no more.
  Future<void> supporting(
    Directory folder, {
    required Map<String, String> unsupported,
    required RegExp without,
  }) async {
    final yaml = File('${folder.path}/kit.yaml');
    final kit = (loadYaml(await yaml.readAsString()) as Map)
        .cast<String, Object?>();
    // JSON is YAML: the copy's kit.yaml, with its checks as given.
    await yaml.writeAsString(
      jsonEncode({
        ...kit,
        'unsupported': unsupported,
        'recordings': {
          for (final MapEntry(:key, :value)
              in (kit['recordings']! as Map).entries)
            if (!without.hasMatch('$key')) '$key': value,
        },
      }),
    );
    for (final file in folder.listSync(recursive: true).whereType<File>()) {
      final path = file.path.substring(folder.path.length + 1);
      if (file.path != yaml.path && without.hasMatch(path)) file.deleteSync();
    }
  }

  /// What the suite's [file] did on the kits in [kits], its checks whose
  /// names hold [name] alone when given: each check by its name, the reason
  /// it was skipped for, and its result.
  Future<List<({String name, String? skipped, String result})>> suiteOn(
    String file,
    String kits, {
    String? name,
  }) async {
    final events = await reported(file, kits: kits, name: name);
    final started = {
      for (final event in events)
        if (event case {
          'type': 'testStart',
          'test': {
            'id': final int id,
            'name': final String name,
            'metadata': {'skipReason': final String? reason},
          },
        })
          id: (name: name, reason: reason),
    };
    return [
      for (final event in events)
        if (event case {
          'type': 'testDone',
          'testID': final int id,
          'result': final String result,
          'hidden': false,
        })
          (
            name: started[id]!.name,
            skipped: started[id]!.reason,
            result: result,
          ),
    ];
  }

  group(
    'Given a copy of Codex\'s kit stamped as new as its installed CLI, which supports none of the suite\'s checks and holds none of their recordings,',
    () {
      late Map<String, String> reasons;
      late List<({String name, String? skipped, String result})> ran;

      setUpAll(() async {
        final folder = await copyOf(
          'codex',
          stamp: '0.169.0',
          version: ['sh', '-c', '"echo codex-cli 0.169.0"'],
        );
        reasons = {
          for (final check in const [
            'launch',
            'resume',
            'words',
            'compaction',
            'status',
            'allow',
            'deny',
            'question',
            'switch',
            'pick',
            'image',
            'goal',
            'login',
            'models',
            'usage',
            'connection',
            'usage_limit',
            'capacity',
            'limit_question',
            'subscriptions',
            'shortcuts',
          ])
            check: 'none in this copy: $check',
        };
        await supporting(folder, unsupported: reasons, without: RegExp('.'));
        ran = await suiteOn(
          'test/contract/codex_test.dart',
          folder.parent.path,
        );
      });

      test(
        'when the suite runs on it, '
        'then every check but the kit\'s own version shows skipped, with the reason its kit gives it or that its work session isn\'t recorded, and none fails.',
        () {
          final checks = ran.where(
            (check) => !check.name.contains('its live run is due'),
          );

          expect(
            {for (final check in checks) check.skipped},
            {
              for (final reason in reasons.values)
                'the agent doesn\'t support it: $reason',
              // Its work session's steps, and one that Claude's alone has.
              'its kit holds no recording of it yet: its live run makes one',
              'its live run has no such step',
            },
          );
          expect([
            for (final check in ran)
              if (check.result != 'success') check.name,
          ], isEmpty);
        },
      );
    },
  );

  group(
    'Given a copy of Claude\'s kit that supports neither a pick nor a resume, and holds none of their recordings,',
    () {
      late List<({String name, String? skipped, String result})> ran;

      setUpAll(() async {
        final folder = await copyOf('claude');
        await supporting(
          folder,
          unsupported: {
            'pick': 'none in this copy: pick',
            'resume': 'none in this copy: resume',
          },
          without: RegExp(r'(^|/)(pick|resume)[-.]'),
        );
        ran = await suiteOn(
          'test/contract/claude_test.dart',
          folder.parent.path,
        );
      });

      test(
        'when the suite runs on it, '
        'then its pick and its resume show skipped, each with its kit\'s reason, its compaction with its pick\'s, and every other check passes.',
        () {
          expect(
            {
              for (final check in ran)
                if (check.skipped case final reason?
                    when reason.contains('in this copy'))
                  reason,
            },
            {
              'the agent doesn\'t support it: none in this copy: pick',
              'the agent doesn\'t support it: none in this copy: resume',
              'it needs its pick, which is skipped: '
                  'the agent doesn\'t support it: none in this copy: pick',
            },
          );
          expect([
            for (final check in ran)
              if (check.result != 'success') check.name,
          ], isEmpty);
        },
      );
    },
  );

  group(
    'Given a copy of Codex\'s kit that supports no launch, and holds none of its launch\'s and first turn\'s recordings,',
    () {
      late List<({String name, String? skipped, String result})> ran;

      setUpAll(() async {
        final folder = await copyOf('codex');
        await supporting(
          folder,
          unsupported: {
            ...Kit.named('codex').unsupported,
            'launch': 'none in this copy: launch',
          },
          without: RegExp(r'(^|/)(launch|turn)\.'),
        );
        ran = await suiteOn(
          'test/contract/codex_test.dart',
          folder.parent.path,
        );
      });

      test(
        'when the suite runs on it, '
        'then its launch shows skipped with its kit\'s reason, its pick, its resume, its first turn\'s words and its image with their launch\'s, and none fails.',
        () {
          expect(
            {
              for (final check in ran)
                if (check.skipped case final reason?
                    when reason.contains('in this copy'))
                  reason,
            },
            {
              'the agent doesn\'t support it: none in this copy: launch',
              'it needs its launch, which is skipped: '
                  'the agent doesn\'t support it: none in this copy: launch',
            },
          );
          expect([
            for (final check in ran)
              if (check.result != 'success') check.name,
          ], isEmpty);
        },
      );
    },
  );

  group(
    'Given a copy of Claude\'s kit whose denial\'s events have hc\'s block before the hook\'s ask, as a live run recorded them on 2026-11-30, the two racing,',
    () {
      late Directory folder;

      setUpAll(() async {
        folder = await copyOf('claude');
        final events = File('${folder.path}/events/deny.jsonl');
        final lines = await events.readAsLines();
        final ask = lines.removeAt(
          lines.indexWhere((line) => line.contains('"ruddr.ask.')),
        );
        lines.insert(
          lines.indexWhere((line) => line.contains('"state":"blocked"')) + 1,
          ask,
        );
        await events.writeAsString('${lines.join('\n')}\n');
        final yaml = File('${folder.path}/kit.yaml');
        await yaml.writeAsString(
          (await yaml.readAsString()).replaceFirst(
            RegExp(r'^  events/deny\.jsonl: .*$', multiLine: true),
            '  events/deny.jsonl: {cli: ${Kit.named('claude').cli}, '
            'sha256: ${sha256.convert(await events.readAsBytes())}}',
          ),
        );
      });

      group('when the suite\'s denial plays them,', () {
        late List<({String name, String? skipped, String result})> ran;

        setUpAll(() async {
          ran = await suiteOn(
            'test/contract/claude_test.dart',
            folder.parent.path,
            name: 'its recorded turn that asked to run a command you denied',
          );
        });

        test('then each of its two checks runs, none skipped, and passes.', () {
          expect(
            [for (final check in ran) (check.skipped, check.result)],
            [(null, 'success'), (null, 'success')],
          );
        });
      });
    },
  );

  test(
    'Given each agent\'s kit, when its descriptor is read, '
    'then it says the agent takes a role\'s skills-off exactly when its kit names no reason it can\'t (S386).',
    () {
      expect(
        [
          for (final program in agentPrograms)
            (
              program.kind,
              program.descriptorFor(null).can.contains(AgentCan.skillsOff),
            ),
        ],
        [
          for (final program in agentPrograms)
            (
              program.kind,
              Kit.named(program.kind.name).unsupported['skills_off'] == null,
            ),
        ],
      );
    },
  );
}
