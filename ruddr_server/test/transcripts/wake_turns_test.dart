import 'package:ruddr_server/src/antigravity/antigravity_adapter.dart';
import 'package:ruddr_server/src/claude/claude_adapter.dart';
import 'package:ruddr_server/src/codex/codex_adapter.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/grok/grok_adapter.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart';
import 'package:test/test.dart';

import '../antigravity/support/antigravity_steps.dart'
    show antigravityResult, antigravityRuns;
import '../chats/support/compaction_world.dart'
    show
        claudeCommandCall,
        claudeCommandEnded,
        claudePrompt,
        claudeReply,
        claudeTurnEnd,
        codexPrompt,
        codexReply;
import '../chats/support/link_lines.dart' show codexCommand;
import '../chats/support/relaunch_fixtures.dart' show antigravityStep;
import '../chats/support/resume_world.dart' show codexTurnEnd;
import '../grok/support/grok_lines.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/turn_chats.dart';

/// A wake its agent asked Ruddr for in a turn of yours answers you as its line
/// comes, as a job left running there does (S966; quiet.md, *Whose turn it is*):
/// the words that end the turn it begins are a message to you, as the chat's tail
/// tells them, on its pages and by its map's pieces, for every agent. One asked
/// for in any other turn is the agent's own work. A routine's run is a turn you
/// asked for, so its words are to you, and so are those of a wake asked for there.
void main() {
  /// [minute]:[second] past 10:00 on 29 December 2026.
  DateTime at(int minute, [int second = 0]) =>
      DateTime.utc(2026, 12, 29, 10, minute, second);

  const mail = '<hc from="t12 builder">done: S1.</hc>';
  const ask = 'Tell me at 11:00 whether it landed.';
  final eleven = typedNote(['wake w5 · it\'s 11:00']);

  withServerpod(
    'A wake\'s turn',
    (sessionBuilder, _) {
      group(
        'Given Claude\'s turn your "Tell me at 11:00 whether it landed." began, where Claude asked for the wake w5, over with "I\'ll look then.", then one a member\'s mail began, over with "S1 lands.", then w5\'s line, answered with "It landed.",',
        () {
          final lines = [
            claudePrompt('p1', ask, at(0)),
            claudeCommandCall('c1', 'ruddr wake at 11:00', at(0, 1)),
            claudeCommandEnded('c1', 'w5 · wakes you at 11:00', at(0, 2)),
            claudeReply('r1', 'I\'ll look then.', at(0, 3), tokens: 3000),
            claudeTurnEnd('e1', at(0, 4)),
            claudePrompt('m1', mail, at(1)),
            claudeReply('r2', 'S1 lands.', at(1, 1), tokens: 3000),
            claudeTurnEnd('e2', at(1, 2)),
            claudePrompt('w1', eleven, at(2)),
            claudeReply('r3', 'It landed.', at(2, 1), tokens: 3000),
            claudeTurnEnd('e3', at(2, 2)),
          ];
          const bubbles = [ask, 'I\'ll look then.', 'It landed.'];

          test(
            'when it\'s read as it\'s written, '
            'then your message, its answer and the words on the wake are its bubbles.',
            () async {
              expect(await bubblesTold(const ClaudeAdapter(), lines), bubbles);
            },
          );

          test(
            'when it\'s read back a few lines at a time, '
            'then your message, its answer and the words on the wake are its bubbles.',
            () async {
              final moves = await chatHolding(
                sessionBuilder,
                AgentKind.claude,
                lines,
              );

              expect(await bubblesOf(moves, pieces: false), bubbles);
            },
          );

          test(
            'when it\'s read back by the pieces of its map, '
            'then your message, its answer and the words on the wake are its bubbles.',
            () async {
              final moves = await chatHolding(
                sessionBuilder,
                AgentKind.claude,
                lines,
              );
              await moves.service.map(moves.chat.id!);

              expect(await bubblesOf(moves, pieces: true), bubbles);
            },
          );
        },
      );

      group(
        'Given Claude\'s turn your "Publish the plan." began, over with "The plan is up.", then one a member\'s mail began, where Claude asked for the wake w5, then w5\'s line, answered with "S1 landed.",',
        () {
          final lines = [
            claudePrompt('p1', 'Publish the plan.', at(0)),
            claudeReply('r1', 'The plan is up.', at(0, 1), tokens: 3000),
            claudeTurnEnd('e1', at(0, 2)),
            claudePrompt('m1', mail, at(1)),
            claudeCommandCall('c1', 'ruddr wake at 11:00', at(1, 1)),
            claudeCommandEnded('c1', 'w5 · wakes you at 11:00', at(1, 2)),
            claudeReply('q1', '·', at(1, 3), tokens: 3000),
            claudeTurnEnd('e2', at(1, 4)),
            claudePrompt('w1', eleven, at(2)),
            claudeReply('r2', 'S1 landed.', at(2, 1), tokens: 3000),
            claudeTurnEnd('e3', at(2, 2)),
          ];
          const bubbles = ['Publish the plan.', 'The plan is up.'];

          test(
            'when it\'s read as it\'s written, '
            'then your message and its answer are its only bubbles.',
            () async {
              expect(await bubblesTold(const ClaudeAdapter(), lines), bubbles);
            },
          );

          test(
            'when it\'s read back a few lines at a time, '
            'then your message and its answer are its only bubbles.',
            () async {
              final moves = await chatHolding(
                sessionBuilder,
                AgentKind.claude,
                lines,
              );

              expect(await bubblesOf(moves, pieces: false), bubbles);
            },
          );
        },
      );

      group(
        'Given Claude\'s turn your "Tell me at 11:00 whether it landed." began, where Claude asked for the wake w5, over with a lone "·", then one a member\'s mail began, where it asked for w6, over with a lone "·" too, then both wakes\' lines in one note, w6\'s first, answered with "It landed.",',
        () {
          final lines = [
            claudePrompt('p1', ask, at(0)),
            claudeCommandCall('c1', 'ruddr wake at 11:00', at(0, 1)),
            claudeCommandEnded('c1', 'w5 · wakes you at 11:00', at(0, 2)),
            claudeReply('q1', '·', at(0, 3), tokens: 3000),
            claudeTurnEnd('e1', at(0, 4)),
            claudePrompt('m1', mail, at(1)),
            claudeCommandCall('c2', 'ruddr wake land S1', at(1, 1)),
            claudeCommandEnded(
              'c2',
              'w6 · wakes you once S1\'s land ends',
              at(1, 2),
            ),
            claudeReply('q2', '·', at(1, 3), tokens: 3000),
            claudeTurnEnd('e2', at(1, 4)),
            claudePrompt(
              'w1',
              typedNote([
                'wake w6 · S1 landed as 74271bd',
                'wake w5 · it\'s 11:00',
              ]),
              at(2),
            ),
            claudeReply('r1', 'It landed.', at(2, 1), tokens: 3000),
            claudeTurnEnd('e3', at(2, 2)),
          ];

          test(
            'when it\'s read as it\'s written, '
            'then your message and those words are its bubbles.',
            () async {
              expect(await bubblesTold(const ClaudeAdapter(), lines), [
                ask,
                'It landed.',
              ]);
            },
          );

          test(
            'when it\'s read back a few lines at a time, '
            'then your message and those words are its bubbles.',
            () async {
              final moves = await chatHolding(
                sessionBuilder,
                AgentKind.claude,
                lines,
              );

              expect(await bubblesOf(moves, pieces: false), [
                ask,
                'It landed.',
              ]);
            },
          );
        },
      );

      test(
        'Given Claude\'s turn your "Run the tests." began, where Claude ran them on GitHub as try 12, over with a lone "·", then one a member\'s mail began, then the line of the try\'s end, answered with "They pass.", '
        'when it\'s read back a few lines at a time, '
        'then your message and those words are its bubbles.',
        () async {
          final moves = await chatHolding(sessionBuilder, AgentKind.claude, [
            claudePrompt('p1', 'Run the tests.', at(0)),
            claudeCommandCall('c1', 'ruddr unit try test/shell', at(0, 1)),
            claudeCommandEnded(
              'c1',
              'try 12 · on GitHub · takes 3 machines · wakes you once it ends · https://github.com/acme/harbor/actions/runs/7',
              at(0, 2),
            ),
            claudeReply('q1', '·', at(0, 3), tokens: 3000),
            claudeTurnEnd('e1', at(0, 4)),
            claudePrompt('m1', mail, at(1)),
            claudeReply('r1', 'S1 lands.', at(1, 1), tokens: 3000),
            claudeTurnEnd('e2', at(1, 2)),
            claudePrompt('w1', typedNote(['wake w7 · try 12 passed']), at(2)),
            claudeReply('r2', 'They pass.', at(2, 1), tokens: 3000),
            claudeTurnEnd('e3', at(2, 2)),
          ]);

          final bubbles = await bubblesOf(moves, pieces: false);

          expect(bubbles, ['Run the tests.', 'They pass.']);
        },
      );

      group(
        'Given Codex\'s turn your "Tell me at 11:00 whether it landed." began, where Codex asked for the wake w5, over with a lone "·", then one a member\'s mail began, over with "S1 lands.", then w5\'s line, answered with "It landed.",',
        () {
          final lines = [
            codexPrompt('p1', ask, at(0)),
            codexCommand(
              'c1',
              'ruddr wake at 11:00',
              'w5 · wakes you at 11:00\n',
              at(0, 1),
            ),
            codexReply('q1', '·', at(0, 2)),
            codexTurnEnd(at(0, 3)),
            codexPrompt('m1', mail, at(1)),
            codexReply('r1', 'S1 lands.', at(1, 1)),
            codexTurnEnd(at(1, 2)),
            codexPrompt('w1', eleven, at(2)),
            codexReply('r2', 'It landed.', at(2, 1)),
            codexTurnEnd(at(2, 2)),
          ];

          test(
            'when it\'s read as it\'s written, '
            'then your message and the words on the wake are its bubbles.',
            () async {
              expect(await bubblesTold(const CodexAdapter(), lines), [
                ask,
                'It landed.',
              ]);
            },
          );

          test(
            'when it\'s read back a few lines at a time, '
            'then your message and the words on the wake are its bubbles.',
            () async {
              final moves = await chatHolding(
                sessionBuilder,
                AgentKind.codex,
                lines,
              );

              expect(await bubblesOf(moves, pieces: false), [
                ask,
                'It landed.',
              ]);
            },
          );
        },
      );

      group(
        'Given Grok\'s turn your "Tell me at 11:00 whether it landed." began, where Grok asked for the wake w5, as its reader names it, over with a lone "·", then one a member\'s mail began, over with "S1 lands.", then w5\'s line, answered with "It landed.",',
        () {
          final lines = [
            grokUser('s-1', 1, ask, at(0)),
            grokCall(
              's-1',
              2,
              'shellToolCall',
              {'command': 'ruddr wake at 11:00'},
              at(0, 1),
              wakes: ['w5'],
            ),
            grokReply('s-1', 3, '·', at(0, 2)),
            grokTurn('s-1', 1, at(0, 3)),
            grokUser('s-1', 4, mail, at(1)),
            grokReply('s-1', 5, 'S1 lands.', at(1, 1)),
            grokTurn('s-1', 2, at(1, 2)),
            grokUser('s-1', 6, eleven, at(2)),
            grokReply('s-1', 7, 'It landed.', at(2, 1)),
            grokTurn('s-1', 3, at(2, 2)),
          ];

          test(
            'when it\'s read as it\'s written, '
            'then your message and the words on the wake are its bubbles.',
            () async {
              expect(await bubblesTold(const GrokAdapter(), lines), [
                ask,
                'It landed.',
              ]);
            },
          );

          test(
            'when it\'s read back a few lines at a time, '
            'then your message and the words on the wake are its bubbles.',
            () async {
              final moves = await chatHolding(
                sessionBuilder,
                AgentKind.grok,
                lines,
              );

              expect(await bubblesOf(moves, pieces: false), [
                ask,
                'It landed.',
              ]);
            },
          );
        },
      );

      group(
        'Given Antigravity\'s turn your "Tell me at 11:00 whether it landed." began, where Antigravity asked for the wake w5, over with "I\'ll look then.", then one a member\'s mail began, over with "S1 lands.", then w5\'s line, answered with "It landed.",',
        () {
          String says(int index, String words, DateTime at) => antigravityStep(
            index,
            'PLANNER_RESPONSE',
            at,
            content: words,
            model: 'gemini-4-hydrogen-low',
          );
          final lines = [
            antigravityStep(0, 'USER_INPUT', at(0), content: ask),
            antigravityRuns(1, 'ruddr wake at 11:00', at(0, 1)),
            antigravityResult(
              2,
              at(0, 2),
              printed: 'w5 · wakes you at 11:00',
            ),
            says(3, 'I\'ll look then.', at(0, 3)),
            antigravityStep(4, 'USER_INPUT', at(1), content: mail),
            says(5, 'S1 lands.', at(1, 1)),
            antigravityStep(6, 'USER_INPUT', at(2), content: eleven),
            says(7, 'It landed.', at(2, 1)),
          ];

          test(
            'when it\'s read as it\'s written, '
            'then your message, its answer and the words on the wake are its bubbles.',
            () async {
              expect(await bubblesTold(const AntigravityAdapter(), lines), [
                ask,
                'I\'ll look then.',
                'It landed.',
              ]);
            },
          );

          test(
            'when it\'s read back a few lines at a time, '
            'then your message, its answer and the words on the wake are its bubbles.',
            () async {
              final moves = await chatHolding(
                sessionBuilder,
                AgentKind.antigravity,
                lines,
              );

              expect(await bubblesOf(moves, pieces: false), [
                ask,
                'I\'ll look then.',
                'It landed.',
              ]);
            },
          );
        },
      );

      group(
        'Given Claude\'s turn a unit\'s step that Ruddr typed in began, over with "S1 lands.", then a run of your routine "The numbers", where Claude asked for the wake w5, over with "Two rose.", then a member\'s mail\'s, then w5\'s line, answered with "A third rose.",',
        () {
          final lines = [
            claudePrompt(
              'u1',
              typedNote(['unit S1 · passed, round 1']),
              at(0),
            ),
            claudeReply('r1', 'S1 lands.', at(0, 1), tokens: 3000),
            claudeTurnEnd('e1', at(0, 2)),
            claudePrompt(
              'n1',
              routineNote(
                name: 'The numbers',
                instructions: 'Read the numbers, then again at 11:00.',
              ),
              at(1),
            ),
            claudeCommandCall('c1', 'ruddr wake at 11:00', at(1, 1)),
            claudeCommandEnded('c1', 'w5 · wakes you at 11:00', at(1, 2)),
            claudeReply('r2', 'Two rose.', at(1, 3), tokens: 3000),
            claudeTurnEnd('e2', at(1, 4)),
            claudePrompt('m1', mail, at(2)),
            claudeReply('r3', 'S2 lands.', at(2, 1), tokens: 3000),
            claudeTurnEnd('e3', at(2, 2)),
            claudePrompt('w1', eleven, at(3)),
            claudeReply('r4', 'A third rose.', at(3, 1), tokens: 3000),
            claudeTurnEnd('e4', at(3, 2)),
          ];

          test(
            'when it\'s read as it\'s written, '
            'then the words of the routine\'s run and those on its wake are its bubbles.',
            () async {
              expect(await bubblesTold(const ClaudeAdapter(), lines), [
                'Two rose.',
                'A third rose.',
              ]);
            },
          );

          test(
            'when it\'s read back a few lines at a time, '
            'then the words of the routine\'s run and those on its wake are its bubbles.',
            () async {
              final moves = await chatHolding(
                sessionBuilder,
                AgentKind.claude,
                lines,
              );

              expect(await bubblesOf(moves, pieces: false), [
                'Two rose.',
                'A third rose.',
              ]);
            },
          );
        },
      );

      test(
        'Given a chat of Claude\'s whose turn your "Tell me at 11:00 whether it landed." began, where Claude asked for the wake w5, then one a member\'s mail began, its wake still to come, '
        'when a server that starts there reads w5\'s line, answered with "It landed.", '
        'then those words are a message to you.',
        () async {
          final moves = await chatHolding(sessionBuilder, AgentKind.claude, [
            claudePrompt('p1', ask, at(0)),
            claudeCommandCall('c1', 'ruddr wake at 11:00', at(0, 1)),
            claudeCommandEnded('c1', 'w5 · wakes you at 11:00', at(0, 2)),
            claudeTurnEnd('e1', at(0, 3)),
            claudePrompt('m1', mail, at(1)),
            claudeReply('r1', 'S1 lands.', at(1, 1), tokens: 3000),
            claudeTurnEnd('e2', at(1, 2)),
          ]);

          final words = await toldByNextStart(
            moves,
            [
              claudePrompt('w1', eleven, at(2)),
              claudeReply('r2', 'It landed.', at(2, 1), tokens: 3000),
              claudeTurnEnd('e3', at(2, 2)),
            ],
            id: 'r2',
            waitsSince: at(0, 2),
          );

          expect(words?.toYou, isTrue);
        },
      );

      test(
        'Given a chat of Claude\'s whose turn your "Tell me at 11:00 whether it landed." began, where Claude asked for the wake w5, then one a member\'s mail began, and w5\'s, still under way, '
        'when a server that starts there, no wake left to come, reads "It landed.", '
        'then those words are a message to you.',
        () async {
          final moves = await chatHolding(sessionBuilder, AgentKind.claude, [
            claudePrompt('p1', ask, at(0)),
            claudeCommandCall('c1', 'ruddr wake at 11:00', at(0, 1)),
            claudeCommandEnded('c1', 'w5 · wakes you at 11:00', at(0, 2)),
            claudeTurnEnd('e1', at(0, 3)),
            claudePrompt('m1', mail, at(1)),
            claudeReply('r1', 'S1 lands.', at(1, 1), tokens: 3000),
            claudeTurnEnd('e2', at(1, 2)),
            claudePrompt('w1', eleven, at(2)),
          ]);

          final words = await toldByNextStart(
            moves,
            [
              claudeReply('r2', 'It landed.', at(2, 1), tokens: 3000),
              claudeTurnEnd('e3', at(2, 2)),
            ],
            id: 'r2',
            waitsSince: null,
          );

          expect(words?.toYou, isTrue);
        },
      );

      test(
        'Given a chat of Claude\'s whose turn your message began, then one a member\'s mail began, where Claude asked for the wake w5, and w5\'s, still under way, '
        'when a server that starts there, no wake left to come, reads "It landed.", '
        'then those words are the agent\'s own.',
        () async {
          final moves = await chatHolding(sessionBuilder, AgentKind.claude, [
            claudePrompt('p1', 'Publish the plan.', at(0)),
            claudeReply('r1', 'The plan is up.', at(0, 1), tokens: 3000),
            claudeTurnEnd('e1', at(0, 2)),
            claudePrompt('m1', mail, at(1)),
            claudeCommandCall('c1', 'ruddr wake at 11:00', at(1, 1)),
            claudeCommandEnded('c1', 'w5 · wakes you at 11:00', at(1, 2)),
            claudeTurnEnd('e2', at(1, 3)),
            claudePrompt('w1', eleven, at(2)),
          ]);

          final words = await toldByNextStart(
            moves,
            [
              claudeReply('r2', 'It landed.', at(2, 1), tokens: 3000),
              claudeTurnEnd('e3', at(2, 2)),
            ],
            id: 'r2',
            waitsSince: null,
          );

          expect((words?.text, words?.toYou ?? false), ('It landed.', false));
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
