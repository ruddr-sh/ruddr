import 'package:ruddr_client/line_marks.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/threads/thread_service.dart';
import 'package:serverpod/serverpod.dart' show Session;
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show claudePrompt, claudeReply, claudeTurnEnd;
import '../chats/support/pause_chats.dart' show pausedMember;
import '../chats/support/pause_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show teamRoles;
import '../transcripts/support/fixtures.dart';

/// What a thread's messages carry around your words, its tag with its
/// title, and after your first the words it's on (S409) or a file's lines
/// (S132), is the server's, never yours: an @ there names no member of the
/// team, so it wakes none, and your message waits for none (§21). Your own
/// @ still does.
void main() {
  withServerpod(
    'A thread quoting a team\'s name',
    (builder, _) {
      group(
        'Given a coordinator whose agent answered "The notes are ready. Ask @reviewer for feedback.", '
        'and its member "reviewer" paused,',
        () {
          late PauseWorld world;
          late AgentView coordinator;
          late ThreadService threads;

          setUp(() async {
            world = await PauseWorld.start(builder, roles: await teamRoles());
            final directory = await scratchFolder();
            threads = ThreadService(
              directory: directory.path,
              withSession: <T>(Future<T> Function(Session) action) =>
                  action(builder.build()),
              agents: world.agents,
              transcripts: world.transcripts,
              team: world.team,
              list: world.list,
            );
            addTearDown(threads.close);
            await threads.start();
            coordinator = await world.launch();
            await world.status(coordinator.id, 'idle');
            final path = '${directory.path}/coordinator.jsonl';
            await writeLines(path, const []);
            await world.labelSession(
              coordinator.id,
              sessionId: 'quoting',
              path: path,
            );
            final now = DateTime.now().toUtc();
            await appendLines(path, [
              claudePrompt('p1', 'Are the notes ready?', now),
              claudeReply(
                'r1',
                'The notes are ready. Ask @reviewer for feedback.',
                now.add(const Duration(seconds: 1)),
                tokens: 12,
              ),
              claudeTurnEnd('e1', now.add(const Duration(seconds: 2))),
            ]);
            await until(
              () =>
                  world.list.rowOf(coordinator.chatId)?.latestMessage ==
                  'The notes are ready. Ask @reviewer for feedback.',
            );
            await pausedMember(world, coordinator, 'reviewer', 'paused-review');
          });

          test(
            'when you start a thread on the words "@reviewer", at 25 of that answer, with "Can this wait?", '
            'then your message waits for nobody, typed at once, quoting them.',
            () async {
              await threads.begin(
                coordinator.chatId,
                'Can this wait?',
                topic: 'The notes are ready.',
                fromItem: 'r1',
                words: QuotedWords(text: '@reviewer', start: 25),
              );

              expect(
                (
                  world.agents.heldOf(coordinator.chatId).length,
                  world.typedInto(coordinator.id).last,
                ),
                (
                  0,
                  '[thread t1 · The notes are ready.] Can this wait?\n'
                      '​\n'
                      'on the words “@reviewer”',
                ),
              );
            },
          );

          test(
            'when you start a thread on lines 3 to 4 of lib/notes.dart, which read "// Ask @reviewer", with "Can this wait?", '
            'then your message waits for nobody.',
            () async {
              await threads.begin(
                coordinator.chatId,
                'Can this wait?',
                topic: 'Notes',
                place: () => (
                  folder: '/home/app',
                  path: 'lib/notes.dart',
                  first: 3,
                  last: 4,
                  lines: ['// Ask @reviewer', 'notes();'],
                  marks: lineMarksOf(['', '', '// Ask @reviewer', 'notes();']),
                  outdated: false,
                ),
              );

              expect(world.agents.heldOf(coordinator.chatId), isEmpty);
            },
          );

          test(
            'when you start a thread on the words "@reviewer", at 25 of that answer, titled by it, "The notes are ready. Ask @reviewer for feedback.", with "Can this wait?", '
            'then your message waits for nobody, its title in its tag.',
            () async {
              await threads.begin(
                coordinator.chatId,
                'Can this wait?',
                topic: 'The notes are ready. Ask @reviewer for feedback.',
                fromItem: 'r1',
                words: QuotedWords(text: '@reviewer', start: 25),
              );

              expect(
                (
                  world.agents.heldOf(coordinator.chatId).length,
                  world.typedInto(coordinator.id).last,
                ),
                (
                  0,
                  '[thread t1 · The notes are ready. Ask @reviewer for feedback.] '
                      'Can this wait?\n'
                      '\u200B\n'
                      'on the words “@reviewer”',
                ),
              );
            },
          );

          test(
            'when you write "And after that?" in your thread "Notes", retitled "Ask @reviewer for feedback", '
            'then your message waits for nobody.',
            () async {
              final thread = await threads.begin(
                coordinator.chatId,
                'Can this wait?',
                topic: 'Notes',
              );
              await threads.retitle(thread.id!, 'Ask @reviewer for feedback');

              await threads.write(thread.id!, 'And after that?');

              expect(
                (
                  world.agents.heldOf(coordinator.chatId).length,
                  world.typedInto(coordinator.id).last,
                ),
                (0, '[thread t1 · Ask @reviewer for feedback] And after that?'),
              );
            },
          );

          test(
            'when you start a thread on the words "Ask", at 21 of that answer, with "Can this wait, @reviewer?", '
            'then your message waits for the reviewer.',
            () async {
              await threads.begin(
                coordinator.chatId,
                'Can this wait, @reviewer?',
                topic: 'The notes are ready.',
                fromItem: 'r1',
                words: QuotedWords(text: 'Ask', start: 21),
              );

              expect(
                [
                  for (final item in world.agents.heldOf(coordinator.chatId))
                    item.toName,
                ],
                ['reviewer'],
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
