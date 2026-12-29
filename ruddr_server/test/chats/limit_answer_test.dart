import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart' show resumeNote;
import 'package:test/test.dart';

import '../hc/support/fake_core.dart' show FakeHcError;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/fake_clock.dart';
import 'support/limit_screens.dart';
import 'support/resume_world.dart';

/// Claude's usage-limit question, answered for you (S182; agents.md, Auto
/// resume; asks/p1 A): with no subscription that has room, Ruddr answers
/// "Wait here, then continue automatically" the moment the question shows,
/// by that option's own key, once; Claude holds its turn and goes on at the
/// reset, so Ruddr's own try waits 5 minutes past it. Claude's screens are
/// built from its own strings (support/limit_screens.dart).
void main() {
  final limitAt = DateTime.utc(2026, 11, 25, 17);
  final reset = DateTime.utc(2026, 11, 25, 19, 30);

  /// [world]'s Claude agent of [session] at rest, its screen showing Claude's
  /// limit question over [options] once its turn stops on its usage limit
  /// at 17:00, resetting at 19:30, as Claude Code writes it; hc says error.
  /// Claude takes its wait option's digit, as its select takes one: its
  /// screen then shows it holds the turn, unless it isn't [drawnAgain]; hc
  /// refuses the first key it's asked for when it [refusesFirst]. With
  /// [changesTo], its menu changes to those options as the screen's first
  /// read is taken, while that read's reply, [options], is on its way.
  Future<({String agentId, int chatId, String path})> stoppedAtLimit(
    ResumeWorld world,
    String session, {
    required List<String> options,
    List<String>? changesTo,
    bool drawnAgain = true,
    bool refusesFirst = false,
  }) async {
    final agent = await world.idleAgent(session);
    final terminals = world.chats.terminals;
    terminals.screens[agent.agentId] = claudeLimitScreen(options);
    if (changesTo != null) {
      var first = true;
      terminals.answeringRead = (terminal) {
        if (terminal != agent.agentId || !first) return;
        first = false;
        terminals.screens[terminal] = claudeLimitScreen(changesTo);
      };
    }
    final shown = changesTo ?? options;
    final waits = '${shown.indexOf(waitHere) + 1}';
    var refuses = refusesFirst;
    terminals.onKeys = (terminal, keys) {
      if (refuses) {
        refuses = false;
        throw FakeHcError('unavailable', 'the terminal is resuming');
      }
      if (drawnAgain && terminal == agent.agentId && keys.single == waits) {
        terminals.screens[terminal] = claudeHeldScreen();
      }
    };
    await world.writes(agent.path, [
      claudeApiError(
        'limit',
        'You\'ve hit your limit · resets 7:30pm',
        limitAt,
        error: 'rate_limit',
        apiError: 'usage_limit_reached',
        resetsAt: reset,
      ),
    ]);
    await world.status(agent.agentId, 'error');
    return agent;
  }

  /// The keys [world]'s hc was asked to press on [agentId]'s terminal, in
  /// order.
  List<String> pressedOn(ResumeWorld world, String agentId) => [
    for (final press in world.chats.terminals.pressed)
      if (press.startsWith('$agentId ')) press.substring(agentId.length + 1),
  ];

  withServerpod(
    'Claude\'s limit question, answered for you',
    (builder, _) {
      group(
        'Given a Claude agent at rest, with no subscription that has room,',
        () {
          group(
            'when its turn stops at 17:00 on its usage limit, which resets at 19:30, '
            'and its screen asks what to do: Stop and wait for limit to reset, Wait here, then continue automatically when the limit resets, and Upgrade your plan,',
            () {
              late ResumeWorld world;
              late ({String agentId, int chatId, String path}) agent;
              late Interruption? told;
              late ChatPage page;

              setUpAll(() async {
                world = await ResumeWorld.start(
                  builder,
                  clock: FakeClock(limitAt),
                );
                agent = await stoppedAtLimit(
                  world,
                  's182-answered',
                  options: [stopAndWait, waitHere, upgradePlan],
                );
                await until(
                  () => world.chats.agents
                      .switchLinesOf(agent.chatId)
                      .any((line) => line.id.startsWith('answer:')),
                  what: 'the answer\'s line',
                );
                told = world.interruptionOf(agent.chatId);
                page = await world.chats.transcripts.page(agent.chatId);
              });

              test(
                'then its wait option\'s key, 2, is pressed on its screen, once.',
                () {
                  expect(pressedOn(world, agent.agentId), ['2']);
                },
              );

              test(
                'then its row tells the answer at 17:00, Ruddr\'s own try five minutes past the reset, at 19:35.',
                () {
                  expect(
                    [told?.answeredAt, told?.resetsAt, told?.nextTryAt],
                    [limitAt, reset, DateTime.utc(2026, 11, 25, 19, 35)],
                  );
                },
              );

              test(
                'then its page holds Ruddr\'s line of the answer, at 17:00: "Answered for you: Wait here, then continue automatically when the limit resets".',
                () {
                  expect(
                    [
                      for (final item in page.items)
                        if (item.id.startsWith('answer:'))
                          (item.kind, item.text, item.at),
                    ],
                    [
                      (
                        ChatItemKind.notice,
                        'Answered for you: '
                            'Wait here, then continue automatically when the limit resets',
                        limitAt,
                      ),
                    ],
                  );
                },
              );
            },
          );

          group(
            'when its turn stops at 17:00 on its usage limit, which resets at 19:30, '
            'and its screen asks what to do: Switch to usage credits, Upgrade your plan, Stop and wait for limit to reset, and Wait here, then continue automatically when the limit resets,',
            () {
              late ResumeWorld world;
              late ({String agentId, int chatId, String path}) agent;

              setUpAll(() async {
                world = await ResumeWorld.start(
                  builder,
                  clock: FakeClock(limitAt),
                );
                agent = await stoppedAtLimit(
                  world,
                  's182-order',
                  options: [
                    switchToCredits,
                    upgradePlan,
                    stopAndWait,
                    waitHere,
                  ],
                );
                await until(
                  () => world.interruptionOf(agent.chatId)?.answeredAt != null,
                  what: 'the answer',
                );
              });

              test(
                'then only its wait option\'s key, 4, is pressed: neither usage credits nor the upgrade.',
                () {
                  expect(pressedOn(world, agent.agentId), ['4']);
                },
              );
            },
          );

          group(
            'when its turn stops at 17:00 on its usage limit, which resets at 19:30, '
            'and its screen asks what to do with no option that waits: Stop and wait for limit to reset, and Upgrade your plan, '
            'and Ruddr\'s look at it ends,',
            () {
              late ResumeWorld world;
              late ({String agentId, int chatId, String path}) agent;
              late Interruption? told;

              setUpAll(() async {
                world = await ResumeWorld.start(
                  builder,
                  clock: FakeClock(limitAt),
                  questionWithin: const Duration(seconds: 1),
                );
                agent = await stoppedAtLimit(
                  world,
                  's182-other-question',
                  options: [stopAndWait, upgradePlan],
                );
                await until(
                  () => world.logLines.contains(
                    'chat ${agent.chatId}\'s usage limit asks nothing Ruddr answers',
                  ),
                  what: 'the end of Ruddr\'s look',
                );
                told = world.interruptionOf(agent.chatId);
              });

              test('then nothing is pressed on its screen.', () {
                expect(pressedOn(world, agent.agentId), isEmpty);
              });

              test(
                'then its row tells no answer, its try a minute past the reset, at 19:31, as before.',
                () {
                  expect(
                    [told?.answeredAt, told?.nextTryAt],
                    [null, DateTime.utc(2026, 11, 25, 19, 31)],
                  );
                },
              );
            },
          );

          group(
            'when its turn stops at 17:00 on its usage limit, which resets at 19:30, its screen asking what to do with Wait here on key 2, '
            'and as Ruddr reads it, its menu changes to Stop and wait for limit to reset, and Upgrade your plan on key 2, '
            'and Ruddr\'s look at it ends,',
            () {
              late ResumeWorld world;
              late ({String agentId, int chatId, String path}) agent;

              setUpAll(() async {
                world = await ResumeWorld.start(
                  builder,
                  clock: FakeClock(limitAt),
                  questionWithin: const Duration(seconds: 1),
                );
                agent = await stoppedAtLimit(
                  world,
                  's182-stale-menu',
                  options: [stopAndWait, waitHere, upgradePlan],
                  changesTo: [stopAndWait, upgradePlan],
                );
                await until(
                  () =>
                      pressedOn(world, agent.agentId).isNotEmpty ||
                      world.logLines.contains(
                        'chat ${agent.chatId}\'s usage limit asks nothing Ruddr answers',
                      ),
                  what: 'the end of Ruddr\'s look',
                );
              });

              test(
                'then nothing is pressed on its screen, the upgrade\'s key 2 neither.',
                () {
                  expect(pressedOn(world, agent.agentId), isEmpty);
                },
              );
            },
          );

          group(
            'when its turn stops at 17:00 on its usage limit, which resets at 19:30, its screen asking what to do with Wait here on key 2, '
            'and as Ruddr reads it, its menu changes to Stop and wait for limit to reset, Upgrade your plan, and Wait here on key 3,',
            () {
              late ResumeWorld world;
              late ({String agentId, int chatId, String path}) agent;

              setUpAll(() async {
                world = await ResumeWorld.start(
                  builder,
                  clock: FakeClock(limitAt),
                );
                agent = await stoppedAtLimit(
                  world,
                  's182-moved-menu',
                  options: [stopAndWait, waitHere, upgradePlan],
                  changesTo: [stopAndWait, upgradePlan, waitHere],
                );
                await until(
                  () =>
                      world.logLines.contains(
                        'chat ${agent.chatId}\'s limit question still shows after its answer',
                      ) ||
                      world.interruptionOf(agent.chatId)?.answeredAt != null,
                  what: 'the answer',
                );
              });

              test(
                'then only Wait here\'s key as it shows now, 3, is pressed, once.',
                () {
                  expect(pressedOn(world, agent.agentId), ['3']);
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude agent whose turn stopped at 17:00 on its usage limit, which resets at 19:30, '
        'and whose screen, its limit question on it with Wait here on key 2, isn\'t drawn again once Ruddr pressed that key and looked for its end,',
        () {
          late ResumeWorld world;
          late ({String agentId, int chatId, String path}) agent;

          setUpAll(() async {
            world = await ResumeWorld.start(
              builder,
              clock: FakeClock(limitAt),
              questionWithin: const Duration(seconds: 1),
            );
            agent = await stoppedAtLimit(
              world,
              's653-undrawn',
              options: [stopAndWait, waitHere, upgradePlan],
              drawnAgain: false,
            );
            await until(
              () => world.logLines.contains(
                'chat ${agent.chatId}\'s limit question still shows after its answer',
              ),
              what: 'the end of Ruddr\'s look',
            );
          });

          group(
            'when hc reports it blocked on a question of its own, and Ruddr has read its screen again,',
            () {
              setUpAll(() async {
                var reads = 0;
                world.chats.terminals.onRead = (_) => reads++;
                world.chats.terminals.status(
                  agent.agentId,
                  'blocked',
                  kind: 'question',
                );
                // The block's own look, then its answer's two.
                await until(() => reads >= 3, what: 'its screen\'s reads');
                await world.resume.close();
              });

              test(
                'then key 2, which would answer that question, is not pressed again (S653).',
                () {
                  expect(pressedOn(world, agent.agentId), ['2']);
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude agent whose turn stopped at 17:00 on its usage limit, which resets at 19:30, '
        'and whose screen, its limit question on it with Wait here on key 2, isn\'t drawn again once Ruddr pressed that key,',
        () {
          late ResumeWorld world;
          late ({String agentId, int chatId, String path}) agent;

          setUp(() async {
            // Ruddr would look for ten minutes for the question's end.
            world = await ResumeWorld.start(
              builder,
              clock: FakeClock(limitAt),
              questionWithin: const Duration(minutes: 10),
            );
            agent = await stoppedAtLimit(
              world,
              's798-undrawn',
              options: [stopAndWait, waitHere, upgradePlan],
              drawnAgain: false,
            );
            await until(
              () => pressedOn(world, agent.agentId).isNotEmpty,
              what: 'the answer\'s key',
            );
          });

          test(
            'when its agent ends, '
            'then Ruddr looks for the question\'s end no more, and tells no answer.',
            () async {
              world.chats.terminals.exit(agent.agentId);
              await until(
                () => world.logLines.contains(
                  'chat ${agent.chatId}\'s limit question still shows after its answer',
                ),
                what: 'the end of Ruddr\'s look',
              );

              expect(world.interruptionOf(agent.chatId)?.answeredAt, isNull);
            },
          );
        },
      );

      group(
        'Given a Claude agent whose turn stopped at 17:00 on its usage limit, which resets at 19:30, '
        'and whose screen shows its limit question with Wait here on key 2, which hc refused as Ruddr pressed it,',
        () {
          late ResumeWorld world;
          late ({String agentId, int chatId, String path}) agent;

          setUpAll(() async {
            world = await ResumeWorld.start(builder, clock: FakeClock(limitAt));
            agent = await stoppedAtLimit(
              world,
              's660-refused',
              options: [stopAndWait, waitHere, upgradePlan],
              refusesFirst: true,
            );
            await until(
              () => pressedOn(world, agent.agentId).isNotEmpty,
              what: 'the key hc refused',
            );
          });

          group('when hc reports it blocked on a question of its own,', () {
            setUpAll(() async {
              world.chats.terminals.status(
                agent.agentId,
                'blocked',
                kind: 'question',
              );
              await until(
                () => world.interruptionOf(agent.chatId)?.answeredAt != null,
                what: 'the answer',
              );
            });

            test('then key 2 is asked of hc again, once (S660).', () {
              expect(pressedOn(world, agent.agentId), ['2', '2']);
            });
          });
        },
      );

      group(
        'Given a Claude agent whose turn stopped at 17:00 on its usage limit, which resets at 19:30, '
        'and whose limit question Ruddr answered then, Wait here,',
        () {
          late ResumeWorld world;
          late ({String agentId, int chatId, String path}) agent;

          setUp(() async {
            world = await ResumeWorld.start(builder, clock: FakeClock(limitAt));
            agent = await stoppedAtLimit(
              world,
              's182-held',
              options: [stopAndWait, waitHere, upgradePlan],
            );
            await until(
              () => world.interruptionOf(agent.chatId)?.answeredAt != null,
              what: 'the answer',
            );
          });

          group(
            'when the clock comes to 19:31, a minute past the reset, no turn of its since, '
            'and auto resume stops after what it does then,',
            () {
              setUp(() async {
                world.clock.moveTo(DateTime.utc(2026, 11, 25, 19, 31));
                await world.resume.close();
              });

              test('then nothing went into its agent.', () {
                expect(world.typedInto(agent.agentId), isEmpty);
              });
            },
          );

          group(
            'when the clock comes to 19:35, five minutes past the reset, no turn of its since,',
            () {
              setUp(() async {
                world.clock.moveTo(DateTime.utc(2026, 11, 25, 19, 35));
                await until(
                  () => world.typedInto(agent.agentId).isNotEmpty,
                  what: 'Ruddr\'s own try',
                );
              });

              test(
                'then Ruddr\'s own try goes in: "Continue where you stopped.".',
                () {
                  expect(world.typedInto(agent.agentId), [resumeNote]);
                },
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
