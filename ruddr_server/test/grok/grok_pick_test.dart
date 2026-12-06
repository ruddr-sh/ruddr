import 'dart:io';

import 'package:ruddr_server/src/agents/agent_programs.dart';
import 'package:ruddr_server/src/agents/model_lists.dart';
import 'package:ruddr_server/src/agents/model_reads.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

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

/// A Grok chat's pick mid-run (S317; other-agents.md, Grok's column): one
/// line of its own, `/model <id>[fast=false] <effort>`, as its own picker
/// writes it, so it asks nothing after; hc tells no rest of it, so the
/// server reads at once what its session keeps (TranscriptMirrors.readNow),
/// whose transcript then names the pick, and one line says it in the chat.
void main() {
  withServerpod(
    'A Grok chat\'s pick',
    (builder, _) {
      /// A Grok chat on gpt-6-luna at low, on a server listing [models], its
      /// transcript the server's, its store as its recorded first turn left
      /// it, that turn ended, idle; its pick named through its transcript,
      /// which the server writes from a read of its session's files at once
      /// (mechanics only).
      Future<
        ({PauseWorld world, GrokMirrors grok, AgentView agent, String session})
      >
      lunaChat(ModelLists models) async {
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
            model: 'gpt-6-luna',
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
        'Given a Grok chat on GPT-6 Luna · low, its transcript the server\'s, its store as its recorded first turn left it, that turn ended, idle, on a server listing Grok\'s GPT-6 Luna, '
        'and whose Grok, once typed `/model`, keeps its session\'s effort as its recorded pick wrote it, gpt-6-luna at medium,',
        () {
          late PauseWorld world;
          late GrokMirrors grok;
          late AgentView agent;
          late String session;

          setUpAll(() async {
            (:world, :grok, :agent, :session) = await lunaChat(
              await listing(listed),
            );
            world.terminals.answeringSend = (terminal, text) async {
              if (text.startsWith('/model ')) {
                await grok.keeps(
                  session,
                  'grok-session-effort',
                  (grokRest(4)['files']! as Map)['grok-session-effort']!
                      as String,
                );
              }
            };
          });

          group('when you pick GPT-6 Luna at medium,', () {
            late ChatListRow? row;

            setUpAll(() async {
              await world.picks!.pick(
                agent.chatId,
                model: 'GPT-6 Luna',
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
                  '/model gpt-6-luna[fast=false] medium',
                ]);
              },
            );

            test(
              'then its chat\'s line says GPT-6 Luna · medium from here.',
              () {
                expect(said(world.agents.pickLinesOf(agent.chatId)), [
                  (ChatItemKind.runsOn, 'GPT-6 Luna', 'medium'),
                ]);
              },
            );

            test(
              'then its row runs on GPT-6 Luna · medium, with no pick waiting.',
              () {
                expect(
                  (row?.runsOn?.model, row?.runsOn?.effort, row?.pick),
                  ('GPT-6 Luna', 'medium', null),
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
        'Given a Grok chat on GPT-6 Luna · low, its transcript the server\'s, its store as its recorded first turn left it, that turn ended, idle, on a server listing Grok\'s models as its kit recorded them, Composer 2.5 with no effort, '
        'and whose Grok, once typed `/model`, keeps its session\'s model and effort as Grok 2.0.9 keeps Composer 2.5\'s, its effort file naming that model alone,',
        () {
          late PauseWorld world;
          late GrokMirrors grok;
          late AgentView agent;
          late String session;

          setUpAll(() async {
            final reads = ModelReads(
              programs: {
                AgentKind.grok: Player(
                  Kit.named('grok'),
                ).programTaking('models.jsonl'),
              },
              homes: {AgentKind.grok: await grokModelsHome()},
            );
            addTearDown(reads.close);
            await reads.read(AgentKind.grok);
            (:world, :grok, :agent, :session) = await lunaChat(
              await listing('', reads: reads),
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
