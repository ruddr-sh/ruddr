import 'dart:convert';

import 'package:ruddr_server/src/antigravity/antigravity_adapter.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/subscriptions.dart' show Subscriptions;
import 'package:ruddr_server/src/transcripts/adapter.dart'
    show endsTurn, resumeNote;
import 'package:ruddr_server/src/transcripts/entry.dart';
import 'package:test/test.dart';

import '../chats/support/fake_clock.dart';
import '../chats/support/resume_world.dart';
import '../contract/support/kit.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../machine/support/given_accounts.dart';
import '../machine/support/machine_world.dart';

typedef _Agent = ({String agentId, int chatId, String path});

/// An Antigravity chat comes back by itself after its stops, as Claude's
/// and Codex's do (S359; agents.md, Auto resume; other-agents.md, How it
/// stops): agy tries a failed request again in its turn itself, each failed
/// try an `ERROR_MESSAGE` step in its own words, and hc's error, in agy's
/// words, ends that turn. S359's probe recorded a lost connection
/// (`transcripts/connection_lost.jsonl`, hc's words beside it); a spent
/// quota and a full service are in agy's own words of them, as its CLI's
/// strings hold them.
void main() {
  /// What S359's probe of agy 1.5.25 recorded, its first turn and the
  /// second one its lost connection stopped.
  final recorded = Kit.named(
    'antigravity',
  ).lines('transcripts/connection_lost.jsonl');

  /// hc's words as agy's lost connection ended its turn (S359's probe).
  const networkIssue =
      'There was a network issue connecting to the server, please try again.';

  /// agy's words of its first failed try (S359's probe).
  const firstTry =
      'API error (attempt 1): request failed: Post '
      '"https://daily-cloudcode-pa.googleapis.com/v1internal:streamGenerateContent?alt=sse": '
      'proxyconnect tcp: dial tcp 127.0.0.1:43461: connect: connection refused';

  /// The clock as it is now, to the second: hc dates a status by its own
  /// clock, which a world's runs from.
  DateTime nowToTheSecond() => DateTime.fromMillisecondsSinceEpoch(
    DateTime.now().millisecondsSinceEpoch ~/ 1000 * 1000,
    isUtc: true,
  );

  /// An `ERROR_MESSAGE` step of agy's, as its transcript writes one: its
  /// [error] words, step [step], made at [at].
  String errorStep(int step, String error, DateTime at) => jsonEncode({
    'step_index': step,
    'source': 'SYSTEM',
    'type': 'ERROR_MESSAGE',
    'status': 'DONE',
    'error': error,
    'created_at': at.toUtc().toIso8601String().replaceFirst('.000', ''),
  });

  /// A message of yours as agy's transcript writes it: [text], step [step],
  /// at [at].
  String userStep(int step, String text, DateTime at) => jsonEncode({
    'step_index': step,
    'source': 'USER_EXPLICIT',
    'type': 'USER_INPUT',
    'status': 'DONE',
    'created_at': at.toUtc().toIso8601String().replaceFirst('.000', ''),
    'content': '<USER_REQUEST>\n$text\n</USER_REQUEST>',
  });

  test(
    'Given S359\'s probe\'s turn that a lost connection stopped, '
    'when its steps are read, '
    'then its eight failed tries read as agy\'s notices of a lost connection, each ending no turn.',
    () {
      const adapter = AntigravityAdapter();

      expect(
        [
          for (final line in recorded)
            if (adapter.parse(line) case final ItemEntry entry
                when entry.item.kind == ChatItemKind.notice)
              (entry.item.failureCause, entry.failure, endsTurn(entry)),
        ],
        List.filled(8, (InterruptionCause.connection, null, false)),
      );
    },
  );

  withServerpod('Antigravity\'s stops', (builder, _) {
    /// When hc said chat [chatId]'s agent is in error, as its record keeps
    /// it.
    DateTime? errorAtOf(ResumeWorld world, int chatId) =>
        world.chats.agents.recordOf(chatId)?.liveTerminal?.errorAt;

    group(
      'Given an Antigravity agent at work whose turn S359\'s probe recorded, its eight tries failing on a lost connection from 19:11:46 to 19:13:59,',
      () {
        late ResumeWorld world;
        late _Agent agent;

        setUpAll(() async {
          world = await ResumeWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 12, 6, 19, 14, 29)),
          );
          agent = await world.idleAgent(
            'agy-lost',
            kind: AgentKind.antigravity,
          );
          await world.status(agent.agentId, 'working');
          await world.writes(agent.path, recorded);
          await world.readThrough(agent.chatId, agent.path);
        });

        group('when hc says error, in agy\'s words "$networkIssue",', () {
          late Interruption? told;
          late DateTime? errorAt;
          late ChatLostConnection? run;
          late List<ChatItem> page;

          setUpAll(() async {
            await world.status(agent.agentId, 'error', msg: networkIssue);
            await until(() => world.interruptionOf(agent.chatId) != null);
            await until(
              () => world.chats.agents.lostConnectionOf(agent.chatId) != null,
            );
            told = world.interruptionOf(agent.chatId);
            errorAt = errorAtOf(world, agent.chatId);
            run = world.chats.agents.lostConnectionOf(agent.chatId);
            page = (await world.chats.streams.page(agent.chatId)).items;
          });

          test(
            'then its turn stopped on a lost connection since its first try, at 19:11:46, its next try a minute after hc\'s error.',
            () {
              expect(
                (told?.cause, told?.since, told?.nextTryAt),
                (
                  InterruptionCause.connection,
                  DateTime.utc(2026, 12, 6, 19, 11, 46),
                  errorAt?.add(const Duration(minutes: 1)),
                ),
              );
            },
          );

          test(
            'then its eight tries make no try of Ruddr\'s: its interruption and its run count none.',
            () {
              expect((told?.attempt, run?.tries), (0, 0));
            },
          );

          test(
            'then its page holds its two messages, its reply, and one lost connection line since 19:11:46 in hc\'s words, and none of its tries\' notices.',
            () {
              expect(
                [
                  for (final item in page)
                    (
                      item.kind,
                      item.text,
                      item.lostConnection?.since,
                      item.lostConnection?.words,
                    ),
                ],
                [
                  (
                    ChatItemKind.userText,
                    'Reply with one word: first.',
                    null,
                    null,
                  ),
                  (ChatItemKind.assistantText, 'first', null, null),
                  (
                    ChatItemKind.userText,
                    'Reply with one word: second.',
                    null,
                    null,
                  ),
                  (
                    ChatItemKind.lostConnection,
                    null,
                    DateTime.utc(2026, 12, 6, 19, 11, 46),
                    networkIssue,
                  ),
                ],
              );
            },
          );
        });
      },
    );

    group(
      'Given an Antigravity agent whose turn stopped on a lost connection, its two tries in the words S359\'s probe recorded, and hc\'s error in agy\'s,',
      () {
        late ResumeWorld world;
        late _Agent agent;
        late DateTime errorAt;

        setUpAll(() async {
          final now = nowToTheSecond();
          world = await ResumeWorld.start(builder, clock: FakeClock(now));
          agent = await world.idleAgent(
            'agy-goes-on',
            kind: AgentKind.antigravity,
          );
          await world.status(agent.agentId, 'working');
          await world.writes(agent.path, [
            userStep(
              0,
              'Reply with one word: second.',
              now.subtract(const Duration(minutes: 3)),
            ),
            errorStep(1, firstTry, now.subtract(const Duration(minutes: 3))),
            errorStep(
              2,
              firstTry.replaceFirst('attempt 1', 'attempt 2'),
              now.subtract(const Duration(minutes: 2)),
            ),
          ]);
          await world.readThrough(agent.chatId, agent.path);
          await world.status(agent.agentId, 'error', msg: networkIssue);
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
      'Given an Antigravity agent at work whose last try failed on a full service, its step in agy\'s own words, "API error (attempt 9): MODEL_CAPACITY_EXHAUSTED",',
      () {
        late ResumeWorld world;
        late _Agent agent;

        setUpAll(() async {
          final now = nowToTheSecond();
          world = await ResumeWorld.start(builder, clock: FakeClock(now));
          agent = await world.idleAgent(
            'agy-capacity',
            kind: AgentKind.antigravity,
          );
          await world.status(agent.agentId, 'working');
          await world.writes(agent.path, [
            userStep(
              0,
              'Reply with one word: full.',
              now.subtract(const Duration(minutes: 1)),
            ),
            errorStep(
              1,
              'API error (attempt 9): MODEL_CAPACITY_EXHAUSTED',
              now.subtract(const Duration(seconds: 10)),
            ),
          ]);
          await world.readThrough(agent.chatId, agent.path);
        });

        test(
          'when hc says error, '
          'then its turn stops on the capacity, its next try a minute after hc\'s error.',
          () async {
            await world.status(agent.agentId, 'error');
            await until(
              () => world.interruptionOf(agent.chatId) != null,
              what: 'its stop',
            );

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
      'Given the machine reading Antigravity\'s account, its Gemini Models\' week used up until three hours on, and an Antigravity agent at work whose turn stopped on its spent quota, its step in agy\'s own words, "You have exhausted your quota on this model.", hc saying so,',
      () {
        late ResumeWorld world;
        late _Agent agent;
        late DateTime reset;
        late Interruption? told;
        late List<ChatItem> lines;

        setUpAll(() async {
          final now = nowToTheSecond();
          reset = now.add(const Duration(hours: 3));
          final clock = FakeClock(now);
          final accounts = GivenAccounts(at: clock.now)
            ..antigravity = [
              weekWindow(
                used: 100,
                resetsAt: reset,
              ).copyWith(name: 'Gemini Models'),
            ];
          final machine = await MachineWorld.start(
            now: clock.now,
            accounts: accounts,
          );
          await machine.machine.readProviders();
          world = await ResumeWorld.start(
            builder,
            clock: clock,
            core: machine.core,
            terminals: machine.terminals,
            rooms: machine.machine,
          );
          agent = await world.idleAgent(
            'agy-quota-read',
            kind: AgentKind.antigravity,
          );
          await world.status(agent.agentId, 'working');
          await world.writes(agent.path, [
            userStep(0, 'Reply with one word: quota.', now),
            errorStep(1, 'You have exhausted your quota on this model.', now),
          ]);
          await world.readThrough(agent.chatId, agent.path);
          await world.status(
            agent.agentId,
            'error',
            msg: 'You have exhausted your quota on this model.',
          );
          await until(
            () => world.interruptionOf(agent.chatId)?.waitsFor != null,
            what: 'its wait',
          );
          told = world.interruptionOf(agent.chatId);
          lines = world.chats.agents.switchLinesOf(agent.chatId);
        });

        test(
          'when its row is read, '
          'then it waits for room, as a Claude chat on Main alone does, going on at the week\'s reset, its next try a minute past it (S640).',
          () {
            expect(
              [told?.cause, told?.waitsFor, told?.goesOnAt, told?.nextTryAt],
              [
                InterruptionCause.usageLimit,
                LimitWait.room,
                reset,
                reset.add(const Duration(minutes: 1)),
              ],
            );
          },
        );

        test(
          'when its chat\'s lines are read, '
          'then its lines say Main\'s week ran out, resetting then, and that it waits for room on Main (S640).',
          () {
            expect(
              [
                for (final line in lines)
                  (
                    line.kind,
                    line.subscriptionLine?.subscription,
                    line.subscriptionLine?.window,
                    line.subscriptionLine?.resetsAt,
                  ),
              ],
              [
                (
                  ChatItemKind.limitReached,
                  Subscriptions.main,
                  UsageWindowKind.week,
                  reset,
                ),
                (ChatItemKind.limitWait, Subscriptions.main, null, null),
              ],
            );
          },
        );

        test(
          'when the clock comes to a minute past the reset, '
          'then "Continue where you stopped." goes into its agent (S640).',
          () async {
            world.clock.moveTo(reset.add(const Duration(minutes: 1)));
            await until(
              () => world.typedInto(agent.agentId).isNotEmpty,
              what: 'its resume',
            );

            expect(world.typedInto(agent.agentId), [resumeNote]);
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
