import 'dart:async';

import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:serverpod/serverpod.dart' show Session;
import 'package:test/test.dart';

import '../hc/support/fake_core.dart' show FakeHcCore;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../machine/support/given_accounts.dart';
import '../team/support/team_support.dart' show teamRoles;
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart' show claudeReply, claudeTurnEnd;
import 'support/fake_clock.dart';
import 'support/installed_programs.dart';
import 'support/limit_world.dart';
import 'support/pause_world.dart';
import 'support/relaunch_fixtures.dart';
import 'support/resume_world.dart';
import 'support/version_moves.dart';

/// A relaunch resumes the session the chat runs (S218; AGENTS.md, a resume
/// always comes back as the session ran; the coordinator's 2026-11-27: a
/// member started fresh came back on the session before it once its
/// subscription switched): the one its live launch named, kept on its row
/// as that launch names it. A chat started fresh comes back on its fresh
/// session whatever relaunches it, and Undo of its fresh start on the
/// session before it.
void main() {
  /// Starts [agent]'s chat fresh in [world], its new agent reporting
  /// [session] with a transcript of one turn that ended, hc saying
  /// [state]: returns that new agent once its chat's row read that turn's
  /// end.
  Future<AgentView> startedFresh(
    PauseWorld world,
    AgentView agent, {
    required String session,
    required String state,
  }) async {
    final fresh = await world.agents.startFresh(agent.chatId);
    final at = DateTime.now().toUtc();
    final path = '${(await scratchFolder()).path}/$session.jsonl';
    await writeLines(path, [
      claudeReply('reply-$session', 'Ready.', at, tokens: 40000),
      claudeTurnEnd('end-$session', at),
    ]);
    await world.labelSession(fresh.id, sessionId: session, path: path);
    await world.status(fresh.id, state);
    await rowRead(
      world.list,
      agent.chatId,
      (row) => !(row.lastTurnEndedAt?.isBefore(at) ?? true),
      what: 'chat ${agent.chatId}\'s row to read its fresh turn\'s end',
    );
    return fresh;
  }

  /// The session [argv], a run's, resumes, or null for none.
  String? resumedIn(List<String> argv) {
    final at = argv.indexOf('--resume');
    return at < 0 ? null : argv[at + 1];
  }

  withServerpod(
    'A relaunch after a Start fresh',
    (builder, _) {
      group(
        'Given Claude on Main reporting session "s218-switch-before", started fresh, its new agent reporting session "s218-switch-fresh", idle, '
        'and Second with room,',
        () {
          final at = DateTime.utc(2026, 11, 27, 9);
          final weekBack = DateTime.utc(2026, 11, 30, 9);
          late LimitWorld world;
          late int chatId;
          late String freshId;
          late String path;

          setUpAll(() async {
            world = await LimitWorld.start(
              builder,
              clock: FakeClock(at),
              main: [weekWindow(used: 20, resetsAt: weekBack)],
              others: {
                'Second': [weekWindow(used: 20, resetsAt: weekBack)],
              },
            );
            final agent = await world.chatOn('Main', 's218-switch-before');
            chatId = agent.chatId;
            final chats = world.chats.chats;
            final fresh = await chats.agents.startFresh(chatId);
            freshId = fresh.id;
            path = await chats.recordFor(
              fresh,
              const [],
              session: 's218-switch-fresh',
            );
            await world.chats.status(freshId, 'idle');
          });

          test(
            'when Main\'s week runs out on its turn, '
            'then it restarts on Second resuming session "s218-switch-fresh".',
            () async {
              final core = world.chats.chats.core;
              List<List<String>> runs() => [
                for (final (method, params) in core.calls)
                  if (method == 'terminal.run' &&
                      (params['labels'] as Map?)?['ruddr.chat'] == '$chatId')
                    (params['argv']! as List).cast<String>(),
              ];
              await world.readMain([weekWindow(used: 100, resetsAt: weekBack)]);
              await world.chats.writes(path, [
                claudeApiError(
                  'limit',
                  'You\'ve hit your limit · resets Nov 30, 9am',
                  at,
                  error: 'rate_limit',
                  apiError: 'usage_limit_reached',
                  resetsAt: weekBack,
                  rateLimitType: 'seven_day',
                ),
              ]);
              await world.chats.status(freshId, 'error');
              await until(() => runs().length == 3, what: 'the restart\'s run');

              expect(
                (
                  world.subscriptionOf(chatId),
                  resumedIn(runs().last),
                ),
                ('Second', 's218-switch-fresh'),
              );
            },
          );
        },
      );

      group(
        'Given Claude reporting session "s218-pause-before", started fresh, its new agent reporting session "s218-pause-fresh", idle,',
        () {
          late PauseWorld world;
          late AgentView fresh;

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            final old = await claudeIn(
              world,
              session: 's218-pause-before',
              state: 'idle',
            );
            fresh = await startedFresh(
              world,
              old,
              session: 's218-pause-fresh',
              state: 'idle',
            );
          });

          test(
            'when it is paused and resumed, '
            'then it resumes session "s218-pause-fresh".',
            () async {
              await world.pauses.pause(fresh.chatId);
              await until(() => world.stateOf(fresh.chatId).pausedAt != null);
              await world.agents.resume(fresh.chatId);

              expect(
                resumedIn(world.runsOf(fresh.chatId).last),
                's218-pause-fresh',
              );
            },
          );
        },
      );

      group(
        'Given Claude reporting session "s218-restart-before", started fresh, its new agent reporting session "s218-restart-fresh", idle, as the server stopped,',
        () {
          late PauseWorld before;
          late AgentView fresh;

          setUpAll(() async {
            before = await PauseWorld.start(builder);
            final old = await claudeIn(
              before,
              session: 's218-restart-before',
              state: 'idle',
            );
            fresh = await startedFresh(
              before,
              old,
              session: 's218-restart-fresh',
              state: 'idle',
            );
            await before.close();
          });

          test(
            'when the server starts again on an hc that keeps its terminal finished for the reason stopped_by_restart, as after WSL restarts, '
            'and it is resumed, '
            'then it resumes session "s218-restart-fresh".',
            () async {
              before.terminals.finishedAway(
                fresh.id,
                reason: 'stopped_by_restart',
              );
              final after = await PauseWorld.start(
                builder,
                core: before.core,
                terminals: before.terminals,
              );
              await until(() => after.stateOf(fresh.chatId).pausedAt != null);
              await after.agents.resume(fresh.chatId);

              expect(
                resumedIn(after.runsOf(fresh.chatId).last),
                's218-restart-fresh',
              );
            },
          );
        },
      );

      group(
        'Given Claude reporting session "s218-stale-before", started fresh, its new agent reporting session "s218-stale-fresh", idle, as the server stopped, '
        'and its row on session "s218-stale-before" still, as a server from before S218 left it,',
        () {
          late PauseWorld before;
          late AgentView fresh;

          setUpAll(() async {
            before = await PauseWorld.start(builder);
            final old = await claudeIn(
              before,
              session: 's218-stale-before',
              state: 'idle',
            );
            fresh = await startedFresh(
              before,
              old,
              session: 's218-stale-fresh',
              state: 'idle',
            );
            await before.close();
            final db = builder.build();
            final row = (await Chat.db.findById(db, fresh.chatId))!;
            await Chat.db.updateRow(
              db,
              row.copyWith(sessionId: 's218-stale-before'),
              columns: (t) => [t.sessionId],
            );
          });

          test(
            'when the server starts again on an hc that keeps its terminal finished for the reason stopped_by_restart, as after WSL restarts, '
            'and it is resumed, '
            'then it resumes session "s218-stale-fresh", the one its terminal named.',
            () async {
              before.terminals.finishedAway(
                fresh.id,
                reason: 'stopped_by_restart',
              );
              final after = await PauseWorld.start(
                builder,
                core: before.core,
                terminals: before.terminals,
              );
              await until(() => after.stateOf(fresh.chatId).pausedAt != null);
              await after.agents.resume(fresh.chatId);

              expect(
                resumedIn(after.runsOf(fresh.chatId).last),
                's218-stale-fresh',
              );
            },
          );
        },
      );

      group(
        'Given Claude reporting session "s218-kill-before", done, launched before the launch\'s version, as the server stopped, '
        'and hc that goes down as its relaunch\'s kill comes,',
        () {
          late PauseWorld before;
          late AgentView agent;
          late Object? Function(String method, Map<String, Object?> params)
          answers;

          setUpAll(() async {
            before = await PauseWorld.start(builder);
            agent = await claudeIn(
              before,
              session: 's218-kill-before',
              state: 'done',
            );
            await asLaunchedBefore(builder, before, agent);
            await before.close();
            answers = before.core.onCall;
            before.core.onCall = (method, params) async {
              if (method == 'terminal.kill' && params['terminal'] == agent.id) {
                await before.core.down();
                return FakeHcCore.noReply;
              }
              return answers(method, params);
            };
          });

          test(
            'when the server starts again, your "Go on." has it relaunched, and its session is cleared to "s218-kill-clear" before hc comes back, '
            'then its relaunch resumes session "s218-kill-clear".',
            () async {
              final world = await PauseWorld.start(
                builder,
                core: before.core,
                terminals: before.terminals,
                relaunching: true,
              );
              await workFor(world, agent);
              await until(
                () => !world.agents.gateway.connected,
                what: 'hc gone as its relaunch\'s kill came',
              );
              final path =
                  '${(await scratchFolder()).path}/s218-kill-clear.jsonl';
              await writeLines(path, []);
              world.reportSession(
                agent.id,
                sessionId: 's218-kill-clear',
                path: path,
                source: 'clear',
              );
              world.core.onCall = answers;
              await world.core.restart(
                seq: 0,
                terminals: world.terminals.records.values.toList(),
              );
              await until(
                () => world.runsOf(agent.chatId).length == 2,
                what: 'its relaunch',
              );

              expect(
                resumedIn(world.runsOf(agent.chatId).last),
                's218-kill-clear',
              );
            },
          );
        },
      );

      group(
        'Given Claude reporting session "s218-version-before" on Claude Code 2.1.300, started fresh, its new agent reporting session "s218-version-fresh", idle, '
        'and Claude Code 2.1.330 found installed since,',
        () {
          late PauseWorld world;
          late AgentView fresh;

          setUpAll(() async {
            final programs = InstalledPrograms(
              claude: '2.1.300 (Claude Code)',
              codex: 'codex-cli 0.169.0',
            );
            final versions = await versionsOf(programs);
            world = await PauseWorld.start(
              builder,
              relaunching: true,
              versions: versions,
            );
            final old = await claudeIn(
              world,
              session: 's218-version-before',
              replyModel: 'claude-opus-5-5',
              state: 'idle',
            );
            fresh = await startedFresh(
              world,
              old,
              session: 's218-version-fresh',
              state: 'idle',
            );
            programs.claude = '2.1.330 (Claude Code)';
            await versions.read();
          });

          test(
            'when its next turn ends, and you send it "And now?", '
            'then it moves onto 2.1.330 resuming session "s218-version-fresh".',
            () async {
              await turnEnds(world, fresh, replyModel: 'claude-opus-5-5');
              await workFor(world, fresh, words: 'And now?');
              final back = await world.readyResumed(fresh);

              expect(
                (
                  world.agents.gateway.terminals[back.id]!.labels[LaunchRecipe
                      .cliLabel],
                  resumedIn(world.runsOf(fresh.chatId).last),
                ),
                ('2.1.330', 's218-version-fresh'),
              );
            },
          );
        },
      );

      group(
        'Given Claude in no role reporting session "s218-role-before", started fresh, its new agent reporting session "s218-role-fresh", working,',
        () {
          late PauseWorld world;
          late AgentView fresh;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              roles: await teamRoles(),
              relaunching: true,
            );
            final old = await claudeIn(
              world,
              session: 's218-role-before',
              state: 'idle',
            );
            fresh = await startedFresh(
              world,
              old,
              session: 's218-role-fresh',
              state: 'working',
            );
          });

          test(
            'when it is given the implementer role and its turn ends, '
            'then it comes back resuming session "s218-role-fresh".',
            () async {
              await world.agents.setRole(fresh.chatId, 'implementer');
              world.terminals.status(fresh.id, 'done');
              await until(
                () =>
                    world.resumedAgentOf(fresh) != null &&
                    world.stateOf(fresh.chatId).hcAddress ==
                        world.resumedAgentOf(fresh)!.id,
                what: 'its relaunch',
              );

              expect(
                resumedIn(world.runsOf(fresh.chatId).last),
                's218-role-fresh',
              );
            },
          );
        },
      );

      group(
        'Given Claude reporting session "s218-undo-before", started fresh, its new agent reporting session "s218-undo-fresh", '
        'and paused and resumed on it, idle,',
        () {
          late PauseWorld world;
          late int chatId;

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            final old = await claudeIn(
              world,
              session: 's218-undo-before',
              state: 'idle',
            );
            final fresh = await startedFresh(
              world,
              old,
              session: 's218-undo-fresh',
              state: 'idle',
            );
            chatId = fresh.chatId;
            final path = transcriptOf(world, fresh);
            await world.pauses.pause(chatId);
            await until(() => world.stateOf(chatId).pausedAt != null);
            final back = await world.agents.resume(chatId);
            await world.labelSession(
              back.id,
              sessionId: 's218-undo-fresh',
              path: path,
            );
            await world.status(back.id, 'idle');
          });

          test(
            'when its Start fresh is undone, '
            'then it resumes session "s218-undo-before".',
            () async {
              await world.agents.undoFresh(chatId);

              expect(
                resumedIn(world.runsOf(chatId).last),
                's218-undo-before',
              );
            },
          );
        },
      );

      group(
        'Given Claude reporting session "s218-slow-before", started fresh, its new agent reporting session "s218-slow-fresh", idle, '
        'and the write of that session to its row held up as it went,',
        () {
          late PauseWorld world;
          late AgentView fresh;
          late String before;
          late Completer<void> release;

          setUpAll(() async {
            final held = Completer<void>();
            release = Completer<void>();
            var holding = false;
            world = await PauseWorld.start(
              builder,
              // The agents' first write of a chat's row once holding, held
              // until released (mechanics only).
              agentSessions: <T>(Future<T> Function(Session) action) async {
                if (holding && !held.isCompleted && T == Chat) {
                  held.complete();
                  await release.future;
                }
                return action(builder.build());
              },
            );
            addTearDown(() {
              if (!release.isCompleted) release.complete();
            });
            final old = await claudeIn(
              world,
              session: 's218-slow-before',
              state: 'idle',
            );
            before = transcriptOf(world, old);
            fresh = await world.agents.startFresh(old.chatId);
            final path =
                '${(await scratchFolder()).path}/s218-slow-fresh.jsonl';
            await writeLines(path, []);
            holding = true;
            await world.labelSession(
              fresh.id,
              sessionId: 's218-slow-fresh',
              path: path,
            );
            await untilDone(held.future, 'its write to be held');
            await world.status(fresh.id, 'idle');
          });

          test(
            'when its Start fresh is undone, its agent coming back on "s218-slow-before", that held write goes in after, '
            'and the server starts again on an hc that lost its terminals, as after WSL restarts, and it is resumed, '
            'then its row holds session "s218-slow-before", and it resumes that session.',
            () async {
              final undone = await world.agents.undoFresh(fresh.chatId);
              await world.labelSession(
                undone.id,
                sessionId: 's218-slow-before',
                path: before,
                source: 'resume',
              );
              await world.status(undone.id, 'idle');
              release.complete();
              await world.close();
              world.terminals.remove(undone.id);
              final after = await PauseWorld.start(
                builder,
                core: world.core,
                terminals: world.terminals,
              );
              await until(() => after.stateOf(fresh.chatId).pausedAt != null);
              await after.agents.resume(fresh.chatId);
              final row = await Chat.db.findById(builder.build(), fresh.chatId);

              expect(
                (row?.sessionId, resumedIn(after.runsOf(fresh.chatId).last)),
                ('s218-slow-before', 's218-slow-before'),
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
