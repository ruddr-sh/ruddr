import 'package:ruddr_server/src/agents/agent_service.dart' show LiveLine;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart' show resumeNote;
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../machine/support/given_accounts.dart';
import 'support/compaction_world.dart'
    show claudePrompt, claudeReply, claudeTurnEnd;
import 'support/fake_clock.dart';
import 'support/limit_world.dart';
import 'support/resume_world.dart';

typedef _Agent = ({String agentId, int chatId, String path});

/// A line of a chat as these tests read it: its kind, the words of a message
/// from another agent, and the window a limit or its wait names.
typedef _Line = (ChatItemKind, String?, UsageWindowKind?);

/// A usage limit is said once in its chat while the wait for its reset
/// stands (L689): what comes to its agent meanwhile starts a turn the same
/// limit refuses, which draws nothing new, neither Ruddr's line of it nor
/// Claude Code's own.
void main() {
  final at = DateTime.utc(2026, 11, 27, 9);
  final fiveHoursBack = DateTime.utc(2026, 11, 27, 14);
  final nextFiveHoursBack = DateTime.utc(2026, 11, 27, 19);
  final secondWeekBack = DateTime.utc(2026, 11, 29, 4);
  final mainWeekBack = DateTime.utc(2026, 11, 30, 14);

  final secondWithRoom = [
    fiveHoursWindow(used: 30, resetsAt: fiveHoursBack),
    weekWindow(used: 20, resetsAt: secondWeekBack),
  ];

  DateTime after(int minutes) => at.add(Duration(minutes: minutes));

  _Line lineOf(ChatItem item) => (
    item.kind,
    item.kind == ChatItemKind.fromAgent ? item.text : null,
    item.subscriptionLine?.window,
  );

  const limit = (
    ChatItemKind.limitReached,
    null,
    UsageWindowKind.fiveHours,
  );
  const wait = (ChatItemKind.limitWait, null, UsageWindowKind.fiveHours);
  const weekLimit = (ChatItemKind.limitReached, null, UsageWindowKind.week);

  /// [world]'s chat of [agent] as its newest page draws it.
  Future<List<_Line>> drawn(LimitWorld world, _Agent agent) async {
    final page = await world.chats.chats.transcripts.page(agent.chatId);
    return page.items.map(lineOf).toList();
  }

  /// [words] of another agent coming to [agent] at [at], and the turn they
  /// start refused by its limit still, resetting at [resetsAt], as Claude
  /// Code 2.1.358 writes it: its own line of it first, then its error.
  Future<void> refused(
    LimitWorld world,
    _Agent agent,
    String words, {
    required DateTime at,
    required DateTime resetsAt,
  }) async {
    world.clock.moveTo(at);
    await world.chats.status(agent.agentId, 'working');
    await world.chats.writes(agent.path, [
      claudePrompt('mail-$words', '<hc from="t9 helper">$words</hc>', at),
      claudeInformational(
        'again-$words',
        'Usage limit reached again · set to continue automatically at 2pm',
        at,
        parent: 'mail-$words',
      ),
    ]);
    await world.limitOf(
      agent,
      id: 'limit-$words',
      at: at,
      resetsAt: resetsAt,
      rateLimitType: 'five_hour',
    );
    await world.chats.readThrough(agent.chatId, agent.path);
  }

  withServerpod(
    'A usage limit said once',
    (builder, _) {
      /// A Claude chat of [session] on Second, whose turn stopped on Second's
      /// five hours at 09:00, resetting at 14:00, with Claude Code's own line
      /// after it, and waits for them: Main's week is all used.
      Future<({LimitWorld world, _Agent agent})> waiting(
        String session,
      ) async {
        final world = await LimitWorld.start(
          builder,
          clock: FakeClock(at),
          main: [weekWindow(used: 100, resetsAt: mainWeekBack)],
          others: {'Second': secondWithRoom},
        );
        final agent = await world.chatOn('Second', session);
        await world.limitOf(
          agent,
          id: 'limit',
          at: at,
          resetsAt: fiveHoursBack,
          rateLimitType: 'five_hour',
        );
        await world.chats.writes(agent.path, [
          claudeInformational(
            'note',
            'Usage limit reached · set to continue automatically at 2pm',
            at,
            parent: 'limit',
          ),
        ]);
        await until(
          () => world.chats.chats.agents
              .switchLinesOf(agent.chatId)
              .any((line) => line.kind == ChatItemKind.limitWait),
          what: 'its wait\'s line',
        );
        return (world: world, agent: agent);
      }

      group(
        'Given a Claude chat on Second waiting since 09:00 for its five hours, which reset at 14:00,',
        () {
          late LimitWorld world;
          late _Agent agent;

          setUpAll(() async {
            (:world, :agent) = await waiting('l689-once');
          });

          group(
            'when three messages of another agent come at 09:05, 09:10 and 09:15, each turn refused by the same limit,',
            () {
              final told = <LiveLine>[];
              late List<_Line> page;
              late ChatListRow row;

              setUpAll(() async {
                final listening = world.chats.chats.agents.liveLines.listen(
                  told.add,
                );
                addTearDown(listening.cancel);
                for (final (words, minutes) in [
                  ('One', 5),
                  ('Two', 10),
                  ('Three', 15),
                ]) {
                  await refused(
                    world,
                    agent,
                    words,
                    at: after(minutes),
                    resetsAt: fiveHoursBack,
                  );
                }
                page = await drawn(world, agent);
                row = world.chats.chats.list.rowOf(agent.chatId)!;
              });

              test(
                'then its thread holds the first limit\'s line, its wait\'s, and the three messages, one after the other.',
                () {
                  expect(page, [
                    limit,
                    wait,
                    (ChatItemKind.fromAgent, 'One', null),
                    (ChatItemKind.fromAgent, 'Two', null),
                    (ChatItemKind.fromAgent, 'Three', null),
                  ]);
                },
              );

              test('then no line of a limit came to who watches it.', () {
                expect(
                  told
                      .where((live) => live.chatId == agent.chatId)
                      .map((live) => lineOf(live.line)),
                  isEmpty,
                );
              });

              test(
                'then its row names its wait, held by the limit it met at 09:00.',
                () {
                  expect(
                    (row.line?.kind, row.interruption?.since),
                    (ChatItemKind.limitWait, at),
                  );
                },
              );
            },
          );
        },
      );

      test(
        'Given a Claude chat on Second waiting since 09:00 for its five hours, which reset at 14:00, a message at 09:05 refused by the same limit, '
        'when the server starts again, '
        'then its thread holds that limit\'s line once.',
        () async {
          final (:world, :agent) = await waiting('l689-restart');
          await refused(
            world,
            agent,
            'One',
            at: after(5),
            resetsAt: fiveHoursBack,
          );
          await world.chats.close();

          await world.restartChats();
          await until(
            () => world.chats.chats.agents.chat(agent.chatId) != null,
            what: 'its chat, read back',
          );

          expect(await drawn(world, agent), [
            limit,
            wait,
            (ChatItemKind.fromAgent, 'One', null),
          ]);
        },
      );

      test(
        'Given a Claude chat on Second waiting since 09:00 for its five hours, which reset at 14:00, '
        'when it goes on at 14:01 and its five hours run out again at 14:30, until 19:00, '
        'then its thread holds that limit\'s line and its wait\'s too.',
        () async {
          final (:world, :agent) = await waiting('l689-later');

          world.clock.moveTo(fiveHoursBack.add(const Duration(minutes: 1)));
          await until(
            () => world.chats.typedInto(agent.agentId).contains(resumeNote),
            what: 'its try at the reset',
          );
          await refused(
            world,
            agent,
            'Later',
            at: fiveHoursBack.add(const Duration(minutes: 30)),
            resetsAt: nextFiveHoursBack,
          );

          expect(await drawn(world, agent), [
            limit,
            wait,
            (ChatItemKind.fromAgent, 'Later', null),
            limit,
            wait,
          ]);
        },
      );

      test(
        'Given a Claude chat on Second waiting since 09:00 for its five hours, which reset at 14:00, '
        'when a message comes at 09:05, its turn refused by Second\'s week, until Nov 29, '
        'then its thread holds the week\'s line too.',
        () async {
          final (:world, :agent) = await waiting('l689-week');

          await world.chats.status(agent.agentId, 'working');
          await world.limitOf(
            agent,
            id: 'week',
            at: after(5),
            resetsAt: secondWeekBack,
            rateLimitType: 'seven_day',
          );

          expect(
            (await drawn(world, agent)).where(
              (line) => line.$1 == ChatItemKind.limitReached,
            ),
            [limit, weekLimit],
          );
        },
      );

      test(
        'Given a Claude chat on Second waiting since 09:00 for its five hours, which reset at 14:00, '
        'when a turn gets through at 09:20, and the same five hours refuse the next at 09:30, '
        'then its thread holds that limit\'s line and its wait\'s after what was said.',
        () async {
          final (:world, :agent) = await waiting('l689-between');

          await world.chats.status(agent.agentId, 'working');
          await world.chats.writes(agent.path, [
            claudePrompt('through', 'Any news?', after(20)),
            claudeReply('news', 'The build passed.', after(20), tokens: 9),
            claudeTurnEnd('end', after(20)),
          ]);
          await world.chats.readThrough(agent.chatId, agent.path);
          await world.chats.status(agent.agentId, 'idle');
          await until(
            () => world.chats.interruptionOf(agent.chatId) == null,
            what: 'its limit over',
          );
          await refused(
            world,
            agent,
            'Next',
            at: after(30),
            resetsAt: fiveHoursBack,
          );

          expect(await drawn(world, agent), [
            limit,
            wait,
            (ChatItemKind.userText, null, null),
            (ChatItemKind.assistantText, null, null),
            (ChatItemKind.fromAgent, 'Next', null),
            limit,
            wait,
          ]);
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
