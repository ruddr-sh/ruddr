import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart';

/// A compaction as one record, kept as its row (S165, round 6): frozen
/// first, then written, then handed to hc; its signals go by its handoff;
/// one record stays asked, a refusal folding the later into it; and a
/// restart takes each up as its row stood.
void main() {
  withServerpod('A compaction kept as its row', (sessionBuilder, _) {
    /// Launches Claude in [world] on a transcript whose turn ended at
    /// 40,000 tokens, idle; returns it and the transcript's path
    /// (mechanics only).
    Future<(AgentView, String)> idleClaude(CompactionWorld world) async {
      final agent = await world.launch();
      final path = '${(await scratchFolder()).path}/transcript.jsonl';
      final end = DateTime.now().toUtc();
      await writeLines(path, [
        claudePrompt('p1', 'Write it.', end),
        claudeReply('r1', 'Written.', end, tokens: 40000),
        claudeTurnEnd('e1', end),
      ]);
      await world.labelSession(agent.id, path);
      await world.status(agent.id, 'idle');
      await until(
        () => world.list.rowOf(agent.chatId)?.lastTurnEndedAt != null,
      );
      return (agent, path);
    }

    /// Writes [agent]'s compaction line at [at], from [before] to [after]
    /// tokens, and waits for its row to read it (mechanics only).
    Future<void> compactionLineOf(
      CompactionWorld world,
      AgentView agent,
      String path, {
      required DateTime at,
      required int before,
      required int after,
    }) async {
      await appendLines(path, [
        claudeCompaction(
          'c${at.microsecondsSinceEpoch}',
          at,
          trigger: 'manual',
          before: before,
          after: after,
        ),
      ]);
      await until(() => world.list.rowOf(agent.chatId)?.contextTokens == after);
    }

    /// Has [other] mail [text] to [agent] in [world], held on disk as a
    /// compaction's hold holds it, and returns its seq in the held line
    /// (mechanics only).
    Future<int> heldMail(
      CompactionWorld world,
      AgentView agent,
      AgentView other,
      String text,
    ) async {
      world.agents.holdForCompaction(agent.chatId, 'held-by-the-stop');
      await world.agents.sendToChat(agent.chatId, text, caller: other.id);
      return (await HeldMessage.db.find(
        sessionBuilder.build(),
        where: (t) => t.chatId.equals(agent.chatId),
      )).singleWhere((message) => message.text == text).seq;
    }

    /// Writes [row] as a stop left it (mechanics only).
    Future<void> leftByAStop(Compaction row) async {
      await Compaction.db.insertRow(sessionBuilder.build(), row);
    }

    /// The note an agent's [foci] go in as.
    String noteOf(List<String> foci) =>
        '<ruddr-watch>\n'
        'compacted as asked, to carry on from this focus:\n'
        '${foci.join('\n')}\n'
        '</ruddr-watch>';

    group(
      'Given an idle Claude chat whose last turn ended, and an hc that holds its first /compact\'s answer and then refuses it,',
      () {
        late CompactionWorld world;
        late AgentView agent;
        late Completer<void> answer;

        setUp(() async {
          world = await CompactionWorld.start(sessionBuilder);
          (agent, _) = await idleClaude(world);
          answer = Completer<void>();
          addTearDown(() {
            if (!answer.isCompleted) answer.complete();
          });
          final calls = world.core.onCall;
          var refused = false;
          world.core.onCall = (method, params) async {
            if (method == 'terminal.send' &&
                params['terminal'] == agent.id &&
                '${params['text']}'.startsWith('/compact') &&
                !refused) {
              refused = true;
              await answer.future;
              throw FakeHcError('unavailable', 'Synthetic refusal for now');
            }
            return calls(method, params);
          };
        });

        group(
          'when an agent asks to compact it with the focus "Keep A.", asks again with "Keep B." as that /compact waits for hc\'s answer, hc then refuses it, and the agent then works and rests,',
          () {
            late List<String> typed;

            setUp(() async {
              await world.compactor.compactAsked(
                agent.chatId,
                focus: 'Keep A.',
              );
              await until(() => world.typedInto(agent.id).isNotEmpty);
              await world.compactor.compactAsked(
                agent.chatId,
                focus: 'Keep B.',
              );
              answer.complete();
              await until(
                () => world.logLines.any(
                  (line) => line.startsWith('could not compact chat '),
                ),
              );
              await world.status(agent.id, 'working');
              await world.status(agent.id, 'idle');
              await until(() => world.typedInto(agent.id).length > 1);
              typed = world.typedInto(agent.id);
            });

            test(
              'then one /compact goes in again, the later ask folded into the first, both foci on its line.',
              () {
                expect(typed, ['/compact Keep A.', '/compact Keep A. Keep B.']);
              },
            );
          },
        );
      },
    );

    group(
      'Given an idle Claude chat whose last turn ended, and an hc that holds its first /compact\'s answer and then refuses it,',
      () {
        late CompactionWorld world;
        late AgentView agent;
        late Completer<void> answer;

        setUp(() async {
          world = await CompactionWorld.start(sessionBuilder);
          (agent, _) = await idleClaude(world);
          answer = Completer<void>();
          addTearDown(() {
            if (!answer.isCompleted) answer.complete();
          });
          final calls = world.core.onCall;
          var refused = false;
          world.core.onCall = (method, params) async {
            if (method == 'terminal.send' &&
                params['terminal'] == agent.id &&
                '${params['text']}'.startsWith('/compact') &&
                !refused) {
              refused = true;
              await answer.future;
              throw FakeHcError('unavailable', 'Synthetic refusal for now');
            }
            return calls(method, params);
          };
        });

        group(
          'when a unit compacts it, an agent asks to compact it with the focus "Keep B." as that /compact waits for hc\'s answer, and hc then refuses it,',
          () {
            late List<String> typed;

            setUp(() async {
              final unit = world.compactor.compactFor(
                agent.chatId,
                CompactionCause.idle,
              );
              await until(() => world.typedInto(agent.id).isNotEmpty);
              await world.compactor.compactAsked(
                agent.chatId,
                focus: 'Keep B.',
              );
              answer.complete();
              await unit;
              await until(() => world.typedInto(agent.id).length > 1);
              typed = world.typedInto(agent.id);
            });

            test(
              'then the unit\'s, which answers no ask, goes, and the later ask stands alone, with its own /compact and focus.',
              () {
                expect(typed, ['/compact', '/compact Keep B.']);
              },
            );
          },
        );
      },
    );

    group(
      'Given an idle Claude chat whose last turn ended, and a compactor on a clock the test moves,',
      () {
        late CompactionWorld world;
        late AgentView agent;
        late String path;
        late DateTime clock;

        setUp(() async {
          clock = DateTime.now().toUtc();
          world = await CompactionWorld.start(sessionBuilder, now: () => clock);
          (agent, path) = await idleClaude(world);
        });

        group(
          'when you compact it, it works on that /compact and rests, an agent asks to compact it with the focus "B.", the write after B.\'s ask waits, a compaction line is written at a time before B.\'s /compact reaches hc, and comes after it went in,',
          () {
            late List<CompactionCause?> causes;

            setUp(() async {
              await world.compactor.compact(agent.chatId);
              await until(() => world.typedInto(agent.id).isNotEmpty);
              await until(() => world.agents.unansweredIn(agent.id) == 0);
              await world.status(agent.id, 'working');
              await world.status(agent.id, 'idle');
              await until(() => !world.compactor.going(agent.chatId));
              clock = clock.add(const Duration(seconds: 1));
              final release = Completer<void>();
              addTearDown(() {
                if (!release.isCompleted) release.complete();
              });
              final waits = world.holdLogWrite(release.future, passing: 1);
              final asked = world.compactor.compactAsked(
                agent.chatId,
                focus: 'B.',
              );
              await waits;
              final lineAt = clock.add(const Duration(seconds: 1));
              clock = lineAt.add(const Duration(seconds: 1));
              release.complete();
              await asked;
              await until(() => world.typedInto(agent.id).length == 2);
              await until(() => world.agents.unansweredIn(agent.id) == 0);
              await compactionLineOf(
                world,
                agent,
                path,
                at: lineAt,
                before: 40000,
                after: 8000,
              );
              causes = [
                for (final item in (await world.streams.page(
                  agent.chatId,
                )).items)
                  if (item.kind == ChatItemKind.compaction)
                    item.compactionCause,
              ];
            });

            test(
              'then the line takes the cause of yours, the last handed to hc before it, not B.\'s, frozen before it but handed after.',
              () {
                expect(causes, [CompactionCause.you]);
              },
            );
          },
        );
      },
    );

    group(
      'Given a Claude chat an agent asked to compact with the focus "Keep A.", its /compact gone in, the agent working on it, then asked again with "Keep B." and mailed "Mail.",',
      () {
        late CompactionWorld before;
        late AgentView agent;
        late String path;

        setUp(() async {
          before = await CompactionWorld.start(sessionBuilder);
          (agent, path) = await idleClaude(before);
          final other = await before.launch();
          await before.compactor.compactAsked(agent.chatId, focus: 'Keep A.');
          await until(() => before.typedInto(agent.id).isNotEmpty);
          await until(() => before.agents.unansweredIn(agent.id) == 0);
          await before.status(agent.id, 'working');
          await before.compactor.compactAsked(agent.chatId, focus: 'Keep B.');
          await before.agents.sendToChat(
            agent.chatId,
            'Mail.',
            caller: other.id,
          );
        });

        group(
          'when its compaction line comes, the server then restarts, and the agent then rests,',
          () {
            late List<String> typed;

            setUp(() async {
              await compactionLineOf(
                before,
                agent,
                path,
                at: DateTime.now().toUtc(),
                before: 40000,
                after: 8000,
              );
              // Its completion and its notes are written together.
              await until(
                () => !before.log.open.any((row) => row.chatId == agent.chatId),
              );
              await before.close();
              final after = await CompactionWorld.start(
                sessionBuilder,
                core: before.core,
                terminals: before.terminals,
              );
              await until(() => after.agents.agentOf(agent.chatId) != null);
              await after.status(agent.id, 'idle');
              await until(() => after.typedInto(agent.id).length > 2);
              typed = after.typedInto(agent.id);
            });

            test(
              'then the later ask\'s note goes in first, then the mail.',
              () {
                expect(typed, [
                  '/compact Keep A.',
                  noteOf(['Keep B.']),
                  'Mail.',
                ]);
              },
            );
          },
        );
      },
    );

    group(
      'Given a working Claude chat mailed "Mail.", and a stop that left a compaction an agent asked for with the focus "Keep A.", handed to hc with its handoff time unknown, holding the mail,',
      () {
        late CompactionWorld before;
        late AgentView agent;
        late String path;

        setUp(() async {
          before = await CompactionWorld.start(sessionBuilder);
          (agent, path) = await idleClaude(before);
          final other = await before.launch();
          await before.status(agent.id, 'working');
          final mail = await heldMail(before, agent, other, 'Mail.');
          await before.close();
          await leftByAStop(
            Compaction(
              chatId: agent.chatId,
              cause: CompactionCause.agent,
              at: DateTime.now().toUtc(),
              state: CompactionState.handing,
              key: 'a1b2c3d4e5f60718',
              command: '/compact Keep A.',
              foci: ['Keep A.'],
              typed: 1,
              asks: CompactionCause.agent,
              holdsFrom: mail,
            ),
          );
        });

        group(
          'when the server starts again, its context is read at 40,000 tokens and then at 8,000 with no compaction line, and the agent rests,',
          () {
            late List<String> typed;

            setUp(() async {
              final after = await CompactionWorld.start(
                sessionBuilder,
                core: before.core,
                terminals: before.terminals,
              );
              await until(
                () => after.list.rowOf(agent.chatId)?.contextTokens == 40000,
              );
              await appendLines(path, [
                claudeReply(
                  'r2',
                  'Summed up.',
                  DateTime.now().toUtc(),
                  tokens: 8000,
                ),
              ]);
              await until(
                () => after.list.rowOf(agent.chatId)?.contextTokens == 8000,
              );
              await after.status(agent.id, 'idle');
              await until(() => after.typedInto(agent.id).isNotEmpty);
              typed = after.typedInto(agent.id);
            });

            test(
              'then the drop, both its readings after the restart, completes it: the mail goes in, and no /compact again.',
              () {
                expect(typed, ['Mail.']);
              },
            );
          },
        );

        group(
          'when the server starts again with lost answers settling after 300 ms, and the agent rests with no evidence of it,',
          () {
            late List<String> typed;
            late bool held;

            setUp(() async {
              final after = await CompactionWorld.start(
                sessionBuilder,
                core: before.core,
                terminals: before.terminals,
                settleAfter: const Duration(milliseconds: 300),
              );
              await until(() => after.agents.agentOf(agent.chatId) != null);
              await after.status(agent.id, 'idle');
              await until(() => after.typedInto(agent.id).isNotEmpty);
              await until(() => after.agents.unansweredIn(agent.id) == 0);
              typed = after.typedInto(agent.id);
              held = after.agents.holdsForCompaction(agent.chatId);
            });

            test(
              'then, the wait over, it\'s asked again and typed again, with its focus.',
              () {
                expect(typed, ['/compact Keep A.']);
              },
            );

            test('then the mail still waits behind it.', () {
              expect(held, isTrue);
            });
          },
        );
      },
    );

    group(
      'Given a working Claude chat mailed "Mail.", and a stop that left two compactions asked by agents, with "Keep A." and then "Keep B.", the later holding the mail,',
      () {
        late CompactionWorld before;
        late AgentView agent;

        setUp(() async {
          before = await CompactionWorld.start(sessionBuilder);
          (agent, _) = await idleClaude(before);
          final other = await before.launch();
          await before.status(agent.id, 'working');
          final mail = await heldMail(before, agent, other, 'Mail.');
          await before.close();
          for (final (key, focus, from) in [
            ('0a0b0c0d0e0f0102', 'Keep A.', mail - 1),
            ('1a1b1c1d1e1f1112', 'Keep B.', mail),
          ]) {
            await leftByAStop(
              Compaction(
                chatId: agent.chatId,
                cause: CompactionCause.agent,
                at: DateTime.now().toUtc(),
                state: CompactionState.asked,
                key: key,
                foci: [focus],
                asks: CompactionCause.agent,
                holdsFrom: from,
              ),
            );
          }
        });

        group('when the server starts again and the agent rests,', () {
          late List<String> typed;
          late bool held;

          setUp(() async {
            final after = await CompactionWorld.start(
              sessionBuilder,
              core: before.core,
              terminals: before.terminals,
            );
            await until(() => after.agents.agentOf(agent.chatId) != null);
            await after.status(agent.id, 'idle');
            await until(() => after.typedInto(agent.id).isNotEmpty);
            await until(() => after.agents.unansweredIn(agent.id) == 0);
            typed = after.typedInto(agent.id);
            held = after.agents.holdsForCompaction(agent.chatId);
          });

          test(
            'then they fold into one, whose /compact takes both foci in order.',
            () {
              expect(typed, ['/compact Keep A. Keep B.']);
            },
          );

          test('then the mail still waits behind it.', () {
            expect(held, isTrue);
          });
        });
      },
    );

    group(
      'Given a working Claude chat mailed "Mail.", and a stop that left a compaction an agent asked for with "Keep F." and "Keep G.", frozen with the command "/compact Keep F.", holding the mail,',
      () {
        late CompactionWorld before;
        late AgentView agent;
        late String path;

        setUp(() async {
          before = await CompactionWorld.start(sessionBuilder);
          (agent, path) = await idleClaude(before);
          final other = await before.launch();
          await before.status(agent.id, 'working');
          final mail = await heldMail(before, agent, other, 'Mail.');
          await before.close();
          await leftByAStop(
            Compaction(
              chatId: agent.chatId,
              cause: CompactionCause.agent,
              at: DateTime.now().toUtc(),
              state: CompactionState.frozen,
              key: '2a2b2c2d2e2f2122',
              command: '/compact Keep F.',
              foci: ['Keep F.', 'Keep G.'],
              typed: 1,
              asks: CompactionCause.agent,
              holdsFrom: mail,
            ),
          );
        });

        group(
          'when the server starts again, the agent rests, and its compaction line then comes,',
          () {
            late List<String> beforeItsLine;
            late bool heldBeforeItsLine;
            late List<String> typed;

            setUp(() async {
              final after = await CompactionWorld.start(
                sessionBuilder,
                core: before.core,
                terminals: before.terminals,
              );
              await until(() => after.agents.agentOf(agent.chatId) != null);
              await after.status(agent.id, 'idle');
              await until(() => after.typedInto(agent.id).isNotEmpty);
              await until(() => after.agents.unansweredIn(agent.id) == 0);
              beforeItsLine = after.typedInto(agent.id);
              heldBeforeItsLine = after.agents.holdsForCompaction(
                agent.chatId,
              );
              await compactionLineOf(
                after,
                agent,
                path,
                at: DateTime.now().toUtc(),
                before: 40000,
                after: 8000,
              );
              await until(() => after.typedInto(agent.id).length > 2);
              typed = after.typedInto(agent.id);
            });

            test(
              'then it\'s handed to hc with exactly its written command.',
              () {
                expect(beforeItsLine, ['/compact Keep F.']);
              },
            );

            test('then the mail waits behind it till its line.', () {
              expect(heldBeforeItsLine, isTrue);
            });

            test(
              'then the focus its line didn\'t take goes in as a note, then the mail.',
              () {
                expect(typed, [
                  '/compact Keep F.',
                  noteOf(['Keep G.']),
                  'Mail.',
                ]);
              },
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
