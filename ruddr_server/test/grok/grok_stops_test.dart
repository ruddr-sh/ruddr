import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/grok/grok_stops.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart' show resumeNote;
import 'package:test/test.dart';

import '../chats/support/fake_clock.dart';
import '../chats/support/resume_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';

typedef _Agent = ({String agentId, int chatId, String path});

/// A Grok chat comes back by itself after its stops, as Claude's and
/// Codex's do (S359; agents.md, Auto resume; other-agents.md, How it
/// stops): Grok tries a failed request again in its turn itself, telling hc
/// it works in its words, then says error in its words of why, and nothing
/// of that turn reaches its store. Each stop's words are those S359's probe
/// recorded of Grok 2.0.9: its lost connection on xAI's own service, its
/// rate limit, server error and output limit at a server of the probe's.
/// Each of hc's errors is its own stop, a try of Ruddr's that fails again
/// too.
void main() {
  withServerpod('Grok\'s stops', (builder, _) {
    /// A Grok agent of [session], idle on a new world whose clock runs from
    /// now, to the second: hc dates a status by its own clock.
    Future<(ResumeWorld, _Agent)> grokNow(String session) async {
      final world = await ResumeWorld.start(
        builder,
        clock: FakeClock(
          DateTime.fromMillisecondsSinceEpoch(
            DateTime.now().millisecondsSinceEpoch ~/ 1000 * 1000,
            isUtc: true,
          ),
        ),
      );
      final agent = await world.idleAgent(session, kind: AgentKind.grok);
      return (world, agent);
    }

    /// When hc said chat [chatId]'s agent is in error, as its record keeps
    /// it.
    DateTime? errorAtOf(ResumeWorld world, int chatId) =>
        world.chats.agents.recordOf(chatId)?.liveTerminal?.errorAt;

    group(
      'Given a Grok agent whose tries told hc "Connection failed | Retrying (10/10)",',
      () {
        late ResumeWorld world;
        late _Agent agent;

        setUpAll(() async {
          (world, agent) = await grokNow('grok-lost');
          await world.status(
            agent.agentId,
            'working',
            msg: 'Connection failed | Retrying (10/10)',
          );
        });

        group(
          'when hc says error, in Grok\'s words "Connection failed: Check your network and try again.",',
          () {
            late Interruption? told;
            late DateTime? errorAt;

            setUpAll(() async {
              await world.status(
                agent.agentId,
                'error',
                msg: 'Connection failed: Check your network and try again.',
              );
              await until(() => world.interruptionOf(agent.chatId) != null);
              told = world.interruptionOf(agent.chatId);
              errorAt = errorAtOf(world, agent.chatId);
            });

            test(
              'then its turn stopped on a lost connection at hc\'s error, no try yet, its next a minute after.',
              () {
                expect(
                  (told?.cause, told?.since, told?.attempt, told?.nextTryAt),
                  (
                    InterruptionCause.connection,
                    errorAt,
                    0,
                    errorAt?.add(const Duration(minutes: 1)),
                  ),
                );
              },
            );

            test('then its error is no stop that needs you.', () {
              expect(
                world.chats.list.stopNeedingYou(
                  world.chats.list.rowOf(agent.chatId)!,
                ),
                isNull,
              );
            });
          },
        );
      },
    );

    group(
      'Given a Grok agent whose turn stopped on a lost connection, hc\'s error in Grok\'s words,',
      () {
        late ResumeWorld world;
        late _Agent agent;
        late DateTime errorAt;

        setUpAll(() async {
          (world, agent) = await grokNow('grok-goes-on');
          await world.status(
            agent.agentId,
            'working',
            msg: 'Connection failed | Retrying (10/10)',
          );
          await world.status(
            agent.agentId,
            'error',
            msg: 'Connection failed: Check your network and try again.',
          );
          await until(() => world.interruptionOf(agent.chatId) != null);
          errorAt = errorAtOf(world, agent.chatId)!;
        });

        test(
          'when the clock comes to a minute after hc\'s error, '
          'then "Continue where you stopped." goes into its agent.',
          () async {
            world.clock.moveTo(errorAt.add(const Duration(minutes: 1)));
            await until(() => world.typedInto(agent.agentId).isNotEmpty);

            expect(world.typedInto(agent.agentId), [resumeNote]);
          },
        );
      },
    );

    group(
      'Given a Grok agent whose turn stopped on a lost connection, hc\'s error in Grok\'s words, and whose first try of Ruddr\'s went in,',
      () {
        late ResumeWorld world;
        late _Agent agent;
        late DateTime firstErrorAt;

        setUpAll(() async {
          (world, agent) = await grokNow('grok-again');
          await world.status(
            agent.agentId,
            'working',
            msg: 'Connection failed | Retrying (10/10)',
          );
          await world.status(
            agent.agentId,
            'error',
            msg: 'Connection failed: Check your network and try again.',
          );
          await until(() => world.interruptionOf(agent.chatId) != null);
          firstErrorAt = errorAtOf(world, agent.chatId)!;
          world.clock.moveTo(firstErrorAt.add(const Duration(minutes: 1)));
          await until(() => world.typedInto(agent.agentId).isNotEmpty);
        });

        group(
          'when that try fails again, its tries and hc\'s error in Grok\'s words, its store holding nothing of either turn,',
          () {
            late Interruption? told;
            late DateTime? errorAt;

            setUpAll(() async {
              await world.status(
                agent.agentId,
                'working',
                msg: 'Connection failed | Retrying (10/10)',
              );
              await world.status(
                agent.agentId,
                'error',
                msg: 'Connection failed: Check your network and try again.',
              );
              await until(
                () => errorAtOf(world, agent.chatId) != firstErrorAt,
                what: 'hc\'s second error',
              );
              errorAt = errorAtOf(world, agent.chatId);
              await until(
                () => world.interruptionOf(agent.chatId)?.lastAt == errorAt,
                what: 'the second stop told',
              );
              told = world.interruptionOf(agent.chatId);
            });

            test(
              'then its turn stopped again on a lost connection since the first, one try of Ruddr\'s made, its next two minutes after hc\'s second error.',
              () {
                expect(
                  (told?.cause, told?.since, told?.attempt, told?.nextTryAt),
                  (
                    InterruptionCause.connection,
                    firstErrorAt,
                    1,
                    errorAt?.add(const Duration(minutes: 2)),
                  ),
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given a Grok agent at work as its computer fell asleep,',
      () {
        late ResumeWorld world;
        late _Agent agent;

        setUpAll(() async {
          (world, agent) = await grokNow('grok-slept');
          await world.status(agent.agentId, 'working');
        });

        // What follows the title is made up: no probe met these words.
        test(
          'when hc says error, in Grok\'s words "Connection stalled: Nothing came for a while.", '
          'then its turn stops on a lost connection, its next try a minute after hc\'s error (S866).',
          () async {
            await world.status(
              agent.agentId,
              'error',
              msg: 'Connection stalled: Nothing came for a while.',
            );
            await until(
              () => world.interruptionOf(agent.chatId) != null,
              what: 'its interruption',
            );

            expect(
              (
                world.interruptionOf(agent.chatId)?.cause,
                world.interruptionOf(agent.chatId)?.nextTryAt,
              ),
              (
                InterruptionCause.connection,
                errorAtOf(world, agent.chatId)?.add(const Duration(minutes: 1)),
              ),
            );
          },
        );
      },
    );

    test(
      'Given Grok\'s words "No response from the model: Send your message again.", '
      'when Ruddr reads why its turn stopped, '
      'then it\'s a lost connection (S866).',
      () {
        final cause = grokCauseOf(
          'No response from the model: Send your message again.',
        );

        expect(cause, InterruptionCause.connection);
      },
    );

    test(
      'Given Grok\'s words "Request timed out: Send your message again.", '
      'when Ruddr reads why its turn stopped, '
      'then it\'s a lost connection (S866).',
      () {
        final cause = grokCauseOf(
          'Request timed out: Send your message again.',
        );

        expect(cause, InterruptionCause.connection);
      },
    );

    group(
      'Given a Grok agent whose try told hc "Rate limited | Retrying (1/15)",',
      () {
        late ResumeWorld world;
        late _Agent agent;

        setUpAll(() async {
          (world, agent) = await grokNow('grok-rate');
          await world.status(
            agent.agentId,
            'working',
            msg: 'Rate limited | Retrying (1/15)',
          );
        });

        test(
          'when hc says error, in its provider\'s words "requests: Rate limit reached for requests. Please try again later.", '
          'then its turn stops on the capacity, its next try a minute after hc\'s error.',
          () async {
            await world.status(
              agent.agentId,
              'error',
              msg:
                  'requests: Rate limit reached for requests. Please try '
                  'again later.',
            );
            await until(() => world.interruptionOf(agent.chatId) != null);

            expect(
              (
                world.interruptionOf(agent.chatId)?.cause,
                world.interruptionOf(agent.chatId)?.nextTryAt,
              ),
              (
                InterruptionCause.capacity,
                errorAtOf(world, agent.chatId)?.add(const Duration(minutes: 1)),
              ),
            );
          },
        );
      },
    );

    group(
      'Given a Grok agent whose tries told hc "Server error (500) | Retrying (1/15)",',
      () {
        late ResumeWorld world;
        late _Agent agent;

        setUpAll(() async {
          (world, agent) = await grokNow('grok-server');
          await world.status(
            agent.agentId,
            'working',
            msg: 'Server error (500) | Retrying (1/15)',
          );
        });

        test(
          'when hc says error, in Grok\'s words "Server error (500): Something went wrong on our side. Wait a minute and send again.", '
          'then its turn stops on the capacity, its next try a minute after hc\'s error.',
          () async {
            await world.status(
              agent.agentId,
              'error',
              msg:
                  'Server error (500): Something went wrong on our side. '
                  'Wait a minute and send again.',
            );
            await until(() => world.interruptionOf(agent.chatId) != null);

            expect(
              (
                world.interruptionOf(agent.chatId)?.cause,
                world.interruptionOf(agent.chatId)?.nextTryAt,
              ),
              (
                InterruptionCause.capacity,
                errorAtOf(world, agent.chatId)?.add(const Duration(minutes: 1)),
              ),
            );
          },
        );
      },
    );

    group(
      'Given a Grok agent whose last words at work told hc "Rate limited | Retrying (1/15)",',
      () {
        late ResumeWorld world;
        late _Agent agent;

        setUpAll(() async {
          (world, agent) = await grokNow('grok-truncated');
          await world.status(
            agent.agentId,
            'working',
            msg: 'Rate limited | Retrying (1/15)',
          );
        });

        group(
          'when hc says error, in Grok\'s words "Response truncated: The model hit its output limit.",',
          () {
            late ({String item, DateTime? at})? stop;
            late DateTime? errorAt;
            late Interruption? held;

            setUpAll(() async {
              await world.status(
                agent.agentId,
                'error',
                msg: 'Response truncated: The model hit its output limit.',
              );
              await until(
                () =>
                    world.chats.list.stopNeedingYou(
                      world.chats.list.rowOf(agent.chatId)!,
                    ) !=
                    null,
              );
              stop = world.chats.list.stopNeedingYou(
                world.chats.list.rowOf(agent.chatId)!,
              );
              errorAt = errorAtOf(world, agent.chatId);
              held = world.interruptionOf(agent.chatId);
            });

            test(
              'then its error is a stop that needs you, from hc\'s error.',
              () {
                expect(stop?.at, errorAt);
              },
            );

            test('then nothing tries it again.', () {
              expect(held, isNull);
            });
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
