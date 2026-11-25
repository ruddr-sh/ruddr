import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart';

/// An agent's own compaction (S165; `ruddr agent compact`): its `/compact`
/// goes in once its turn ends, with the focus it keeps, recorded first as
/// the agent's ask, and what comes for it after the ask goes in once that
/// compaction completed. A compaction's phase alone says whether it ended:
/// one ask joins it until it completed, and hc's answer settles its send
/// only.
void main() {
  withServerpod('An agent compacting itself', (sessionBuilder, endpoints) {
    /// Launches [kind] in [world] and labels its transcript, a scratch file
    /// of [lines]; returns the agent and the file's path.
    Future<(AgentView, String)> launchIn(
      CompactionWorld world,
      List<String> lines, {
      AgentKind kind = AgentKind.claude,
    }) async {
      final agent = await world.launch(kind: kind);
      final path = '${(await scratchFolder()).path}/transcript.jsonl';
      await writeLines(path, lines);
      await world.labelSession(agent.id, path);
      return (agent, path);
    }

    /// The server's records of `/compact`s sent to chat [chatId].
    Future<List<CompactionCause>> recordsOf(int chatId) async => [
      for (final row in await Compaction.db.find(
        sessionBuilder.build(),
        where: (t) => t.chatId.equals(chatId),
      ))
        row.cause,
    ];

    /// Ends [agent]'s turn in its transcript at [path] as Claude does, and
    /// has hc tell it idle.
    Future<void> endTurnOf(
      CompactionWorld world,
      AgentView agent,
      String path,
    ) async {
      final at = DateTime.now().toUtc();
      await appendLines(path, [
        claudeReply('r1', 'Written.', at, tokens: 40000),
        claudeTurnEnd('e1', at.add(const Duration(milliseconds: 1))),
      ]);
      await until(
        () => world.list.rowOf(agent.chatId)?.lastTurnEndedAt != null,
      );
      await world.status(agent.id, 'idle');
    }

    /// Writes [agent]'s compaction line in its transcript at [path], from
    /// [before] to [after] tokens, and waits for its row to read it.
    Future<void> compactionLineOf(
      CompactionWorld world,
      AgentView agent,
      String path, {
      required int before,
      required int after,
    }) async {
      final at = DateTime.now().toUtc();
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
      // Its record takes the line after the tail read it: no compaction
      // handed to hc before it is left open.
      await world.agents.until(
        agent.chatId,
        (record) => !record.compactions.any(
          (it) => it.open && (it.typedAt?.isBefore(at) ?? false),
        ),
      );
    }

    /// The lines of a Codex session that a prompt of yours began.
    List<String> codexBegun() {
      final at = DateTime.now().toUtc();
      return [
        codexSessionMeta('s168-codex', at),
        codexPrompt('p1', 'Write it.', at),
      ];
    }

    /// Writes Codex's compaction line in its transcript at [path].
    Future<void> codexLineAt(String path) => appendLines(path, [
      codexCompaction(
        'c${DateTime.now().microsecondsSinceEpoch}',
        DateTime.now().toUtc(),
      ),
    ]);

    /// Has hc type the first `/compact` into [agent], then drop its
    /// connection with no answer, as a lost answer (mechanics only).
    void losesFirstCompactAnswer(CompactionWorld world, AgentView agent) {
      final answer = world.core.onCall;
      var lost = false;
      world.core.onCall = (method, params) {
        if (method == 'terminal.send' &&
            params['terminal'] == agent.id &&
            '${params['text']}'.startsWith('/compact') &&
            !lost) {
          lost = true;
          answer(method, params);
          world.core.subscribers.single.drop();
          return FakeHcCore.noReply;
        }
        return answer(method, params);
      };
    }

    group('Given a working Claude chat, in a turn of yours,', () {
      late CompactionWorld world;
      late AgentView agent;
      late String path;

      setUp(() async {
        world = await CompactionWorld.start(sessionBuilder);
        (agent, path) = await launchIn(world, [
          claudePrompt('p1', 'Write it.', DateTime.now().toUtc()),
        ]);
        await world.status(agent.id, 'working');
      });

      group(
        'when its coordinator compacts it with the focus "S165 in hand." and "Next: compactions.dart." on two lines, and its turn then ends,',
        () {
          late List<String> typed;
          late List<CompactionCause> recordedFirst;

          setUp(() async {
            final answer = world.core.onCall;
            world.core.onCall = (method, params) async {
              if (method == 'terminal.send' &&
                  '${params['text']}'.startsWith('/compact')) {
                recordedFirst = await recordsOf(agent.chatId);
              }
              return answer(method, params);
            };
            await world.compactor.compactMember(
              agent.chatId,
              focus: 'S165 in hand.\nNext: compactions.dart.',
            );
            await endTurnOf(world, agent, path);
            await until(() => world.typedInto(agent.id).isNotEmpty);
            typed = world.typedInto(agent.id);
          });

          test(
            'then /compact goes in with the focus as its instructions, on one line.',
            () {
              expect(typed, ['/compact S165 in hand. Next: compactions.dart.']);
            },
          );

          test(
            'then the server recorded it as the agent\'s ask before it went in.',
            () {
              expect(recordedFirst, [CompactionCause.agent]);
            },
          );
        },
      );

      group(
        'when its coordinator compacts it, another agent then sends it "Mail.", its turn then ends, and its compaction line then comes, from 40,000 tokens to 8,000,',
        () {
          late List<String> beforeItsEnd;
          late List<String> beforeItsLine;
          late List<String> typed;

          setUp(() async {
            final other = await world.launch();
            await world.compactor.compactMember(agent.chatId);
            await world.agents.sendToChat(
              agent.chatId,
              'Mail.',
              caller: other.id,
            );
            beforeItsEnd = world.typedInto(agent.id);
            await endTurnOf(world, agent, path);
            await until(() => world.typedInto(agent.id).isNotEmpty);
            await until(() => world.agents.unansweredIn(agent.id) == 0);
            beforeItsLine = world.typedInto(agent.id);
            await compactionLineOf(
              world,
              agent,
              path,
              before: 40000,
              after: 8000,
            );
            await until(() => world.typedInto(agent.id).length > 1);
            typed = world.typedInto(agent.id);
          });

          test('then the mail waits while its turn runs.', () {
            expect(beforeItsEnd, isEmpty);
          });

          test('then the mail waits while its compaction runs.', () {
            expect(beforeItsLine, ['/compact']);
          });

          test('then the mail goes in after /compact.', () {
            expect(typed, ['/compact', 'Mail.']);
          });
        },
      );
    });

    group(
      'Given an idle Claude chat whose last turn ended, at a context of 40,000 tokens,',
      () {
        late CompactionWorld world;
        late AgentView agent;
        late String path;

        setUp(() async {
          world = await CompactionWorld.start(sessionBuilder);
          final end = DateTime.now().toUtc();
          (agent, path) = await launchIn(world, [
            claudePrompt('p1', 'Write it.', end),
            claudeReply('r1', 'Written.', end, tokens: 40000),
            claudeTurnEnd('e1', end),
          ]);
          await world.status(agent.id, 'idle');
          await until(
            () => world.list.rowOf(agent.chatId)?.lastTurnEndedAt != null,
          );
        });

        test(
          'when its coordinator compacts it and its compaction line then comes, '
          'then that line is the agent\'s ask, with the context before and after it.',
          () async {
            await world.compactor.compactMember(agent.chatId);
            await until(() => world.typedInto(agent.id).isNotEmpty);
            await appendLines(path, [
              claudeCompaction(
                'c1',
                DateTime.now().toUtc(),
                trigger: 'manual',
                before: 40000,
                after: 8000,
              ),
            ]);
            await until(
              () => world.list.rowOf(agent.chatId)?.contextTokens == 8000,
            );
            final lines = [
              for (final item in (await world.streams.page(agent.chatId)).items)
                if (item.kind == ChatItemKind.compaction)
                  (item.compactionCause, item.contextBefore, item.contextAfter),
            ];

            expect(lines, [(CompactionCause.agent, 40000, 8000)]);
          },
        );
      },
    );

    group('Given a working Codex chat,', () {
      late CompactionWorld world;
      late AgentView agent;
      late String path;

      setUp(() async {
        world = await CompactionWorld.start(sessionBuilder);
        (agent, path) = await launchIn(
          world,
          codexBegun(),
          kind: AgentKind.codex,
        );
        await world.status(agent.id, 'working');
      });

      group(
        'when its coordinator compacts it with the focus "S165 in hand." and "Next: compactions.dart." on two lines, another agent then sends it "Mail.", it then rests, and its compaction line then comes,',
        () {
          late List<String> typed;

          setUp(() async {
            final other = await world.launch();
            await world.compactor.compactMember(
              agent.chatId,
              focus: 'S165 in hand.\nNext: compactions.dart.',
            );
            await world.agents.sendToChat(
              agent.chatId,
              'Mail.',
              caller: other.id,
            );
            await world.status(agent.id, 'idle');
            await until(() => world.typedInto(agent.id).isNotEmpty);
            await codexLineAt(path);
            await until(() => world.typedInto(agent.id).length > 2);
            typed = world.typedInto(agent.id);
          });

          test(
            'then a bare /compact goes in, then the focus as a <ruddr-watch> note, then the mail.',
            () {
              expect(typed, [
                '/compact',
                '<ruddr-watch>\n'
                    'compacted as asked, to carry on from this focus:\n'
                    'S165 in hand.\n'
                    'Next: compactions.dart.\n'
                    '</ruddr-watch>',
                'Mail.',
              ]);
            },
          );
        },
      );
    });

    group(
      'Given a working Codex chat, and an hc that refuses its first note of a focus as unavailable for now,',
      () {
        late CompactionWorld world;
        late AgentView agent;
        late String path;
        late List<String> taken;

        setUp(() async {
          world = await CompactionWorld.start(sessionBuilder);
          (agent, path) = await launchIn(
            world,
            codexBegun(),
            kind: AgentKind.codex,
          );
          await world.status(agent.id, 'working');
          taken = [];
          var refused = false;
          final answer = world.core.onCall;
          world.core.onCall = (method, params) async {
            if (method != 'terminal.send' || params['terminal'] != agent.id) {
              return answer(method, params);
            }
            final text = params['text']! as String;
            if (text.startsWith('<ruddr-watch>\ncompacted as asked') &&
                !refused) {
              refused = true;
              throw FakeHcError('unavailable', 'Synthetic refusal for now');
            }
            final result = await Future.sync(() => answer(method, params));
            taken.add(text);
            return result;
          };
        });

        group(
          'when its coordinator compacts it with the focus "Keep the pending review.", another agent then sends it "Mail.", it then rests, and its compaction line then comes,',
          () {
            setUp(() async {
              final other = await world.launch();
              await world.compactor.compactMember(
                agent.chatId,
                focus: 'Keep the pending review.',
              );
              await world.agents.sendToChat(
                agent.chatId,
                'Mail.',
                caller: other.id,
              );
              await world.status(agent.id, 'idle');
              await until(() => taken.isNotEmpty);
              await codexLineAt(path);
              await until(() => taken.contains('Mail.'));
            });

            test(
              'then hc takes the bare /compact, then the focus\'s note, tried again, then the mail.',
              () {
                expect(taken, [
                  '/compact',
                  '<ruddr-watch>\n'
                      'compacted as asked, to carry on from this focus:\n'
                      'Keep the pending review.\n'
                      '</ruddr-watch>',
                  'Mail.',
                ]);
              },
            );
          },
        );
      },
    );

    group(
      'Given a working Claude chat, in a turn of yours,',
      () {
        late CompactionWorld world;
        late AgentView agent;
        late String path;

        setUp(() async {
          world = await CompactionWorld.start(sessionBuilder);
          (agent, path) = await launchIn(world, [
            claudePrompt('p1', 'Write it.', DateTime.now().toUtc()),
          ]);
          await world.status(agent.id, 'working');
        });

        test(
          'when its coordinator compacts it with the focus "Keep S165.", again with "Keep S166.", and its turn then ends, '
          'then one /compact goes in, with both foci on one line.',
          () async {
            await world.compactor.compactMember(
              agent.chatId,
              focus: 'Keep S165.',
            );
            await world.compactor.compactMember(
              agent.chatId,
              focus: 'Keep S166.',
            );
            await endTurnOf(world, agent, path);
            await until(() => world.typedInto(agent.id).isNotEmpty);

            expect(world.typedInto(agent.id), [
              '/compact Keep S165. Keep S166.',
            ]);
          },
        );
      },
    );

    group(
      'Given an idle Claude chat whose last turn ended, and an hc that holds its answers,',
      () {
        late CompactionWorld world;
        late AgentView agent;
        late String path;
        late Completer<void> answers;

        setUp(() async {
          world = await CompactionWorld.start(sessionBuilder);
          final end = DateTime.now().toUtc();
          (agent, path) = await launchIn(world, [
            claudePrompt('p1', 'Write it.', end),
            claudeReply('r1', 'Written.', end, tokens: 40000),
            claudeTurnEnd('e1', end),
          ]);
          await world.status(agent.id, 'idle');
          await until(
            () => world.list.rowOf(agent.chatId)?.lastTurnEndedAt != null,
          );
          answers = Completer<void>();
          addTearDown(() {
            if (!answers.isCompleted) answers.complete();
          });
          world.holdSends(answers.future);
        });

        test(
          'when its coordinator compacts it with the focus "Keep S165.", compacts it again with "Keep S166." as that /compact waits for hc\'s answer, hc then answers, and its compaction line then comes, from 40,000 tokens to 8,000, '
          'then the one /compact answers both, the later focus typed right after it as a note.',
          () async {
            await world.compactor.compactMember(
              agent.chatId,
              focus: 'Keep S165.',
            );
            await until(() => world.typedInto(agent.id).isNotEmpty);
            await world.compactor.compactMember(
              agent.chatId,
              focus: 'Keep S166.',
            );
            answers.complete();
            await until(() => world.agents.unansweredIn(agent.id) == 0);
            await compactionLineOf(
              world,
              agent,
              path,
              before: 40000,
              after: 8000,
            );
            await until(() => world.typedInto(agent.id).length > 1);

            expect(world.typedInto(agent.id), [
              '/compact Keep S165.',
              '<ruddr-watch>\n'
                  'compacted as asked, to carry on from this focus:\n'
                  'Keep S166.\n'
                  '</ruddr-watch>',
            ]);
          },
        );
      },
    );

    group(
      'Given an idle Claude chat whose last turn ended, asked to compact with the focus "Keep S165.", its /compact gone in and its compaction under way,',
      () {
        late CompactionWorld world;
        late AgentView agent;
        late String path;

        setUp(() async {
          world = await CompactionWorld.start(sessionBuilder);
          final end = DateTime.now().toUtc();
          (agent, path) = await launchIn(world, [
            claudePrompt('p1', 'Write it.', end),
            claudeReply('r1', 'Written.', end, tokens: 40000),
            claudeTurnEnd('e1', end),
          ]);
          await world.status(agent.id, 'idle');
          await until(
            () => world.list.rowOf(agent.chatId)?.lastTurnEndedAt != null,
          );
          await world.compactor.compactMember(
            agent.chatId,
            focus: 'Keep S165.',
          );
          await until(() => world.typedInto(agent.id).isNotEmpty);
          await world.status(agent.id, 'working');
        });

        test(
          'when its coordinator compacts it again with the focus "Keep S166." and its compaction line then comes, '
          'then no second /compact goes in, and the later focus goes in as a note.',
          () async {
            await world.compactor.compactMember(
              agent.chatId,
              focus: 'Keep S166.',
            );
            await compactionLineOf(
              world,
              agent,
              path,
              before: 40000,
              after: 8000,
            );
            await until(() => world.typedInto(agent.id).length > 1);

            expect(world.typedInto(agent.id), [
              '/compact Keep S165.',
              '<ruddr-watch>\n'
                  'compacted as asked, to carry on from this focus:\n'
                  'Keep S166.\n'
                  '</ruddr-watch>',
            ]);
          },
        );
      },
    );

    group('Given a working Codex chat,', () {
      late CompactionWorld world;
      late AgentView agent;
      late String path;

      setUp(() async {
        world = await CompactionWorld.start(sessionBuilder);
        (agent, path) = await launchIn(
          world,
          codexBegun(),
          kind: AgentKind.codex,
        );
        await world.status(agent.id, 'working');
      });

      test(
        'when its coordinator compacts it with the focus "Keep S165.", again with "Keep S166.", it then rests, and its compaction line then comes, '
        'then a bare /compact goes in, then both foci in one note.',
        () async {
          await world.compactor.compactMember(
            agent.chatId,
            focus: 'Keep S165.',
          );
          await world.compactor.compactMember(
            agent.chatId,
            focus: 'Keep S166.',
          );
          await world.status(agent.id, 'idle');
          await until(() => world.typedInto(agent.id).isNotEmpty);
          await codexLineAt(path);
          await until(() => world.typedInto(agent.id).length > 1);

          expect(world.typedInto(agent.id), [
            '/compact',
            '<ruddr-watch>\n'
                'compacted as asked, to carry on from this focus:\n'
                'Keep S165.\n'
                'Keep S166.\n'
                '</ruddr-watch>',
          ]);
        },
      );
    });

    group(
      'Given an idle Claude chat whose last turn ended, at a context of 40,000 tokens, asked to compact with the focus "First.", its /compact typed and hc\'s answer to it held,',
      () {
        late CompactionWorld world;
        late AgentView agent;
        late String path;
        late Completer<void> answer;

        setUp(() async {
          world = await CompactionWorld.start(sessionBuilder);
          final end = DateTime.now().toUtc();
          (agent, path) = await launchIn(world, [
            claudePrompt('p1', 'Write it.', end),
            claudeReply('r1', 'Written.', end, tokens: 40000),
            claudeTurnEnd('e1', end),
          ]);
          await world.status(agent.id, 'idle');
          await until(
            () => world.list.rowOf(agent.chatId)?.lastTurnEndedAt != null,
          );
          answer = Completer<void>();
          addTearDown(() {
            if (!answer.isCompleted) answer.complete();
          });
          world.holdSends(answer.future);
          await world.compactor.compactMember(agent.chatId, focus: 'First.');
          await until(() => world.typedInto(agent.id).isNotEmpty);
        });

        group(
          'when its compaction line comes, to 8,000 tokens, before hc answers, hc then answers, and its coordinator compacts it again with the focus "Second.",',
          () {
            late DateTime? compactingAfterAnswer;
            late List<String> typed;

            setUp(() async {
              await compactionLineOf(
                world,
                agent,
                path,
                before: 40000,
                after: 8000,
              );
              answer.complete();
              await until(() => world.agents.unansweredIn(agent.id) == 0);
              // Its row reads its record, which takes the line and the
              // answer after the tail and the lane told them.
              await world.agents.until(
                agent.chatId,
                (record) => record.asks.every((it) => !it.open),
              );
              compactingAfterAnswer = world.list
                  .rowOf(agent.chatId)
                  ?.compactingSince;
              await world.compactor.compactMember(
                agent.chatId,
                focus: 'Second.',
              );
              await until(() => world.typedInto(agent.id).length > 1);
              typed = world.typedInto(agent.id);
            });

            test(
              'then its row says no compaction is under way once hc answered.',
              () {
                expect(compactingAfterAnswer, isNull);
              },
            );

            test('then the later ask starts a compaction of its own.', () {
              expect(typed, ['/compact First.', '/compact Second.']);
            });
          },
        );

        group(
          'when hc answers, its compaction line then comes, to 8,000 tokens, and its coordinator compacts it again with the focus "Second.",',
          () {
            late List<String> typed;

            setUp(() async {
              answer.complete();
              await until(() => world.agents.unansweredIn(agent.id) == 0);
              await compactionLineOf(
                world,
                agent,
                path,
                before: 40000,
                after: 8000,
              );
              await world.compactor.compactMember(
                agent.chatId,
                focus: 'Second.',
              );
              await until(() => world.typedInto(agent.id).length > 1);
              typed = world.typedInto(agent.id);
            });

            test('then the later ask starts a compaction of its own.', () {
              expect(typed, ['/compact First.', '/compact Second.']);
            });
          },
        );

        group(
          'when its compaction line comes, to 8,000 tokens, its coordinator compacts it again with the focus "Second.", and hc then answers the first /compact,',
          () {
            late List<String> typed;

            setUp(() async {
              await compactionLineOf(
                world,
                agent,
                path,
                before: 40000,
                after: 8000,
              );
              await world.compactor.compactMember(
                agent.chatId,
                focus: 'Second.',
              );
              answer.complete();
              await until(() => world.typedInto(agent.id).length > 1);
              await until(() => world.agents.unansweredIn(agent.id) == 0);
              typed = world.typedInto(agent.id);
            });

            test(
              'then the ask after its completion gets its own compaction.',
              () {
                expect(typed, ['/compact First.', '/compact Second.']);
              },
            );
          },
        );

        group(
          'when its compaction line comes, to 8,000 tokens, its coordinator compacts it again with the focus "Second.", another agent then sends it "Mail.", and hc then answers the first /compact,',
          () {
            late List<String> beforeItsLine;
            late bool heldBeforeItsLine;
            late List<String> typed;

            setUp(() async {
              final other = await world.launch();
              await compactionLineOf(
                world,
                agent,
                path,
                before: 40000,
                after: 8000,
              );
              await world.compactor.compactMember(
                agent.chatId,
                focus: 'Second.',
              );
              await world.agents.sendToChat(
                agent.chatId,
                'Mail.',
                caller: other.id,
              );
              answer.complete();
              await until(() => world.typedInto(agent.id).length > 1);
              await until(() => world.agents.unansweredIn(agent.id) == 0);
              beforeItsLine = world.typedInto(agent.id);
              heldBeforeItsLine = world.compactor.holds(agent.chatId);
              await compactionLineOf(
                world,
                agent,
                path,
                before: 8000,
                after: 3000,
              );
              await until(() => world.typedInto(agent.id).length > 2);
              typed = world.typedInto(agent.id);
            });

            test(
              'then the first one\'s late answer lets nothing in: the mail waits behind the later compaction.',
              () {
                expect(beforeItsLine, ['/compact First.', '/compact Second.']);
                expect(heldBeforeItsLine, isTrue);
              },
            );

            test(
              'then the mail goes in once the later compaction\'s line comes.',
              () {
                expect(typed, ['/compact First.', '/compact Second.', 'Mail.']);
              },
            );
          },
        );
      },
    );

    group(
      'Given an idle Claude chat whose last turn ended, at a context of 40,000 tokens, and an hc that types its first /compact and loses its answer,',
      () {
        late CompactionWorld world;
        late AgentView agent;
        late String path;
        late AgentView other;

        setUp(() async {
          world = await CompactionWorld.start(sessionBuilder);
          final end = DateTime.now().toUtc();
          (agent, path) = await launchIn(world, [
            claudePrompt('p1', 'Write it.', end),
            claudeReply('r1', 'Written.', end, tokens: 40000),
            claudeTurnEnd('e1', end),
          ]);
          other = await world.launch();
          await world.status(agent.id, 'idle');
          await until(
            () => world.list.rowOf(agent.chatId)?.lastTurnEndedAt != null,
          );
          losesFirstCompactAnswer(world, agent);
        });

        group(
          'when its coordinator compacts it with the focus "Keep the review.", another agent then sends it "Mail.", the server is back with hc, and its compaction line then comes, to 8,000 tokens,',
          () {
            late DateTime? compactingAfterItsLine;
            late List<String> typed;

            setUp(() async {
              await world.compactor.compactMember(
                agent.chatId,
                focus: 'Keep the review.',
              );
              await world.agents.sendToChat(
                agent.chatId,
                'Mail.',
                caller: other.id,
              );
              await until(() => world.typedInto(agent.id).isNotEmpty);
              await until(
                () =>
                    world.core.connections >= 2 &&
                    world.agents.gateway.connected,
              );
              await compactionLineOf(
                world,
                agent,
                path,
                before: 40000,
                after: 8000,
              );
              compactingAfterItsLine = world.list
                  .rowOf(agent.chatId)
                  ?.compactingSince;
              await until(() => world.typedInto(agent.id).length > 1);
              typed = world.typedInto(agent.id);
            });

            test('then its row no longer says it compacts.', () {
              expect(compactingAfterItsLine, isNull);
            });

            test(
              'then the line completes it, and the mail goes in after /compact.',
              () {
                expect(typed, ['/compact Keep the review.', 'Mail.']);
              },
            );
          },
        );
      },
    );

    group(
      'Given an idle Claude chat whose last turn ended, a lane whose lost answers settle after 300 ms, and an hc that types its first /compact and loses its answer,',
      () {
        late CompactionWorld world;
        late AgentView agent;
        late AgentView other;

        setUp(() async {
          world = await CompactionWorld.start(
            sessionBuilder,
            settleAfter: const Duration(milliseconds: 300),
          );
          final end = DateTime.now().toUtc();
          (agent, _) = await launchIn(world, [
            claudePrompt('p1', 'Write it.', end),
            claudeReply('r1', 'Written.', end, tokens: 40000),
            claudeTurnEnd('e1', end),
          ]);
          other = await world.launch();
          await world.status(agent.id, 'idle');
          await until(
            () => world.list.rowOf(agent.chatId)?.lastTurnEndedAt != null,
          );
          losesFirstCompactAnswer(world, agent);
        });

        group(
          'when its coordinator compacts it with the focus "Keep the review.", another agent then sends it "Mail.", and no sign of its compaction comes as the lost answer settles,',
          () {
            late bool heldAsItSettles;
            late List<String> typed;

            setUp(() async {
              await world.compactor.compactMember(
                agent.chatId,
                focus: 'Keep the review.',
              );
              await world.agents.sendToChat(
                agent.chatId,
                'Mail.',
                caller: other.id,
              );
              await until(() => world.typedInto(agent.id).length > 1);
              await until(() => world.agents.unansweredIn(agent.id) == 0);
              heldAsItSettles = world.compactor.holds(agent.chatId);
              typed = world.typedInto(agent.id);
            });

            test('then the mail still waits behind its compaction.', () {
              expect(heldAsItSettles, isTrue);
            });

            test(
              'then its /compact goes in again, with its focus, ahead of the mail.',
              () {
                expect(typed, [
                  '/compact Keep the review.',
                  '/compact Keep the review.',
                ]);
              },
            );
          },
        );
      },
    );

    group(
      'Given an idle Claude chat whose last turn ended, at a context of 40,000 tokens, a lane whose lost answers settle after one second, and an hc that types its first /compact and loses its answer,',
      () {
        late CompactionWorld world;
        late AgentView agent;
        late String path;

        setUp(() async {
          world = await CompactionWorld.start(
            sessionBuilder,
            settleAfter: const Duration(seconds: 1),
          );
          final end = DateTime.now().toUtc();
          (agent, path) = await launchIn(world, [
            claudePrompt('p1', 'Write it.', end),
            claudeReply('r1', 'Written.', end, tokens: 40000),
            claudeTurnEnd('e1', end),
          ]);
          await world.status(agent.id, 'idle');
          await until(
            () => world.list.rowOf(agent.chatId)?.lastTurnEndedAt != null,
          );
          losesFirstCompactAnswer(world, agent);
        });

        group(
          'when its coordinator compacts it with the focus "A.", you compact it once the server is back with hc, the lost answer then settles with no evidence and its /compact goes in again, and a compaction line then comes, to 8,000 tokens,',
          () {
            late List<String> typed;
            late bool heldAfterTheLine;

            setUp(() async {
              await world.compactor.compactMember(agent.chatId, focus: 'A.');
              await until(
                () => world.logLines.any(
                  (line) => line.startsWith(
                    'could not compact chat ${agent.chatId}',
                  ),
                ),
              );
              await until(
                () =>
                    world.agents.gateway.connected &&
                    world.agents.unansweredIn(agent.id) == 0,
              );
              await world.compactor.compact(agent.chatId);
              await until(() => world.typedInto(agent.id).length == 2);
              await until(() => world.agents.unansweredIn(agent.id) == 0);
              typed = world.typedInto(agent.id);
              await compactionLineOf(
                world,
                agent,
                path,
                before: 40000,
                after: 8000,
              );
              heldAfterTheLine = world.compactor.holds(
                agent.chatId,
              );
            });

            test(
              'then the agent\'s /compact goes in, then again once its lost answer settled, yours folded into it.',
              () {
                expect(typed, ['/compact A.', '/compact A.']);
              },
            );

            test(
              'then the line completes the agent\'s, the last handed to hc, which lets go what it held.',
              () {
                expect(heldAfterTheLine, isFalse);
              },
            );
          },
        );
      },
    );

    group(
      'Given an idle Claude chat whose last turn ended, at a context of 40,000 tokens, and a compactor on a clock the test moves,',
      () {
        late CompactionWorld world;
        late AgentView agent;
        late String path;
        late DateTime clock;

        setUp(() async {
          clock = DateTime.now().toUtc();
          world = await CompactionWorld.start(sessionBuilder, now: () => clock);
          (agent, path) = await launchIn(world, [
            claudePrompt('p1', 'Write it.', clock),
            claudeReply('r1', 'Written.', clock, tokens: 40000),
            claudeTurnEnd('e1', clock),
          ]);
          await world.status(agent.id, 'idle');
          await until(
            () => world.list.rowOf(agent.chatId)?.lastTurnEndedAt != null,
          );
        });

        group(
          'when its coordinator compacts it with the focus "First.", its frozen record\'s write waits, it compacts it again with "Second." meanwhile, the write then goes on, and its compaction line then comes, to 8,000 tokens,',
          () {
            late List<String> beforeItsLine;
            late List<String> typed;

            setUp(() async {
              final release = Completer<void>();
              addTearDown(() {
                if (!release.isCompleted) release.complete();
              });
              // Its row's write, as its /compact is handed to hc, waits.
              final waits = world.holdLogWrite(release.future);
              final first = world.compactor.compactMember(
                agent.chatId,
                focus: 'First.',
              );
              await waits;
              final second = world.compactor.compactMember(
                agent.chatId,
                focus: 'Second.',
              );
              release.complete();
              await first;
              await second;
              await until(() => world.typedInto(agent.id).isNotEmpty);
              await until(() => world.agents.unansweredIn(agent.id) == 0);
              beforeItsLine = world.typedInto(agent.id);
              await compactionLineOf(
                world,
                agent,
                path,
                before: 40000,
                after: 8000,
              );
              await until(() => world.typedInto(agent.id).length > 1);
              typed = world.typedInto(agent.id);
            });

            test(
              'then its /compact takes only the focus asked before its freeze.',
              () {
                expect(beforeItsLine, ['/compact First.']);
              },
            );

            test(
              'then the later ask, its own record, is answered by it: its focus goes in as a note once it completed.',
              () {
                expect(typed, [
                  '/compact First.',
                  '<ruddr-watch>\n'
                      'compacted as asked, to carry on from this focus:\n'
                      'Second.\n'
                      '</ruddr-watch>',
                ]);
              },
            );
          },
        );

        group(
          'when you compact it, its frozen record\'s write waits, its coordinator compacts it with the focus "Keep the review." meanwhile, the write then goes on, and its compaction line then comes, to 8,000 tokens,',
          () {
            late List<String> beforeItsLine;
            late List<String> typed;
            late List<CompactionCause?> causes;

            setUp(() async {
              final release = Completer<void>();
              addTearDown(() {
                if (!release.isCompleted) release.complete();
              });
              // Your /compact's row's write, as it's handed to hc, waits.
              final waits = world.holdLogWrite(release.future);
              final yours = world.compactor.compact(agent.chatId);
              await waits;
              final asked = world.compactor.compactMember(
                agent.chatId,
                focus: 'Keep the review.',
              );
              release.complete();
              await yours;
              await asked;
              await until(() => world.typedInto(agent.id).isNotEmpty);
              await until(() => world.agents.unansweredIn(agent.id) == 0);
              beforeItsLine = world.typedInto(agent.id);
              await compactionLineOf(
                world,
                agent,
                path,
                before: 40000,
                after: 8000,
              );
              await until(() => world.typedInto(agent.id).length > 1);
              typed = world.typedInto(agent.id);
              causes = [
                for (final item in (await world.streams.page(
                  agent.chatId,
                )).items)
                  if (item.kind == ChatItemKind.compaction)
                    item.compactionCause,
              ];
            });

            test('then your /compact goes in bare, as frozen.', () {
              expect(beforeItsLine, ['/compact']);
            });

            test('then its line keeps the cause frozen with it, yours.', () {
              expect(causes, [CompactionCause.you]);
            });

            test(
              'then the agent\'s later ask is answered by it: its focus goes in as a note once it completed.',
              () {
                expect(typed, [
                  '/compact',
                  '<ruddr-watch>\n'
                      'compacted as asked, to carry on from this focus:\n'
                      'Keep the review.\n'
                      '</ruddr-watch>',
                ]);
              },
            );
          },
        );

        group(
          'when its coordinator compacts it with the focus "A.", its compaction line comes, to 20,000 tokens, it compacts it again with "B.", B.\'s frozen record\'s write waits, a compaction line is written at a time before B.\'s /compact reaches hc, and comes, to 8,000 tokens, after it went in,',
          () {
            late List<String> typed;
            late bool compactingAfterTheLine;
            late bool heldAfterTheLine;

            setUp(() async {
              await world.compactor.compactMember(agent.chatId, focus: 'A.');
              await until(() => world.typedInto(agent.id).isNotEmpty);
              await until(() => world.agents.unansweredIn(agent.id) == 0);
              await compactionLineOf(
                world,
                agent,
                path,
                before: 40000,
                after: 20000,
              );
              await until(() => !world.compactor.going(agent.chatId));
              clock = clock.add(const Duration(seconds: 1));
              final release = Completer<void>();
              addTearDown(() {
                if (!release.isCompleted) release.complete();
              });
              // B.'s row's write, as its /compact is handed to hc, waits.
              final waits = world.holdLogWrite(release.future);
              final asked = world.compactor.compactMember(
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
              await appendLines(path, [
                claudeCompaction(
                  'c1',
                  lineAt,
                  trigger: 'manual',
                  before: 40000,
                  after: 8000,
                ),
              ]);
              await until(
                () => world.list.rowOf(agent.chatId)?.contextTokens == 8000,
              );
              typed = world.typedInto(agent.id);
              compactingAfterTheLine = world.compactor.going(agent.chatId);
              heldAfterTheLine = world.compactor.holds(agent.chatId);
            });

            test('then both /compacts go in, each with its focus.', () {
              expect(typed, ['/compact A.', '/compact B.']);
            });

            test(
              'then the line, older than B.\'s handoff, leaves B. under way, holding what comes for its agent.',
              () {
                expect(compactingAfterTheLine, isTrue);
                expect(heldAfterTheLine, isTrue);
              },
            );
          },
        );
      },
    );

    group(
      'Given an idle Claude chat whose last turn ended, at a context of 40,000 tokens,',
      () {
        late CompactionWorld world;
        late AgentView agent;
        late String path;
        late AgentView other;

        setUp(() async {
          world = await CompactionWorld.start(sessionBuilder);
          final end = DateTime.now().toUtc();
          (agent, path) = await launchIn(world, [
            claudePrompt('p1', 'Write it.', end),
            claudeReply('r1', 'Written.', end, tokens: 40000),
            claudeTurnEnd('e1', end),
          ]);
          other = await world.launch();
          await world.status(agent.id, 'idle');
          await until(
            () => world.list.rowOf(agent.chatId)?.lastTurnEndedAt != null,
          );
        });

        group(
          'when you compact it, another agent sends it "Mail." before its /compact reaches hc, and the mail\'s turn then ends,',
          () {
            late List<DateTime?> compactingBeforeItsEnd;
            late List<String> typedBeforeItsEnd;
            late List<String> typed;

            setUp(() async {
              final told = <DateTime?>[];
              final changes = world.list.changes.listen((event) {
                if (event.row case final row? when row.chatId == agent.chatId) {
                  told.add(row.compactingSince);
                }
              });
              addTearDown(changes.cancel);
              // Its /compact's row's write, as it's handed to hc, waits
              // till the mail went in (S168: the order the scenario names).
              final release = Completer<void>();
              addTearDown(() {
                if (!release.isCompleted) release.complete();
              });
              final waits = world.holdLogWrite(release.future);
              await world.compactor.compact(agent.chatId);
              await waits;
              await world.agents.sendToChat(
                agent.chatId,
                'Mail.',
                caller: other.id,
              );
              await until(() => world.typedInto(agent.id).isNotEmpty);
              release.complete();
              await until(() => world.agents.unansweredIn(agent.id) == 0);
              compactingBeforeItsEnd = told.whereType<DateTime>().toList();
              typedBeforeItsEnd = world.typedInto(agent.id);
              await endTurnOf(world, agent, path);
              await until(() => world.typedInto(agent.id).length > 1);
              typed = world.typedInto(agent.id);
            });

            test(
              'then its row never says it compacts while the mail\'s turn runs.',
              () {
                expect(compactingBeforeItsEnd, isEmpty);
              },
            );

            test('then only the mail goes in while its turn runs.', () {
              expect(typedBeforeItsEnd, ['Mail.']);
            });

            test('then its /compact goes in once that turn ended.', () {
              expect(typed, ['Mail.', '/compact']);
            });
          },
        );

        group(
          'when its coordinator compacts it with the focus "Keep the review.", another agent then sends it "Mail.", its context is read at 40,000 tokens after its /compact went in, and then at 8,000, with no compaction line,',
          () {
            late DateTime? compactingAfterTheDrop;
            late List<String> typed;

            setUp(() async {
              await world.compactor.compactMember(
                agent.chatId,
                focus: 'Keep the review.',
              );
              await world.agents.sendToChat(
                agent.chatId,
                'Mail.',
                caller: other.id,
              );
              await until(() => world.typedInto(agent.id).isNotEmpty);
              await until(() => world.agents.unansweredIn(agent.id) == 0);
              final at = DateTime.now().toUtc();
              await appendLines(path, [
                claudeReply('r2', 'Summing up.', at, tokens: 40000),
              ]);
              await until(
                () =>
                    world.list.rowOf(agent.chatId)?.latestMessage ==
                    'Summing up.',
              );
              await appendLines(path, [
                claudeReply(
                  'r3',
                  'Summed up.',
                  at.add(const Duration(milliseconds: 1)),
                  tokens: 8000,
                ),
              ]);
              await until(
                () => world.list.rowOf(agent.chatId)?.contextTokens == 8000,
              );
              // Its record takes the drop after its row reads it (S168).
              await world.agents.until(
                agent.chatId,
                (record) => !record.compactions.any((it) => it.open),
              );
              compactingAfterTheDrop = world.list
                  .rowOf(agent.chatId)
                  ?.compactingSince;
              await until(() => world.typedInto(agent.id).length > 1);
              typed = world.typedInto(agent.id);
            });

            test('then its row no longer says it compacts.', () {
              expect(compactingAfterTheDrop, isNull);
            });

            test(
              'then the drop completes it, and the mail goes in after /compact.',
              () {
                expect(typed, ['/compact Keep the review.', 'Mail.']);
              },
            );
          },
        );

        group(
          'when its coordinator compacts it with the focus "Keep the review.", another agent then sends it "Mail.", and its context is next read at 8,000 tokens, with no compaction line,',
          () {
            late DateTime? compactingAfterTheDrop;
            late bool heldAfterTheDrop;

            setUp(() async {
              await world.compactor.compactMember(
                agent.chatId,
                focus: 'Keep the review.',
              );
              await world.agents.sendToChat(
                agent.chatId,
                'Mail.',
                caller: other.id,
              );
              await until(() => world.typedInto(agent.id).isNotEmpty);
              await until(() => world.agents.unansweredIn(agent.id) == 0);
              await appendLines(path, [
                claudeReply(
                  'r2',
                  'Summed up.',
                  DateTime.now().toUtc(),
                  tokens: 8000,
                ),
              ]);
              await until(
                () => world.list.rowOf(agent.chatId)?.contextTokens == 8000,
              );
              compactingAfterTheDrop = world.list
                  .rowOf(agent.chatId)
                  ?.compactingSince;
              heldAfterTheDrop = world.compactor.holds(agent.chatId);
            });

            test(
              'then the drop, whose reading before it came before its /compact, completes nothing: its row still says it compacts.',
              () {
                expect(compactingAfterTheDrop, isNotNull);
              },
            );

            test('then the mail still waits behind its compaction.', () {
              expect(heldAfterTheDrop, isTrue);
            });
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
