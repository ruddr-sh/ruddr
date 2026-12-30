import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart';
import 'package:test/test.dart';

import '../antigravity/support/antigravity_steps.dart'
    show
        antigravityGoesOn,
        antigravityResult,
        antigravityRuns,
        antigravityTaskTold;
import '../chats/support/compaction_world.dart'
    show
        claudeBackgroundCall,
        claudeCommandCall,
        claudeCommandEnded,
        claudePrompt,
        claudeReply,
        claudeTaskNotice,
        claudeTaskStarted,
        claudeTurnEnd,
        codexPrompt,
        codexReply;
import '../chats/support/relaunch_fixtures.dart' show antigravityStep;
import '../chats/support/resume_world.dart' show codexTurnEnd;
import '../grok/support/grok_lines.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/agent_moves.dart';
import 'support/fixtures.dart';
import 'support/turn_chats.dart';

/// Each turn has its start and its end, though neither draws a line (S966;
/// quiet.md, *Whose turn it is* and The lone `·`): one that its agent ends with a
/// lone `·` is over, and what Ruddr types in by itself begins another. So what
/// the agent answers its team there folds into the run, and is no message to you,
/// in the chat's map, on its pages and by its map's pieces, for every agent.
void main() {
  /// [minute]:[second] past 10:00 on 29 December 2026.
  DateTime at(int minute, [int second = 0]) =>
      DateTime.utc(2026, 12, 29, 10, minute, second);

  const mail = '<hc from="t12 builder">done: S1.</hc>';
  final step = typedNote(['unit S1 · passed, round 1']);
  const noteOnReview =
      'harbor-review page note n3 on lib/mooring.dart:12 at 74271bd · “Can this be fixed?”';

  withServerpod(
    'A quiet turn',
    (sessionBuilder, _) {
      group(
        'Given Claude\'s turn your "Publish the plan." began, over with a lone `·` after its call, then a member\'s mail, which it answers with "S1 lands.",',
        () {
          late AgentMoves moves;

          setUpAll(() async {
            moves = await chatHolding(sessionBuilder, AgentKind.claude, [
              claudePrompt('p1', 'Publish the plan.', at(0)),
              claudeCommandCall('c1', 'ruddr page publish plan', at(0, 1)),
              claudeCommandEnded('c1', 'plan v1', at(0, 2)),
              claudeReply('q1', '·', at(0, 3), tokens: 3000),
              claudeTurnEnd('e1', at(0, 4)),
              claudePrompt('m1', mail, at(1)),
              claudeCommandCall('c2', 'git show', at(1, 1)),
              claudeCommandEnded('c2', '74271bd', at(1, 2)),
              claudeReply('r1', 'S1 lands.', at(1, 3), tokens: 3000),
              claudeTurnEnd('e2', at(1, 4)),
            ]);
          });

          test(
            'when its history is read back a few lines at a time, '
            'then your message is its only bubble.',
            () async {
              final bubbles = await bubblesOf(moves, pieces: false);

              expect(bubbles, ['Publish the plan.']);
            },
          );

          test(
            'when its map is read, '
            'then the map counts your message as its only one.',
            () async {
              final messages = await messagesIn(moves);

              expect(messages, 1);
            },
          );
        },
      );

      test(
        'Given Codex\'s turn your "Publish the plan." began, over with a lone `·`, then a member\'s mail, which it answers with "S1 lands.", '
        'when its map is read, '
        'then the map counts your message as its only one.',
        () async {
          final moves = await chatHolding(sessionBuilder, AgentKind.codex, [
            codexPrompt('p1', 'Publish the plan.', at(0)),
            codexReply('q1', '·', at(0, 3)),
            codexTurnEnd(at(0, 4)),
            codexPrompt('m1', mail, at(1)),
            codexReply('r1', 'S1 lands.', at(1, 3)),
            codexTurnEnd(at(1, 4)),
          ]);

          final messages = await messagesIn(moves);

          expect(messages, 1);
        },
      );

      test(
        'Given Grok\'s turn your "Publish the plan." began, over with a lone `·`, then a member\'s mail, which it answers with "S1 lands.", '
        'when its map is read, '
        'then the map counts your message as its only one.',
        () async {
          final moves = await chatHolding(sessionBuilder, AgentKind.grok, [
            grokUser('s-1', 1, 'Publish the plan.', at(0)),
            grokReply('s-1', 2, '·', at(0, 3)),
            grokTurn('s-1', 1, at(0, 4)),
            grokUser('s-1', 3, mail, at(1)),
            grokReply('s-1', 4, 'S1 lands.', at(1, 3)),
            grokTurn('s-1', 2, at(1, 4)),
          ]);

          final messages = await messagesIn(moves);

          expect(messages, 1);
        },
      );

      test(
        'Given Antigravity\'s turn your "Publish the plan." began, over with a lone `·` after its call, then a member\'s mail, which it answers with "S1 lands.", '
        'when its map is read, '
        'then the map counts your message as its only one.',
        () async {
          final moves = await chatHolding(
            sessionBuilder,
            AgentKind.antigravity,
            [
              antigravityStep(
                0,
                'USER_INPUT',
                at(0),
                content: 'Publish the plan.',
              ),
              antigravityRuns(1, 'ruddr page publish plan', at(0, 1)),
              antigravityResult(2, at(0, 2)),
              antigravityStep(
                3,
                'PLANNER_RESPONSE',
                at(0, 3),
                content: '·',
                model: 'gemini-4-hydrogen-low',
              ),
              antigravityStep(4, 'USER_INPUT', at(1), content: mail),
              antigravityStep(
                5,
                'PLANNER_RESPONSE',
                at(1, 3),
                content: 'S1 lands.',
                model: 'gemini-4-hydrogen-low',
              ),
            ],
          );

          final messages = await messagesIn(moves);

          expect(messages, 1);
        },
      );

      group(
        'Given Claude\'s turn your "Publish the plan." began, over with "The plan is up.", then a unit\'s step that Ruddr typed in, which it answers with "S1 lands.",',
        () {
          late AgentMoves moves;

          setUpAll(() async {
            moves = await chatHolding(sessionBuilder, AgentKind.claude, [
              claudePrompt('p1', 'Publish the plan.', at(0)),
              claudeCommandCall('c1', 'ruddr page publish plan', at(0, 1)),
              claudeCommandEnded('c1', 'plan v1', at(0, 2)),
              claudeReply('r1', 'The plan is up.', at(0, 3), tokens: 3000),
              claudeTurnEnd('e1', at(0, 4)),
              claudePrompt('w1', step, at(1)),
              claudeCommandCall('c2', 'git show', at(1, 1)),
              claudeCommandEnded('c2', '74271bd', at(1, 2)),
              claudeReply('r2', 'S1 lands.', at(1, 3), tokens: 3000),
              claudeTurnEnd('e2', at(1, 4)),
            ]);
          });

          test(
            'when its history is read back a few lines at a time, '
            'then your message and its answer are its only bubbles.',
            () async {
              final bubbles = await bubblesOf(moves, pieces: false);

              expect(bubbles, ['Publish the plan.', 'The plan is up.']);
            },
          );

          test(
            'when its map is read, '
            'then the map counts your message and its answer as its only two.',
            () async {
              final messages = await messagesIn(moves);

              expect(messages, 2);
            },
          );
        },
      );

      test(
        'Given Codex\'s turn your "Publish the plan." began, over with "The plan is up.", then a unit\'s step that Ruddr typed in, which it answers with "S1 lands.", '
        'when its map is read, '
        'then the map counts your message and its answer as its only two.',
        () async {
          final moves = await chatHolding(sessionBuilder, AgentKind.codex, [
            codexPrompt('p1', 'Publish the plan.', at(0)),
            codexReply('r1', 'The plan is up.', at(0, 3)),
            codexTurnEnd(at(0, 4)),
            codexPrompt('w1', step, at(1)),
            codexReply('r2', 'S1 lands.', at(1, 3)),
            codexTurnEnd(at(1, 4)),
          ]);

          final messages = await messagesIn(moves);

          expect(messages, 2);
        },
      );

      test(
        'Given Grok\'s turn your "Publish the plan." began, over with "The plan is up.", then a unit\'s step that Ruddr typed in, which it answers with "S1 lands.", '
        'when its map is read, '
        'then the map counts your message and its answer as its only two.',
        () async {
          final moves = await chatHolding(sessionBuilder, AgentKind.grok, [
            grokUser('s-1', 1, 'Publish the plan.', at(0)),
            grokReply('s-1', 2, 'The plan is up.', at(0, 3)),
            grokTurn('s-1', 1, at(0, 4)),
            grokUser('s-1', 3, step, at(1)),
            grokReply('s-1', 4, 'S1 lands.', at(1, 3)),
            grokTurn('s-1', 2, at(1, 4)),
          ]);

          final messages = await messagesIn(moves);

          expect(messages, 2);
        },
      );

      test(
        'Given Antigravity\'s turn your "Publish the plan." began, over with "The plan is up.", then a unit\'s step that Ruddr typed in, which it answers with "S1 lands.", '
        'when its map is read, '
        'then the map counts your message and its answer as its only two.',
        () async {
          final moves = await chatHolding(
            sessionBuilder,
            AgentKind.antigravity,
            [
              antigravityStep(
                0,
                'USER_INPUT',
                at(0),
                content: 'Publish the plan.',
              ),
              antigravityStep(
                1,
                'PLANNER_RESPONSE',
                at(0, 3),
                content: 'The plan is up.',
                model: 'gemini-4-hydrogen-low',
              ),
              antigravityStep(2, 'USER_INPUT', at(1), content: step),
              antigravityStep(
                3,
                'PLANNER_RESPONSE',
                at(1, 3),
                content: 'S1 lands.',
                model: 'gemini-4-hydrogen-low',
              ),
            ],
          );

          final messages = await messagesIn(moves);

          expect(messages, 2);
        },
      );

      test(
        'Given Antigravity\'s turn a member\'s mail began, which left the build running as task c1/task-2, then one your "Publish the plan." began, over with "The plan is up.", then the build\'s end, which draws no line, with "The build is done.", '
        'when its map is read, '
        'then the map counts your message and its answer as its only two.',
        () async {
          final moves = await chatHolding(
            sessionBuilder,
            AgentKind.antigravity,
            [
              antigravityStep(0, 'USER_INPUT', at(0), content: mail),
              antigravityRuns(1, 'dart compile exe', at(0, 1)),
              antigravityGoesOn(
                2,
                'dart compile exe',
                at(0, 2),
                task: 'c1/task-2',
              ),
              antigravityStep(
                3,
                'PLANNER_RESPONSE',
                at(0, 3),
                content: 'The build runs.',
                model: 'gemini-4-hydrogen-low',
              ),
              antigravityStep(
                4,
                'USER_INPUT',
                at(1),
                content: 'Publish the plan.',
              ),
              antigravityStep(
                5,
                'PLANNER_RESPONSE',
                at(1, 3),
                content: 'The plan is up.',
                model: 'gemini-4-hydrogen-low',
              ),
              antigravityTaskTold(
                6,
                at(2),
                task: 'c1/task-2',
                ended: 'finished',
              ),
              antigravityStep(
                7,
                'PLANNER_RESPONSE',
                at(2, 1),
                content: 'The build is done.',
                model: 'gemini-4-hydrogen-low',
              ),
            ],
          );

          final messages = await messagesIn(moves);

          expect(messages, 2);
        },
      );

      group(
        'Given Claude\'s chat that a unit\'s step began, before any message, answered with "S1 lands.", then the turns your "Publish the plan." and "Ship it." began, over with "The plan is up." and "Shipped.",',
        () {
          final lines = [
            claudePrompt('w1', step, at(0)),
            claudeReply('r1', 'S1 lands.', at(0, 1), tokens: 3000),
            claudeTurnEnd('e1', at(0, 2)),
            claudePrompt('p1', 'Publish the plan.', at(1)),
            claudeReply('r2', 'The plan is up.', at(1, 1), tokens: 3000),
            claudeTurnEnd('e2', at(1, 2)),
            claudePrompt('p2', 'Ship it.', at(2)),
            claudeReply('r3', 'Shipped.', at(2, 1), tokens: 3000),
            claudeTurnEnd('e3', at(2, 2)),
          ];

          test(
            'when it\'s read back to its start by the pieces of its map, the first of them that answer\'s, '
            'then your messages and their answers are its only bubbles.',
            () async {
              final moves = await chatHolding(
                sessionBuilder,
                AgentKind.claude,
                lines,
              );
              await moves.service.map(moves.chat.id!);

              final bubbles = await bubblesOf(moves, pieces: true);

              expect(bubbles, [
                'Publish the plan.',
                'The plan is up.',
                'Ship it.',
                'Shipped.',
              ]);
            },
          );

          test(
            'when its history is read back a few lines at a time, '
            'then your messages and their answers are its only bubbles.',
            () async {
              final moves = await chatHolding(
                sessionBuilder,
                AgentKind.claude,
                lines,
              );

              final bubbles = await bubblesOf(moves, pieces: false);

              expect(bubbles, [
                'Publish the plan.',
                'The plan is up.',
                'Ship it.',
                'Shipped.',
              ]);
            },
          );
        },
      );

      group(
        'Given Claude\'s turn your "Publish the plan." began, over with a lone `·`, then one your note on a review began, its line in the chat, which left the tests running and ended with a lone `·`, then a member\'s mail, which it answers with "S1 lands.",',
        () {
          final noteLine = ChatItem(
            id: 'page:3:n3',
            kind: ChatItemKind.pageLine,
            pageId: 3,
            pageEntry: PageEntry(
              kind: PageEntryKind.note,
              text: 'Can this be fixed?',
              at: at(1),
            ),
            truncated: false,
            running: false,
            queued: false,
            at: at(1),
          );
          final lines = [
            claudePrompt('p1', 'Publish the plan.', at(0)),
            claudeCommandCall('c1', 'ruddr page publish plan', at(0, 1)),
            claudeCommandEnded('c1', 'plan v1', at(0, 2)),
            claudeReply('q1', '·', at(0, 3), tokens: 3000),
            claudeTurnEnd('e1', at(0, 4)),
            claudePrompt('w1', typedNote([noteOnReview]), at(1, 1)),
            claudeBackgroundCall('tests', 'dart test', at(1, 2)),
            claudeTaskStarted('tests', at(1, 3)),
            claudeReply('q2', '·', at(1, 4), tokens: 3000),
            claudeTurnEnd('e2', at(1, 5)),
            claudePrompt('m1', mail, at(2)),
            claudeReply('r1', 'S1 lands.', at(2, 1), tokens: 3000),
            claudeTurnEnd('e3', at(2, 2)),
          ];

          test(
            'when it\'s read back by the pieces of its map, '
            'then your message is its only bubble.',
            () async {
              final moves = await chatHolding(
                sessionBuilder,
                AgentKind.claude,
                lines,
                recorded: [noteLine],
              );
              await moves.service.map(moves.chat.id!);

              final bubbles = await bubblesOf(moves, pieces: true);

              expect(bubbles, ['Publish the plan.']);
            },
          );

          test(
            'when its map is cut there, kept, and read by a server started once the tests ended with "The tests pass.", '
            'then the map counts your message, and then those words too.',
            () async {
              final moves = await chatHolding(
                sessionBuilder,
                AgentKind.claude,
                lines,
                recorded: [noteLine],
                maps: (await scratchFolder()).path,
              );
              final cut = await moves.service.map(moves.chat.id!);
              await moves.writes('s-1', [
                claudeTaskNotice(
                  'tests',
                  'The tests completed',
                  at(3),
                  call: 'toolu_tests',
                ),
                claudeReply('r2', 'The tests pass.', at(3, 1), tokens: 3000),
                claudeTurnEnd('e4', at(3, 2)),
              ]);

              final started = await moves.mapStartedNow(onItsMaps: true);

              expect([countedIn(cut), countedIn(started)], [1, 2]);
            },
          );
        },
      );

      group(
        'Given Claude\'s turn your "Publish the plan." began, over with a lone `·`, then a member\'s mail with six calls and a lone `·`, another with six calls and "Both land.", then your "Ship it." and its answer "Shipped.",',
        () {
          late AgentMoves moves;

          setUpAll(() async {
            moves = await chatHolding(sessionBuilder, AgentKind.claude, [
              claudePrompt('p1', 'Publish the plan.', at(0)),
              claudeCommandCall('c0', 'ruddr page publish plan', at(0, 1)),
              claudeCommandEnded('c0', 'plan v1', at(0, 2)),
              claudeReply('q1', '·', at(0, 3), tokens: 3000),
              claudeTurnEnd('e1', at(0, 4)),
              claudePrompt('m1', mail, at(1)),
              for (var n = 1; n <= 6; n++) ...[
                claudeCommandCall('c$n', 'git show HEAD~$n', at(1, 2 * n)),
                claudeCommandEnded('c$n', '74271b$n', at(1, 2 * n + 1)),
              ],
              claudeReply('q2', '·', at(1, 20), tokens: 3000),
              claudeTurnEnd('e2', at(1, 21)),
              claudePrompt(
                'm2',
                '<hc from="t9 painter">done: A1.</hc>',
                at(2),
              ),
              for (var n = 7; n <= 12; n++) ...[
                claudeCommandCall('c$n', 'git show HEAD~$n', at(2, 2 * n)),
                claudeCommandEnded('c$n', '74271b$n', at(2, 2 * n + 1)),
              ],
              claudeReply('r2', 'Both land.', at(2, 40), tokens: 3000),
              claudeTurnEnd('e3', at(2, 41)),
              claudePrompt('p2', 'Ship it.', at(3)),
              claudeReply('r3', 'Shipped.', at(3, 1), tokens: 3000),
              claudeTurnEnd('e4', at(3, 2)),
            ]);
            await moves.service.map(moves.chat.id!);
          });

          test(
            'when it\'s read back by the pieces of its map, a rest standing for the first of its run\'s lines, '
            'then your messages and the answer to the second are its only bubbles.',
            () async {
              final bubbles = await bubblesOf(moves, pieces: true);

              expect(bubbles, ['Publish the plan.', 'Ship it.', 'Shipped.']);
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
