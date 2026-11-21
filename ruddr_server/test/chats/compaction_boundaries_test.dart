import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/agents/settings_file.dart';
import 'package:ruddr_server/src/chats/claude_windows.dart';
import 'package:ruddr_server/src/chats/compactions.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:serverpod/serverpod.dart' show Session;
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart';

void main() {
  withServerpod('Compaction boundaries', (builder, _) {
    Future<AgentView> idleChat(
      CompactionWorld world, {
      int tokens = 40000,
      Duration ago = const Duration(seconds: 5),
    }) async {
      final agent = await world.launch();
      final at = DateTime.now().toUtc().subtract(ago);
      final path = '${(await scratchFolder()).path}/idle.jsonl';
      await writeLines(path, [
        claudeReply(
          'reply',
          'Ready.',
          at.subtract(const Duration(seconds: 1)),
          tokens: tokens,
        ),
        claudeTurnEnd('end', at),
      ]);
      await world.labelSession(agent.id, path);
      await world.status(agent.id, 'idle');
      await until(() => world.list.rowOf(agent.chatId)?.lastTurnEndedAt == at);
      return agent;
    }

    group('Given a first send whose interrupt is awaiting hc,', () {
      late CompactionWorld world;
      late AgentView agent;
      late Completer<void> release;
      late Future<void> first;

      setUpAll(() async {
        world = await CompactionWorld.start(builder);
        agent = await idleChat(world);
        release = Completer<void>();
        addTearDown(() {
          if (!release.isCompleted) release.complete();
        });
        final entered = Completer<void>();
        final answer = world.core.onCall;
        world.core.onCall = (method, params) {
          if (method == 'terminal.interrupt') {
            entered.complete();
            return release.future.then((_) => answer(method, params));
          }
          return answer(method, params);
        };
        first = world.agents.send(agent.id, 'First', interrupt: true);
        await entered.future;
      });

      group('when a second send arrives before the interrupt reply,', () {
        late List<String> sent;

        setUpAll(() async {
          final second = world.agents.send(agent.id, 'Second');
          await pumpEventQueue();
          release.complete();
          await Future.wait([first, second]);
          sent = world.typedInto(agent.id);
        });

        test(
          'then the agent receives the messages in their requested order.',
          () {
            expect(sent, ['First', 'Second']);
          },
        );
      });
    });

    group('Given an idle chat whose attempted send hc explicitly refused,', () {
      late CompactionWorld world;
      late AgentView agent;
      Object? refusal;

      setUpAll(() async {
        world = await CompactionWorld.start(builder);
        agent = await idleChat(world);
        world.terminals.refuseSend = 'unavailable';
        try {
          await world.agents.send(agent.id, 'Not typed');
        } on Object catch (error) {
          refusal = error;
        }
        world.terminals.refuseSend = null;
      });

      group('when you ask to compact without sending another message,', () {
        late List<String> sent;

        setUpAll(() async {
          await world.compactor.compact(agent.chatId);
          try {
            await until(() => world.typedInto(agent.id).contains('/compact'));
          } on TimeoutException {
            // A refused send started no turn; capture the missing compact.
          }
          sent = world.typedInto(agent.id);
        });

        test(
          'then that refused send does not make Compact wait for a nonexistent turn.',
          () {
            expect(refusal, isA<AgentException>());
            expect(sent, ['Not typed', '/compact']);
          },
        );
      });
    });

    group(
      'Given an idle chat already compacted by the idle rule in its current stretch,',
      () {
        late CompactionWorld before;
        late AgentView agent;

        setUpAll(() async {
          before = await CompactionWorld.start(
            builder,
            idleAfter: const Duration(hours: 1),
          );
          agent = await idleChat(
            before,
            tokens: 160000,
            ago: const Duration(minutes: 51),
          );
          await before.compactor.close();
          final due = Compactor(
            agents: before.agents,
            transcripts: before.transcripts,
            list: before.list,
            log: before.log,
          );
          addTearDown(due.close);
          due.start();
          await until(() => before.typedInto(agent.id).contains('/compact'));
          await until(() => before.agents.unansweredIn(agent.id) == 0);
          await due.close();
          await before.close();
        });

        group('when the server restarts before another turn ends,', () {
          late List<String> sent;

          setUpAll(() async {
            final after = await CompactionWorld.start(
              builder,
              core: before.core,
              terminals: before.terminals,
            );
            await until(
              () => after.list.rowOf(agent.chatId)?.lastTurnEndedAt != null,
            );
            try {
              await until(
                () => after.typedInto(agent.id).length > 1,
                within: absentFor,
              );
            } on TimeoutException {
              // A second idle compact is forbidden in the same stretch.
            }
            sent = after.typedInto(agent.id);
          });

          test(
            'then the existing idle compaction record prevents a second one.',
            () {
              expect(sent, ['/compact']);
            },
          );
        });
      },
    );

    group(
      'Given an overdue idle compaction whose record is still being written,',
      () {
        late CompactionWorld world;
        late AgentView agent;
        late Completer<void> release;
        late Completer<void> recorded;

        setUpAll(() async {
          world = await CompactionWorld.start(
            builder,
            idleAfter: const Duration(hours: 1),
          );
          agent = await idleChat(
            world,
            tokens: 160000,
            ago: const Duration(minutes: 51),
          );
          await world.compactor.close();
          release = Completer<void>();
          recorded = Completer<void>();
          addTearDown(() {
            if (!release.isCompleted) release.complete();
          });
          final entered = Completer<void>();
          final log = CompactionLog(
            withSession: <T>(Future<T> Function(Session) action) async {
              if (!entered.isCompleted) {
                entered.complete();
                await release.future;
              }
              final result = await action(builder.build());
              if (!recorded.isCompleted) recorded.complete();
              return result;
            },
          );
          final compactor = Compactor(
            agents: world.agents,
            transcripts: world.transcripts,
            list: world.list,
            log: log,
          );
          addTearDown(compactor.close);
          compactor.start();
          await entered.future;
        });

        group(
          'when you turn auto-compaction off before that write finishes,',
          () {
            late List<String> sent;

            setUpAll(() async {
              await world.agents.setAutoCompact(agent.chatId, false);
              release.complete();
              await recorded.future;
              try {
                await until(
                  () => world.typedInto(agent.id).isNotEmpty,
                  within: absentFor,
                );
              } on TimeoutException {
                // The idle rule must re-check its switch before typing.
              }
              sent = world.typedInto(agent.id);
            });

            test('then the disabled idle rule types nothing.', () {
              expect(sent, isEmpty);
            });
          },
        );
      },
    );
    group(
      'Given an overdue idle compaction whose record is still being written,',
      () {
        late CompactionWorld world;
        late AgentView agent;
        late Completer<void> release;
        late Completer<void> recorded;
        late CompactionLog log;
        late List<String> logs;

        setUpAll(() async {
          world = await CompactionWorld.start(
            builder,
            idleAfter: const Duration(hours: 1),
          );
          agent = await idleChat(
            world,
            tokens: 160000,
            ago: const Duration(minutes: 51),
          );
          await world.compactor.close();
          release = Completer<void>();
          recorded = Completer<void>();
          addTearDown(() {
            if (!release.isCompleted) release.complete();
          });
          final entered = Completer<void>();
          log = CompactionLog(
            withSession: <T>(Future<T> Function(Session) action) async {
              if (!entered.isCompleted) {
                entered.complete();
                await release.future;
              }
              final result = await action(builder.build());
              if (!recorded.isCompleted) recorded.complete();
              return result;
            },
          );
          logs = [];
          final compactor = Compactor(
            agents: world.agents,
            transcripts: world.transcripts,
            list: world.list,
            log: log,
            logLine: logs.add,
          );
          addTearDown(compactor.close);
          compactor.start();
          await entered.future;
        });

        group(
          'when the agent begins working before that write finishes,',
          () {
            late List<String> sent;
            late CompactionCause? cause;
            late CompactionCause? afterRestart;

            setUpAll(() async {
              await world.status(agent.id, 'working');
              release.complete();
              await recorded.future;
              await until(() => logs.isNotEmpty);
              sent = world.typedInto(agent.id);
              // A manual compaction from the terminal has no server send.
              final lineAt = DateTime.now().toUtc();
              cause = log.causeAt(agent.chatId, lineAt);
              final reloaded = CompactionLog(
                withSession: <T>(action) => action(builder.build()),
              );
              await reloaded.start();
              afterRestart = reloaded.causeAt(agent.chatId, lineAt);
            });

            test(
              'then the dropped request neither types nor claims a later compaction.',
              () {
                expect(sent, isEmpty);
                expect(cause, isNull);
                expect(afterRestart, isNull);
              },
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);

  group('Given malformed Claude settings containing a private value,', () {
    late ClaudeWindows windows;
    late List<String> logs;
    const privateValue = 'made-up-private-settings-value';

    setUpAll(() async {
      final path = await claudeSettings({});
      await File(path).writeAsString('{"token":"$privateValue",broken}');
      logs = [];
      windows = ClaudeWindows(
        settings: claudeSettingsFile(path, log: logs.add),
      );
    });

    group('when the context window is read,', () {
      late int? window;
      late String logged;

      setUpAll(() {
        window = windows.of('claude-haiku-5-5');
        logged = logs.join('\n');
      });

      test(
        'then the unavailable window is reported without copying settings content.',
        () {
          expect(window, isNull);
          expect(logged, isNotEmpty);
          expect(logged, isNot(contains(privateValue)));
        },
      );
    });
  });
}
