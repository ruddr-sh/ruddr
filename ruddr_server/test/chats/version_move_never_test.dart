import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/fake_clock.dart';
import 'support/installed_programs.dart';
import 'support/pause_world.dart';
import 'support/relaunch_fixtures.dart';
import 'support/version_moves.dart';

/// What never moves onto a newer Claude Code (S147; agents.md, Onto a new
/// Claude Code or Codex): an agent mid-turn, blocked, archived, interrupted
/// (S146), held by Pause all, or paused. Each is set beside another agent
/// whose turn ends after its own and does move on Update all now: those
/// moves go a minute apart, in the order their turns ended, on a clock that
/// stays at 17:00, so a move of the first would hold the other's.
void main() {
  withServerpod('Never onto a newer Claude Code', (builder, _) {
    /// The day of the next world's clock: each world's is a day after the
    /// one before, as the records of the worlds before it, which share its
    /// database, count their starts too.
    var day = 21;

    /// A world whose agents move a minute apart on a clock at 17:00, with
    /// Claude Code 2.1.300 installed as they launch; [programs] prints it.
    Future<PauseWorld> worldOn2_1_300(InstalledPrograms programs) async =>
        PauseWorld.start(
          builder,
          relaunching: true,
          versions: await versionsOf(programs),
          moveClock: FakeClock(DateTime.utc(2026, 11, day++, 17)),
        );

    /// Claude reporting [session] in [world], resting on its first turn.
    Future<AgentView> resting(PauseWorld world, String session) => claudeIn(
      world,
      session: session,
      replyModel: 'claude-opus-5-5',
      state: 'idle',
    );

    /// Finds [version] installed for [world]'s agents: [programs] prints it,
    /// and the versions read it.
    Future<void> found(
      PauseWorld world,
      InstalledPrograms programs,
      String version,
    ) async {
      programs.claude = '$version (Claude Code)';
      await world.versions!.read();
    }

    group(
      'Given Claude "s147-working" and Claude "s147-other", resting on Claude Code 2.1.300, and 2.1.330 found since,',
      () {
        late PauseWorld world;
        late AgentView working;
        late AgentView other;

        setUpAll(() async {
          final programs = InstalledPrograms(
            claude: '2.1.300 (Claude Code)',
            codex: 'codex-cli 0.169.0',
          );
          world = await worldOn2_1_300(programs);
          working = await resting(world, 's147-working');
          other = await resting(world, 's147-other');
          await found(world, programs, '2.1.330');
        });

        group(
          'when "s147-working"\'s turn ends in its transcript while hc says it works on, '
          'and "s147-other"\'s turn ends after it and you Update all now,',
          () {
            setUpAll(() async {
              await turnEnds(
                world,
                working,
                replyModel: 'claude-opus-5-5',
                state: 'working',
              );
              await turnEnds(world, other, replyModel: 'claude-opus-5-5');
              await world.versionMoves!.updateAll();
              await until(() => stopped(world, other.id));
            });

            test(
              'then "s147-working" keeps running, as "s147-other", after it, moved.',
              () {
                expect(
                  (stopped(world, working.id), stopped(world, other.id)),
                  (false, true),
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given Claude "s147-blocked" and Claude "s147-other", resting on Claude Code 2.1.300, and 2.1.330 found since,',
      () {
        late PauseWorld world;
        late AgentView blocked;
        late AgentView other;

        setUpAll(() async {
          final programs = InstalledPrograms(
            claude: '2.1.300 (Claude Code)',
            codex: 'codex-cli 0.169.0',
          );
          world = await worldOn2_1_300(programs);
          blocked = await resting(world, 's147-blocked');
          other = await resting(world, 's147-other');
          await found(world, programs, '2.1.330');
        });

        group(
          'when "s147-blocked"\'s turn ends in its transcript while hc says it\'s blocked on you, '
          'and "s147-other"\'s turn ends after it and you Update all now,',
          () {
            setUpAll(() async {
              await turnEnds(
                world,
                blocked,
                replyModel: 'claude-opus-5-5',
                state: 'blocked',
              );
              await turnEnds(world, other, replyModel: 'claude-opus-5-5');
              await world.versionMoves!.updateAll();
              await until(() => stopped(world, other.id));
            });

            test(
              'then "s147-blocked" keeps running, as "s147-other", after it, moved.',
              () {
                expect(
                  (stopped(world, blocked.id), stopped(world, other.id)),
                  (false, true),
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given Claude "s147-archived", archived on Claude Code 2.1.300, and Claude "s147-other", resting on it,',
      () {
        late PauseWorld world;
        late InstalledPrograms programs;
        late AgentView archived;
        late AgentView other;

        setUpAll(() async {
          programs = InstalledPrograms(
            claude: '2.1.300 (Claude Code)',
            codex: 'codex-cli 0.169.0',
          );
          world = await worldOn2_1_300(programs);
          archived = await resting(world, 's147-archived');
          other = await resting(world, 's147-other');
          // Archive pauses its agent, as its record has it (S101, S168).
          await world.pauses.archive(archived.chatId);
          await until(
            () => world.stateOf(archived.chatId).pausedAt != null,
            what: 'its archive\'s pause',
          );
        });

        group(
          'when 2.1.330 is found installed, "s147-other"\'s turn ends, and you Update all now,',
          () {
            setUpAll(() async {
              await found(world, programs, '2.1.330');
              await turnEnds(world, other, replyModel: 'claude-opus-5-5');
              await world.versionMoves!.updateAll();
              await until(() => stopped(world, other.id));
            });

            test(
              'then "s147-archived" stays archived, never resumed, as "s147-other" moved.',
              () {
                expect(
                  (
                    world.runsOf(archived.chatId).length,
                    world.stateOf(archived.chatId).archivedAt != null,
                    stopped(world, other.id),
                  ),
                  (1, true, true),
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given Claude "s147-interrupted" and Claude "s147-other", resting on Claude Code 2.1.300, and 2.1.330 found since,',
      () {
        late PauseWorld world;
        late AgentView interrupted;
        late AgentView other;

        setUpAll(() async {
          final programs = InstalledPrograms(
            claude: '2.1.300 (Claude Code)',
            codex: 'codex-cli 0.169.0',
          );
          world = await worldOn2_1_300(programs);
          interrupted = await resting(world, 's147-interrupted');
          other = await resting(world, 's147-other');
          await found(world, programs, '2.1.330');
        });

        group(
          'when "s147-interrupted"\'s transcript marks a turn\'s end as hc says it works on, that turn fails on a lost connection, hc says it\'s idle, '
          'and "s147-other"\'s turn ends after it and you Update all now,',
          () {
            setUpAll(() async {
              // A turn that gets through ends an interruption (S168): this
              // one fails after its end is marked.
              await turnEnds(
                world,
                interrupted,
                replyModel: 'claude-opus-5-5',
                state: 'working',
              );
              final now = DateTime.now().toUtc();
              await world.agents.turnFailed(
                interrupted.chatId,
                Interruption(
                  cause: InterruptionCause.connection,
                  since: now,
                  lastAt: now,
                  attempt: 0,
                  nextTryAt: now.add(const Duration(minutes: 1)),
                ),
              );
              await world.status(interrupted.id, 'idle');
              await turnEnds(world, other, replyModel: 'claude-opus-5-5');
              await world.versionMoves!.updateAll();
              await until(() => stopped(world, other.id));
            });

            test(
              'then "s147-interrupted" keeps running, as "s147-other", after it, moved.',
              () {
                expect(
                  (stopped(world, interrupted.id), stopped(world, other.id)),
                  (false, true),
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given Claude "s147-held", held by Pause all, and Claude "s147-other", resting on Claude Code 2.1.300, and 2.1.330 found since,',
      () {
        late PauseWorld world;
        late AgentView held;
        late AgentView other;
        late Future<void> holding;

        setUpAll(() async {
          final programs = InstalledPrograms(
            claude: '2.1.300 (Claude Code)',
            codex: 'codex-cli 0.169.0',
          );
          world = await worldOn2_1_300(programs);
          held = await resting(world, 's147-held');
          other = await resting(world, 's147-other');
          // Pause all holds it as it works: its pause waits for its turn's
          // end, as its record has it (S161, S168).
          await world.status(held.id, 'working');
          holding = world.pauses.pause(
            held.chatId,
            why: m.PauseCause.pauseAll,
          );
          await until(
            () => world.agents.recordOf(held.chatId)?.openPause != null,
            what: 'Pause all\'s hold',
          );
          await found(world, programs, '2.1.330');
        });

        group(
          'when "s147-held"\'s turn ends, "s147-other"\'s turn ends after it, and you Update all now,',
          () {
            setUpAll(() async {
              await turnEnds(world, held, replyModel: 'claude-opus-5-5');
              await holding;
              await turnEnds(world, other, replyModel: 'claude-opus-5-5');
              await world.versionMoves!.updateAll();
              await until(() => stopped(world, other.id));
            });

            test(
              'then "s147-held"\'s move never started, as "s147-other", after it, moved.',
              () {
                expect(
                  (
                    versionMoveOf(world, held)?.startedAt,
                    stopped(world, other.id),
                  ),
                  (null, true),
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given Claude "s147-paused", paused on Claude Code 2.1.300, and Claude "s147-other", resting on it,',
      () {
        late PauseWorld world;
        late InstalledPrograms programs;
        late AgentView paused;
        late AgentView other;

        setUpAll(() async {
          programs = InstalledPrograms(
            claude: '2.1.300 (Claude Code)',
            codex: 'codex-cli 0.169.0',
          );
          world = await worldOn2_1_300(programs);
          (paused, _) = await world.pausedChat('s147-paused');
          other = await resting(world, 's147-other');
        });

        group(
          'when 2.1.330 is found installed, "s147-other"\'s turn ends, and you Update all now,',
          () {
            setUpAll(() async {
              await found(world, programs, '2.1.330');
              await turnEnds(world, other, replyModel: 'claude-opus-5-5');
              await world.versionMoves!.updateAll();
              await until(() => stopped(world, other.id));
            });

            test(
              'then "s147-paused" stays paused, never resumed, as "s147-other" moved.',
              () {
                expect(
                  (
                    world.runsOf(paused.chatId).length,
                    world.stateOf(paused.chatId).pausedAt != null,
                    stopped(world, other.id),
                  ),
                  (1, true, true),
                );
              },
            );

            test('then "s147-paused"\'s row tells nothing to move to.', () {
              final row = world.list.rowOf(paused.chatId)!;

              expect((row.agentVersion, row.newVersion), (null, null));
            });
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
