import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/agents/agent_programs.dart' show programOf;
import 'package:ruddr_server/src/agents/model_lists.dart';
import 'package:ruddr_server/src/agents/own_defaults.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart' show resumeNote;
import 'package:test/test.dart';

import '../chats/support/fake_clock.dart';
import '../chats/support/listed_models.dart' show recordedLists;
import '../chats/support/pick_fixtures.dart' show listing;
import '../chats/support/resume_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart' show scratchFolder;
import 'support/grok_mirrors.dart' show grokKeepsAsAt, grokRest;

typedef _Agent = ({String agentId, int chatId, String path});

/// What hc says as Grok 2.0.21 stops a turn on GPT-6 Luna, which its login's
/// plan doesn't include (S506's probe): at once, with no try, its own screen
/// offering Switch to Grok 4.7, Buy Credits and Try Again.
const _notIncluded =
    'GPT-6 Luna is not included in your weekly usage: '
    'Buy credits or switch to a Grok model to continue.';

/// A Grok chat on a model its plan doesn't include says so, naming the
/// model, and waits for you at once (S506; other-agents.md, How it stops):
/// Ruddr answers none of Grok's choices, and goes on once you pick another
/// model in the chat and Grok takes it.
void main() {
  withServerpod(
    'A Grok chat on a model its plan doesn\'t include',
    (
      builder,
      _,
    ) {
      /// A new world whose clock runs from now, to the second, as hc dates a
      /// status by its own clock, on the server's [lists] when given, Grok's
      /// home [grokHome] when given, and your picks typed in (mechanics
      /// only).
      Future<ResumeWorld> worldOn(ModelLists? lists, {String? grokHome}) =>
          ResumeWorld.start(
            builder,
            clock: FakeClock(
              DateTime.fromMillisecondsSinceEpoch(
                DateTime.now().millisecondsSinceEpoch ~/ 1000 * 1000,
                isUtc: true,
              ),
            ),
            models: lists,
            homes: {AgentKind.grok: ?grokHome},
            picksWithin: const Duration(seconds: 10),
          );

      /// [worldOn] with [models] listed when given (mechanics only).
      Future<ResumeWorld> worldNow({String? models, String? grokHome}) async =>
          worldOn(
            models == null ? null : await listing(models),
            grokHome: grokHome,
          );

      /// [agent]'s turn, which hc says works, then stops in [words], as Grok
      /// tells it; once its interruption is told (mechanics only).
      Future<void> stopsIn(
        ResumeWorld world,
        _Agent agent,
        String words,
      ) async {
        await world.status(
          agent.agentId,
          'working',
          msg: 'Waiting for response…',
        );
        await world.status(agent.agentId, 'error', msg: words);
        await until(
          () => world.interruptionOf(agent.chatId) != null,
          what: 'its interruption told',
        );
      }

      /// When hc said chat [chatId]'s agent is in error, as its record keeps
      /// it.
      DateTime? errorAtOf(ResumeWorld world, int chatId) =>
          world.chats.agents.recordOf(chatId)?.liveTerminal?.errorAt;

      /// The keys the server pressed in [agentId], in order.
      List<List<Object?>> pressedIn(ResumeWorld world, String agentId) => [
        for (final (method, params) in world.chats.core.calls)
          if (method == 'terminal.keys' && params['terminal'] == agentId)
            params['keys']! as List<Object?>,
      ];

      /// Waits as long as a test watches for what must not happen, until
      /// anything goes into chat [agent]'s agent, a key or a message, or a
      /// process of its own is launched (mechanics only).
      Future<void> watchedFor(ResumeWorld world, _Agent agent) async {
        try {
          await until(
            () =>
                world.typedInto(agent.agentId).isNotEmpty ||
                pressedIn(world, agent.agentId).isNotEmpty ||
                world.runsFor(agent.chatId).length > 1,
            within: absentFor,
            what: 'something going into its agent, or a process launched',
          );
        } on TimeoutException {
          // Nothing went in, as nothing should.
        }
      }

      group('Given a Grok agent on GPT-6 Luna at low, idle,', () {
        late ResumeWorld world;
        late _Agent agent;

        setUpAll(() async {
          world = await worldNow();
          agent = await world.idleAgent(
            'grok-not-in-plan',
            kind: AgentKind.grok,
            model: 'gpt-6-luna',
            effort: 'low',
          );
        });

        group(
          'when its turn works, then hc says error in Grok\'s words "GPT-6 Luna is not included in your weekly usage: Buy credits or switch to a Grok model to continue.",',
          () {
            late Interruption? told;
            late DateTime? errorAt;
            late ({String item, DateTime? at})? needs;

            setUpAll(() async {
              await stopsIn(world, agent, _notIncluded);
              told = world.interruptionOf(agent.chatId);
              errorAt = errorAtOf(world, agent.chatId);
              needs = world.chats.list.stopNeedingYou(
                world.chats.list.rowOf(agent.chatId)!,
              );
            });

            test(
              'then its row tells its turn stopped on a model its plan doesn\'t include, GPT-6 Luna, waiting for you since hc\'s error, with no try of Ruddr\'s.',
              () {
                expect(
                  (
                    told?.cause,
                    told?.model,
                    told?.waitsForYouSince,
                    told?.nextTryAt,
                  ),
                  (InterruptionCause.notInPlan, 'GPT-6 Luna', errorAt, null),
                );
              },
            );

            test('then its stop needs you from hc\'s error.', () {
              expect(needs?.at, allOf(isNotNull, errorAt));
            });
          },
        );
      });

      group(
        'Given a Grok agent started with nothing named, on a server whose Grok\'s recorded list marks grok-4.7 its default, so that a new chat\'s card marks 4.7 256k,',
        () {
          late ModelLists lists;
          late ResumeWorld world;
          late _Agent agent;

          setUp(() async {
            final reads = await recordedLists([AgentKind.grok]);
            await reads.read(AgentKind.grok);
            lists = ModelLists(path: 'config/models.yaml', reads: reads);
            world = await worldOn(lists);
            agent = await world.idleAgent(
              'grok-default-not-in-plan',
              kind: AgentKind.grok,
            );
          });

          test(
            'when its turn stops, hc\'s error in Grok\'s words that Grok 4.7 is not included in your weekly usage, '
            'then a new chat\'s card, which marked 4.7 256k, marks no model for Grok (S743).',
            () async {
              Future<String?> marked() async => (await lists.lists())
                  .singleWhere((each) => each.agent == AgentKind.grok)
                  .ownModel;
              final before = await marked();

              await stopsIn(
                world,
                agent,
                'Grok 4.7 is not included in your weekly usage: '
                'Buy credits or switch to another model to continue.',
              );

              expect([before, await marked()], ['4.7 256k', null]);
            },
          );
        },
      );

      group(
        'Given a Claude chat waiting to move to Grok with nothing named, on a server whose Grok\'s recorded list marks grok-4.7 its default, so that its row names 4.7 256k, and a Grok agent of another chat,',
        () {
          late ResumeWorld world;
          late int waiting;
          late _Agent grok;

          setUp(() async {
            final reads = await recordedLists([AgentKind.grok]);
            await reads.read(AgentKind.grok);
            world = await worldOn(
              ModelLists(path: 'config/models.yaml', reads: reads),
            );
            waiting = (await world.idleAgent('atlas-waiting')).chatId;
            await world.chats.agents.pickAgent(
              waiting,
              NextAgent(agentKind: AgentKind.grok),
            );
            grok = await world.idleAgent(
              'harbor-not-in-plan',
              kind: AgentKind.grok,
            );
          });

          test(
            'when the other chat\'s turn stops, hc\'s error in Grok\'s words that Grok 4.7 is not included in your weekly usage, '
            'then the waiting chat\'s row, which named 4.7 256k, names no model for Grok (S743).',
            () async {
              String? named() =>
                  world.chats.list.rowOf(waiting)!.nextAgent!.model;
              final before = named();

              await stopsIn(
                world,
                grok,
                'Grok 4.7 is not included in your weekly usage: '
                'Buy credits or switch to another model to continue.',
              );

              expect([before, named()], ['4.7 256k', null]);
            },
          );
        },
      );

      group(
        'Given a Grok agent on a server whose Grok never listed its models, its config naming gpt-6-luna, so that a new chat\'s card marks it,',
        () {
          late ModelLists lists;
          late ResumeWorld world;
          late _Agent agent;

          setUp(() async {
            final folder = (await scratchFolder()).path;
            await File(
              '$folder/config.toml',
            ).writeAsString('[models]\ndefault = "gpt-6-luna"\n');
            lists = ModelLists(
              path: 'config/models.yaml',
              own: OwnDefaults(
                settings: {
                  AgentKind.grok: programOf(
                    AgentKind.grok,
                  )!.settingsIn(folder),
                },
              ),
            );
            world = await worldOn(lists);
            agent = await world.idleAgent(
              'grok-unlisted-not-in-plan',
              kind: AgentKind.grok,
            );
          });

          test(
            'when its turn stops, hc\'s error in Grok\'s words that GPT-6 Luna is not included in your weekly usage, '
            'then a new chat\'s card, which marked gpt-6-luna, marks no model for Grok (S743).',
            () async {
              Future<String?> marked() async => (await lists.lists())
                  .singleWhere((each) => each.agent == AgentKind.grok)
                  .ownModelId;
              final before = await marked();

              await stopsIn(
                world,
                agent,
                'GPT-6 Luna is not included in your weekly usage: '
                'Buy credits or switch to another model to continue.',
              );

              expect([before, await marked()], ['gpt-6-luna', null]);
            },
          );
        },
      );

      group(
        'Given a Grok agent on GPT-6 Luna at low, whose turn stopped on GPT-6 Luna not in its plan, hc\'s error in Grok\'s words,',
        () {
          late ResumeWorld world;
          late _Agent agent;

          setUp(() async {
            world = await worldNow();
            agent = await world.idleAgent(
              'grok-not-in-plan-waits',
              kind: AgentKind.grok,
              model: 'gpt-6-luna',
              effort: 'low',
            );
            await stopsIn(world, agent, _notIncluded);
          });

          test(
            'when the clock comes to a day after hc\'s error, and the server is watched as long as a test watches for what must not happen, '
            'then nothing went into its agent, no key that answers Grok\'s choices and no message, and no process of its own was launched.',
            () async {
              world.clock.moveTo(
                errorAtOf(world, agent.chatId)!.add(const Duration(days: 1)),
              );
              await watchedFor(world, agent);

              expect(
                [
                  world.typedInto(agent.agentId),
                  pressedIn(world, agent.agentId),
                  world.runsFor(agent.chatId),
                ],
                [isEmpty, isEmpty, hasLength(1)],
              );
            },
          );

          test(
            'when you resume all now, '
            'then it\'s none of the chats tried, and it still waits for you since hc\'s error, with no process of its own launched (A348).',
            () async {
              final tried = await world.resume.resumeAll();
              await watchedFor(world, agent);
              final told = world.interruptionOf(agent.chatId);

              expect(
                [tried, told?.waitsForYouSince, world.runsFor(agent.chatId)],
                [
                  isNot(contains(agent.chatId)),
                  errorAtOf(world, agent.chatId),
                  hasLength(1),
                ],
              );
            },
          );
        },
      );

      group(
        'Given a Grok agent on GPT-6 Luna at low, whose turn stopped on GPT-6 Luna not in its plan, hc\'s error in Grok\'s words, and the server stopped,',
        () {
          late ResumeWorld first;
          late _Agent agent;
          late DateTime errorAt;

          setUpAll(() async {
            first = await worldNow();
            agent = await first.idleAgent(
              'grok-not-in-plan-reopen',
              kind: AgentKind.grok,
              model: 'gpt-6-luna',
              effort: 'low',
            );
            await stopsIn(first, agent, _notIncluded);
            errorAt = errorAtOf(first, agent.chatId)!;
            await first.close();
          });

          test(
            'when it starts again, on the same hc and rows, '
            'then its row still tells its turn stopped on a model its plan doesn\'t include, GPT-6 Luna, waiting for you since hc\'s error.',
            () async {
              final world = await ResumeWorld.start(
                builder,
                clock: first.clock,
                core: first.chats.core,
                terminals: first.chats.terminals,
              );
              final told = world.interruptionOf(agent.chatId);

              expect(
                (told?.cause, told?.model, told?.waitsForYouSince),
                (InterruptionCause.notInPlan, 'GPT-6 Luna', errorAt),
              );
            },
          );
        },
      );

      group(
        'Given a Grok agent on GPT-6 Luna at low, on a server listing Grok\'s GPT-6 Luna and its 4.7 256k, at low, medium and high, whose turn stopped on GPT-6 Luna not in its plan, hc\'s error in Grok\'s words, '
        'and its session kept in Grok\'s home as its recorded first turn\'s rest left it,',
        () {
          late ResumeWorld world;
          late _Agent agent;

          setUpAll(() async {
            final home = (await scratchFolder()).path;
            await grokKeepsAsAt(home, 'grok-not-in-plan-picked', grokRest(1));
            world = await worldNow(
              models: '''
grok:
  models:
    GPT-6 Luna: gpt-6-luna
    4.7 256k: grok-4.7[context=256k]
  efforts: [low, medium, high]
''',
              grokHome: home,
            );
            agent = await world.idleAgent(
              'grok-not-in-plan-picked',
              kind: AgentKind.grok,
              model: 'gpt-6-luna',
              effort: 'low',
            );
            await stopsIn(world, agent, _notIncluded);
          });

          group(
            'when you pick 4.7 256k at low 5 minutes later, and its new process reports in at rest,',
            () {
              late String relaunched;
              late Interruption? told;
              late DateTime? errorAt;
              late List<ChatItem> page;
              final heard = <ChatItem>[];

              setUpAll(() async {
                final watching = world.chats.agents.liveLines
                    .where((live) => live.chatId == agent.chatId)
                    .listen((live) => heard.add(live.line));
                addTearDown(watching.cancel);
                errorAt = errorAtOf(world, agent.chatId);
                world.clock.moveTo(
                  world.clock.now().add(const Duration(minutes: 5)),
                );
                await world.picks!.pick(
                  agent.chatId,
                  model: '4.7 256k',
                  effort: 'low',
                );
                await until(
                  () => world.runsFor(agent.chatId).length == 2,
                  what: 'its relaunch',
                );
                relaunched = world.latestTerminalOf(agent.chatId);
                await world.status(relaunched, 'idle');
                await until(
                  () => world.typedInto(relaunched).isNotEmpty,
                  what: 'its resume',
                );
                told = world.interruptionOf(agent.chatId);
                page = (await world.chats.streams.page(agent.chatId)).items;
              });

              test(
                'then its agent is launched again resuming its session, on Grok 4.7 at its 256k, at low.',
                () {
                  expect(
                    world.runsFor(agent.chatId).last,
                    containsAllInOrder([
                      '-m',
                      'grok-4.7[context=256k]',
                      '--effort',
                      'low',
                      '--resume',
                      'grok-not-in-plan-picked',
                    ]),
                  );
                },
              );

              test(
                'then "Continue where you stopped." goes into its new process, and nothing went into the one its plan stopped.',
                () {
                  expect(
                    [
                      world.typedInto(relaunched),
                      world.typedInto(agent.agentId),
                    ],
                    [
                      [resumeNote],
                      isEmpty,
                    ],
                  );
                },
              );

              test(
                'then a device that watched and one that opens it then both read one line of that stop, Grok\'s, on GPT-6 Luna its plan doesn\'t include, from hc\'s error (S747).',
                () {
                  final line = (
                    AgentKind.grok,
                    InterruptionCause.notInPlan,
                    'GPT-6 Luna',
                    errorAt,
                  );
                  expect(
                    [
                      for (final items in [heard, page])
                        [
                          for (final item in items)
                            if (item.kind == ChatItemKind.stopped)
                              (
                                item.stop?.agentKind,
                                item.stop?.cause,
                                item.stop?.model,
                                item.at,
                              ),
                        ],
                    ],
                    [
                      [line],
                      [line],
                    ],
                  );
                },
              );

              test('then its row waits for you no more.', () {
                expect(
                  (told?.cause, told?.waitsForYouSince),
                  (InterruptionCause.notInPlan, null),
                );
              });
            },
          );
        },
      );

      group(
        'Given a Grok agent on GPT-6 Luna at low, whose turn stopped on GPT-6 Luna not in its plan, hc\'s error in Grok\'s words,',
        () {
          late ResumeWorld world;
          late _Agent agent;

          setUp(() async {
            world = await worldNow();
            agent = await world.idleAgent(
              'grok-not-in-plan-message',
              kind: AgentKind.grok,
              model: 'gpt-6-luna',
              effort: 'low',
            );
            await stopsIn(world, agent, _notIncluded);
          });

          test(
            'when you send "Count the files." as it waits, and the server is watched as long as a test watches for what must not happen, '
            'then it\'s held: nothing went into its agent, no process of its own was launched, and it still waits for you since hc\'s error (S506).',
            () async {
              await world.chats.agents.sendToChat(
                agent.chatId,
                'Count the files.',
              );
              await watchedFor(world, agent);
              final told = world.interruptionOf(agent.chatId);

              expect(
                [
                  [
                    for (final item in world.chats.agents.heldOf(agent.chatId))
                      item.text,
                  ],
                  world.chats.agents.recordOf(agent.chatId)?.liveAsks,
                  world.typedInto(agent.agentId),
                  world.runsFor(agent.chatId),
                  told?.waitsForYouSince,
                ],
                [
                  ['Count the files.'],
                  isEmpty,
                  isEmpty,
                  hasLength(1),
                  errorAtOf(world, agent.chatId),
                ],
              );
            },
          );

          test(
            'when its coordinator sends it "Run the tests." as it waits, as `ruddr agent send` does, and the server is watched as long as a test watches for what must not happen, '
            'then it\'s held: nothing went into its agent, no process of its own was launched, and it still waits for you since hc\'s error (S506).',
            () async {
              await world.chats.agents.sendToChat(
                agent.chatId,
                'Run the tests.',
                caller: 'coordinator',
              );
              await watchedFor(world, agent);
              final told = world.interruptionOf(agent.chatId);

              expect(
                [
                  world.chats.agents.heldOf(agent.chatId).length,
                  world.chats.agents.recordOf(agent.chatId)?.liveAsks,
                  world.typedInto(agent.agentId),
                  world.runsFor(agent.chatId),
                  told?.waitsForYouSince,
                ],
                [
                  1,
                  isEmpty,
                  isEmpty,
                  hasLength(1),
                  errorAtOf(world, agent.chatId),
                ],
              );
            },
          );
        },
      );

      group(
        'Given a Grok agent on GPT-6 Luna at low, on a server listing Grok\'s GPT-6 Luna and its 4.7 256k, at low, medium and high, whose turn stopped on GPT-6 Luna not in its plan, hc\'s error in Grok\'s words, '
        'and your message "Count the files." sent as it waits,',
        () {
          late ResumeWorld world;
          late _Agent agent;

          setUpAll(() async {
            world = await worldNow(
              models: '''
grok:
  models:
    GPT-6 Luna: gpt-6-luna
    4.7 256k: grok-4.7[context=256k]
  efforts: [low, medium, high]
''',
            );
            agent = await world.idleAgent(
              'grok-not-in-plan-held',
              kind: AgentKind.grok,
              model: 'gpt-6-luna',
              effort: 'low',
            );
            await stopsIn(world, agent, _notIncluded);
            await world.chats.agents.sendToChat(
              agent.chatId,
              'Count the files.',
            );
          });

          group(
            'when you pick 4.7 256k at low, and its new process reports in at rest,',
            () {
              late String relaunched;

              setUpAll(() async {
                await world.picks!.pick(
                  agent.chatId,
                  model: '4.7 256k',
                  effort: 'low',
                );
                await until(
                  () => world.runsFor(agent.chatId).length == 2,
                  what: 'its relaunch',
                );
                relaunched = world.latestTerminalOf(agent.chatId);
                await world.status(relaunched, 'idle');
                await until(
                  () => world.typedInto(relaunched).length == 2,
                  what: 'its resume, then your message',
                );
              });

              test(
                'then "Continue where you stopped." goes into its new process, then "Count the files.", and nothing into the one its plan stopped (S506).',
                () {
                  expect(
                    [
                      world.typedInto(relaunched),
                      world.typedInto(agent.agentId),
                    ],
                    [
                      [resumeNote, 'Count the files.'],
                      isEmpty,
                    ],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a Grok agent on GPT-6 Luna at low, on a server listing Grok\'s GPT-6 Luna at low, medium and high, whose turn stopped on GPT-6 Luna not in its plan, hc\'s error in Grok\'s words,',
        () {
          late ResumeWorld world;
          late _Agent agent;

          setUpAll(() async {
            world = await worldNow(
              models: '''
grok:
  models:
    GPT-6 Luna: gpt-6-luna
  efforts: [low, medium, high]
''',
            );
            agent = await world.idleAgent(
              'grok-not-in-plan-effort',
              kind: AgentKind.grok,
              model: 'gpt-6-luna',
              effort: 'low',
            );
            await stopsIn(world, agent, _notIncluded);
          });

          test(
            'when you pick GPT-6 Luna at medium, its effort alone, and the server is watched as long as a test watches for what must not happen, '
            'then it still waits for you on GPT-6 Luna since hc\'s error, with no process of its own launched and nothing typed (S506).',
            () async {
              await world.picks!.pick(
                agent.chatId,
                model: 'GPT-6 Luna',
                effort: 'medium',
              );
              await watchedFor(world, agent);
              final told = world.interruptionOf(agent.chatId);

              expect(
                [
                  told?.model,
                  told?.waitsForYouSince,
                  world.runsFor(agent.chatId),
                  world.typedInto(agent.agentId),
                ],
                [
                  'GPT-6 Luna',
                  errorAtOf(world, agent.chatId),
                  hasLength(1),
                  isEmpty,
                ],
              );
            },
          );
        },
      );

      group(
        'Given a Grok agent launched on Grok\'s own, on a server listing Grok\'s GPT-6 Luna and its 4.7 256k, at low, medium and high, whose turn stopped on GPT-6 Luna not in its plan, hc\'s error in Grok\'s words, before its session named a model (A348),',
        () {
          late ResumeWorld world;
          late _Agent agent;

          setUp(() async {
            final home = (await scratchFolder()).path;
            await grokKeepsAsAt(home, 'grok-not-in-plan-own', grokRest(1));
            world = await worldNow(
              models: '''
grok:
  models:
    GPT-6 Luna: gpt-6-luna
    4.7 256k: grok-4.7[context=256k]
  efforts: [low, medium, high]
''',
              grokHome: home,
            );
            agent = await world.idleAgent(
              'grok-not-in-plan-own',
              kind: AgentKind.grok,
            );
            await stopsIn(world, agent, _notIncluded);
          });

          test(
            'when you pick GPT-6 Luna at medium, its effort alone, and the server is watched as long as a test watches for what must not happen, '
            'then it still waits for you since hc\'s error, with no process of its own launched and nothing typed.',
            () async {
              await world.picks!.pick(
                agent.chatId,
                model: 'GPT-6 Luna',
                effort: 'medium',
              );
              await watchedFor(world, agent);
              final told = world.interruptionOf(agent.chatId);

              expect(
                [
                  told?.waitsForYouSince,
                  world.runsFor(agent.chatId),
                  world.typedInto(agent.agentId),
                ],
                [errorAtOf(world, agent.chatId), hasLength(1), isEmpty],
              );
            },
          );

          test(
            'when you pick 4.7 256k at low, '
            'then its agent is launched again resuming its session, on Grok 4.7 at its 256k, at low.',
            () async {
              await world.picks!.pick(
                agent.chatId,
                model: '4.7 256k',
                effort: 'low',
              );
              await until(
                () => world.runsFor(agent.chatId).length == 2,
                what: 'its relaunch',
              );

              expect(
                world.runsFor(agent.chatId).last,
                containsAllInOrder([
                  '-m',
                  'grok-4.7[context=256k]',
                  '--effort',
                  'low',
                  '--resume',
                  'grok-not-in-plan-own',
                ]),
              );
            },
          );
        },
      );

      group('Given a Grok agent on Grok 4.7 at low, idle,', () {
        late ResumeWorld world;
        late _Agent agent;

        setUpAll(() async {
          world = await worldNow();
          agent = await world.idleAgent(
            'grok-in-plan',
            kind: AgentKind.grok,
            model: 'grok-4.7',
            effort: 'low',
          );
        });

        test(
          'when its turn works, then hc says error in Grok\'s words "Server error (500): Something went wrong on our side. Wait a minute and send again.", '
          'then its row tells its turn stopped on Grok at capacity, naming no model, its next try a minute after hc\'s error.',
          () async {
            await stopsIn(
              world,
              agent,
              'Server error (500): Something went wrong on our side. '
              'Wait a minute and send again.',
            );
            final told = world.interruptionOf(agent.chatId);
            final errorAt = errorAtOf(world, agent.chatId);

            expect(
              (told?.cause, told?.model, told?.nextTryAt),
              (
                InterruptionCause.capacity,
                null,
                errorAt?.add(const Duration(minutes: 1)),
              ),
            );
          },
        );
      });
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
