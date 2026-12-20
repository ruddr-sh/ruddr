import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show Teammate;
import '../transcripts/support/fixtures.dart' show appendLines, linesThrough;
import '../transcripts/support/goal_lines.dart';
import 'support/compaction_world.dart' show claudePrompt, claudeReply;
import 'support/model_world.dart';

/// A chat's goal and its loop on its model's stream (S531; goals.md, It
/// stands on the box's head): its model carries them as last read, and
/// each change comes as a `goal` event, its goal and loop as they stand
/// then, which the device takes in the model's place. The chats are made
/// up.
void main() {
  DateTime at(int minute) => DateTime.utc(2026, 12, 19, 9, minute);

  /// Chat [chatId]'s goal and loop as [stream]'s device holds them: its
  /// latest model's, or the goal event's that came after it; and whether
  /// its model came (mechanics only).
  ({bool modeled, ChatGoal? goal, ChatLoop? loop}) heldOf(
    ModelStream stream,
    int chatId,
  ) {
    ({bool modeled, ChatGoal? goal, ChatLoop? loop}) held = (
      modeled: false,
      goal: null,
      loop: null,
    );
    for (final event in stream.events) {
      if (event.chatId != chatId) continue;
      if (event.kind == ChatModelEventKind.model) {
        held = (
          modeled: true,
          goal: event.model?.goal,
          loop: event.model?.loop,
        );
      } else if (event.kind == ChatModelEventKind.goal && held.modeled) {
        held = (modeled: true, goal: event.goal, loop: event.loop);
      }
    }
    return held;
  }

  withServerpod(
    'A chat\'s goal and loop on its model\'s stream',
    (builder, _) {
      group(
        'Given the chat "ada" whose transcript holds your /goal "Capture B with no search history" at 09:01,',
        () {
          late ModelWorld world;
          late Teammate ada;

          setUp(() async {
            world = await ModelWorld.start(builder, readsGoals: true);
            ada = await world.chatWith('ada', [
              claudePrompt('p1', 'Plan the parser.', at(0)),
              claudeGoalStatus(
                'g1',
                at(1),
                condition: 'Capture B with no search history',
                met: false,
                sentinel: true,
              ),
              claudeReply('r1', 'Working on it.', at(2), tokens: 1000),
            ], last: 'Working on it.');
          });

          test(
            'when a device watches the models, '
            'then it holds ada\'s goal unchecked since 09:01, taking Clear, and no loop.',
            () async {
              final stream = world.watch();
              await stream.until(
                (_) => heldOf(stream, ada.chatId).goal != null,
                what: 'ada\'s goal',
              );
              final held = heldOf(stream, ada.chatId);

              expect(
                [held.goal?.toJson(), held.loop],
                [
                  ChatGoal(
                    objective: 'Capture B with no search history',
                    state: ChatGoalState.unchecked,
                    since: at(1),
                    actions: [GoalAction.clear],
                  ).toJson(),
                  null,
                ],
              );
            },
          );

          test(
            'when a device holding its goal watches, and its transcript reads its goal met at 09:03, '
            'then a goal event tells the device no goal stands.',
            () async {
              final stream = world.watch();
              await stream.until(
                (_) => heldOf(stream, ada.chatId).goal != null,
                what: 'ada\'s goal',
              );
              final path = (await world.chats.transcripts.transcriptsOf(
                ada.chatId,
              )).last.path;
              await appendLines(path, [
                claudeGoalStatus(
                  'g2',
                  at(3),
                  condition: 'Capture B with no search history',
                  met: true,
                  iterations: 1,
                ),
              ]);
              await stream.until(
                (_) => heldOf(stream, ada.chatId).goal == null,
                what: 'ada\'s goal met',
              );

              final told = [
                for (final event in stream.events)
                  if (event.kind == ChatModelEventKind.goal &&
                      event.chatId == ada.chatId)
                    event,
              ];

              expect(told.last.goal, isNull);
            },
          );
        },
      );

      test(
        'Given the chat "bea" whose transcript holds Claude\'s loop recording, L461\'s, through its CronCreate\'s result at 11:53:24, '
        'when a device watches the models, '
        'then it holds bea\'s loop every 60 seconds, its next firing at 11:54:22.',
        () async {
          final world = await ModelWorld.start(builder, readsGoals: true);
          final bea = await world.chatWith('bea', [
            ...linesThrough('claude/loop.jsonl', 'aae70907'),
            claudeReply(
              'r1',
              'Scheduled.',
              DateTime.utc(2026, 12, 19, 11, 53, 30),
              tokens: 1000,
            ),
          ], last: 'Scheduled.');

          final stream = world.watch();
          await stream.until(
            (_) => heldOf(stream, bea.chatId).loop != null,
            what: 'bea\'s loop',
          );
          final loop = heldOf(stream, bea.chatId).loop;

          expect(
            (loop?.everySeconds, loop?.nextAt),
            (60, DateTime.utc(2026, 12, 19, 11, 54, 22, 160)),
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
