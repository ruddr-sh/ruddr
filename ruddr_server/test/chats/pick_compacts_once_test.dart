import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../agents/support/fleet_shows.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart'
    show
        claudeCompaction,
        claudePrompt,
        claudeReply,
        claudeTurnEnd,
        codexPrompt,
        codexReply,
        codexSettings,
        codexTurnEnd;
import 'support/pause_world.dart';
import 'support/pick_fixtures.dart';
import 'support/relaunch_fixtures.dart';

/// Claude's Haiku and Opus, at low and high; Codex's luna and terra, at low
/// and high.
const listed = '''
claude:
  models:
    Haiku: claude-haiku-5-5
    Opus: claude-opus-5-5
  efforts: [low, high]
codex:
  models:
    luna: gpt-6-luna
    terra: gpt-6.1-terra
  efforts: [low, high]
''';

/// A pick compacts by the turns its chat holds, never by a clock (S695;
/// compaction.md, Each compactor): a session that had none since it last
/// compacted, or since it began, takes the pick as it is.
void main() {
  withServerpod('A pick compacts its chat once', (builder, _) {
    /// Launches Claude on Haiku · low in [world], reporting [session], a
    /// turn behind it, idle (mechanics only).
    Future<AgentView> idleClaude(PauseWorld world, String session) async {
      final agent = await claudeIn(
        world,
        session: session,
        model: 'claude-haiku-5-5',
        effort: 'low',
        state: 'idle',
      );
      await statusLine(world, agent, model: 'claude-haiku-5-5', effort: 'low');
      return agent;
    }

    /// Launches Codex on luna · low in [world], reporting thread [session],
    /// a turn behind it, idle, its compaction switch on (mechanics only).
    Future<AgentView> idleCodex(PauseWorld world, String session) async {
      final agent = await codexIn(
        world,
        session: session,
        model: 'gpt-6-luna',
        effort: 'low',
        state: 'idle',
      );
      await world.agents.setAutoCompact(agent.chatId, true);
      await until(
        () => world.list.rowOf(agent.chatId)?.autoCompact == true,
        what: 'its row to say its compaction switch is on',
      );
      return agent;
    }

    /// Has [agent]'s Codex write its thread settings as each `/model` sets
    /// them, and compact on `/compact` when it [compacts] (mechanics only).
    void codexTakesPicks(
      PauseWorld world,
      AgentView agent, {
      required bool compacts,
    }) {
      final path = transcriptOf(world, agent);
      final command = RegExp(r'^/model (\S+) --reasoning=(\S+)$');
      world.terminals.answeringSend = (terminal, text) async {
        if (compacts && text == '/compact') {
          unawaited(compacting(world, agent));
        }
        if (command.firstMatch(text) case final it?) {
          await appendLines(path, [
            codexSettings(it.group(1)!, it.group(2)!, DateTime.now()),
          ]);
        }
      };
    }

    /// Picks [model] at [effort] for [agent], and waits until its chat's
    /// line says it (mechanics only).
    Future<void> pick(
      PauseWorld world,
      AgentView agent, {
      required String model,
      required String effort,
    }) async {
      await world.picks!.pick(agent.chatId, model: model, effort: effort);
      await until(
        () => switch (world.agents.pickLinesOf(agent.chatId).lastOrNull) {
          final line? =>
            line.runsOn?.model == model && line.runsOn?.effort == effort,
          null => false,
        },
        what: '$model at $effort to be taken',
      );
    }

    /// Has [agent]'s row read a turn of [lines] that ended at [at], hc
    /// saying it works and then rests (mechanics only).
    Future<void> turnOf(
      PauseWorld world,
      AgentView agent,
      DateTime at,
      List<String> lines,
    ) async {
      await statusShown(world.agents, world.terminals, agent.id, 'working');
      await appendLines(transcriptOf(world, agent), lines);
      await rowRead(
        world.list,
        agent.chatId,
        (row) => row.lastTurnEndedAt == at,
      );
      await statusShown(world.agents, world.terminals, agent.id, 'idle');
    }

    group(
      'Given an idle Claude chat on Haiku · low, a turn behind it, picked onto Opus at high, whose /compact wasn\'t seen within its limit, Opus taken since,',
      () {
        late PauseWorld world;
        late AgentView agent;

        setUp(() async {
          world = await PauseWorld.start(
            builder,
            models: await listing(listed),
            picking: (
              compactionLimit: picking.compactionLimit,
              takeWithin: unhurried.takeWithin,
            ),
          );
          agent = await idleClaude(world, 's695-claude-late');
          world.terminals.answeringSend = (terminal, text) {
            if (text.startsWith('/model ')) {
              world.terminals.label(terminal, {
                'ruddr.model': text.substring('/model '.length),
              });
            }
            if (text.startsWith('/effort ')) {
              world.terminals.label(terminal, {
                'ruddr.effort': text.substring('/effort '.length),
              });
            }
          };
          await pick(world, agent, model: 'Opus', effort: 'high');
        });

        test(
          'when hc says only now that it works on that compaction, then that it rests, and you pick Haiku at low, '
          'then it is typed Haiku\'s commands with no second /compact.',
          () async {
            await statusShown(
              world.agents,
              world.terminals,
              agent.id,
              'working',
            );
            await statusShown(world.agents, world.terminals, agent.id, 'idle');
            await pick(world, agent, model: 'Haiku', effort: 'low');

            expect(world.typedInto(agent.id), [
              '/compact',
              '/model claude-opus-5-5',
              '/effort high',
              '/model claude-haiku-5-5',
              '/effort low',
            ]);
          },
        );

        test(
          'when it does "Sort the crates", typed in its terminal, and you pick Haiku at low, '
          'then it compacts again before Haiku\'s commands.',
          () async {
            final at = DateTime.now().toUtc();
            await turnOf(world, agent, at, [
              claudePrompt('p-sort', 'Sort the crates', at),
              claudeReply('r-sort', 'Sorted.', at, tokens: 41000),
              claudeTurnEnd('e-sort', at),
            ]);
            await pick(world, agent, model: 'Haiku', effort: 'low');

            expect(world.typedInto(agent.id), [
              '/compact',
              '/model claude-opus-5-5',
              '/effort high',
              '/compact',
              '/model claude-haiku-5-5',
              '/effort low',
            ]);
          },
        );
      },
    );

    group(
      'Given an idle Codex chat on luna · low, its compaction switch on, a turn behind it, picked onto terra at high, whose /compact wasn\'t seen within its limit, terra taken since,',
      () {
        late PauseWorld world;
        late AgentView agent;

        setUp(() async {
          world = await PauseWorld.start(
            builder,
            models: await listing(listed),
            picking: (
              compactionLimit: picking.compactionLimit,
              takeWithin: unhurried.takeWithin,
            ),
          );
          agent = await idleCodex(world, 's695-codex-late');
          codexTakesPicks(world, agent, compacts: false);
          await pick(world, agent, model: 'terra', effort: 'high');
        });

        test(
          'when hc says only now that it works on that compaction, then that it rests, and you pick luna at low, '
          'then it is typed luna\'s command with no second /compact.',
          () async {
            await statusShown(
              world.agents,
              world.terminals,
              agent.id,
              'working',
            );
            await statusShown(world.agents, world.terminals, agent.id, 'idle');
            await pick(world, agent, model: 'luna', effort: 'low');

            expect(world.typedInto(agent.id), [
              '/compact',
              '/model gpt-6.1-terra --reasoning=high',
              '/model gpt-6-luna --reasoning=low',
            ]);
          },
        );

        test(
          'when it does "Sort the crates", typed in its terminal, and you pick luna at low, '
          'then it compacts again before luna\'s command.',
          () async {
            final at = DateTime.now().toUtc();
            await turnOf(world, agent, at, [
              codexPrompt('p-sort', 'Sort the crates', at),
              codexReply('r-sort', 'Sorted.', at),
              codexTurnEnd(at),
            ]);
            await pick(world, agent, model: 'luna', effort: 'low');

            expect(world.typedInto(agent.id), [
              '/compact',
              '/model gpt-6.1-terra --reasoning=high',
              '/compact',
              '/model gpt-6-luna --reasoning=low',
            ]);
          },
        );
      },
    );

    group(
      'Given an idle Claude chat on Haiku · low, a turn behind it, compacted by your Compact now,',
      () {
        late PauseWorld world;
        late AgentView agent;

        setUpAll(() async {
          world = await PauseWorld.start(
            builder,
            models: await listing(listed),
            picking: unhurried,
          );
          agent = await idleClaude(world, 's695-claude-yours');
          takesPicks(world, agent);
          await world.compactor.compact(agent.chatId);
          await until(
            () => world.typedInto(agent.id).isNotEmpty,
            what: 'its /compact to go in',
          );
          await until(
            () async => !await world.compactor.going(agent.chatId),
            what: 'its compaction to end',
          );
        });

        group('when you pick Opus at high,', () {
          setUpAll(() async {
            await pick(world, agent, model: 'Opus', effort: 'high');
          });

          test(
            'then it is typed Opus\'s commands with no second /compact.',
            () {
              expect(world.typedInto(agent.id), [
                '/compact',
                '/model claude-opus-5-5',
                '/effort high',
              ]);
            },
          );
        });
      },
    );

    group(
      'Given an idle Codex chat on luna · low, its compaction switch on, a turn behind it, compacted by your Compact now,',
      () {
        late PauseWorld world;
        late AgentView agent;

        setUpAll(() async {
          world = await PauseWorld.start(
            builder,
            models: await listing(listed),
            picking: unhurried,
          );
          agent = await idleCodex(world, 's695-codex-yours');
          codexTakesPicks(world, agent, compacts: true);
          await world.compactor.compact(agent.chatId);
          await until(
            () => world.typedInto(agent.id).isNotEmpty,
            what: 'its /compact to go in',
          );
          await until(
            () async => !await world.compactor.going(agent.chatId),
            what: 'its compaction to end',
          );
        });

        group('when you pick terra at high,', () {
          setUpAll(() async {
            await pick(world, agent, model: 'terra', effort: 'high');
          });

          test(
            'then it is typed terra\'s command with no second /compact.',
            () {
              expect(world.typedInto(agent.id), [
                '/compact',
                '/model gpt-6.1-terra --reasoning=high',
              ]);
            },
          );
        });
      },
    );

    group(
      'Given an idle Claude chat on Haiku · low, a turn behind it, whose transcript says a /compact typed in its terminal took it from 180,000 tokens to 8,000,',
      () {
        late PauseWorld world;
        late AgentView agent;

        setUpAll(() async {
          world = await PauseWorld.start(
            builder,
            models: await listing(listed),
            picking: unhurried,
          );
          agent = await idleClaude(world, 's695-claude-typed');
          takesPicks(world, agent);
          await appendLines(transcriptOf(world, agent), [
            claudeCompaction(
              'c-typed',
              DateTime.now().toUtc(),
              trigger: 'manual',
              before: 180000,
              after: 8000,
            ),
          ]);
          await rowRead(
            world.list,
            agent.chatId,
            (row) => row.contextTokens == 8000,
          );
        });

        group('when you pick Opus at high,', () {
          setUpAll(() async {
            await pick(world, agent, model: 'Opus', effort: 'high');
          });

          test('then it is typed Opus\'s commands with no /compact first.', () {
            expect(world.typedInto(agent.id), [
              '/model claude-opus-5-5',
              '/effort high',
            ]);
          });
        });
      },
    );

    group(
      'Given a Claude chat on Haiku · low, a turn behind it, started fresh, its new session idle on Haiku · low,',
      () {
        late PauseWorld world;
        late AgentView fresh;

        setUpAll(() async {
          world = await PauseWorld.start(
            builder,
            models: await listing(listed),
            picking: unhurried,
          );
          final old = await idleClaude(world, 's695-claude-before');
          fresh = await world.agents.startFresh(old.chatId);
          final path =
              '${(await scratchFolder()).path}/s695-claude-fresh.jsonl';
          await writeLines(path, []);
          await world.labelSession(
            fresh.id,
            sessionId: 's695-claude-fresh',
            path: path,
          );
          await world.status(fresh.id, 'idle');
          await statusLine(
            world,
            fresh,
            model: 'claude-haiku-5-5',
            effort: 'low',
          );
          takesPicks(world, fresh);
        });

        group('when you pick Opus at high,', () {
          setUpAll(() async {
            await pick(world, fresh, model: 'Opus', effort: 'high');
          });

          test('then it is typed Opus\'s commands with no /compact first.', () {
            expect(world.typedInto(fresh.id), [
              '/model claude-opus-5-5',
              '/effort high',
            ]);
          });
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
