import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/agents/model_reads.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/roles/roles.dart';
import 'package:test/test.dart';

import '../contract/support/kit.dart';
import '../contract/support/player.dart';
import '../hc/support/fake_core.dart' show FakeHcError;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show tokenOf;
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart'
    show
        claudePrompt,
        claudeReply,
        claudeTurnEnd,
        codexSettings,
        codexTurnContext;
import 'support/pause_world.dart';
import 'support/pick_fixtures.dart';
import 'support/relaunch_fixtures.dart';

/// Claude's Haiku and Opus, at low, high and max; Codex's luna and terra,
/// at low, high and xhigh.
const listed = '''
claude:
  models:
    Haiku: claude-haiku-5-5
    Opus: claude-opus-5-5
  efforts: [low, high, max]
codex:
  models:
    luna: gpt-6-luna
    terra: gpt-6.1-terra
  efforts: [low, high, xhigh]
''';

/// A chat's model and effort, picked and kept (S85; picker.md, When a pick
/// applies, p9 D; docs/probes/s85-probe.txt): `agents.pick` waits for an
/// agent's idle moment, at once for an idle one and at its turn's end for a
/// working one, where the server compacts, then types the agent's own
/// commands, Claude's `/model` and `/effort`, Codex's `/model` with its
/// arguments, nothing else between them; a paused one takes it at its
/// resume, in its command. What the session runs is what its agent names,
/// and once it names the pick, one line says it in the chat. A pick it
/// refuses changes nothing.
void main() {
  withServerpod(
    'A chat\'s model and effort, picked and kept',
    (builder, _) {
      group(
        'Given a Claude chat on Haiku · low, reporting session "s85-claude-idle", its turn ended, idle, on a server listing Claude\'s Haiku and Opus, whose Claude compacts on /compact and names on its status line what /model and /effort set,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              models: await listing(listed),
              picking: picking,
            );
            agent = await claudeIn(
              world,
              session: 's85-claude-idle',
              model: 'claude-haiku-5-5',
              effort: 'low',
              state: 'idle',
            );
            await statusLine(
              world,
              agent,
              model: 'claude-haiku-5-5',
              effort: 'low',
            );
            world.terminals.answeringSend = (terminal, text) {
              if (text == '/compact') unawaited(compacting(world, agent));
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
          });

          group('when you pick Opus at high,', () {
            late ChatListRow? row;

            setUpAll(() async {
              await world.picks!.pick(
                agent.chatId,
                model: 'Opus',
                effort: 'high',
              );
              await until(
                () => world.agents.pickLinesOf(agent.chatId).isNotEmpty,
              );
              row = world.list.rowOf(agent.chatId);
            });

            test(
              'then its agent is typed /compact, then /model claude-opus-5-5, then /effort high.',
              () {
                expect(world.typedInto(agent.id), [
                  '/compact',
                  '/model claude-opus-5-5',
                  '/effort high',
                ]);
              },
            );

            test('then its row runs on Opus · high, with no pick waiting.', () {
              expect(
                (row?.runsOn?.model, row?.runsOn?.effort, row?.pick),
                ('Opus', 'high', null),
              );
            });

            test('then its chat\'s line says Opus · high from here.', () {
              expect(said(world.agents.pickLinesOf(agent.chatId)), [
                (ChatItemKind.runsOn, 'Opus', 'high'),
              ]);
            });

            test('then hc ran its agent once only: no relaunch.', () {
              expect(world.runsOf(agent.chatId), hasLength(1));
            });

            test(
              'then its chat keeps claude-opus-5-5 at high for its resumes.',
              () {
                final chat = world.chatOf(agent.chatId);

                expect(
                  (
                    chat.model,
                    chat.effort,
                    world.stateOf(agent.chatId).pick?.model,
                  ),
                  ('claude-opus-5-5', 'high', null),
                );
              },
            );
          });
        },
      );

      group(
        'Given a Codex chat on luna · low, reporting thread "s85-codex-idle", its turn ended, idle, its compaction switch off, as a Codex chat\'s is unless set on, on a server listing Codex\'s luna and terra, whose Codex compacts on /compact and writes its thread settings for /model,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              models: await listing(listed),
              picking: picking,
            );
            agent = await codexIn(
              world,
              session: 's85-codex-idle',
              model: 'gpt-6-luna',
              effort: 'low',
              state: 'idle',
            );
            final path = transcriptOf(world, agent);
            world.terminals.answeringSend = (terminal, text) async {
              if (text == '/compact') unawaited(compacting(world, agent));
              if (text == '/model gpt-6.1-terra --reasoning=xhigh') {
                await appendLines(path, [
                  codexSettings('gpt-6.1-terra', 'xhigh', DateTime.now()),
                ]);
              }
            };
          });

          group('when you pick terra at xhigh,', () {
            late ChatListRow? row;

            setUpAll(() async {
              await world.picks!.pick(
                agent.chatId,
                model: 'terra',
                effort: 'xhigh',
              );
              await until(
                () => world.agents.pickLinesOf(agent.chatId).isNotEmpty,
              );
              row = world.list.rowOf(agent.chatId);
            });

            test(
              'then its agent is typed /model gpt-6.1-terra --reasoning=xhigh, with no /compact before it.',
              () {
                // The switch off stops a pick's compaction (compaction-path/p3 A).
                expect(world.typedInto(agent.id), [
                  '/model gpt-6.1-terra --reasoning=xhigh',
                ]);
              },
            );

            test(
              'then its row runs on terra · xhigh, with no pick waiting.',
              () {
                expect(
                  (row?.runsOn?.model, row?.runsOn?.effort, row?.pick),
                  ('terra', 'xhigh', null),
                );
              },
            );

            test('then its chat\'s line says terra · xhigh from here.', () {
              expect(said(world.agents.pickLinesOf(agent.chatId)), [
                (ChatItemKind.runsOn, 'terra', 'xhigh'),
              ]);
            });
          });
        },
      );

      group(
        'Given a Claude chat on Haiku · low, reporting session "s85-claude-working", hc saying it works, on a server listing Claude\'s Haiku and Opus,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              models: await listing(listed),
              picking: picking,
            );
            agent = await claudeIn(
              world,
              session: 's85-claude-working',
              model: 'claude-haiku-5-5',
              effort: 'low',
              state: 'working',
            );
          });

          group('when you pick Opus at high,', () {
            late ChatListRow? row;

            setUpAll(() async {
              await world.picks!.pick(
                agent.chatId,
                model: 'Opus',
                effort: 'high',
              );
              row = world.list.rowOf(agent.chatId);
            });

            test(
              'then its row carries Opus · high waiting, and still runs on Haiku · low.',
              () {
                expect(
                  (
                    row?.pick?.model,
                    row?.pick?.effort,
                    row?.runsOn?.model,
                    row?.runsOn?.effort,
                  ),
                  ('Opus', 'high', 'Haiku', 'low'),
                );
              },
            );

            test('then nothing is typed into its agent.', () {
              expect(world.typedInto(agent.id), isEmpty);
            });
          });
        },
      );

      group(
        'Given a Claude chat on Haiku · low, reporting session "s85-claude-ends", hc saying it works, picked to run on Opus at high, whose Claude compacts on /compact and names on its status line what /model and /effort set,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              models: await listing(listed),
              picking: picking,
            );
            agent = await claudeIn(
              world,
              session: 's85-claude-ends',
              model: 'claude-haiku-5-5',
              effort: 'low',
              state: 'working',
            );
            await statusLine(
              world,
              agent,
              model: 'claude-haiku-5-5',
              effort: 'low',
            );
            world.terminals.answeringSend = (terminal, text) {
              if (text == '/compact') unawaited(compacting(world, agent));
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
            await world.picks!.pick(
              agent.chatId,
              model: 'Opus',
              effort: 'high',
            );
          });

          test(
            'when its turn ends, '
            'then its agent is typed /compact, then /model claude-opus-5-5, then /effort high.',
            () async {
              final ended = DateTime.now().toUtc();
              await appendLines(transcriptOf(world, agent), [
                claudePrompt('next', 'Go on', ended),
                claudeReply('went', 'Went on.', ended, tokens: 41000),
                claudeTurnEnd('went-end', ended),
              ]);
              await world.status(agent.id, 'idle');
              await until(
                () => world.agents.pickLinesOf(agent.chatId).isNotEmpty,
              );

              expect(world.typedInto(agent.id), [
                '/compact',
                '/model claude-opus-5-5',
                '/effort high',
              ]);
            },
          );
        },
      );

      group(
        'Given a Claude chat on Haiku · low, reporting session "s85-claude-asks", its turn ended, idle, on a server listing Claude\'s Haiku and Opus, whose Claude compacts on /compact, asks "Switch model?" on its screen after /model until Enter takes it, and names on its status line what /effort sets,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              models: await listing(listed),
              picking: picking,
            );
            agent = await claudeIn(
              world,
              session: 's85-claude-asks',
              model: 'claude-haiku-5-5',
              effort: 'low',
              state: 'idle',
            );
            await statusLine(
              world,
              agent,
              model: 'claude-haiku-5-5',
              effort: 'low',
            );
            world.terminals.answeringSend = (terminal, text) {
              if (text == '/compact') unawaited(compacting(world, agent));
              if (text == '/model claude-opus-5-5') {
                world.terminals.screens[terminal] =
                    '❯ /model claude-opus-5-5\n'
                    '   Switch model?\n'
                    '   Your next response will be slower and use more tokens\n'
                    '   ❯ 1. Yes, switch to Opus 5.5\n'
                    '     2. No, go back\n';
              }
              if (text.startsWith('/effort ')) {
                world.terminals.label(terminal, {
                  'ruddr.effort': text.substring('/effort '.length),
                });
              }
            };
            world.terminals.onKeys = (terminal, keys) {
              if (keys.contains('enter') &&
                  (world.terminals.screens[terminal] ?? '').contains(
                    'Switch model?',
                  )) {
                world.terminals.screens[terminal] = '❯ ';
                world.terminals.label(terminal, {
                  'ruddr.model': 'claude-opus-5-5',
                });
              }
            };
          });

          group('when you pick Opus at high,', () {
            late ChatListRow? row;

            setUpAll(() async {
              await world.picks!.pick(
                agent.chatId,
                model: 'Opus',
                effort: 'high',
              );
              await until(
                () => world.agents.pickLinesOf(agent.chatId).isNotEmpty,
              );
              row = world.list.rowOf(agent.chatId);
            });

            test('then its Switch model? is answered with Enter, once.', () {
              expect(world.terminals.pressed, ['${agent.id} enter']);
            });

            test('then its row runs on Opus · high, with no pick waiting.', () {
              expect(
                (row?.runsOn?.model, row?.runsOn?.effort, row?.pick),
                ('Opus', 'high', null),
              );
            });
          });
        },
      );

      group(
        'Given a Claude chat on Haiku · low, reporting session "s653-claude-asks", its turn ended, idle, on a server listing Claude\'s Haiku and Opus, whose Claude compacts on /compact, asks "Switch model?" on its screen after /model, and once Enter takes it still shows it there for three reads of its screen before it names what /model set, and names on its status line what /effort sets,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              models: await listing(listed),
              picking: (
                compactionLimit: picking.compactionLimit,
                takeWithin: const Duration(seconds: 30),
              ),
            );
            agent = await claudeIn(
              world,
              session: 's653-claude-asks',
              model: 'claude-haiku-5-5',
              effort: 'low',
              state: 'idle',
            );
            await statusLine(
              world,
              agent,
              model: 'claude-haiku-5-5',
              effort: 'low',
            );
            world.terminals.answeringSend = (terminal, text) {
              if (text == '/compact') unawaited(compacting(world, agent));
              if (text == '/model claude-opus-5-5') {
                world.terminals.screens[terminal] =
                    '❯ /model claude-opus-5-5\n'
                    '   Switch model?\n'
                    '   Your next response will be slower and use more tokens\n'
                    '   ❯ 1. Yes, switch to Opus 5.5\n'
                    '     2. No, go back\n';
              }
              if (text.startsWith('/effort ')) {
                world.terminals.label(terminal, {
                  'ruddr.effort': text.substring('/effort '.length),
                });
              }
            };
            int? readsSince;
            world.terminals.onKeys = (terminal, keys) => readsSince ??= 0;
            world.terminals.onRead = (terminal) {
              if (readsSince == null) return;
              readsSince = readsSince! + 1;
              if (readsSince != 4) return;
              world.terminals.screens[terminal] = '❯ ';
              world.terminals.label(terminal, {
                'ruddr.model': 'claude-opus-5-5',
              });
            };
          });

          test(
            'when you pick Opus at high, '
            'then its Switch model? is answered with Enter, once (S653).',
            () async {
              await world.picks!.pick(
                agent.chatId,
                model: 'Opus',
                effort: 'high',
              );
              await until(
                () => world.agents.pickLinesOf(agent.chatId).isNotEmpty,
                what: 'its pick\'s line',
              );

              expect(world.terminals.pressed, ['${agent.id} enter']);
            },
          );
        },
      );

      group(
        'Given a Claude chat on Haiku · low, reporting session "s653-claude-blocked", its turn ended, idle, on a server listing Claude\'s Haiku and Opus, whose Claude compacts on /compact, asks "Switch model?" on its screen after /model, and is blocked on a permission by then,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              models: await listing(listed),
              picking: (
                compactionLimit: picking.compactionLimit,
                takeWithin: const Duration(seconds: 1),
              ),
            );
            agent = await claudeIn(
              world,
              session: 's653-claude-blocked',
              model: 'claude-haiku-5-5',
              effort: 'low',
              state: 'idle',
            );
            await statusLine(
              world,
              agent,
              model: 'claude-haiku-5-5',
              effort: 'low',
            );
            world.terminals.answeringSend = (terminal, text) {
              if (text == '/compact') unawaited(compacting(world, agent));
              if (text == '/model claude-opus-5-5') {
                world.terminals.screens[terminal] =
                    '❯ /model claude-opus-5-5\n'
                    '   Switch model?\n'
                    '   Your next response will be slower and use more tokens\n'
                    '   ❯ 1. Yes, switch to Opus 5.5\n'
                    '     2. No, go back\n';
                world.terminals.status(
                  terminal,
                  'blocked',
                  kind: 'permission',
                  msg: 'approve Bash: touch notes.txt',
                );
              }
            };
          });

          test(
            'when you pick Opus at high, '
            'then no Enter is pressed, which its permission would take (S653).',
            () async {
              await world.picks!.pick(
                agent.chatId,
                model: 'Opus',
                effort: 'high',
              );
              await until(
                () => world.list.rowOf(agent.chatId)?.pick == null,
                what: 'its pick to go',
              );

              expect(world.terminals.pressed, isEmpty);
            },
          );
        },
      );

      group(
        'Given a Claude chat on Haiku · low, reporting session "s660-claude-refused", its turn ended, idle, on a server listing Claude\'s Haiku and Opus, whose Claude compacts on /compact, asks "Switch model?" on its screen after /model, and names what /model set once Enter takes it, and whose hc refuses the first Enter it\'s asked for,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              models: await listing(listed),
              picking: (
                compactionLimit: picking.compactionLimit,
                takeWithin: const Duration(seconds: 30),
              ),
            );
            agent = await claudeIn(
              world,
              session: 's660-claude-refused',
              model: 'claude-haiku-5-5',
              effort: 'low',
              state: 'idle',
            );
            await statusLine(
              world,
              agent,
              model: 'claude-haiku-5-5',
              effort: 'low',
            );
            world.terminals.answeringSend = (terminal, text) {
              if (text == '/compact') unawaited(compacting(world, agent));
              if (text == '/model claude-opus-5-5') {
                world.terminals.screens[terminal] =
                    '❯ /model claude-opus-5-5\n'
                    '   Switch model?\n'
                    '   Your next response will be slower and use more tokens\n'
                    '   ❯ 1. Yes, switch to Opus 5.5\n'
                    '     2. No, go back\n';
              }
              if (text.startsWith('/effort ')) {
                world.terminals.label(terminal, {
                  'ruddr.effort': text.substring('/effort '.length),
                });
              }
            };
            world.terminals.onKeys = (terminal, keys) {
              if (world.terminals.pressed.length == 1) {
                throw FakeHcError('unavailable', 'the terminal is resuming');
              }
              world.terminals.screens[terminal] = '❯ ';
              world.terminals.label(terminal, {
                'ruddr.model': 'claude-opus-5-5',
              });
            };
          });

          group('when you pick Opus at high,', () {
            setUpAll(() async {
              await world.picks!.pick(
                agent.chatId,
                model: 'Opus',
                effort: 'high',
              );
              await until(
                () => world.list.rowOf(agent.chatId)?.pick == null,
                what: 'its pick to go',
              );
            });

            test(
              'then hc is asked for Enter once more after the one it refused (S660).',
              () {
                expect(world.terminals.pressed, [
                  '${agent.id} enter',
                  '${agent.id} enter',
                ]);
              },
            );

            test('then its row runs on Opus · high (S660).', () {
              final row = world.list.rowOf(agent.chatId);

              expect(
                (row?.runsOn?.model, row?.runsOn?.effort),
                ('Opus', 'high'),
              );
            });
          });
        },
      );

      group(
        'Given a Claude chat on Haiku · low, reporting session "s660-claude-lost", its turn ended, idle, on a server listing Claude\'s Haiku and Opus, whose Claude compacts on /compact, asks "Switch model?" on its screen after /model, still showing it there after Enter, and whose hc goes away before it answers that Enter, to be back at once,',
        () {
          late PauseWorld world;
          late AgentView agent;
          late int readsSince;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              models: await listing(listed),
              picking: (
                compactionLimit: picking.compactionLimit,
                takeWithin: const Duration(seconds: 30),
              ),
            );
            agent = await claudeIn(
              world,
              session: 's660-claude-lost',
              model: 'claude-haiku-5-5',
              effort: 'low',
              state: 'idle',
            );
            await statusLine(
              world,
              agent,
              model: 'claude-haiku-5-5',
              effort: 'low',
            );
            world.terminals.answeringSend = (terminal, text) {
              if (text == '/compact') unawaited(compacting(world, agent));
              if (text == '/model claude-opus-5-5') {
                world.terminals.screens[terminal] =
                    '❯ /model claude-opus-5-5\n'
                    '   Switch model?\n'
                    '   Your next response will be slower and use more tokens\n'
                    '   ❯ 1. Yes, switch to Opus 5.5\n'
                    '     2. No, go back\n';
              }
              if (text.startsWith('/effort ')) {
                world.terminals.label(terminal, {
                  'ruddr.effort': text.substring('/effort '.length),
                });
              }
            };
            readsSince = 0;
            world.terminals.onRead = (terminal) {
              if (world.terminals.pressed.isNotEmpty) readsSince++;
            };
            world.terminals.onKeys = (terminal, keys) {
              world.core.subscribers.single.drop();
            };
          });

          test(
            'when you pick Opus at high, and its screen is read three times more, '
            'then no other Enter follows the one that may have gone in (S660).',
            () async {
              await world.picks!.pick(
                agent.chatId,
                model: 'Opus',
                effort: 'high',
              );
              await until(
                () => readsSince >= 3,
                what: 'three reads of its screen after its Enter',
              );

              expect(world.terminals.pressed, ['${agent.id} enter']);
            },
          );
        },
      );

      group(
        'Given a Claude chat on Haiku · low, reporting session "s85-claude-refuses", its turn ended, idle, on a server listing Claude\'s Haiku and Opus, whose Claude compacts on /compact and names nothing new after /model, as one refusing a model it can\'t run ("Model \'x\' not found"),',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              models: await listing(listed),
              picking: picking,
            );
            agent = await claudeIn(
              world,
              session: 's85-claude-refuses',
              model: 'claude-haiku-5-5',
              effort: 'low',
              state: 'idle',
            );
            await statusLine(
              world,
              agent,
              model: 'claude-haiku-5-5',
              effort: 'low',
            );
            world.terminals.answeringSend = (terminal, text) {
              if (text == '/compact') unawaited(compacting(world, agent));
            };
          });

          group('when you pick Opus at high,', () {
            late ChatListRow? row;

            setUpAll(() async {
              await world.picks!.pick(
                agent.chatId,
                model: 'Opus',
                effort: 'high',
              );
              await until(() => world.list.rowOf(agent.chatId)?.pick == null);
              row = world.list.rowOf(agent.chatId);
            });

            test(
              'then its agent is typed /compact, then /model claude-opus-5-5, and no /effort.',
              () {
                expect(world.typedInto(agent.id), [
                  '/compact',
                  '/model claude-opus-5-5',
                ]);
              },
            );

            test(
              'then its row still runs on Haiku · low, with no pick waiting.',
              () {
                expect(
                  (row?.runsOn?.model, row?.runsOn?.effort, row?.pick),
                  ('Haiku', 'low', null),
                );
              },
            );

            test('then no line says the pick.', () {
              expect(world.agents.pickLinesOf(agent.chatId), isEmpty);
            });
          });
        },
      );

      group(
        'Given a Claude chat on Haiku · low, reporting session "s85-claude-uncompacted", its turn ended, idle, on a server listing Claude\'s Haiku and Opus, whose Claude does nothing on /compact, as one whose compaction fails, and names on its status line what /model and /effort set,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              models: await listing(listed),
              picking: picking,
            );
            agent = await claudeIn(
              world,
              session: 's85-claude-uncompacted',
              model: 'claude-haiku-5-5',
              effort: 'low',
              state: 'idle',
            );
            await statusLine(
              world,
              agent,
              model: 'claude-haiku-5-5',
              effort: 'low',
            );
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
          });

          group('when you pick Opus at high,', () {
            late ChatListRow? row;

            setUpAll(() async {
              await world.picks!.pick(
                agent.chatId,
                model: 'Opus',
                effort: 'high',
              );
              await until(
                () => world.agents.pickLinesOf(agent.chatId).isNotEmpty,
              );
              row = world.list.rowOf(agent.chatId);
            });

            test(
              'then its agent is typed /compact, then, its compaction\'s wait over, /model claude-opus-5-5 and /effort high.',
              () {
                expect(world.typedInto(agent.id), [
                  '/compact',
                  '/model claude-opus-5-5',
                  '/effort high',
                ]);
              },
            );

            test('then its row runs on Opus · high, with no pick waiting.', () {
              expect(
                (row?.runsOn?.model, row?.runsOn?.effort, row?.pick),
                ('Opus', 'high', null),
              );
            });
          });
        },
      );

      group(
        'Given a Claude chat on Haiku · low, reporting session "s85-claude-held", its turn ended, idle, on a server listing Claude\'s Haiku and Opus, whose Claude compacts on /compact and names on its status line what /model and /effort set, and to which you send "Go on" as its /model goes in,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              models: await listing(listed),
              picking: picking,
            );
            agent = await claudeIn(
              world,
              session: 's85-claude-held',
              model: 'claude-haiku-5-5',
              effort: 'low',
              state: 'idle',
            );
            await statusLine(
              world,
              agent,
              model: 'claude-haiku-5-5',
              effort: 'low',
            );
            world.terminals.answeringSend = (terminal, text) async {
              if (text == '/compact') unawaited(compacting(world, agent));
              if (text.startsWith('/model ')) {
                await world.agents.sendToChat(agent.chatId, 'Go on');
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
          });

          test(
            'when you pick Opus at high, '
            'then its agent is typed /compact, /model claude-opus-5-5 and /effort high, then your "Go on".',
            () async {
              await world.picks!.pick(
                agent.chatId,
                model: 'Opus',
                effort: 'high',
              );
              await until(() => world.typedInto(agent.id).length == 4);

              expect(world.typedInto(agent.id), [
                '/compact',
                '/model claude-opus-5-5',
                '/effort high',
                'Go on',
              ]);
            },
          );
        },
      );

      group(
        'Given a Claude chat on Haiku · low, reporting session "s85-claude-resumed", paused, picked to run on Opus at high, on a server listing Claude\'s Haiku and Opus,',
        () {
          late PauseWorld world;
          late AgentView paused;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              models: await listing(listed),
              picking: picking,
            );
            (paused, _) = await world.pausedChat('s85-claude-resumed');
            await world.picks!.pick(
              paused.chatId,
              model: 'Opus',
              effort: 'high',
            );
          });

          group('when you resume it,', () {
            late AgentView back;

            setUpAll(() async {
              await world.agents.resume(paused.chatId);
              back = await world.readyResumed(paused);
              await until(
                () => world.agents.pickLinesOf(paused.chatId).isNotEmpty,
              );
            });

            test(
              'then its resume\'s command runs it on claude-opus-5-5 at high.',
              () {
                expect(
                  world.runsOf(paused.chatId).last,
                  containsAllInOrder([
                    '--model',
                    'claude-opus-5-5',
                    '--effort',
                    'high',
                    '--resume',
                    's85-claude-resumed',
                  ]),
                );
              },
            );

            test(
              'then its row runs on Opus · high, with no pick waiting.',
              () {
                final row = world.list.rowOf(paused.chatId);

                expect(
                  (row?.runsOn?.model, row?.runsOn?.effort, row?.pick),
                  ('Opus', 'high', null),
                );
              },
            );

            test('then its chat\'s line says Opus · high from here.', () {
              expect(said(world.agents.pickLinesOf(paused.chatId)), [
                (ChatItemKind.runsOn, 'Opus', 'high'),
              ]);
            });

            test('then no command is typed into its agent.', () {
              expect(
                world.typedInto(back.id).where((text) => text.startsWith('/')),
                isEmpty,
              );
            });
          });
        },
      );

      group(
        'Given a Claude chat on Haiku · low, reporting session "s85-unlisted", idle, on a server listing Claude\'s Haiku and Opus,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              models: await listing(listed),
              picking: picking,
            );
            agent = await claudeIn(
              world,
              session: 's85-unlisted',
              model: 'claude-haiku-5-5',
              effort: 'low',
              state: 'idle',
            );
          });

          group('when you pick Sonnet at high, which isn\'t listed,', () {
            AgentException? refused;

            setUpAll(() async {
              try {
                await world.picks!.pick(
                  agent.chatId,
                  model: 'Sonnet',
                  effort: 'high',
                );
              } on AgentException catch (error) {
                refused = error;
              }
            });

            test(
              'then the pick is refused as invalid, naming Claude\'s models.',
              () {
                expect(
                  (refused?.kind, refused?.message),
                  (
                    AgentErrorKind.invalid,
                    'Sonnet isn\'t one of claude\'s models: Haiku, Opus',
                  ),
                );
              },
            );

            test(
              'then its row carries no pick, and nothing is typed into its agent.',
              () {
                expect(
                  [
                    world.list.rowOf(agent.chatId)?.pick,
                    world.typedInto(agent.id),
                  ],
                  [null, isEmpty],
                );
              },
            );
          });
        },
      );

      group(
        'Given a Claude chat on Haiku · low, reporting session "s85-back", hc saying it works, picked to run on Opus at high, on a server listing Claude\'s Haiku and Opus,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              models: await listing(listed),
              picking: picking,
            );
            agent = await claudeIn(
              world,
              session: 's85-back',
              model: 'claude-haiku-5-5',
              effort: 'low',
              state: 'working',
            );
            await world.picks!.pick(
              agent.chatId,
              model: 'Opus',
              effort: 'high',
            );
          });

          test(
            'when you pick Haiku at low, what it runs on, '
            'then its row carries no pick waiting, and runs on Haiku · low.',
            () async {
              await world.picks!.pick(
                agent.chatId,
                model: 'Haiku',
                effort: 'low',
              );
              final row = world.list.rowOf(agent.chatId);

              expect(
                (row?.pick, row?.runsOn?.model, row?.runsOn?.effort),
                (null, 'Haiku', 'low'),
              );
            },
          );
        },
      );

      group(
        'Given a coordinator\'s Claude chat, reporting session "s85-lead", and its member "builder", started in the implementer\'s role on claude, claude-opus-5-5 at xhigh, its task taken and its turn ended, idle,',
        () {
          late PauseWorld world;
          late Chat member;

          setUpAll(() async {
            final roles = await Directory.systemTemp.createTemp('roles.');
            addTearDown(() => roles.delete(recursive: true));
            await File('${roles.path}/implementer.md').writeAsString(
              '---\nagent: claude\nmodel: claude-opus-5-5\neffort: xhigh\n---\n'
              'You implement the task.\n',
            );
            world = await PauseWorld.start(
              builder,
              roles: Roles(directory: roles.path),
              models: await listing(listed),
              picking: picking,
            );
            final lead = await claudeIn(
              world,
              session: 's85-lead',
              model: 'claude-opus-5-5',
              effort: 'max',
              state: 'idle',
            );
            final name = await world.team.start(
              tokenOf(world.core, lead.chatId),
              role: 'implementer',
              name: 'builder',
              task: 'Build it',
            );
            member = world.agents.chats.values.singleWhere(
              (chat) =>
                  chat.coordinatorChatId == lead.chatId &&
                  chat.memberName == name,
            );
            await until(() => world.agentOf(member.id!) != null);
          });

          test(
            'when the team\'s rows are read, '
            'then the member\'s row runs on Opus · xhigh, as its role names.',
            () {
              final row = world.list.rowOf(member.id!)!;

              expect(
                (row.memberName, row.runsOn?.model, row.runsOn?.effort),
                ('builder', 'Opus', 'xhigh'),
              );
            },
          );
        },
      );

      group(
        'Given an idle Codex chat on luna · low, reporting thread "s85-codex-pause", its last turn\'s context naming luna at low, on a server listing Codex\'s luna and terra, whose Codex compacts on /compact and took your pick of terra at high by its thread settings,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              models: await listing(listed),
              picking: picking,
            );
            agent = await codexIn(
              world,
              session: 's85-codex-pause',
              model: 'gpt-6-luna',
              effort: 'low',
              state: 'idle',
            );
            final path = transcriptOf(world, agent);
            await appendLines(path, [
              codexTurnContext(
                'gpt-6-luna',
                'low',
                DateTime.now().toUtc().subtract(const Duration(seconds: 4)),
              ),
            ]);
            world.terminals.answeringSend = (terminal, text) async {
              if (text == '/compact') unawaited(compacting(world, agent));
              if (text == '/model gpt-6.1-terra --reasoning=high') {
                await appendLines(path, [
                  codexSettings('gpt-6.1-terra', 'high', DateTime.now()),
                ]);
              }
            };
            await world.picks!.pick(
              agent.chatId,
              model: 'terra',
              effort: 'high',
            );
            await until(
              () => world.agents.pickLinesOf(agent.chatId).isNotEmpty,
            );
          });

          group('when you pause it and resume it before another turn,', () {
            late List<String> resumed;

            setUpAll(() async {
              await world.pauses.pause(agent.chatId);
              await world.agents.resume(agent.chatId);
              resumed = world.runsOf(agent.chatId).last;
            });

            test('then its resume runs gpt-6.1-terra at high.', () {
              final model = resumed.indexOf('-m');

              expect(resumed.sublist(model, model + 4), [
                '-m',
                'gpt-6.1-terra',
                '-c',
                'model_reasoning_effort=high',
              ]);
            });
          });
        },
      );

      group(
        'Given an idle Claude chat on Haiku · low, reporting session "s85-claude-overtaken", its turn ended, on a server listing Claude\'s Haiku and Opus, picked to run on Opus at high, its /compact gone in, hc saying it works and its transcript marking that turn\'s end, whose Claude names on its status line what /model and /effort set,',
        () {
          late PauseWorld world;
          late AgentView agent;
          late DateTime? endedAtModel;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              models: await listing(listed),
              picking: (
                compactionLimit: const Duration(seconds: 10),
                takeWithin: picking.takeWithin,
              ),
            );
            agent = await claudeIn(
              world,
              session: 's85-claude-overtaken',
              model: 'claude-haiku-5-5',
              effort: 'low',
              state: 'idle',
            );
            await statusLine(
              world,
              agent,
              model: 'claude-haiku-5-5',
              effort: 'low',
            );
            world.terminals.answeringSend = (terminal, text) {
              if (text.startsWith('/model ')) {
                endedAtModel = world.list.rowOf(agent.chatId)?.lastTurnEndedAt;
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
            await world.picks!.pick(
              agent.chatId,
              model: 'Opus',
              effort: 'high',
            );
            await until(
              () => world.list.rowOf(agent.chatId)?.compactingSince != null,
            );
            await world.status(agent.id, 'working');
            final compacted = DateTime.now().toUtc().subtract(
              const Duration(milliseconds: 1),
            );
            await appendLines(transcriptOf(world, agent), [
              claudeTurnEnd('s85-compacted', compacted),
            ]);
            await rowRead(
              world.list,
              agent.chatId,
              (row) => row.lastTurnEndedAt == compacted,
            );
          });

          group(
            'when "Next task" goes in and hc says idle before that task\'s turn ends, which it does after,',
            () {
              late DateTime taskEnded;

              setUpAll(() async {
                await world.agents.sendToChat(agent.chatId, 'Next task');
                await world.status(agent.id, 'idle');
                await until(
                  () => world.list.rowOf(agent.chatId)?.compactingSince == null,
                );
                taskEnded = DateTime.now().toUtc();
                await appendLines(transcriptOf(world, agent), [
                  claudePrompt('s85-task', 'Next task', taskEnded),
                  claudeTurnEnd('s85-task-ended', taskEnded),
                ]);
                await until(
                  () => world.agents.pickLinesOf(agent.chatId).isNotEmpty,
                );
              });

              test('then /model went in only once the task\'s turn ended.', () {
                expect(endedAtModel, taskEnded);
              });

              test(
                'then its agent is typed /compact once, then Next task, then /model claude-opus-5-5, then /effort high.',
                () {
                  expect(world.typedInto(agent.id), [
                    '/compact',
                    'Next task',
                    '/model claude-opus-5-5',
                    '/effort high',
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given an idle Claude chat on Haiku · low, reporting session "s85-claude-again", its turn ended, on a server listing Claude\'s Haiku and Opus, whose Claude compacts on /compact and names on its status line what /model and /effort set, holding its answer to the first /model,',
        () {
          late PauseWorld world;
          late AgentView agent;
          late Completer<void> modelTyped;
          late Completer<void> answer;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              models: await listing(listed),
              picking: unhurried,
            );
            agent = await claudeIn(
              world,
              session: 's85-claude-again',
              model: 'claude-haiku-5-5',
              effort: 'low',
              state: 'idle',
            );
            await statusLine(
              world,
              agent,
              model: 'claude-haiku-5-5',
              effort: 'low',
            );
            modelTyped = Completer<void>();
            answer = Completer<void>();
            addTearDown(() {
              if (!answer.isCompleted) answer.complete();
            });
            world.terminals.answeringSend = (terminal, text) async {
              if (text == '/compact') unawaited(compacting(world, agent));
              if (text.startsWith('/model ')) {
                if (!modelTyped.isCompleted) {
                  modelTyped.complete();
                  await answer.future;
                }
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
          });

          group(
            'when you pick Opus at high, and Haiku at low while its /model claude-opus-5-5 waits for its answer, which comes after,',
            () {
              late ChatListRow? row;

              setUpAll(() async {
                await world.picks!.pick(
                  agent.chatId,
                  model: 'Opus',
                  effort: 'high',
                );
                await untilDone(modelTyped.future, 'the first /model typed');
                await world.picks!.pick(
                  agent.chatId,
                  model: 'Haiku',
                  effort: 'low',
                );
                answer.complete();
                await until(
                  () => world.agents.pickLinesOf(agent.chatId).isNotEmpty,
                );
                row = world.list.rowOf(agent.chatId);
              });

              test(
                'then its agent is typed /compact, /model claude-opus-5-5, then /model claude-haiku-5-5, and no /effort.',
                () {
                  expect(world.typedInto(agent.id), [
                    '/compact',
                    '/model claude-opus-5-5',
                    '/model claude-haiku-5-5',
                  ]);
                },
              );

              test(
                'then its row runs on Haiku · low, with no pick waiting.',
                () {
                  expect(
                    (row?.runsOn?.model, row?.runsOn?.effort, row?.pick),
                    ('Haiku', 'low', null),
                  );
                },
              );

              test(
                'then its chat\'s line says Haiku · low from here alone.',
                () {
                  expect(said(world.agents.pickLinesOf(agent.chatId)), [
                    (ChatItemKind.runsOn, 'Haiku', 'low'),
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given an idle Claude chat on Haiku · low, reporting session "s85-claude-held", its turn ended, on a server listing Claude\'s Haiku and Opus at low, high and max, whose Claude compacts on /compact and names on its status line what /model and /effort set, holding its answer to the first /model,',
        () {
          late PauseWorld world;
          late AgentView agent;
          late Completer<void> modelTyped;
          late Completer<void> answer;
          late Completer<({String model, String effort})> taskTyped;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              models: await listing(listed),
              picking: unhurried,
            );
            agent = await claudeIn(
              world,
              session: 's85-claude-held',
              model: 'claude-haiku-5-5',
              effort: 'low',
              state: 'idle',
            );
            await statusLine(
              world,
              agent,
              model: 'claude-haiku-5-5',
              effort: 'low',
            );
            modelTyped = Completer<void>();
            answer = Completer<void>();
            taskTyped = Completer<({String model, String effort})>();
            addTearDown(() {
              if (!answer.isCompleted) answer.complete();
            });
            world.terminals.answeringSend = (terminal, text) async {
              if (text == '/compact') unawaited(compacting(world, agent));
              if (text.startsWith('/model ')) {
                if (!modelTyped.isCompleted) {
                  modelTyped.complete();
                  await answer.future;
                }
                world.terminals.label(terminal, {
                  'ruddr.model': text.substring('/model '.length),
                });
              }
              if (text.startsWith('/effort ')) {
                world.terminals.label(terminal, {
                  'ruddr.effort': text.substring('/effort '.length),
                });
              }
              if (text == 'Review the patch') {
                final runs = world.agents.runsOnOf(agent.chatId)!;
                taskTyped.complete((model: runs.model, effort: runs.effort));
              }
            };
          });

          group(
            'when you pick Opus at high, and Opus at max while its /model claude-opus-5-5 waits for its answer, and send "Review the patch" before that answer comes,',
            () {
              late ({String model, String effort}) taskOn;

              setUpAll(() async {
                await world.picks!.pick(
                  agent.chatId,
                  model: 'Opus',
                  effort: 'high',
                );
                await untilDone(modelTyped.future, 'the first /model typed');
                await world.picks!.pick(
                  agent.chatId,
                  model: 'Opus',
                  effort: 'max',
                );
                await world.agents.sendToChat(
                  agent.chatId,
                  'Review the patch',
                );
                answer.complete();
                taskOn = await untilDone(
                  taskTyped.future,
                  '"Review the patch" typed',
                );
              });

              test(
                'then the task goes in on the whole newest pick, Opus · max.',
                () {
                  expect(taskOn, (model: 'Opus', effort: 'max'));
                },
              );

              test(
                'then its agent is typed /compact, /model claude-opus-5-5, /effort max, then the task.',
                () {
                  expect(world.typedInto(agent.id), [
                    '/compact',
                    '/model claude-opus-5-5',
                    '/effort max',
                    'Review the patch',
                  ]);
                },
              );
            },
          );
        },
      );

      test(
        'Given a server listing Codex\'s terra as gpt-6.1-terra, '
        'when a Codex chat is launched on terra at high, by its name, '
        'then hc runs Codex on gpt-6.1-terra at high.',
        () async {
          final world = await PauseWorld.start(
            builder,
            models: await listing(listed),
          );
          final folder = await Directory.systemTemp.createTemp('work.');
          addTearDown(() => folder.delete(recursive: true));

          final agent = await world.agents.launch(
            LaunchRequest(
              kind: AgentKind.codex,
              cwd: folder.path,
              model: 'terra',
              effort: 'high',
            ),
          );
          final launched = world.runsOf(agent.chatId).single;

          expect(
            launched.sublist(
              launched.indexOf('-m'),
              launched.indexOf('-m') + 4,
            ),
            ['-m', 'gpt-6.1-terra', '-c', 'model_reasoning_effort=high'],
          );
        },
      );

      group(
        'Given a working Codex chat on gpt-6.1-astra at high, on a server naming its astra as gpt-6.1-astra, and Codex\'s list as recorded, gpt-6.3-astra among its models and gpt-6.1-astra not, yet to be read,',
        () {
          late PauseWorld world;
          late AgentView agent;
          late ModelReads reads;

          setUp(() async {
            final kept = File('${(await scratchFolder()).path}/models.json');
            await kept.writeAsString(
              keptModelsText({
                AgentKind.codex: [
                  (
                    id: 'gpt-6.1-astra',
                    name: 'GPT-6.1-Astra',
                    efforts: ['high'],
                  ),
                ],
              }),
            );
            reads = ModelReads(
              programs: {
                AgentKind.codex: Player(
                  Kit.named('codex'),
                ).programTaking('models.jsonl'),
              },
              keptAt: kept.path,
            );
            addTearDown(reads.close);
            world = await PauseWorld.start(
              builder,
              models: await listing(
                'codex:\n  models:\n    astra: gpt-6.1-astra\n',
                reads: reads,
              ),
            );
            agent = await codexIn(
              world,
              session: 'retired-astra',
              model: 'gpt-6.1-astra',
              effort: 'high',
              state: 'working',
            );
          });

          test(
            'when Codex\'s list is read, '
            'then the chat runs on gpt-6.1-astra, by its own id, as astra is gpt-6.3-astra.',
            () async {
              await reads.read(AgentKind.codex);

              final runs = world.agents.runsOnOf(agent.chatId);
              expect(
                [runs?.model, runs?.effort, runs?.id],
                ['gpt-6.1-astra', 'high', 'gpt-6.1-astra'],
              );
            },
          );

          test(
            'when Codex\'s list is read, '
            'then a chat-list snapshot taken after it holds its row on gpt-6.1-astra, by its id too, not on astra (L428).',
            () async {
              await reads.read(AgentKind.codex);

              final snapshot = await untilDone(
                world.list.watchList().first,
                'the list\'s snapshot',
              );
              final runs = snapshot.rows!
                  .singleWhere((row) => row.chatId == agent.chatId)
                  .runsOn;
              expect(
                [runs?.model, runs?.id],
                ['gpt-6.1-astra', 'gpt-6.1-astra'],
              );
            },
          );

          test(
            'when Codex\'s list is read, '
            'then the chat list tells its row\'s change, from astra to gpt-6.1-astra (L428).',
            () async {
              final told = <String?>[];
              final listening = world.list.changes.listen((event) {
                if (event.row?.chatId == agent.chatId) {
                  told.add(event.row?.runsOn?.model);
                }
              });
              addTearDown(listening.cancel);
              final before = world.list.rowOf(agent.chatId)?.runsOn?.model;

              await reads.read(AgentKind.codex);

              expect([before, ...told], ['astra', 'gpt-6.1-astra']);
            },
          );

          test(
            'when Codex\'s list is read and astra at high is picked, '
            'then the pick waits, on gpt-6.3-astra.',
            () async {
              await reads.read(AgentKind.codex);
              await world.agents.pick(
                agent.chatId,
                model: 'astra',
                effort: 'high',
              );

              expect(
                world.agents.pickWaiting(agent.chatId),
                (model: 'gpt-6.3-astra', effort: 'high'),
              );
            },
          );

          test(
            'when Codex\'s list is read and astra at high is picked, '
            'then the pick its row carries, as JSON, names astra, as an app before L428 reads it, at high, with gpt-6.3-astra\'s id beside them.',
            () async {
              await reads.read(AgentKind.codex);
              await world.agents.pick(
                agent.chatId,
                model: 'astra',
                effort: 'high',
              );

              final json = world.agents.pickOf(agent.chatId)?.toJson();
              expect(
                [json?['model'], json?['effort'], json?['id']],
                ['astra', 'high', 'gpt-6.3-astra'],
              );
            },
          );
        },
      );

      group(
        'Given a working Codex chat on gpt-6.1-astra at high, and Codex\'s list kept with gpt-6.3-astra, gpt-6.2-astra and gpt-6.1-astra, each at high, astra gpt-6.3-astra, its family\'s latest,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUp(() async {
            final kept = File('${(await scratchFolder()).path}/models.json');
            await kept.writeAsString(
              keptModelsText({
                AgentKind.codex: [
                  (
                    id: 'gpt-6.3-astra',
                    name: 'GPT-6.3-Astra',
                    efforts: ['high'],
                  ),
                  (
                    id: 'gpt-6.2-astra',
                    name: 'GPT-6.2-Astra',
                    efforts: ['high'],
                  ),
                  (
                    id: 'gpt-6.1-astra',
                    name: 'GPT-6.1-Astra',
                    efforts: ['high'],
                  ),
                ],
              }),
            );
            final reads = ModelReads(keptAt: kept.path);
            addTearDown(reads.close);
            world = await PauseWorld.start(
              builder,
              models: await listing(
                'codex:\n  models:\n    astra: gpt-6.1-astra\n',
                reads: reads,
              ),
            );
            agent = await codexIn(
              world,
              session: 'astra-picks',
              model: 'gpt-6.1-astra',
              effort: 'high',
              state: 'working',
            );
          });

          test(
            'when gpt-6.2-astra at high is picked by its id, as a card\'s tab showed it, '
            'then the pick waits on gpt-6.2-astra, not on astra\'s gpt-6.3-astra (L428).',
            () async {
              await world.agents.pick(
                agent.chatId,
                model: 'gpt-6.2-astra',
                effort: 'high',
              );

              expect(
                world.agents.pickWaiting(agent.chatId),
                (model: 'gpt-6.2-astra', effort: 'high'),
              );
            },
          );

          group('with astra at high picked, waiting on gpt-6.3-astra,', () {
            setUp(() async {
              await world.agents.pick(
                agent.chatId,
                model: 'astra',
                effort: 'high',
              );
            });

            test(
              'when gpt-6.1-astra at high, what it runs on, is picked by its id, '
              'then no pick waits, the one waiting taken away (L428).',
              () async {
                await world.agents.pick(
                  agent.chatId,
                  model: 'gpt-6.1-astra',
                  effort: 'high',
                );

                expect(world.agents.pickWaiting(agent.chatId), isNull);
              },
            );
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
