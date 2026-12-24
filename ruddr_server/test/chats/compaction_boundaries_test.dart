import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/claude/claude_settings.dart';
import 'package:ruddr_server/src/chats/compactions.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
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
      await rowRead(
        world.list,
        agent.chatId,
        (row) => row.lastTurnEndedAt == at,
      );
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
            await rowRead(
              after.list,
              agent.chatId,
              (row) => row.lastTurnEndedAt != null,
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
        'then the window is Claude\'s auto, 400000 tokens, as Claude runs without settings it can\'t read, and the unreadable file is reported without copying settings content.',
        () {
          expect(window, 400000);
          expect(logged, isNotEmpty);
          expect(logged, isNot(contains(privateValue)));
        },
      );
    });
  });
}
