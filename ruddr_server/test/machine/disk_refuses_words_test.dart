@TestOn('linux')
library;

import 'dart:io';

import 'package:ruddr_client/ruddr_client.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart' show scratchGit;
import '../hc/support/waits.dart';
import '../support/answering_disk.dart';
import 'support/disk_world.dart';

/// What you wrote that your PC's disk took none of (S749; loading.md, *A
/// disk that takes no writes*): each chat it was for says from when to when,
/// whichever place you wrote it in, by the thread, the decision, the page or
/// the file it was on. The compiled server on a disk that answers its writes
/// as one that can only be read.
void main() {
  group(
    'Given a chat for each place you write in, one you wrote nothing in, and a disk that takes no writes,',
    () {
      late DiskWorld world;
      late DiskChat agents;
      late DiskChat starts;
      late DiskChat thread;
      late DiskChat noted;
      late DiskChat answered;
      late DiskChat page;
      late DiskChat written;
      late DiskChat file;
      late DiskChat asked;
      late DiskChat quiet;
      late int threadId;
      late int notedId;
      late int answeredId;
      late int pageId;
      late int writtenId;
      late String note;
      late int projectId;
      late String worktree;

      setUpAll(() async {
        world = await DiskWorld.start();
        final app = world.app;
        agents = world.chat;
        starts = await world.launches();
        thread = await world.launches();
        noted = await world.launches();
        answered = await world.launches();
        page = await world.launches();
        written = await world.launches();
        file = await world.launches();
        asked = await world.launches();
        quiet = await world.launches();
        threadId = (await app.threads.start(thread.chatId, 'Which Mac?')).id!;
        notedId = await _decisionOf(world, noted, 'moorings');
        answeredId = await _decisionOf(world, answered, 'berths');
        pageId = await _pageOf(world, page, 'tides');
        writtenId = await _pageOf(world, written, 'channels');
        note = (await app.pages.note(
          writtenId,
          1,
          'page.md',
          '',
          null,
          'How deep?',
        )).id!;
        worktree = '${world.server.home}/work';
        await _repositoryAt(worktree);
        projectId = (await app.projects.make(worktree, 'harbor')).id;
        await file.recordWrote('$worktree/dock.txt');
        await until(
          () async => (await app.files.worktrees(
            projectId,
          )).any((each) => each.answers == file.chatId),
          what: 'the chat that wrote in the worktree',
        );
        await asked.asks(
          (client) => client.state.setBlock(
            asked.token,
            'berths',
            'Berths',
            null,
            'Two to paint',
          ),
        );
        world.disk.answers(DiskError.readOnly);
      });

      group('when you write in each, and the disk takes writes again,', () {
        late Map<String, String> answers;
        late DateTime? since;
        late Map<DiskChat, List<ChatItem>> outages;

        setUpAll(() async {
          final app = world.app;
          answers = {
            'agent': await answerOf(
              () => app.agents.sendToChat(agents.chatId, 'Go on'),
            ),
            'new thread': await answerOf(
              () => app.threads.start(starts.chatId, 'And on Linux?'),
            ),
            'thread': await answerOf(
              () => app.threads.write(threadId, 'An older one'),
            ),
            'note on a decision': await answerOf(
              () => app.decisions.note(notedId, 1, 'q', 'Why now?'),
            ),
            'answer': await answerOf(
              () => app.decisions.answer(answeredId, 1, ['A'], null),
            ),
            'note on a page': await answerOf(
              () => app.pages.note(pageId, 1, 'page.md', '', null, 'By when?'),
            ),
            'note\'s thread': await answerOf(
              () => app.pages.write(writtenId, note, 'At low tide'),
            ),
            'note on a file': await answerOf(
              () => app.files.note(
                projectId,
                worktree,
                'dock.txt',
                1,
                1,
                'Which dock?',
              ),
            ),
            'question': await answerOf(
              () => app.state.ask(asked.chatId, 'berths', 'Which first?'),
            ),
          };
          await world.untilTold(DiskTroubleKind.refuses);
          since = world.told.last?.since;
          world.disk.takesWrites();
          await world.untilTold(null);
          outages = {
            for (final chat in [
              agents,
              starts,
              thread,
              noted,
              answered,
              page,
              written,
              file,
              asked,
              quiet,
            ])
              chat: await chat.outages(),
          };
        });

        test(
          'then each is refused as your PC\'s disk takes no writes.',
          () {
            expect(answers.values.toSet(), {
              'failed: your PC\'s disk takes no writes',
            });
          },
        );

        test('then the agent\'s chat says since when.', () {
          expect(_sinces(outages[agents]!), [since]);
        });

        test('then the chat you began a thread in says since when.', () {
          expect(_sinces(outages[starts]!), [since]);
        });

        test('then the chat whose thread you wrote in says since when.', () {
          expect(_sinces(outages[thread]!), [since]);
        });

        test('then the chat whose decision you noted says since when.', () {
          expect(_sinces(outages[noted]!), [since]);
        });

        test('then the chat whose decision you answered says since when.', () {
          expect(_sinces(outages[answered]!), [since]);
        });

        test('then the chat whose page you noted says since when.', () {
          expect(_sinces(outages[page]!), [since]);
        });

        test(
          'then the chat whose page\'s thread you wrote in says since when.',
          () {
            expect(_sinces(outages[written]!), [since]);
          },
        );

        test(
          'then the chat that wrote the file you noted says since when.',
          () {
            expect(_sinces(outages[file]!), [since]);
          },
        );

        test('then the chat whose state you asked of says since when.', () {
          expect(_sinces(outages[asked]!), [since]);
        });

        test('then the chat you wrote nothing in says nothing of it.', () {
          expect(outages[quiet], isEmpty);
        });
      });
    },
  );
}

/// When each of [lines], a chat's of the disk, says it began (mechanics
/// only).
List<DateTime?> _sinces(List<ChatItem> lines) => [
  for (final line in lines) line.disk?.since,
];

/// The decision [chat]'s agent opens on [topic], by its id (mechanics only).
Future<int> _decisionOf(DiskWorld world, DiskChat chat, String topic) async {
  await chat.asks(
    (client) => client.decisions.open(
      chat.token,
      topic,
      DecisionKind.one,
      true,
      null,
      '# Which way?\n## A. The first\n## B. The second',
    ),
  );
  final open = await untilDone(
    world.app.decisions.watch().first,
    'the decisions to open',
  );
  return open.decisions!
      .singleWhere((decision) => decision.chatId == chat.chatId)
      .id!;
}

/// The page [chat]'s agent opens on [topic], a Markdown file, by its id
/// (mechanics only).
Future<int> _pageOf(DiskWorld world, DiskChat chat, String topic) async {
  final file = File('${world.server.home}/work/$topic.md');
  await file.writeAsString('# $topic\n\nWhat we know.\n');
  await chat.asks(
    (client) => client.pages.open(chat.token, file.path, topic),
  );
  final open = await untilDone(
    world.app.pages.watch().first,
    'the pages to open',
  );
  return open.pages!.singleWhere((page) => page.chatId == chat.chatId).id!;
}

/// Makes [folder] a git repository with one commit (mechanics only).
Future<void> _repositoryAt(String folder) async {
  await File('$folder/dock.txt').writeAsString('dock\n');
  for (final args in [
    ['init', '-q', '-b', 'main'],
    ['add', 'dock.txt'],
    [
      '-c',
      'user.name=Test',
      '-c',
      'user.email=test@example.com',
      'commit',
      '-q',
      '-m',
      'Lay the dock',
    ],
  ]) {
    final ran = await Process.run(
      'git',
      args,
      workingDirectory: folder,
      environment: scratchGit,
    );
    if (ran.exitCode != 0) throw StateError('${ran.stderr}');
  }
}
