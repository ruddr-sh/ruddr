import 'dart:io';

import 'package:ruddr_server/src/agents/feature_reads.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/roles/roles.dart';
import 'package:test/test.dart';

import '../codex/support/stand_in_codex.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/scratch_files.dart';
import 'support/pause_world.dart';
import 'support/relaunch_fixtures.dart';

/// A chat in a role that turns off a feature its Codex doesn't have (S631):
/// its agent starts and comes back without it, where Codex would refuse to
/// start, and the chat says so at each start.
void main() {
  withServerpod(
    'A role naming a feature Codex lacks',
    (builder, _) {
      /// A server whose reviewer role, on Codex, turns off [featuresOff],
      /// and which asks [codex], 0.180.0, for its features.
      Future<PauseWorld> serverOf(
        StandInCodex codex, {
        required String featuresOff,
      }) async {
        final roles = await newScratch('roles');
        await File('$roles/reviewer.md').writeAsString(
          '---\nagent: codex\nfeatures-off: $featuresOff\n---\nYou review.\n',
        );
        final world = await PauseWorld.start(
          builder,
          roles: Roles(directory: roles),
        );
        world.agents.features = FeatureReads(
          programs: {AgentKind.codex: codex.path},
          shell: const ['/usr/bin/env'],
        );
        world.agents.installedVersion = (_) => '0.180.0';
        return world;
      }

      /// What chat [chatId]'s last launch turned off, as Codex is given it.
      List<String> turnedOff(PauseWorld world, int chatId) => [
        for (final word in world.runsOf(chatId).last)
          if (word.startsWith('features.')) word,
      ];

      /// What chat [chatId]'s thread says of its role's features, as a
      /// device that opens it reads it.
      Future<List<String?>> saidOf(PauseWorld world, int chatId) async => [
        for (final item in (await world.transcripts.page(chatId)).items)
          if (item.text?.startsWith('Its role turns off') ?? false) item.text,
      ];

      group(
        'Given a reviewer role that turns off plugins and telepathy, and a Codex that has plugins alone,',
        () {
          late PauseWorld world;

          setUpAll(() async {
            world = await serverOf(
              StandInCodex(await newScratch('codex'))..having(['plugins']),
              featuresOff: 'plugins, telepathy',
            );
          });

          group('when a chat starts in it,', () {
            late AgentView agent;
            late List<String?> said;
            late bool owed;

            setUpAll(() async {
              agent = await codexIn(
                world,
                session: 's631-lacks',
                role: 'reviewer',
                state: 'done',
              );
              said = await saidOf(world, agent.chatId);
              owed = await world.agents.leftOutChanged(agent.chatId);
            });

            test('then its agent starts with plugins off alone.', () {
              expect(turnedOff(world, agent.chatId), [
                'features.plugins=false',
              ]);
            });

            test('then its thread says telepathy was left out.', () {
              expect(said, [
                'Its role turns off telepathy, a feature Codex 0.180.0 doesn\'t '
                    'have, so it started without that',
              ]);
            });

            test('then its agent isn\'t owed a relaunch for it.', () {
              expect(owed, isFalse);
            });
          });
        },
      );

      test(
        'Given a chat in a reviewer role that turns off telepathy, plugins and mind_reading, started on a Codex that has plugins alone, and paused, '
        'when it\'s resumed, '
        'then it comes back without the two, and its thread says so of each start.',
        () async {
          final world = await serverOf(
            StandInCodex(await newScratch('codex'))..having(['plugins']),
            featuresOff: 'telepathy, plugins, mind_reading',
          );
          final agent = await codexIn(
            world,
            session: 's631-twice',
            role: 'reviewer',
            state: 'done',
          );
          await world.pauses.pause(agent.chatId);

          await world.agents.resume(agent.chatId);
          await world.readyResumed(agent);
          final said = await saidOf(world, agent.chatId);

          const line =
              'Its role turns off telepathy and mind_reading, features Codex '
              '0.180.0 doesn\'t have, so it started without those';
          expect(
            [turnedOff(world, agent.chatId), said],
            [
              ['features.plugins=false'],
              [line, line],
            ],
          );
        },
      );

      test(
        'Given a reviewer role that turns off plugins and telepathy, and a Codex that has both, '
        'when a chat starts in it, '
        'then its agent starts with both off, and its thread says nothing of them.',
        () async {
          final world = await serverOf(
            StandInCodex(await newScratch('codex'))
              ..having(['plugins', 'telepathy']),
            featuresOff: 'plugins, telepathy',
          );

          final agent = await codexIn(
            world,
            session: 's631-both',
            role: 'reviewer',
            state: 'done',
          );
          final said = await saidOf(world, agent.chatId);

          expect(
            [turnedOff(world, agent.chatId), said],
            [
              ['features.plugins=false', 'features.telepathy=false'],
              isEmpty,
            ],
          );
        },
      );

      test(
        'Given a chat in a reviewer role that turns off plugins and telepathy, started on a Codex that has both, and paused, '
        'when Codex is updated to one without telepathy, and it\'s resumed, '
        'then it comes back on its thread with plugins off alone, and says telepathy was left out.',
        () async {
          final codex = StandInCodex(await newScratch('codex'))
            ..having(['plugins', 'telepathy']);
          final world = await serverOf(
            codex,
            featuresOff: 'plugins, telepathy',
          );
          final agent = await codexIn(
            world,
            session: 's631-updated',
            role: 'reviewer',
            state: 'done',
          );
          await world.pauses.pause(agent.chatId);

          codex.having(['plugins']);
          await world.agents.resume(agent.chatId);
          await world.readyResumed(agent);
          final said = await saidOf(world, agent.chatId);

          expect(
            [
              turnedOff(world, agent.chatId),
              world.runsOf(agent.chatId).last.last,
              said,
            ],
            [
              ['features.plugins=false'],
              's631-updated',
              [
                'Its role turns off telepathy, a feature Codex 0.180.0 doesn\'t '
                    'have, so it started without that',
              ],
            ],
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
