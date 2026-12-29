import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/agents/agent_versions.dart';
import 'package:ruddr_server/src/agents/model_part.dart';
import 'package:ruddr_server/src/agents/model_reads.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/installed_programs.dart';
import '../chats/support/listed_models.dart' show recordedLists;
import '../contract/support/kit.dart';
import '../contract/support/player.dart';
import '../hc/support/waits.dart';
import '../transcripts/support/fixtures.dart';

/// Each agent lists its own models, each with its own efforts, read from it
/// at the server's start and again when its version moves, the last list
/// kept for a start with it unreachable (L274; other-agents.md, *Models
/// from the agent*), from each agent's recorded list in its kit.
void main() {
  /// Each of [models] as its id, then its efforts.
  List<List<String>> idsAndEfforts(List<ReadModel>? models) => [
    for (final model in models ?? const <ReadModel>[])
      [model.id, ...model.efforts],
  ];

  /// How many times the program that [runs] counts ran.
  int ranIn(String runs) =>
      File(runs).existsSync() ? File(runs).readAsLinesSync().length : 0;

  group('Given Claude\'s recorded models list, its aliases among them,', () {
    group('when the server reads it,', () {
      late List<ReadModel>? listed;

      setUpAll(() async {
        final reads = ModelReads(
          programs: {
            AgentKind.claude: Player(
              Kit.named('claude'),
            ).programTaking('models.jsonl'),
          },
        );
        addTearDown(reads.close);
        listed = await reads.read(AgentKind.claude);
      });

      test(
        'then each model reads once, by the id its alias resolves to, in its order.',
        () {
          expect(
            [for (final model in listed!) model.id],
            [
              'claude-opus-5-6',
              'claude-fable-5-2',
              'claude-sonnet-5-6',
              'claude-haiku-5-5',
              'claude-opus-5-5',
              'claude-sonnet-5-5',
              'claude-fable-5-1',
              'claude-haiku-4-5-20251001',
              'claude-sonnet-5',
              'claude-opus-5',
              'claude-fable-5',
              'claude-opus-4-8',
              'claude-opus-4-7',
              'claude-opus-4-6',
            ],
          );
        },
      );

      test(
        'then each model takes its own efforts: Opus 5.6 up to max, Opus 4.6 without xhigh, and Haiku 4.5 none.',
        () {
          expect(
            idsAndEfforts(listed).where(
              (model) => const {
                'claude-opus-5-6',
                'claude-opus-4-6',
                'claude-haiku-4-5-20251001',
              }.contains(model.first),
            ),
            [
              ['claude-opus-5-6', 'low', 'medium', 'high', 'xhigh', 'max'],
              ['claude-haiku-4-5-20251001'],
              ['claude-opus-4-6', 'low', 'medium', 'high', 'max'],
            ],
          );
        },
      );
    });
  });

  group('Given Codex\'s recorded models list,', () {
    group('when the server reads it,', () {
      late List<ReadModel>? listed;

      setUpAll(() async {
        final reads = ModelReads(
          programs: {
            AgentKind.codex: Player(
              Kit.named('codex'),
            ).programTaking('models.jsonl'),
          },
        );
        addTearDown(reads.close);
        listed = await reads.read(AgentKind.codex);
      });

      test('then each model reads by its id, in its order.', () {
        expect(
          [for (final model in listed!) model.id],
          [
            'gpt-6.3-astra',
            'gpt-6.2-astra',
            'gpt-6.2-sol',
            'gpt-6.1-terra',
            'gpt-6.1-sol',
            'gpt-6-astra',
            'gpt-6-sol',
            'gpt-6-luna',
            'gpt-5.6-luna',
          ],
        );
      });

      test(
        'then gpt-6-luna takes max, as its own list holds it, and no ultra, which it doesn\'t.',
        () {
          expect(
            idsAndEfforts(
              listed,
            ).where((model) => model.first == 'gpt-6-luna'),
            [
              ['gpt-6-luna', 'low', 'medium', 'high', 'xhigh', 'max'],
            ],
          );
        },
      );

      test(
        'then gpt-6.2-sol takes max and ultra, as its own list holds both.',
        () {
          expect(
            idsAndEfforts(
              listed,
            ).where((model) => model.first == 'gpt-6.2-sol'),
            [
              ['gpt-6.2-sol', 'low', 'medium', 'high', 'xhigh', 'max', 'ultra'],
            ],
          );
        },
      );

      test(
        'then gpt-6.3-astra takes persistent after ultra, as its own list holds it.',
        () {
          expect(
            idsAndEfforts(
              listed,
            ).where((model) => model.first == 'gpt-6.3-astra'),
            [
              [
                'gpt-6.3-astra',
                'low',
                'medium',
                'high',
                'xhigh',
                'max',
                'ultra',
                'persistent',
              ],
            ],
          );
        },
      );
    });
  });

  group(
    'Given Claude\'s recorded models list, read as its version was first found, 2.1.332,',
    () {
      late String runs;
      late InstalledPrograms installed;
      late AgentVersions versions;

      setUp(() async {
        runs = '${(await scratchFolder()).path}/runs';
        final reads = ModelReads(
          programs: {
            AgentKind.claude: Player(
              Kit.named('claude'),
            ).programTaking('models.jsonl', runs: runs),
          },
        );
        addTearDown(reads.close);
        installed = InstalledPrograms(
          claude: '2.1.332 (Claude Code)',
          codex: null,
        );
        versions = AgentVersions(run: installed.run);
        addTearDown(versions.close);
        reads.follow(versions);
        await versions.read();
        await until(() => ranIn(runs) == 1, what: 'its first read');
      });

      test(
        'when its installed version moves to 2.1.333, '
        'then its list is read again.',
        () async {
          installed.claude = '2.1.333 (Claude Code)';
          await versions.read();
          await until(() => ranIn(runs) == 2, what: 'its second read');

          expect(ranIn(runs), 2);
        },
      );

      test(
        'when its installed version is read again, still 2.1.332, '
        'then its list isn\'t read again.',
        () async {
          await versions.read();
          bool readAgain;
          try {
            await until(
              () => ranIn(runs) > 1,
              within: absentFor,
              what: 'a second read',
            );
            readAgain = true;
          } on TimeoutException {
            readAgain = false;
          }

          expect(readAgain, isFalse);
        },
      );
    },
  );

  group('Given Claude\'s recorded models list, read and kept,', () {
    late String kept;

    setUp(() async {
      kept = '${(await scratchFolder()).path}/models.json';
      final first = ModelReads(
        programs: {
          AgentKind.claude: Player(
            Kit.named('claude'),
          ).programTaking('models.jsonl'),
        },
        keptAt: kept,
      );
      await first.read(AgentKind.claude);
      await first.close();
    });

    test(
      'when the server starts again with Claude unreachable and reads it, '
      'then its models are the list it kept, each with its efforts.',
      () async {
        final again = ModelReads(
          programs: {
            AgentKind.claude: ['/bin/false'],
          },
          keptAt: kept,
        );
        addTearDown(again.close);

        final listed = await again.read(AgentKind.claude);

        expect(idsAndEfforts(listed).take(2), [
          ['claude-opus-5-6', 'low', 'medium', 'high', 'xhigh', 'max'],
          ['claude-fable-5-2', 'low', 'medium', 'high', 'xhigh', 'max'],
        ]);
      },
    );
  });

  group(
    'Given Codex\'s recorded models list, read as its version was first found, 0.169.0,',
    () {
      late String runs;
      late InstalledPrograms installed;
      late AgentVersions versions;

      setUp(() async {
        runs = '${(await scratchFolder()).path}/runs';
        final reads = ModelReads(
          programs: {
            AgentKind.codex: Player(
              Kit.named('codex'),
            ).programTaking('models.jsonl', runs: runs),
          },
        );
        addTearDown(reads.close);
        installed = InstalledPrograms(
          claude: null,
          codex: 'codex-cli 0.169.0',
        );
        versions = AgentVersions(run: installed.run);
        addTearDown(versions.close);
        reads.follow(versions);
        await versions.read();
        await until(() => ranIn(runs) == 1, what: 'its first read');
      });

      test(
        'when its installed version moves to 0.170.0, '
        'then its list is read again.',
        () async {
          installed.codex = 'codex-cli 0.170.0';
          await versions.read();
          await until(() => ranIn(runs) == 2, what: 'its second read');

          expect(ranIn(runs), 2);
        },
      );
    },
  );

  group('Given Codex\'s recorded models list, read and kept,', () {
    late String kept;

    setUp(() async {
      kept = '${(await scratchFolder()).path}/models.json';
      final first = ModelReads(
        programs: {
          AgentKind.codex: Player(
            Kit.named('codex'),
          ).programTaking('models.jsonl'),
        },
        keptAt: kept,
      );
      await first.read(AgentKind.codex);
      await first.close();
    });

    test(
      'when the server starts again with Codex unreachable and reads it, '
      'then its models are the list it kept, each with its efforts.',
      () async {
        final again = ModelReads(
          programs: {
            AgentKind.codex: ['/bin/false'],
          },
          keptAt: kept,
        );
        addTearDown(again.close);

        final listed = await again.read(AgentKind.codex);

        expect(idsAndEfforts(listed).take(1), [
          [
            'gpt-6.3-astra',
            'low',
            'medium',
            'high',
            'xhigh',
            'max',
            'ultra',
            'persistent',
          ],
        ]);
      },
    );

    test(
      'when the server starts again and Codex lists its models as it kept them, '
      'then its reads tell no list changed (L428).',
      () async {
        final again = ModelReads(
          programs: {
            AgentKind.codex: Player(
              Kit.named('codex'),
            ).programTaking('models.jsonl'),
          },
          keptAt: kept,
        );
        addTearDown(again.close);
        final told = <AgentKind>[];
        final listening = again.changes.listen(told.add);
        addTearDown(listening.cancel);

        await again.read(AgentKind.codex);

        expect(told, isEmpty);
      },
    );
  });

  group(
    'Given Codex\'s recorded list, kept from when it marked gpt-6.2-astra its default, not gpt-6.3-astra,',
    () {
      late ModelReads reads;

      setUp(() async {
        final kept = '${(await scratchFolder()).path}/models.json';
        final recorded = await recordedLists([AgentKind.codex]);
        await recorded.read(AgentKind.codex);
        File(kept).writeAsStringSync(
          keptModelsText(
            {AgentKind.codex: recorded.of(AgentKind.codex)!},
            defaults: {
              AgentKind.codex: (
                model: 'gpt-6.2-astra',
                efforts: recorded.defaultsOf(AgentKind.codex).efforts,
              ),
            },
          ),
        );
        reads = await recordedLists([AgentKind.codex], keptAt: kept);
      });

      test(
        'when Codex lists the same models, as recorded, gpt-6.3-astra its default, '
        'then its reads tell Codex\'s list changed (S743).',
        () async {
          final told = <AgentKind>[];
          final listening = reads.changes.listen(told.add);
          addTearDown(listening.cancel);

          await reads.read(AgentKind.codex);

          expect(told, [AgentKind.codex]);
        },
      );
    },
  );

  group(
    'Given a server whose folder for the lists it keeps takes no file, as a file stands in its place,',
    () {
      late ModelReads reads;

      setUp(() async {
        final place = '${(await scratchFolder()).path}/lists';
        await File(place).writeAsString('');
        reads = await recordedLists(
          [AgentKind.codex],
          keptAt: '$place/models.json',
        );
      });

      test(
        'when Codex lists its models, as recorded, '
        'then its reads tell Codex\'s list changed all the same (S743).',
        () async {
          final told = <AgentKind>[];
          final listening = reads.changes.listen(told.add);
          addTearDown(listening.cancel);

          await reads.read(AgentKind.codex);

          expect(told, [AgentKind.codex]);
        },
      );
    },
  );

  group('Given Codex\'s list kept from when it listed gpt-6-astra alone,', () {
    late ModelReads reads;

    setUp(() async {
      final kept = '${(await scratchFolder()).path}/models.json';
      File(kept).writeAsStringSync(
        keptModelsText({
          AgentKind.codex: [
            (id: 'gpt-6-astra', name: 'GPT-6-Astra', efforts: ['high']),
          ],
        }),
      );
      reads = ModelReads(
        programs: {
          AgentKind.codex: Player(
            Kit.named('codex'),
          ).programTaking('models.jsonl'),
        },
        keptAt: kept,
      );
      addTearDown(reads.close);
    });

    test(
      'when Codex lists its models, as recorded, gpt-6.2-astra among them, '
      'then its reads tell Codex\'s list changed, once, before the read returns (L428).',
      () async {
        final told = <AgentKind>[];
        final listening = reads.changes.listen(told.add);
        addTearDown(listening.cancel);

        await reads.read(AgentKind.codex);

        expect(told, [AgentKind.codex]);
      },
    );
  });
}
