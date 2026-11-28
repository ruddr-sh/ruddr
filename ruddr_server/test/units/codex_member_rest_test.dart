import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/unit_world.dart';

/// A Codex member that took its coordinator's message rests once its turn
/// ends, and gets its next unit (S225), whatever Codex's memory agent
/// started in its process meanwhile: Codex starts that agent's session in
/// the member's own process, with no transcript, and fires its SessionStart
/// hook there, which labelled the member's terminal with it, so the server
/// followed no transcript from its next start, read no take nor turn end,
/// and the member waited for good (chat 10, 2026-11-27, 07:04:03).
void main() {
  /// SessionStart's input for Codex's memory agent's session "s225-memory",
  /// as Codex 0.169 gives it: no transcript.
  const memoryAgent = <String, Object?>{
    'session_id': 's225-memory',
    'transcript_path': null,
    'cwd': '/work',
    'hook_event_name': 'SessionStart',
    'model': 'gpt-6-luna',
    'permission_mode': 'default',
    'source': 'startup',
  };

  withServerpod(
    'A Codex member\'s next unit once Codex\'s memory agent started',
    (sessionBuilder, _) {
      group(
        'Given a team whose app-reviewer runs on Codex, at rest, its units reviewed by its server-reviewer, '
        'and Codex\'s memory agent\'s session "s225-memory", which has no transcript, started in its process, its SessionStart hook run as Codex runs it,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate reviewer;

          setUpAll(() async {
            world = await UnitWorld.start(
              sessionBuilder,
              team: quietTeam,
              codex: {'reviewer'},
            );
            coordinator = await world.coordinator();
            reviewer = await world.member(
              coordinator,
              'reviewer',
              name: 'app-reviewer',
            );
            await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            await world.sessionStarted(reviewer, memoryAgent);
          });

          test(
            'when its coordinator\'s message "Review S79 first" goes in, S80 is added for it meanwhile, and its transcript shows the message taken and its turn ended, '
            'then it is typed S80\'s line, handed after that turn\'s end.',
            () async {
              await world.chats.team.send(
                coordinator.token,
                'app-reviewer',
                'Review S79 first',
              );
              await world.units.add(
                coordinator.token,
                member: 'app-reviewer',
                brief: briefOf('S80', 'The next'),
                review: 'server-reviewer',
              );
              final ended = await world.endTurn(reviewer);
              final line = await world.watchWith(reviewer, 'unit S80');
              final unit = await world.unitOf(coordinator, 'S80');

              expect(
                [line, unit.handedAt!.isAfter(ended)],
                [
                  ['unit S80 is yours: The next · ruddr unit next'],
                  true,
                ],
              );
            },
          );
        },
      );

      group(
        'Given a team whose app-reviewer runs on Codex, at rest, its units reviewed by its server-reviewer, '
        'and Codex\'s memory agent\'s session "s225-memory", which has no transcript, started in its process, its SessionStart hook run as Codex runs it, '
        'and the server started again since, as a land starts it,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate reviewer;

          setUpAll(() async {
            world = await UnitWorld.start(
              sessionBuilder,
              team: quietTeam,
              codex: {'reviewer'},
            );
            coordinator = await world.coordinator();
            reviewer = await world.member(
              coordinator,
              'reviewer',
              name: 'app-reviewer',
            );
            await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            await world.sessionStarted(reviewer, memoryAgent);
            await world.restartServer();
          });

          test(
            'when its coordinator\'s message "Review S79 first" goes in, S80 is added for it meanwhile, and its transcript shows the message taken and its turn ended, '
            'then it is typed S80\'s line, handed after that turn\'s end.',
            () async {
              await world.chats.team.send(
                coordinator.token,
                'app-reviewer',
                'Review S79 first',
              );
              await world.units.add(
                coordinator.token,
                member: 'app-reviewer',
                brief: briefOf('S80', 'The next'),
                review: 'server-reviewer',
              );
              final ended = await world.endTurn(reviewer);
              final line = await world.watchWith(reviewer, 'unit S80');
              final unit = await world.unitOf(coordinator, 'S80');

              expect(
                [line, unit.handedAt!.isAfter(ended)],
                [
                  ['unit S80 is yours: The next · ruddr unit next'],
                  true,
                ],
              );
            },
          );
        },
      );

      group(
        'Given a team whose app-reviewer runs on Codex, its units reviewed by its server-reviewer, '
        'and its coordinator\'s message "Review S79 first" typed into it, S80 added for it meanwhile,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate reviewer;

          setUpAll(() async {
            world = await UnitWorld.start(
              sessionBuilder,
              team: quietTeam,
              codex: {'reviewer'},
            );
            coordinator = await world.coordinator();
            reviewer = await world.member(
              coordinator,
              'reviewer',
              name: 'app-reviewer',
            );
            await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            await world.chats.team.send(
              coordinator.token,
              'app-reviewer',
              'Review S79 first',
            );
            await world.units.add(
              coordinator.token,
              member: 'app-reviewer',
              brief: briefOf('S80', 'The next'),
              review: 'server-reviewer',
            );
          });

          test(
            'when Codex\'s memory agent\'s session "s225-memory", which has no transcript, starts in its process, its SessionStart hook run as Codex runs it, '
            'and the server stops, its transcript showing the message taken and its turn ended meanwhile, and starts again, '
            'then it is typed S80\'s line, handed after that turn\'s end, its transcript read back.',
            () async {
              await world.sessionStarted(reviewer, memoryAgent);
              late DateTime ended;
              await world.restartServer(
                whileDown: () async => ended = await world.turnEnds(reviewer),
              );
              final line = await world.watchWith(reviewer, 'unit S80');
              final unit = await world.unitOf(coordinator, 'S80');

              expect(
                [line, unit.handedAt!.isAfter(ended)],
                [
                  ['unit S80 is yours: The next · ruddr unit next'],
                  true,
                ],
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
