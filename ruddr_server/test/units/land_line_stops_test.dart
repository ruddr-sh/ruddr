import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../projects/support/folders.dart' show scratchFolder;
import 'support/laid_lines.dart';
import 'support/land_pulls.dart';

/// A line of units across the server's stop (S806; S164): wherever the
/// server stops, it goes on from there once it starts again, and nothing is
/// opened, merged or run twice.
void main() {
  withServerpod(
    'A line of units across the server\'s stop',
    (sessionBuilder, _) {
      group(
        'Given a team whose project app lands on main, pushed to its remote, '
        'and with an after-land script noting what it\'s handed, '
        'and S80 and S81 passed, each writing a file of its own, laid as a line on main,',
        () {
          late PullLands lands;
          late LaidLine line;

          setUp(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (scripts) =>
                  '''
projects:
  app:
    branch: main
    push: [main]
    after: sh $scripts/note.sh after
''',
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
                'S81': {'server/s81.txt': 'S81\n'},
              },
            );
            line = await LaidLine.on(lands.pool.world, lands.pool.repository);
            await line.commit('S80: Adds it', {'server/s80.txt': 'S80\n'});
            await line.commit('S81: Adds it', {'server/s81.txt': 'S81\n'});
          });

          test(
            'when you land it, the server stops with it queued and not pushed, starts again, and its checks pass, '
            'then it opened one pull request, merged once, and each unit landed as its own commit, once.',
            () async {
              final ended = await _landedAcross(
                lands,
                line,
                stops: () async => (await lands.pool.world.landsOf(
                  lands.pool.coordinator,
                )).isNotEmpty,
              );

              expect(ended, await _whole(lands));
            },
          );

          test(
            'when you land it, the server stops once its branch is pushed, starts again, and its checks pass, '
            'then it opened one pull request, merged once, and each unit landed as its own commit, once.',
            () async {
              final ended = await _landedAcross(
                lands,
                line,
                stops: () async => (await lands.pool.world.git(lands.remote, [
                  'for-each-ref',
                  'refs/heads/line',
                ])).isNotEmpty,
              );

              expect(ended, await _whole(lands));
            },
          );

          test(
            'when you land it, the server stops once its pull request is opened, starts again, and its checks pass, '
            'then it opened one pull request, merged once, and each unit landed as its own commit, once.',
            () async {
              final ended = await _landedAcross(
                lands,
                line,
                stops: () async => lands.gh.callsOf('pr create').isNotEmpty,
              );

              expect(ended, await _whole(lands));
            },
          );

          test(
            'when you land it, its checks pass, the server stops once GitHub merged it, and starts again, '
            'then it opened one pull request, merged once, and each unit landed as its own commit, once.',
            () async {
              final ended = await _landedAcross(
                lands,
                line,
                stops: () async => lands.gh.callsOf('pr merge').isNotEmpty,
              );

              expect(ended, await _whole(lands));
            },
          );

          test(
            'when you land it, its checks pass, the server stops once main here followed the merge, and starts again, '
            'then it opened one pull request, merged once, and each unit landed as its own commit, once.',
            () async {
              final ended = await _landedAcross(
                lands,
                line,
                stops: () async => (await lands.pool.landed()).isNotEmpty,
              );

              expect(ended, await _whole(lands));
            },
          );

          test(
            'when you land it, its checks pass, the server stops once the after-land script ran for S80, and starts again, '
            'then it opened one pull request, merged once, and each unit landed as its own commit, once.',
            () async {
              final ended = await _landedAcross(
                lands,
                line,
                stops: () async => lands.notedAs('after').isNotEmpty,
              );

              expect(ended, await _whole(lands));
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, whose pushes wait at a gate, '
        'and S79 passed and landing by pull request, its commit made and its push at the gate, '
        'and S80 and S81 passed and laid as a line on main,',
        () {
          late PullLands lands;
          late LaidLine line;
          late File gate;

          setUp(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (_) =>
                  'projects:\n  app:\n    branch: main\n    push: [main]\n',
              passed: {
                'S79': {'server/s79.txt': 'S79\n'},
                'S80': {'server/s80.txt': 'S80\n'},
                'S81': {'server/s81.txt': 'S81\n'},
              },
            );
            gate = File('${await scratchFolder('gate')}/open');
            await lands.remoteWritesBy(
              'while [[ ! -f "${gate.path}" ]]; do sleep 0.05; done\n'
              'exec git receive-pack "\$1"',
            );
            line = await LaidLine.on(lands.pool.world, lands.pool.repository);
            await line.commit('S80: Adds it', {'server/s80.txt': 'S80\n'});
            await line.commit('S81: Adds it', {'server/s81.txt': 'S81\n'});
          });

          test(
            'when you land the line, the gate opens, and the line\'s checks pass, then S79\'s, '
            'then the line\'s pull request alone opened while it was open, and main holds the line, then S79.',
            () async {
              await _untilPushing(lands, 'S79');

              final ended = await _landedBeside(lands, line, gate);

              expect(ended, _lineThenS79);
            },
          );

          test(
            'when you land the line, the server stops, the gate opens, it starts again, and the line\'s checks pass, then S79\'s, '
            'then the line\'s pull request alone opened while it was open, and main holds the line, then S79.',
            () async {
              final world = lands.pool.world;
              await world.restartStoppingBefore(
                () async =>
                    (await world.landsOf(lands.pool.coordinator)).length == 2,
              );
              await _untilPushing(lands, 'S79');

              final ended = await _landedBeside(
                lands,
                line,
                gate,
                then: world.restart,
              );

              expect(ended, _lineThenS79);
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// What a line's land did, in words, so two compare: how many pull requests
/// it opened and merges it asked, main's subjects since, and each unit's
/// status with the commit it landed as, and what the after-land script was
/// handed.
typedef _Ended = String;

String _said(
  int opened,
  int merges,
  List<String> landed,
  List<String> units,
  List<String> after,
) => [
  'opened $opened, merged $merges',
  ...landed,
  ...units,
  ...after,
].join('\n');

/// [line] landed on [lands], its checks passing whenever its pull request is
/// there, the server stopping at its first write once [stops] holds, then
/// started again (mechanics only); what it did.
Future<_Ended> _landedAcross(
  PullLands lands,
  LaidLine line, {
  required Future<bool> Function() stops,
}) async {
  final world = lands.pool.world;
  Future<void> pass() async {
    if (lands.gh.callsOf('pr create').isEmpty) return;
    await lands.gh.checksOn(
      await lands.headOf(lands.gh.pull(1).branch),
      {'project': 'pass'},
    );
  }

  await world.restartStoppingBefore(stops);
  await lands.landLine(
    line,
    messages: {'S80': 'feat: Add S80', 'S81': 'fix: Add S81'},
  );
  if (!await stops()) {
    await pass();
    await lands.aMinutePasses();
  }
  if (!await stops()) throw StateError('the server never stopped');
  await world.restart();
  await world.units.lands;
  if (lands.gh.pull(1).state == 'OPEN') {
    await pass();
    await lands.aMinutePasses();
  }
  return _said(
    lands.gh.callsOf('pr create').length,
    lands.gh.callsOf('pr merge').length,
    await lands.pool.landed(),
    [
      for (final name in ['S80', 'S81'])
        '$name ${(await lands.statusesOf([name])).single.name} as '
            '${await lands.landedAs(name)}',
    ],
    lands.notedAs('after'),
  );
}

/// Lands unit [name] by pull request, and waits till its commit is made, its
/// push begun (mechanics only).
Future<void> _untilPushing(PullLands lands, String name) async {
  final (:world, :coordinator) = (
    world: lands.pool.world,
    coordinator: lands.pool.coordinator,
  );
  await world.units.land(
    coordinator.token,
    [name],
    message: 'feat: Add $name',
    pr: true,
  );
  await until(
    () async =>
        (await world.landsOf(coordinator)).single.pullRequest?.head != null,
    what: '$name\'s commit made for its pull request',
  );
}

/// [line], of S80 and S81, landed on [lands] beside S79's push, which waits
/// till [gate] is there, made once the line is queued, then [then] run when
/// given; the line's checks pass, then S79's, twice, as its commit was made
/// before the line (mechanics only). What had opened by the time the line's
/// checks passed, and main's subjects at the end.
Future<_Ended> _landedBeside(
  PullLands lands,
  LaidLine line,
  File gate, {
  Future<void> Function()? then,
}) async {
  final world = lands.pool.world;
  await world.units.landLine(
    lands.pool.coordinator.token,
    folder: line.folder,
    commit: 'HEAD',
    message: 'S80 feat: Add S80\nS81 fix: Add S81',
  );
  await gate.create();
  await then?.call();
  await world.units.lands;
  final opened = [
    for (final call in lands.gh.callsOf('pr create'))
      'opened ${call[5].split('/').first}',
  ];
  await lands.gh.checksOn(
    await lands.headOf(lands.gh.pull(1).branch),
    {'project': 'pass'},
  );
  await lands.aMinutePasses();
  for (var run = 1; run <= 2; run++) {
    await lands.gh.checksOn(
      await lands.headOf('unit/S79'),
      {'project': 'pass'},
    );
    await lands.aMinutePasses();
  }
  return [...opened, ...await lands.pool.landed()].join('\n');
}

/// What a line and S79 beside it do: the line's pull request alone opened
/// while it's open, and main holds the line, then S79.
const _Ended _lineThenS79 =
    'opened line\nfeat: Add S80\nfix: Add S81\nfeat: Add S79';

/// What a line's land that nothing stopped does, with main's commits as they
/// are on [lands] now.
Future<_Ended> _whole(PullLands lands) async {
  final [s80, s81] = (await lands.pool.world.git(lands.pool.repository, [
    'log',
    '--reverse',
    '-2',
    '--format=%H',
    'main',
  ])).split('\n');
  return _said(
    1,
    1,
    ['feat: Add S80', 'fix: Add S81'],
    [
      'S80 ${UnitStatus.landed.name} as ${s80.substring(0, 7)}',
      'S81 ${UnitStatus.landed.name} as ${s81.substring(0, 7)}',
    ],
    ['$s80 S80', '$s81 S81'],
  );
}
