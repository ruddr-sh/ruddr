import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart' show TurnEndKind;
import 'package:test/test.dart';

import '../../../tool/live/work.dart';
import '../../../tool/recordings_hold.dart';
import '../../agents/support/fleet_shows.dart' show statusShown;
import '../../chats/support/chat_world.dart';
import '../../hc/support/waits.dart' show until;
import '../../integration/test_tools/serverpod_test_tools.dart';
import '../../transcripts/support/fixtures.dart' show scratchFolder;
import 'kit.dart';

/// What an agent writes as it works beside a plain turn (S850), on [kit], its
/// recorded kit: each step of its live run's work session (tool/live/work.dart)
/// read by the server as a chat of its own. A step its kit holds no recording
/// of yet is skipped, until a live run's is taken.
void workContract(Kit kit) {
  /// Why the check of [step] is skipped; null when it runs.
  String? unless(String step) => switch (workOf(kit.kind)) {
    _ when kit.holds('work/$step.jsonl') => null,
    final steps when steps.any((each) => each.name == step) =>
      'its kit holds no recording of it yet: its live run makes one',
    _ => 'its live run has no such step',
  };

  withServerpod(
    'The contract of an agent\'s work, through the server',
    (builder, _) {
      /// A chat of the agent whose session wrote [lines].
      Future<(ChatWorld, AgentView)> chatOf(Iterable<String> lines) async {
        final world = await ChatWorld.start(builder);
        final agent = await world.launch(kind: kit.kind);
        await statusShown(world.agents, world.terminals, agent.id, 'idle');
        final path = '${(await scratchFolder()).path}/session.jsonl';
        await File(
          path,
        ).writeAsString([for (final line in lines) '$line\n'].join());
        await world.labelSession(agent.id, sessionId: 'work', path: path);
        return (world, agent);
      }

      Future<List<ChatItem>> threadOf(Iterable<String> lines) async {
        final (world, agent) = await chatOf(lines);
        return (await world.streams.page(agent.chatId)).items;
      }

      /// Your messages in the thread of [step]'s recording, each its words.
      Future<List<String?>> yoursIn(String step) async => [
        for (final item in await threadOf(kit.lines('work/$step.jsonl')))
          if (item.kind == ChatItemKind.userText) item.text,
      ];

      /// How many commands the session that wrote [lines] left running.
      Future<int?> leftIn(Iterable<String> lines) async {
        final (world, agent) = await chatOf(lines);
        final left = await world.transcripts.leftRunning(
          agent.chatId,
          agent.id,
        );
        return left?.commands.length;
      }

      test(
        'Given a session that left a command running and ended its turn, '
        'when it is read then, and again once the command ended, '
        'then one command runs, and then none.',
        () async {
          final lines = kit.lines('work/left_running.jsonl');

          final then = await leftIn(whileItRuns(lines));
          final after = await leftIn(lines);

          expect([then, after], [1, 0]);
        },
        skip: unless('left_running'),
      );

      test(
        'Given a session you wrote to as it ran a command, '
        'when its thread is read, '
        'then each of your two messages stands once.',
        () async {
          final yours = await yoursIn('queued');

          expect(yours, [
            startsWith('Run '),
            'Also end your reply with the word zeta.',
          ]);
        },
        skip: unless('queued'),
      );

      test(
        'Given a session whose turn you cut short, '
        'when it is read, '
        'then its turn ended by your stop, your one message in its thread, and no call of it runs still.',
        () async {
          final (world, agent) = await chatOf(kit.lines('work/stopped.jsonl'));
          await until(
            () => world.list.lastTurnEndingOf(agent.chatId) != null,
            what: "its turn's end",
          );
          final items = (await world.streams.page(agent.chatId)).items;

          expect(
            [
              world.list.lastTurnEndingOf(agent.chatId)!.kind,
              for (final item in items)
                if (item.kind == ChatItemKind.userText) item.text,
              for (final item in items)
                if (item.running) 'running: ${item.toolSummary}',
            ],
            [TurnEndKind.interrupted, startsWith('Run `sleep 40` ')],
          );
        },
        skip: unless('stopped'),
      );

      test(
        'Given a session that wrote a file and changed it, '
        'when its thread is read, '
        'then its two changes of the file stand, neither running still.',
        () async {
          final items = await threadOf(kit.lines('work/files.jsonl'));

          expect(
            [
              for (final item in items)
                if (item.toolKind == ToolKind.edit)
                  (item.toolSummary?.split('/').last, item.running),
            ],
            [('tide.txt', false), ('tide.txt', false)],
          );
        },
        skip: unless('files'),
      );

      test(
        'Given a Codex that said each step before it took it, '
        'when its thread is read, '
        'then those are its words on the way, and its last alone its reply.',
        () async {
          final items = await threadOf(kit.lines('work/files.jsonl'));

          final said = [
            for (final item in items)
              if (item.kind == ChatItemKind.progressNote ||
                  item.kind == ChatItemKind.assistantText)
                item.kind,
          ];
          expect(
            [said.toSet(), said.indexOf(ChatItemKind.assistantText)],
            [
              {ChatItemKind.progressNote, ChatItemKind.assistantText},
              said.length - 1,
            ],
          );
        },
        skip: kit.kind == AgentKind.codex
            ? unless('files')
            : 'Codex alone labels its words on the way',
      );

      test(
        'Given a session that took a long paste of yours, '
        'when its thread is read, '
        'then it stands as you sent it.',
        () async {
          expect(await yoursIn('pasted'), [longPaste]);
        },
        skip: unless('pasted'),
      );

      /// The steps of a goal that the thread of [step]'s recording draws.
      Future<List<GoalStep>> goalIn(String step) async => [
        for (final item in await threadOf(kit.lines('work/$step.jsonl')))
          ?item.goalLine?.step,
      ];

      test(
        'Given a session that met the goal you set, '
        'when its thread is read, '
        'then its goal is set, and met at last.',
        () async {
          final steps = await goalIn('goal_met');

          expect([steps.first, steps.last], [GoalStep.started, GoalStep.met]);
        },
        skip: unless('goal_met'),
      );

      test(
        'Given a session whose goal you paused, '
        'when its thread is read, '
        'then its goal is set, and paused at last.',
        () async {
          final steps = await goalIn('goal_paused');

          expect(
            [steps.first, steps.last],
            [GoalStep.started, GoalStep.paused],
          );
        },
        skip: unless('goal_paused'),
      );

      test(
        'Given a session whose goal you cleared, '
        'when its thread is read, '
        'then its goal is cleared at last.',
        () async {
          expect((await goalIn('goal_cleared')).last, GoalStep.cleared);
        },
        skip: unless('goal_cleared'),
      );

      test(
        'Given a session that set itself a wake, and woke, '
        'when its thread is read, '
        'then your one message is the one you sent.',
        () async {
          expect(await yoursIn('woken'), hasLength(1));
        },
        skip: unless('woken'),
      );

      test(
        'Given a session you had compact its context, and wrote to after, '
        'when its thread is read, '
        'then its compaction stands before your message.',
        () async {
          final items = await threadOf(kit.lines('work/compacted.jsonl'));

          expect(
            [
              for (final item in items)
                if (item.kind == ChatItemKind.compaction ||
                    item.text == 'Reply with one word: after.')
                  item.kind,
            ],
            [ChatItemKind.compaction, ChatItemKind.userText],
          );
        },
        skip: unless('compacted'),
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
