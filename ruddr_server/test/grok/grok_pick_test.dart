import 'dart:io';

import 'package:ruddr_server/src/agents/agent_programs.dart';
import 'package:ruddr_server/src/agents/model_lists.dart';
import 'package:ruddr_server/src/agents/model_reads.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../chats/support/pause_world.dart';
import '../chats/support/pick_fixtures.dart' show listing, said;
import '../chats/support/relaunch_fixtures.dart';
import '../contract/support/kit.dart';
import '../contract/support/player.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/grok_kit.dart' show grokModelsHome;
import 'support/grok_mirrors.dart';

/// Grok's GPT-6 Luna, at low, medium and high.
const listed = '''
grok:
  models:
    GPT-6 Luna: gpt-6-luna
  efforts: [low, medium, high]
''';

/// Grok's 4.7 at each of its contexts, by models.yaml's tabs for them, at
/// low, medium and high (S499).
const grokTabs = '''
grok:
  models:
    4.7 256k: grok-4.7[context=256k]
    4.7 500k: grok-4.7[context=500k]
  efforts: [low, medium, high]
''';

/// Grok's models as its kit recorded them, read once (mechanics only).
Future<ModelReads> kitModels() async {
  final reads = ModelReads(
    programs: {
      AgentKind.grok: Player(Kit.named('grok')).programTaking('models.jsonl'),
    },
    homes: {AgentKind.grok: await grokModelsHome()},
  );
  addTearDown(reads.close);
  await reads.read(AgentKind.grok);
  return reads;
}

/// A Grok chat's pick mid-run (S317; other-agents.md, Grok's column): one
/// line of its own, `/model <id>[fast=false] <effort>`, as its own picker
/// writes it, so it asks nothing after; hc tells no rest of it, so the
/// server reads at once what its session keeps (TranscriptMirrors.readNow),
/// whose transcript then names the pick, and one line says it in the chat.
void main() {
  withServerpod(
    'A Grok chat\'s pick',
    (builder, _) {
      /// A Grok chat on grok-4.7 at low, on a server listing [models], its
      /// transcript the server's, its store as its recorded first turn left
      /// it, that turn ended, idle; its pick named through its transcript,
      /// which the server writes from a read of its session's files at once
      /// (mechanics only).
      Future<
        ({PauseWorld world, GrokMirrors grok, AgentView agent, String session})
      >
      recordedChat(ModelLists models) async {
        final world = await PauseWorld.start(
          builder,
          models: models,
          picking: (
            compactionLimit: const Duration(seconds: 10),
            takeWithin: const Duration(seconds: 10),
          ),
        );
        final grok = await GrokMirrors.follow(world.agents.gateway);
        world.agents.readMirror = grok.mirrors.readNow;
        final folder = await Directory.systemTemp.createTemp('work.');
        addTearDown(() => folder.delete(recursive: true));
        final agent = await world.agents.launch(
          LaunchRequest(
            kind: AgentKind.grok,
            cwd: folder.path,
            model: 'grok-4.7',
            effort: 'low',
          ),
        );
        await until(() => world.agents.agents.containsKey(agent.id));
        final session = programOf(
          AgentKind.grok,
        )!.sessionIn(world.runsOf(agent.chatId).single)!.id;
        await grok.storesAsAt(session, 'turn', recorded: grokRecordedSession);
        await grok.keepsAsAt(session, grokRest(1));
        await world.status(agent.id, 'working');
        await world.status(agent.id, 'idle');
        await rowRead(
          world.list,
          agent.chatId,
          (row) => row.lastTurnEndedAt != null,
          what: 'its row to read its first turn\'s end',
        );
        return (world: world, grok: grok, agent: agent, session: session);
      }

      group(
        'Given a Grok chat on Grok 4.7 · low, its transcript the server\'s, its store as its recorded first turn left it, that turn ended, idle, on a server listing Grok 4.7 by the tabs 4.7 256k and 4.7 500k, '
        'and whose Grok, once typed `/model`, keeps its session\'s effort and the model its next turn takes as its recorded pick wrote them, Grok 4.7 at its 500k, at medium,',
        () {
          late PauseWorld world;
          late GrokMirrors grok;
          late AgentView agent;
          late String session;

          setUpAll(() async {
            (:world, :grok, :agent, :session) = await recordedChat(
              await listing(grokTabs),
            );
            world.terminals.answeringSend = (terminal, text) async {
              if (text.startsWith('/model ')) {
                final files = grokRest(4)['files']! as Map;
                for (final name in [
                  'grok-session-effort',
                  'grok-asked-model',
                ]) {
                  await grok.keeps(session, name, files[name]! as String);
                }
              }
            };
          });

          group('when you pick 4.7 500k at medium,', () {
            late ChatListRow? row;

            setUpAll(() async {
              await world.picks!.pick(
                agent.chatId,
                model: '4.7 500k',
                effort: 'medium',
              );
              await until(
                () => world.agents.pickLinesOf(agent.chatId).isNotEmpty,
              );
              row = world.list.rowOf(agent.chatId);
            });

            test(
              'then its agent is typed its pick as one line of Grok\'s own, and nothing else.',
              () {
                expect(world.typedInto(agent.id), [
                  '/model grok-4.7[context=500k,fast=false] medium',
                ]);
              },
            );

            test(
              'then its chat\'s line says 4.7 500k · medium from here.',
              () {
                expect(said(world.agents.pickLinesOf(agent.chatId)), [
                  (ChatItemKind.runsOn, '4.7 500k', 'medium'),
                ]);
              },
            );

            test(
              'then its row runs on 4.7 500k · medium, with no pick waiting.',
              () {
                expect(
                  (row?.runsOn?.model, row?.runsOn?.effort, row?.pick),
                  ('4.7 500k', 'medium', null),
                );
              },
            );

            test('then hc ran its agent once only: no relaunch.', () {
              expect(world.runsOf(agent.chatId), hasLength(1));
            });
          });
        },
      );

      group(
        'Given a Grok chat on Grok 4.7 · low, its transcript the server\'s, its store as its recorded first turn left it, that turn ended, idle, on a server listing Grok\'s models as its kit recorded them, Composer 2.5 with no effort, '
        'and whose Grok, once typed `/model`, keeps its session\'s model and effort as Grok 2.0.9 keeps Composer 2.5\'s, its effort file naming that model alone,',
        () {
          late PauseWorld world;
          late GrokMirrors grok;
          late AgentView agent;
          late String session;

          setUpAll(() async {
            (:world, :grok, :agent, :session) = await recordedChat(
              await listing('', reads: await kitModels()),
            );
            world.terminals.answeringSend = (terminal, text) async {
              if (text.startsWith('/model ')) {
                await grok.keeps(session, 'grok-session-model', 'composer-2.5');
                await grok.keeps(
                  session,
                  'grok-session-effort',
                  'composer-2.5\n',
                );
              }
            };
          });

          group('when you pick Composer 2.5 with no effort,', () {
            late ChatListRow? row;

            setUpAll(() async {
              await world.picks!.pick(
                agent.chatId,
                model: 'Composer 2.5',
                effort: '',
              );
              await until(
                () => world.agents.pickLinesOf(agent.chatId).isNotEmpty,
              );
              row = world.list.rowOf(agent.chatId);
            });

            test(
              'then its agent is typed its model alone, with Grok\'s own setting, and nothing else.',
              () {
                expect(world.typedInto(agent.id), [
                  '/model composer-2.5[fast=false]',
                ]);
              },
            );

            test(
              'then its row runs on Composer 2.5 with no effort, with no pick waiting.',
              () {
                expect(
                  (row?.runsOn?.model, row?.runsOn?.effort, row?.pick),
                  ('Composer 2.5', '', null),
                );
              },
            );
          });
        },
      );

      group(
        'Given a Grok chat on Grok 4.7 · low, its transcript the server\'s, its store as its recorded first turn left it, that turn ended, idle, on a server listing Grok\'s models as its kit recorded them, Grok 4.7 at 256k and at 500k, by the tabs 4.7 256k and 4.7 500k (S499), '
        'and whose Grok, once typed `/model`, keeps its session\'s model and effort, and the model its next turn takes, as Grok 2.0.21 keeps a pick of Grok 4.7 at 500k at high,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            final GrokMirrors grok;
            final String session;
            (:world, :grok, :agent, :session) = await recordedChat(
              await listing(grokTabs, reads: await kitModels()),
            );
            world.terminals.answeringSend = (terminal, text) async {
              if (text.startsWith('/model ')) {
                await grok.keeps(session, 'grok-session-model', 'grok-4.7');
                await grok.keeps(
                  session,
                  'grok-session-effort',
                  'grok-4.7\nhigh',
                );
                await grok.keeps(
                  session,
                  'grok-asked-model',
                  'grok-4.7[context=500k,reasoning_effort=high,fast=false]',
                );
              }
            };
          });

          group('when you pick 4.7 500k at high,', () {
            setUpAll(() async {
              await world.picks!.pick(
                agent.chatId,
                model: '4.7 500k',
                effort: 'high',
              );
              await until(
                () => world.agents.pickLinesOf(agent.chatId).isNotEmpty,
                what: 'its pick\'s line',
              );
            });

            test(
              'then its agent is typed one line naming Grok 4.7 by its 500k and Grok\'s own setting, in one bracket, and nothing else.',
              () {
                expect(world.typedInto(agent.id), [
                  '/model grok-4.7[context=500k,fast=false] high',
                ]);
              },
            );

            test('then its chat\'s line says 4.7 500k · high from here.', () {
              expect(said(world.agents.pickLinesOf(agent.chatId)), [
                (ChatItemKind.runsOn, '4.7 500k', 'high'),
              ]);
            });
          });
        },
      );

      group(
        'Given a Grok chat whose session runs on Grok 4.7 at 500k · low, its transcript the server\'s, idle, on a server listing Grok\'s models as its kit recorded them, Grok 4.7 at 256k and at 500k, by the tabs 4.7 256k and 4.7 500k (S499), '
        'and whose Grok, once typed `/model`, keeps its session\'s model and effort, and the model its next turn takes, as Grok 2.0.21 keeps a pick of Grok 4.7 at 256k at high,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            final GrokMirrors grok;
            final String session;
            (:world, :grok, :agent, :session) = await recordedChat(
              await listing(grokTabs, reads: await kitModels()),
            );
            await grok.keeps(session, 'grok-session-model', 'grok-4.7');
            await grok.keeps(session, 'grok-session-effort', 'grok-4.7\nlow');
            await grok.keeps(
              session,
              'grok-asked-model',
              'grok-4.7[context=500k,reasoning_effort=low,fast=false]',
            );
            await world.status(agent.id, 'working');
            await world.status(agent.id, 'idle');
            await rowRead(
              world.list,
              agent.chatId,
              (row) => row.runsOn?.model == '4.7 500k',
              what: 'its row to run on 4.7 500k',
            );
            world.terminals.answeringSend = (terminal, text) async {
              if (text.startsWith('/model ')) {
                await grok.keeps(
                  session,
                  'grok-session-effort',
                  'grok-4.7\nhigh',
                );
                await grok.keeps(
                  session,
                  'grok-asked-model',
                  'grok-4.7[context=256k,reasoning_effort=high,fast=false]',
                );
              }
            };
          });

          group('when you pick 4.7 256k at high,', () {
            setUpAll(() async {
              await world.picks!.pick(
                agent.chatId,
                model: '4.7 256k',
                effort: 'high',
              );
              await until(
                () => world.agents.pickLinesOf(agent.chatId).isNotEmpty,
                what: 'its pick\'s line',
              );
            });

            test(
              'then its agent is typed one line naming Grok 4.7 by its 256k, as a bare grok-4.7 keeps a session\'s 500k, and nothing else.',
              () {
                expect(world.typedInto(agent.id), [
                  '/model grok-4.7[context=256k,fast=false] high',
                ]);
              },
            );

            test('then its chat\'s line says 4.7 256k · high from here.', () {
              expect(said(world.agents.pickLinesOf(agent.chatId)), [
                (ChatItemKind.runsOn, '4.7 256k', 'high'),
              ]);
            });
          });
        },
      );

      group(
        'Given a working Grok chat on Grok 4.7 at 500k · high, on a server whose kept list of Grok\'s names Grok 4.7 at 256k and at 500k, and whose settings name the tab My 4.7 by its bare id, grok-4.7, and since hide its 500k (S499),',
        () {
          late ChatWorld world;
          late AgentView agent;

          setUp(() async {
            final folder = await Directory.systemTemp.createTemp('models.');
            addTearDown(() => folder.delete(recursive: true));
            final kept = File('${folder.path}/last-models.json')
              ..writeAsStringSync(
                keptModelsText({
                  AgentKind.grok: [
                    (
                      id: 'grok-4.7[context=256k]',
                      name: 'Grok 4.7',
                      efforts: ['high'],
                    ),
                    (
                      id: 'grok-4.7[context=500k]',
                      name: 'Grok 4.7 500k',
                      efforts: ['high'],
                    ),
                  ],
                }),
              );
            final reads = ModelReads(keptAt: kept.path);
            addTearDown(reads.close);
            const tabs = '''
grok:
  models:
    My 4.7: grok-4.7
''';
            final config = File('${folder.path}/models.yaml')
              ..writeAsStringSync(tabs);
            world = await ChatWorld.start(
              builder,
              models: ModelLists(path: config.path, reads: reads),
            );
            agent = await world.agents.launch(
              LaunchRequest(
                kind: AgentKind.grok,
                cwd: folder.path,
                model: 'Grok 4.7 500k',
                effort: 'high',
              ),
            );
            world.agents.runsOnRead(
              agent.chatId,
              model: 'grok-4.7[context=500k]',
              effort: 'high',
            );
            world.terminals.status(agent.id, 'working', turn: 1);
            await until(
              () =>
                  world.agents.agents[agent.id]?.status?.state ==
                  AgentState.working,
              what: 'its chat to work',
            );
            config.writeAsStringSync(
              '$tabs  hide: ["grok-4.7[context=500k]"]\n',
            );
          });

          test(
            'when you pick My 4.7 at high, '
            'then its pick waits to move it to Grok 4.7 at 256k, at high, as the tab names its default context.',
            () async {
              await world.agents.pick(
                agent.chatId,
                model: 'My 4.7',
                effort: 'high',
              );

              expect(world.agents.pickWaiting(agent.chatId), (
                model: 'grok-4.7[context=256k]',
                effort: 'high',
              ));
            },
          );
        },
      );

      group(
        'Given a Grok chat on GPT-6 Luna · low, reporting session c0ffee00-0000-4000-8000-000000000317, its turn ended, paused, picked to run on GPT-6 Luna at medium, on a server listing Grok\'s GPT-6 Luna,',
        () {
          late PauseWorld world;
          late AgentView paused;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              models: await listing(listed),
              picking: (
                compactionLimit: const Duration(seconds: 10),
                takeWithin: const Duration(seconds: 10),
              ),
            );
            paused = await grokIn(
              world,
              session: 'c0ffee00-0000-4000-8000-000000000317',
              model: 'gpt-6-luna',
              effort: 'low',
              state: 'idle',
            );
            await world.pauses.pause(paused.chatId);
            await until(() => world.stateOf(paused.chatId).pausedAt != null);
            await world.picks!.pick(
              paused.chatId,
              model: 'GPT-6 Luna',
              effort: 'medium',
            );
          });

          test(
            'when you resume it, '
            'then its resume names the pick before the session it resumes.',
            () async {
              await world.agents.resume(paused.chatId);

              expect(world.runsOf(paused.chatId).last.skip(3), [
                'grok',
                '-m',
                'gpt-6-luna',
                '--effort',
                'medium',
                '--resume',
                'c0ffee00-0000-4000-8000-000000000317',
                '--trust',
              ]);
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
