import 'package:ruddr_server/src/agents/feature_reads.dart';
import 'package:ruddr_server/src/agents/left_out.dart';
import 'package:ruddr_server/src/codex/codex_left_out.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../support/scratch_files.dart';
import 'support/stand_in_codex.dart';

/// Which of the features a role turns off the installed Codex has (S631):
/// Codex refuses to start on one it doesn't know, so its launch turns off
/// the others alone.
void main() {
  /// What [codex]'s agents leave out in [role], as [reads] knows it.
  Future<LeftOut> leftOutOf(AgentRole role, FeatureReads reads) =>
      reads.known(AgentKind.codex, LeftOut.of(role, AgentKind.codex));

  FeatureReads readsOf(
    StandInCodex codex, {
    void Function(String message)? log,
  }) => FeatureReads(
    programs: {AgentKind.codex: codex.path},
    shell: const ['/usr/bin/env'],
    log: log,
  );

  /// A reviewer role on Codex that turns off [features], and its
  /// connectors with [connectorsOff].
  AgentRole reviewer(List<String> features, {bool connectorsOff = false}) =>
      AgentRole(
        name: 'reviewer',
        agent: AgentKind.codex,
        featuresOff: features,
        connectorsOff: connectorsOff,
      );

  group('Given a Codex that has plugins and image_generation,', () {
    late StandInCodex codex;

    setUp(() async {
      codex = StandInCodex(await newScratch('codex'))
        ..having(['plugins', 'image_generation']);
    });

    test(
      'when a role turns off telepathy, plugins, mind_reading and image_generation, '
      'then its launch turns off plugins and image_generation, the other two unknown.',
      () async {
        final leftOut = await leftOutOf(
          reviewer([
            'telepathy',
            'plugins',
            'mind_reading',
            'image_generation',
          ]),
          readsOf(codex),
        );

        expect(
          [leftOut.codexFlags, leftOut.unknown],
          [
            [
              '-c',
              'features.plugins=false',
              '-c',
              'features.image_generation=false',
            ],
            ['telepathy', 'mind_reading'],
          ],
        );
      },
    );

    test(
      'when a role turns off its connectors, which are the feature apps, '
      'then its launch turns off nothing, apps unknown.',
      () async {
        final leftOut = await leftOutOf(
          reviewer([], connectorsOff: true),
          readsOf(codex),
        );

        expect(
          [leftOut.codexFlags, leftOut.unknown],
          [
            isEmpty,
            ['apps'],
          ],
        );
      },
    );

    test(
      'when a role turns off Plugins and plugins, '
      'then its launch turns off plugins, with Plugins unknown, as no feature is named so.',
      () async {
        final leftOut = await leftOutOf(
          reviewer(['Plugins', 'plugins']),
          readsOf(codex),
        );

        expect(
          [leftOut.codexFlags, leftOut.unknown],
          [
            ['-c', 'features.plugins=false'],
            ['Plugins'],
          ],
        );
      },
    );

    test(
      'when a role turns off telepathy and plugins, and Ruddr itself cli_resume_account_check, as Codex has a second login, '
      'then its launch turns off plugins alone, with telepathy unknown, the one its role names.',
      () async {
        final leftOut = await readsOf(codex).known(
          AgentKind.codex,
          LeftOut.of(
            reviewer(['telepathy', 'plugins']),
            AgentKind.codex,
          ).withRuddrs(['cli_resume_account_check']),
        );

        expect(
          [leftOut.codexFlags, leftOut.unknown],
          [
            ['-c', 'features.plugins=false'],
            ['telepathy'],
          ],
        );
      },
    );

    test(
      'when three agents launch at once in a role that turns off plugins, and a fourth after them, '
      'then Codex is asked once.',
      () async {
        final reads = readsOf(codex);
        final role = reviewer(['plugins']);

        await [
          for (var agent = 0; agent < 3; agent++) leftOutOf(role, reads),
        ].wait;
        await leftOutOf(role, reads);

        expect(codex.runs, 1);
      },
    );

    test(
      'when a role turns off no feature, '
      'then Codex isn\'t asked.',
      () async {
        await leftOutOf(reviewer([]), readsOf(codex));

        expect(codex.runs, 0);
      },
    );

    test(
      'when a role on Claude names telepathy, '
      'then Codex isn\'t asked, as Claude takes no features.',
      () async {
        await readsOf(codex).known(
          AgentKind.claude,
          LeftOut.of(reviewer(['telepathy']), AgentKind.claude),
        );

        expect(codex.runs, 0);
      },
    );
  });

  test(
    'Given an older Codex, which takes any name, '
    'when a role turns off plugins and telepathy, '
    'then its launch turns off both, as before.',
    () async {
      final codex = StandInCodex(await newScratch('codex'))..takingAny();

      final leftOut = await leftOutOf(
        reviewer(['plugins', 'telepathy']),
        readsOf(codex),
      );

      expect(
        [leftOut.codexFlags, leftOut.unknown],
        [
          ['-c', 'features.plugins=false', '-c', 'features.telepathy=false'],
          isEmpty,
        ],
      );
    },
  );

  group(
    'Given a role that turns off plugins and telepathy, and a Codex that has both, asked already while the server runs,',
    () {
      late StandInCodex codex;
      late FeatureReads reads;
      final role = reviewer(['plugins', 'telepathy']);

      setUp(() async {
        codex = StandInCodex(await newScratch('codex'))
          ..having(['plugins', 'telepathy']);
        reads = readsOf(codex);
        await leftOutOf(role, reads);
      });

      test(
        'when Codex is updated to one without telepathy, '
        'then the next launch turns off plugins alone, telepathy unknown.',
        () async {
          codex.having(['plugins']);

          final leftOut = await leftOutOf(role, reads);

          expect(
            [leftOut.codexFlags, leftOut.unknown],
            [
              ['-c', 'features.plugins=false'],
              ['telepathy'],
            ],
          );
        },
      );
    },
  );

  test(
    'Given a Codex that fails before it says which features it has, '
    'when a role turns off plugins, '
    'then its launch turns it off, as its role asks.',
    () async {
      final codex = StandInCodex(await newScratch('codex'))..failing();

      final leftOut = await leftOutOf(reviewer(['plugins']), readsOf(codex));

      expect(
        [leftOut.codexFlags, leftOut.unknown],
        [
          ['-c', 'features.plugins=false'],
          isEmpty,
        ],
      );
    },
  );

  test(
    'Given a Codex that fails quoting a line of its config.toml that holds "probe-secret", '
    'when a role turns off plugins, '
    'then the log says it failed, and nothing of that line.',
    () async {
      final codex = StandInCodex(await newScratch('codex'))
        ..failing(quoted: 'token = probe-secret');
      final logged = <String>[];

      await leftOutOf(
        reviewer(['plugins']),
        readsOf(codex, log: logged.add),
      );

      expect(logged, [
        '${codex.path} didn\'t say its features: exit 1, naming none',
      ]);
    },
  );

  test(
    'Given a Codex that failed as it was asked once, and is mended, '
    'when a role that turns off telepathy, which it lacks, launches again, '
    'then it\'s asked again, and its launch goes without telepathy.',
    () async {
      final folder = await newScratch('codex');
      final codex = StandInCodex(folder)..failing();
      final reads = readsOf(codex);
      await leftOutOf(reviewer(['telepathy']), reads);
      codex.having(['plugins']);

      final leftOut = await leftOutOf(reviewer(['telepathy']), reads);

      expect(
        [leftOut.codexFlags, leftOut.unknown],
        [
          isEmpty,
          ['telepathy'],
        ],
      );
    },
  );

  test(
    'Given two roles that turn off plugins and telepathy, one on a Codex that has both and one on a Codex without telepathy, '
    'when the hashes their chats keep are read, '
    'then they are the same, so an update of Codex is no change to a role.',
    () async {
      final role = reviewer(['plugins', 'telepathy']);
      final both = StandInCodex(await newScratch('codex'))
        ..having(['plugins', 'telepathy']);
      final one = StandInCodex(await newScratch('codex'))..having(['plugins']);

      final hashes = [
        (await leftOutOf(role, readsOf(both))).hash,
        (await leftOutOf(role, readsOf(one))).hash,
      ];

      expect(hashes, [hashes.first, hashes.first]);
    },
  );
}
