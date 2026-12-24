import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/chats/chat_deletes.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/agents/restart_words.dart' show restartLine;
import 'package:ruddr_server/src/transcripts/adapter.dart'
    show resumeNoteOf, routineNote, typedNote;
import 'package:ruddr_server/src/transcripts/said_files.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../chats/support/compaction_world.dart'
    show claudePasted, claudePrompt, claudeReply, claudeTurnEnd;
import '../chats/support/link_lines.dart' show claudeOutput, claudeToolUse;
import '../chats/support/pause_world.dart';
import '../chats/support/pick_fixtures.dart';
import '../chats/support/relaunch_fixtures.dart' show claudeIn;
import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../threads/support/thread_world.dart';
import 'image_paths_test.dart' show follow, imagesWorld, linesIn;
import 'support/fixtures.dart';

// What was said in a chat is a file, for the agent that takes it over
// (S649; other-agents.md, *A chat moves to another agent*): your words,
// its agent's and the threads', each under who said it and when, its runs
// as one line each, a watch by its first line, your words in it whole;
// thinking and the dots of a quiet turn left out. It's topped up with
// what came since its last write, across a restart, and goes with its
// chat.

DateTime at(int minute) => DateTime.utc(2026, 12, 23, 15, minute);

/// [at]'s time on the server's clock, as a heading writes it: `12:04`.
String clock(DateTime at) {
  final local = at.toLocal();
  return '${local.hour.toString().padLeft(2, '0')}:'
      '${local.minute.toString().padLeft(2, '0')}';
}

/// [at]'s day and time on the server's clock, as a heading writes them
/// where the day changes: `23 December, 12:04`.
String dated(DateTime at) =>
    '${at.toLocal().day} ${_months[at.toLocal().month - 1]}, ${clock(at)}';

const _months = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

/// The said files of [world]'s chats and threads, as `run` wires them,
/// in [directory] (mechanics only).
SaidFiles saidIn(ThreadWorld world, {required String directory}) => SaidFiles(
  directory: directory,
  transcripts: world.chats.transcripts,
  threadsOf: world.threads.threadsOf,
  threadPage: world.threads.page,
);

/// What chat [chatId]'s said file holds now (mechanics only).
Future<String> fileOf(SaidFiles said, int chatId) =>
    File(said.pathOf(chatId)).readAsString();

/// Launches a [kind] chat in [world], its transcript a copy of the
/// contract kit's [name] (mechanics only).
Future<int> kitChat(ChatWorld world, AgentKind kind, String name) async {
  final agent = await world.launch(kind: kind);
  final path = '${(await scratchFolder()).path}/kit.jsonl';
  await File(fixture(name)).copy(path);
  await world.labelSession(agent.id, sessionId: 'kit', path: path);
  return agent.chatId;
}

/// The place among the contract kit's codex/turn.jsonl [lines] of its
/// call of ls, which starts its command (mechanics only).
int _callOfLs(List<String> lines) =>
    lines.indexWhere((line) => line.contains('"type":"custom_tool_call"'));

void main() {
  withServerpod(
    'A chat\'s said file',
    (builder, _) {
      group(
        'Given an idle Claude chat, its transcript holding your "Count the files." at 15:01 UTC, its note "I\'ll list them first." and its Bash call described "List the files" at 15:02, its answer "Two files." at 15:03, then its "·" ending a quiet turn at 15:04,',
        () {
          late ThreadWorld world;
          late ThreadChat chat;
          late SaidFiles said;

          setUp(() async {
            world = await ThreadWorld.start(builder, now: () => at(0));
            chat = await world.claudeChat();
            said = saidIn(
              world,
              directory: '${(await scratchFolder()).path}/said',
            );
            await appendLines(chat.path, [
              claudePrompt('p1', 'Count the files.', at(1)),
              claudeReply('n1', "I'll list them first.", at(2), tokens: 9),
              claudeToolUse('c1', 'Bash', {
                'command': 'ls',
                'description': 'List the files',
              }, at(2)),
              claudeOutput('o1', 'c1', 'a.txt\nb.txt', at(2)),
              claudeReply('r1', 'Two files.', at(3), tokens: 9),
              claudeTurnEnd('e1', at(3)),
              claudePrompt('p2', 'Anything else?', at(4)),
              claudeReply('r2', '·', at(4), tokens: 9),
              claudeTurnEnd('e2', at(4)),
            ]);
          });

          test(
            'when its said file is written, '
            'then it holds your words, its note, its call\'s line and its answer under each who said them, and no dots.',
            () async {
              await said.write(chat.chatId);

              expect(
                await fileOf(said, chat.chatId),
                '**You, ${dated(at(1))}**\n'
                'Count the files.\n'
                '\n'
                '**Claude, ${clock(at(2))}**\n'
                "I'll list them first.\n"
                '\n'
                '- ran: List the files\n'
                '\n'
                'Two files.\n'
                '\n'
                '**You, ${clock(at(4))}**\n'
                'Anything else?\n',
              );
            },
          );

          test(
            'when its said file is written, '
            'then its mark names the file, its size and its lines.',
            () async {
              final mark = await said.write(chat.chatId);

              final file = File(said.pathOf(chat.chatId));
              expect(mark, (
                path: said.pathOf(chat.chatId),
                size: await file.length(),
                lines: '\n'.allMatches(await file.readAsString()).length,
              ));
            },
          );

          test(
            'when its said file is written, '
            'then the file can be read and written by the server\'s user alone.',
            () async {
              await said.write(chat.chatId);

              final mode = (await File(said.pathOf(chat.chatId)).stat()).mode;
              expect((mode & 0x1ff).toRadixString(8), '600');
            },
          );
        },
      );

      group(
        'Given an idle Claude chat, its transcript holding your "Count the files." at 15:01 UTC and its answer "Two files." at 15:02, its said file written,',
        () {
          late ThreadWorld world;
          late ThreadChat chat;
          late String directory;
          late SaidFiles said;

          setUp(() async {
            world = await ThreadWorld.start(builder, now: () => at(0));
            chat = await world.claudeChat();
            directory = '${(await scratchFolder()).path}/said';
            said = saidIn(world, directory: directory);
            await appendLines(chat.path, [
              claudePrompt('p1', 'Count the files.', at(1)),
              claudeReply('r1', 'Two files.', at(2), tokens: 9),
              claudeTurnEnd('e1', at(2)),
            ]);
            await said.write(chat.chatId);
          });

          test(
            'when your "And the folders?" at 15:05 and its answer "One folder." at 15:06 come and its file is written, and your "And the links?" at 15:08 and its answer "None." at 15:09 come and it is written again, '
            'then the file holds the three turns, each once.',
            () async {
              await appendLines(chat.path, [
                claudePrompt('p2', 'And the folders?', at(5)),
                claudeReply('r2', 'One folder.', at(6), tokens: 9),
                claudeTurnEnd('e2', at(6)),
              ]);
              await said.write(chat.chatId);
              await appendLines(chat.path, [
                claudePrompt('p3', 'And the links?', at(8)),
                claudeReply('r3', 'None.', at(9), tokens: 9),
                claudeTurnEnd('e3', at(9)),
              ]);
              await said.write(chat.chatId);

              expect(
                await fileOf(said, chat.chatId),
                '**You, ${dated(at(1))}**\n'
                'Count the files.\n'
                '\n'
                '**Claude, ${clock(at(2))}**\n'
                'Two files.\n'
                '\n'
                '**You, ${clock(at(5))}**\n'
                'And the folders?\n'
                '\n'
                '**Claude, ${clock(at(6))}**\n'
                'One folder.\n'
                '\n'
                '**You, ${clock(at(8))}**\n'
                'And the links?\n'
                '\n'
                '**Claude, ${clock(at(9))}**\n'
                'None.\n',
              );
            },
          );

          test(
            'when nothing comes and its file is written again, '
            'then the file is as it was.',
            () async {
              final before = await fileOf(said, chat.chatId);

              await said.write(chat.chatId);

              expect(await fileOf(said, chat.chatId), before);
            },
          );

          test(
            'when the server starts again over the same folder, your "And the folders?" at 15:05 comes, and its file is written, '
            'then the file holds both turns, each once.',
            () async {
              final again = saidIn(world, directory: directory);
              await appendLines(chat.path, [
                claudePrompt('p2', 'And the folders?', at(5)),
              ]);
              await again.write(chat.chatId);

              expect(
                await fileOf(again, chat.chatId),
                '**You, ${dated(at(1))}**\n'
                'Count the files.\n'
                '\n'
                '**Claude, ${clock(at(2))}**\n'
                'Two files.\n'
                '\n'
                '**You, ${clock(at(5))}**\n'
                'And the folders?\n',
              );
            },
          );

          test(
            'when its transcript is written over, shorter, with your "Start over." at 15:07 alone, and its file is written again, '
            'then the file holds "Start over." alone.',
            () async {
              await File(chat.path).writeAsString(
                '${claudePrompt('p9', 'Start over.', at(7))}\n',
              );
              await said.write(chat.chatId);

              expect(
                await fileOf(said, chat.chatId),
                '**You, ${dated(at(7))}**\n'
                'Start over.\n',
              );
            },
          );
        },
      );

      test(
        'Given an idle Claude chat, its transcript holding your "Go on." at 15:01 UTC, then a watch at 15:02 of unit S1\'s findings over two lines, then one at 15:03 of handover/p1\'s note n2 on A, “Rename “Settings” to Options.” and a second paragraph, and its answer n3, A, with the command that settles it, '
        'when its said file is written, '
        'then the findings stand by their first line, and your note, its inner quote and its second paragraph with it, and your answer whole, under You.',
        () async {
          final world = await ThreadWorld.start(builder, now: () => at(0));
          final chat = await world.claudeChat();
          final said = saidIn(
            world,
            directory: '${(await scratchFolder()).path}/said',
          );
          await appendLines(chat.path, [
            claudePrompt('p1', 'Go on.', at(1)),
            claudePrompt(
              'w1',
              claudePasted(
                typedNote([
                  'unit S1 findings, round 1, from server-reviewer-claude · '
                      'fix them, then ruddr unit done S1 --patch <file>\n'
                      'blocker: the count is off by one.',
                ]),
                id: 'w1',
              ),
              at(2),
            ),
            claudePrompt(
              'w2',
              claudePasted(
                typedNote([
                  'handover/p1 note n2 on A · “Rename “Settings” to Options.\n'
                      '\n'
                      'And keep the second paragraph.”',
                  'handover/p1 answer n3: A · ruddr decision settle '
                      'handover/p1 A',
                ]),
                id: 'w2',
              ),
              at(3),
            ),
          ]);

          await said.write(chat.chatId);

          expect(
            await fileOf(said, chat.chatId),
            '**You, ${dated(at(1))}**\n'
            'Go on.\n'
            '\n'
            '- Ruddr: unit S1 findings, round 1, from server-reviewer-claude · '
            'fix them, then ruddr unit done S1 --patch <file>\n'
            '\n'
            '**You, ${clock(at(3))}**\n'
            'handover/p1 note n2 on A · “Rename “Settings” to Options.\n'
            '\n'
            'And keep the second paragraph.”\n'
            '\n'
            '**You, ${clock(at(3))}**\n'
            'handover/p1 answer n3: A · ruddr decision settle handover/p1 A\n',
          );
        },
      );

      test(
        'Given an idle Claude chat, its transcript holding your "Go on." at 15:01 UTC, then 40 watches a second apart, each of the four notes n1 to n4 on its own decision, '
        'when its said file is written, '
        'then each watch\'s notes stand in their order, n1 to n4.',
        () async {
          final world = await ThreadWorld.start(builder, now: () => at(0));
          final chat = await world.claudeChat();
          final said = saidIn(
            world,
            directory: '${(await scratchFolder()).path}/said',
          );
          await appendLines(chat.path, [
            claudePrompt('p1', 'Go on.', at(1)),
            for (var watch = 1; watch <= 40; watch++)
              claudePrompt(
                'w$watch',
                claudePasted(
                  typedNote([
                    for (var note = 1; note <= 4; note++)
                      'notes/p$watch note n$note on A · “Note $note.”',
                  ]),
                  id: 'w$watch',
                ),
                at(2).add(Duration(seconds: watch)),
              ),
          ]);

          await said.write(chat.chatId);

          final notes = RegExp(r'^notes/p(\d+) note (n\d)', multiLine: true)
              .allMatches(await fileOf(said, chat.chatId))
              .map((match) => '${match[1]} ${match[2]}')
              .toList();
          expect(notes, [
            for (var watch = 1; watch <= 40; watch++)
              for (var note = 1; note <= 4; note++) '$watch n$note',
          ]);
        },
      );

      test(
        'Given an idle Claude chat, your thread "Release notes" started from nothing with "Shall the notes list the fixes?", Claude\'s answer "They do, under Fixed." in it at 15:02 UTC, then your "Thanks" in the chat at 15:04 and its "Welcome" at 15:05, '
        'when its said file is written, '
        'then the thread\'s messages stand where they were said, each heading naming the thread.',
        () async {
          final world = await ThreadWorld.start(builder, now: () => at(0));
          final chat = await world.claudeChat();
          final said = saidIn(
            world,
            directory: '${(await scratchFolder()).path}/said',
          );
          await world.threads.begin(
            chat.chatId,
            'Shall the notes list the fixes?',
            topic: 'Release notes',
          );
          await world.write(chat, [
            claudePrompt(
              'p1',
              '[thread t1 · Release notes] Shall the notes list the fixes?',
              at(1),
            ),
            claudeReply('r1', 'They do, under Fixed.', at(2), tokens: 9),
            claudeTurnEnd('e1', at(3)),
            claudePrompt('p2', 'Thanks', at(4)),
            claudeReply('r2', 'Welcome', at(5), tokens: 9),
            claudeTurnEnd('e2', at(6)),
          ], read: () => world.latestIs(chat, 'Welcome'));

          await said.write(chat.chatId);

          expect(
            await fileOf(said, chat.chatId),
            '**You, ${dated(at(1))}, in the thread *Release notes***\n'
            'Shall the notes list the fixes?\n'
            '\n'
            '**Claude, ${clock(at(2))}, in the thread *Release notes***\n'
            'They do, under Fixed.\n'
            '\n'
            '**You, ${clock(at(4))}**\n'
            'Thanks\n'
            '\n'
            '**Claude, ${clock(at(5))}**\n'
            'Welcome\n',
          );
        },
      );

      test(
        'Given a Claude chat whose transcript is the contract kit\'s claude/first_turn.jsonl, your "Run `ls`…" at 15:08 UTC on 30 November and its Bash call described "List entries in working directory", '
        'when its said file is written, '
        'then it reads your words, its call\'s line and its answer 0.',
        () async {
          final world = await ChatWorld.start(builder);
          final chat = await kitChat(
            world,
            AgentKind.claude,
            'claude/first_turn.jsonl',
          );
          final said = SaidFiles(
            directory: '${(await scratchFolder()).path}/said',
            transcripts: world.transcripts,
          );

          await said.write(chat);

          final asked = DateTime.utc(2026, 11, 30, 15, 8);
          expect(
            await fileOf(said, chat),
            '**You, ${dated(asked)}**\n'
            'Run `ls` with the Bash tool, then reply with how many entries it lists.\n'
            '\n'
            '**Claude, ${clock(asked)}**\n'
            '- ran: List entries in working directory\n'
            '\n'
            '0\n',
          );
        },
      );

      test(
        'Given a Codex chat whose transcript is the contract kit\'s codex/turn.jsonl, your "Run `ls`…" at 12:17 UTC on 20 December and its command ls, '
        'when its said file is written, '
        'then it reads your words, its command\'s line and its answer "0 entries.".',
        () async {
          final world = await ChatWorld.start(builder);
          final chat = await kitChat(
            world,
            AgentKind.codex,
            'codex/turn.jsonl',
          );
          final said = SaidFiles(
            directory: '${(await scratchFolder()).path}/said',
            transcripts: world.transcripts,
          );

          await said.write(chat);

          final asked = DateTime.utc(2026, 12, 20, 12, 17);
          expect(
            await fileOf(said, chat),
            '**You, ${dated(asked)}**\n'
            'Run `ls` with your shell tool, then reply with how many entries it lists.\n'
            '\n'
            '**Codex, ${clock(asked)}**\n'
            '- ran ls\n'
            '\n'
            '0 entries.\n',
          );
        },
      );

      group(
        'Given a Codex chat whose transcript holds the contract kit\'s codex/turn.jsonl up to its call of ls, your "Run `ls`…" at 12:17 UTC on 20 December, the command still running,',
        () {
          late ChatWorld world;
          late int chat;
          late String path;
          late List<String> lines;
          late SaidFiles said;

          setUp(() async {
            world = await ChatWorld.start(builder);
            final agent = await world.launch(kind: AgentKind.codex);
            chat = agent.chatId;
            path = '${(await scratchFolder()).path}/kit.jsonl';
            lines = await File(fixture('codex/turn.jsonl')).readAsLines();
            await writeLines(path, lines.take(_callOfLs(lines) + 1));
            await world.labelSession(agent.id, sessionId: 'kit', path: path);
            said = SaidFiles(
              directory: '${(await scratchFolder()).path}/said',
              transcripts: world.transcripts,
            );
          });

          test(
            'when its said file is written, '
            'then the file holds your words and its command\'s line past its mark, which stands at the file\'s start, as their page settles only once the command ends.',
            () async {
              final mark = await said.write(chat);

              final asked = DateTime.utc(2026, 12, 20, 12, 17);
              expect(
                (lines: mark?.lines, file: await fileOf(said, chat)),
                (
                  lines: 0,
                  file:
                      '**You, ${dated(asked)}**\n'
                      'Run `ls` with your shell tool, then reply with how many entries it lists.\n'
                      '\n'
                      '**Codex, ${clock(asked)}**\n'
                      '- ran ls\n',
                ),
              );
            },
          );

          test(
            'when its said file is written, the kit\'s other lines come, its command ending and its answer "0 entries.", and its file is written again, '
            'then its command\'s line stands once.',
            () async {
              await said.write(chat);

              await appendLines(path, lines.skip(_callOfLs(lines) + 1));
              await said.write(chat);

              final asked = DateTime.utc(2026, 12, 20, 12, 17);
              expect(
                await fileOf(said, chat),
                '**You, ${dated(asked)}**\n'
                'Run `ls` with your shell tool, then reply with how many entries it lists.\n'
                '\n'
                '**Codex, ${clock(asked)}**\n'
                '- ran ls\n'
                '\n'
                '0 entries.\n',
              );
            },
          );
        },
      );

      test(
        'Given an idle Claude chat, its transcript holding your "Fix the typo." at 15:01 UTC, then its Edit of lib/notes.md in the chat\'s folder at 15:02 and its answer "Fixed." at 15:03, '
        'when its said file is written, '
        'then its call\'s line names the file from the chat\'s folder.',
        () async {
          final world = await ThreadWorld.start(builder, now: () => at(0));
          final chat = await world.claudeChat();
          final said = saidIn(
            world,
            directory: '${(await scratchFolder()).path}/said',
          );
          final folder = world.chats.transcripts.chatOf(chat.chatId)!.cwd;
          await appendLines(chat.path, [
            claudePrompt('p1', 'Fix the typo.', at(1)),
            claudeToolUse('c1', 'Edit', {
              'file_path': '$folder/lib/notes.md',
              'old_string': 'teh',
              'new_string': 'the',
            }, at(2)),
            claudeOutput('o1', 'c1', 'The file has been updated.', at(2)),
            claudeReply('r1', 'Fixed.', at(3), tokens: 9),
            claudeTurnEnd('e1', at(3)),
          ]);

          await said.write(chat.chatId);

          expect(
            await fileOf(said, chat.chatId),
            '**You, ${dated(at(1))}**\n'
            'Fix the typo.\n'
            '\n'
            '**Claude, ${clock(at(2))}**\n'
            '- edited lib/notes.md\n'
            '\n'
            'Fixed.\n',
          );
        },
      );

      test(
        'Given an idle Claude chat, its transcript holding your "Count the files." at 15:01 UTC, then Ruddr\'s resume after a restart at 15:02 ended its turn, typed in at 15:03, and its answer "Two files." at 15:04, '
        'when its said file is written, '
        'then the resume stands by its line, Ruddr\'s.',
        () async {
          final world = await ThreadWorld.start(builder, now: () => at(0));
          final chat = await world.claudeChat();
          final said = saidIn(
            world,
            directory: '${(await scratchFolder()).path}/said',
          );
          await appendLines(chat.path, [
            claudePrompt('p1', 'Count the files.', at(1)),
            claudePrompt(
              'p2',
              resumeNoteOf(
                restartLine(
                  words: null,
                  at: at(2),
                  now: at(3),
                  turn: true,
                  commands: const [],
                ),
              ),
              at(3),
            ),
            claudeReply('r1', 'Two files.', at(4), tokens: 9),
            claudeTurnEnd('e1', at(4)),
          ]);

          await said.write(chat.chatId);

          expect(
            await fileOf(said, chat.chatId),
            '**You, ${dated(at(1))}**\n'
            'Count the files.\n'
            '\n'
            '- Ruddr: Your terminal ended at 15:02, and with it your turn: continue where you stopped.\n'
            '\n'
            '**Claude, ${clock(at(4))}**\n'
            'Two files.\n',
          );
        },
      );

      test(
        'Given an idle Claude chat, its transcript holding a run of its routine "The week\'s posts" at 15:01 UTC, whose instructions are two lines, and its answer "The posts are ready to read." at 15:02, '
        'when its said file is written, '
        'then the run stands by its routine\'s name and its first line, Ruddr\'s (S682).',
        () async {
          final world = await ThreadWorld.start(builder, now: () => at(0));
          final chat = await world.claudeChat();
          final said = saidIn(
            world,
            directory: '${(await scratchFolder()).path}/said',
          );
          await appendLines(chat.path, [
            claudePrompt(
              'p1',
              routineNote(
                name: 'The week\'s posts',
                instructions: 'Write the week\'s posts.\nThree of them.',
              ),
              at(1),
            ),
            claudeReply('r1', 'The posts are ready to read.', at(2), tokens: 9),
            claudeTurnEnd('e1', at(2)),
          ]);

          await said.write(chat.chatId);

          expect(
            await fileOf(said, chat.chatId),
            '- Ruddr: The week\'s posts · Write the week\'s posts.\n'
            '\n'
            '**Claude, ${dated(at(2))}**\n'
            'The posts are ready to read.\n',
          );
        },
      );

      test(
        'Given a Claude chat whose transcript is the contract kit\'s claude/background_tasks.jsonl, its command run in the background at 20:59 UTC on 10 November and its task\'s notice that it completed, '
        'when its said file is written, '
        'then the finished task stands by its notice\'s line, Ruddr\'s, after the turn that started it.',
        () async {
          final world = await ChatWorld.start(builder);
          final chat = await kitChat(
            world,
            AgentKind.claude,
            'claude/background_tasks.jsonl',
          );
          final said = SaidFiles(
            directory: '${(await scratchFolder()).path}/said',
            transcripts: world.transcripts,
          );

          await said.write(chat);

          final asked = DateTime.utc(2026, 11, 10, 20, 59);
          expect(
            (await fileOf(said, chat)).split('\n').take(9).join('\n'),
            '**You, ${dated(asked)}**\n'
            'Use the Bash tool with run_in_background set to true to run `sleep 20; echo probe-done`. Do not wait for it. Then reply with one word: started.\n'
            '\n'
            '**Claude, ${clock(asked)}**\n'
            '- ran: Run a 20-second background sleep probe\n'
            '\n'
            'started\n'
            '\n'
            '- Ruddr: Background command "Run a 20-second background sleep probe" completed (exit code 0)',
          );
        },
      );

      test(
        'Given a Claude chat whose transcript is the contract kit\'s claude/compacted.jsonl, your paragraph asked for, then /compact, the summary Claude wrote for itself, and your "Reply with one word: after." at 07:24 UTC on 8 November, '
        'when its said file is written, '
        'then nothing stands between /compact and your next words: the summary is left out.',
        () async {
          final world = await ChatWorld.start(builder);
          final chat = await kitChat(
            world,
            AgentKind.claude,
            'claude/compacted.jsonl',
          );
          final said = SaidFiles(
            directory: '${(await scratchFolder()).path}/said',
            transcripts: world.transcripts,
          );

          await said.write(chat);

          final file = (await fileOf(said, chat)).split('\n');
          final asked = DateTime.utc(2026, 11, 8, 7, 24);
          expect(file.sublist(file.indexOf('/compact') - 1), [
            '**You, ${clock(asked)}**',
            '/compact',
            '',
            '**You, ${clock(asked)}**',
            'Reply with one word: after.',
            '',
            '**Claude, ${clock(asked)}**',
            'after',
            '',
          ]);
        },
      );

      test(
        'Given a Claude chat whose transcript is the contract kit\'s claude/peer_receiver.jsonl, s49-sender\'s message at 04:28 UTC on 10 November inside Claude Code\'s cross-session wrapper, '
        'when its said file is written, '
        'then the message stands whole under s49-sender\'s name, with none of the wrapper.',
        () async {
          final world = await ChatWorld.start(builder);
          final chat = await kitChat(
            world,
            AgentKind.claude,
            'claude/peer_receiver.jsonl',
          );
          final said = SaidFiles(
            directory: '${(await scratchFolder()).path}/said',
            transcripts: world.transcripts,
          );

          await said.write(chat);

          final sent = DateTime.utc(2026, 11, 10, 4, 28);
          expect(
            (await fileOf(said, chat)).split('\n').take(2).join('\n'),
            '**s49-sender, ${dated(sent)}**\n'
            'Probe ping. Please answer s49-sender with your SendMessage tool, saying exactly: probe pong.',
          );
        },
      );

      test(
        'Given a Grok chat whose transcript is the contract kit\'s grok/turn.jsonl, your "Run `ls`…" at 06:06 UTC on 17 December, its thinking, its words "I\'ll list the workspace and count the entries." told twice, and its command ls, '
        'when its said file is written, '
        'then it reads your words, its words once, its command\'s line and its answer 0, with no thinking.',
        () async {
          final world = await ChatWorld.start(builder);
          final chat = await kitChat(world, AgentKind.grok, 'grok/turn.jsonl');
          final said = SaidFiles(
            directory: '${(await scratchFolder()).path}/said',
            transcripts: world.transcripts,
          );

          await said.write(chat);

          final asked = DateTime.utc(2026, 12, 17, 6, 6);
          expect(
            await fileOf(said, chat),
            '**You, ${dated(asked)}**\n'
            'Run `ls` with your shell tool, then reply with how many entries it lists.\n'
            '\n'
            '**Grok, ${clock(asked)}**\n'
            "I'll list the workspace and count the entries.\n"
            '\n'
            '- ran ls\n'
            '\n'
            '0\n',
          );
        },
      );

      test(
        'Given a Grok chat whose transcript holds the contract kit\'s grok/turn.jsonl up to its words "I\'ll list the workspace and count the entries.", its said file written, '
        'when the kit\'s other lines come, its words told again among them, and its file is written again, '
        'then its words stand once.',
        () async {
          final world = await ChatWorld.start(builder);
          final agent = await world.launch(kind: AgentKind.grok);
          final path = '${(await scratchFolder()).path}/kit.jsonl';
          final lines = await File(fixture('grok/turn.jsonl')).readAsLines();
          final words = lines.indexWhere(
            (line) => line.contains('"type":"assistantText"'),
          );
          await writeLines(path, lines.take(words + 1));
          await world.labelSession(agent.id, sessionId: 'kit', path: path);
          final said = SaidFiles(
            directory: '${(await scratchFolder()).path}/said',
            transcripts: world.transcripts,
          );
          await said.write(agent.chatId);

          await appendLines(path, lines.skip(words + 1));
          await said.write(agent.chatId);

          final asked = DateTime.utc(2026, 12, 17, 6, 6);
          expect(
            await fileOf(said, agent.chatId),
            '**You, ${dated(asked)}**\n'
            'Run `ls` with your shell tool, then reply with how many entries it lists.\n'
            '\n'
            '**Grok, ${clock(asked)}**\n'
            "I'll list the workspace and count the entries.\n"
            '\n'
            '- ran ls\n'
            '\n'
            '0\n',
          );
        },
      );

      test(
        'Given an Antigravity chat whose transcript is the contract kit\'s antigravity/turn.jsonl, your "Run `ls`…" at 03:12 UTC on 5 December and its command ls, '
        'when its said file is written, '
        'then it reads your words, its command\'s line and its answer "0 entries.".',
        () async {
          final world = await ChatWorld.start(builder);
          final chat = await kitChat(
            world,
            AgentKind.antigravity,
            'antigravity/turn.jsonl',
          );
          final said = SaidFiles(
            directory: '${(await scratchFolder()).path}/said',
            transcripts: world.transcripts,
          );

          await said.write(chat);

          final asked = DateTime.utc(2026, 12, 5, 3, 12);
          expect(
            await fileOf(said, chat),
            '**You, ${dated(asked)}**\n'
            'Run `ls` with your shell tool, then reply with how many entries it lists.\n'
            '\n'
            '**Antigravity, ${clock(asked)}**\n'
            '- ran ls\n'
            '\n'
            '0 entries.\n',
          );
        },
      );

      test(
        'Given a Claude chat whose transcript is the contract kit\'s claude/from_agents.jsonl, your "Reply with one word: plain." at 21:09 UTC on 7 November, then probe-lead\'s "Reply with one word: alpha.", each answered, '
        'when its said file is written, '
        'then probe-lead\'s message stands whole under its name, as yours does under You.',
        () async {
          final world = await ChatWorld.start(builder);
          final chat = await kitChat(
            world,
            AgentKind.claude,
            'claude/from_agents.jsonl',
          );
          final said = SaidFiles(
            directory: '${(await scratchFolder()).path}/said',
            transcripts: world.transcripts,
          );

          await said.write(chat);

          final asked = DateTime.utc(2026, 11, 7, 21, 9);
          expect(
            (await fileOf(said, chat)).split('\n').take(11).join('\n'),
            '**You, ${dated(asked)}**\n'
            'Reply with one word: plain.\n'
            '\n'
            '**Claude, ${clock(asked)}**\n'
            'plain\n'
            '\n'
            '**probe-lead, ${clock(asked)}**\n'
            'Reply with one word: alpha.\n'
            '\n'
            '**Claude, ${clock(asked)}**\n'
            'alpha',
          );
        },
      );

      test(
        'Given a Claude chat whose transcript is probe 17\'s, contract kit claude/image_paths.jsonl, its images kept in the chat\'s folder, its first message "Reply with one word: the main color of this image." with blue.png at 15:58 UTC on 11 November, '
        'when its said file is written, '
        'then that message reads its words, then its image by its path.',
        () async {
          final (world, images) = await imagesWorld(builder);
          final agent = await world.launch();
          final path = '${(await scratchFolder()).path}/claude.jsonl';
          await writeLines(
            path,
            linesIn('claude/image_paths.jsonl', '$images/${agent.chatId}'),
          );
          await follow(world, agent.id, path);
          final said = SaidFiles(
            directory: '${(await scratchFolder()).path}/said',
            transcripts: world.transcripts,
          );

          await said.write(agent.chatId);

          final asked = DateTime.utc(2026, 11, 11, 15, 58);
          expect(
            (await fileOf(said, agent.chatId)).split('\n').take(3).join('\n'),
            '**You, ${dated(asked)}**\n'
            'Reply with one word: the main color of this image.\n'
            '$images/${agent.chatId}/20261111T160000.000Z-claude-blue.png',
          );
        },
      );

      test(
        'Given an idle Claude chat on Haiku · low, its transcript holding your "Count the files." and its answer "Two files.", on a server listing Claude\'s Haiku and Opus, whose Claude compacts on /compact and names on its status line what /model and /effort set, '
        'when Opus at high is picked and taken, and its said file is written, '
        'then the file ends with Ruddr\'s line that it runs on Opus · high from here.',
        () async {
          final world = await PauseWorld.start(
            builder,
            models: await listing('''
claude:
  models:
    Haiku: claude-haiku-5-5
    Opus: claude-opus-5-5
  efforts: [low, high, max]
'''),
            picking: picking,
          );
          final agent = await claudeIn(
            world,
            session: 's649-claude-idle',
            model: 'claude-haiku-5-5',
            effort: 'low',
            state: 'idle',
            lines: [
              claudePrompt('p1', 'Count the files.', at(1)),
              claudeReply('r1', 'Two files.', at(2), tokens: 9),
              claudeTurnEnd('e1', at(2)),
            ],
          );
          await statusLine(
            world,
            agent,
            model: 'claude-haiku-5-5',
            effort: 'low',
          );
          world.terminals.answeringSend = (terminal, text) {
            if (text == '/compact') unawaited(compacting(world, agent));
            if (text.startsWith('/model ')) {
              world.terminals.label(terminal, {
                'ruddr.model': text.substring('/model '.length),
              });
            }
            if (text.startsWith('/effort ')) {
              world.terminals.label(terminal, {
                'ruddr.effort': text.substring('/effort '.length),
              });
            }
          };
          final said = SaidFiles(
            directory: '${(await scratchFolder()).path}/said',
            transcripts: world.transcripts,
          );

          await world.picks!.pick(agent.chatId, model: 'Opus', effort: 'high');
          await until(
            () => world.agents.pickLinesOf(agent.chatId).isNotEmpty,
            what: 'the pick\'s line',
          );
          await said.write(agent.chatId);

          expect(
            (await fileOf(
              said,
              agent.chatId,
            )).split('\n').reversed.skip(1).first,
            '- Ruddr: Opus · high from here',
          );
        },
      );

      test(
        'Given an idle Claude chat, your thread "Release notes" started from nothing with "Shall the notes list the fixes?" and Claude\'s answer in it, then your "Thanks" in the chat and its "Welcome", on a server just started, which knows its threads once it has read them, '
        'when its said file is written, '
        'then the thread\'s messages stand under its name.',
        () async {
          final world = await ThreadWorld.start(builder, now: () => at(0));
          final chat = await world.claudeChat();
          await world.threads.begin(
            chat.chatId,
            'Shall the notes list the fixes?',
            topic: 'Release notes',
          );
          await world.write(chat, [
            claudePrompt(
              'p1',
              '[thread t1 · Release notes] Shall the notes list the fixes?',
              at(1),
            ),
            claudeReply('r1', 'They do, under Fixed.', at(2), tokens: 9),
            claudeTurnEnd('e1', at(3)),
            claudePrompt('p2', 'Thanks', at(4)),
            claudeReply('r2', 'Welcome', at(5), tokens: 9),
            claudeTurnEnd('e2', at(6)),
          ], read: () => world.latestIs(chat, 'Welcome'));
          var read = false;
          final said = SaidFiles(
            directory: '${(await scratchFolder()).path}/said',
            transcripts: world.chats.transcripts,
            threadsOf: (chatId) =>
                read ? world.threads.threadsOf(chatId) : const [],
            threadPage: world.threads.page,
            threadsRead: () async => read = true,
          );

          await said.write(chat.chatId);

          expect(
            await fileOf(said, chat.chatId),
            '**You, ${dated(at(1))}, in the thread *Release notes***\n'
            'Shall the notes list the fixes?\n'
            '\n'
            '**Claude, ${clock(at(2))}, in the thread *Release notes***\n'
            'They do, under Fixed.\n'
            '\n'
            '**You, ${clock(at(4))}**\n'
            'Thanks\n'
            '\n'
            '**Claude, ${clock(at(5))}**\n'
            'Welcome\n',
          );
        },
      );

      test(
        'Given a Claude chat whose said file is written, '
        'when the chat is deleted, '
        'then its said file is gone.',
        () async {
          final world = await DecisionWorld.start(builder);
          final agent = await world.chats.launch();
          final path = '${(await scratchFolder()).path}/s.jsonl';
          await writeLines(path, [
            claudePrompt('p1', 'Count the files.', at(1)),
          ]);
          await world.chats.labelSession(agent.id, sessionId: 's1', path: path);
          final said = SaidFiles(
            directory: '${(await scratchFolder()).path}/said',
            transcripts: world.chats.transcripts,
          );
          await said.write(agent.chatId);

          await ChatDeletes(
            agents: world.chats.agents,
            list: world.chats.list,
            transcripts: world.chats.transcripts,
            asks: world.chats.asks,
            decisions: world.decisions,
            said: said,
          ).delete(agent.chatId);

          expect(await File(said.pathOf(agent.chatId)).exists(), isFalse);
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
