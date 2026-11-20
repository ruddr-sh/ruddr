import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/chat_thread.dart';
import 'package:ruddr_flutter/src/model/project.dart';

import '../support/fake_api.dart';
import 'server_backend_test.dart' show backendOver, heard;

// Code's Files on the wire (A118; S132's files endpoint): the worktrees as
// the picker folds them, a file with its tokens, Find by name and by words
// at once, a note on lines, and the threads on a worktree's files, each
// with the lines it's on.

/// herdr's main worktree and Ruddr's review folded under it.
const herdr = '/scratch/herdr';
const review = '/scratch/herdr/.ruddr/review-a117';

void main() {
  group(
    "Given the server's Files for project 3: herdr, where chat 5 works, and Ruddr's review of A117 folded under it,",
    () {
      late FakeApi api;

      setUp(() {
        api = FakeApi()
          ..filesWorktreesOf[3] = [
            wire.FilesWorktree(
              path: herdr,
              name: 'herdr',
              branch: 'projects',
              head: 'b9b9',
              main: true,
              kind: wire.FilesWorktreeKind.worktree,
              chats: [5, 8],
              answers: 5,
            ),
            wire.FilesWorktree(
              path: review,
              name: 'review-a117',
              main: false,
              kind: wire.FilesWorktreeKind.ruddr,
              within: herdr,
              chats: [],
            ),
          ];
      });

      test(
        'when its worktrees are read, '
        'then herdr is the main one that chat 5 answers in, and the review folds under it, detached.',
        () async {
          final worktrees = await backendOver(
            api,
          ).filesWorktrees(const ProjectId(3));

          expect(
            [
              for (final each in worktrees)
                '${each.name} ${each.branch} ${each.main} ${each.kind.name} '
                    '${each.folded} ${each.within} ${each.chats.join(',')} '
                    '${each.answers}',
            ].join(' / '),
            'herdr projects true worktree false null 5,8 5 / '
            'review-a117 null false ruddr true $herdr  null',
          );
        },
      );
    },
  );

  group(
    "Given herdr's socket_path.dart on the server in WSL's Ubuntu, Dart's server reading its line 1's type,",
    () {
      late FakeApi api;

      setUp(() {
        api = FakeApi()
          ..filesFiles[(3, herdr, 'lib/socket_path.dart')] = wire.FilesFile(
            worktree: herdr,
            path: 'lib/socket_path.dart',
            full: '$herdr/lib/socket_path.dart',
            size: 52,
            text: 'String hcSocketPath(Map<String, String> environment) {\n',
            language: 'dart',
            wslDistro: 'Ubuntu',
            tokens: [
              wire.ReviewToken(
                line: 1,
                start: 0,
                length: 6,
                kind: wire.ReviewTokenKind.type,
              ),
            ],
          );
      });

      test(
        'when it is read, '
        'then the app has its text, its language, its type on line 1 and its distro.',
        () async {
          final file = await backendOver(
            api,
          ).filesFile(const ProjectId(3), herdr, 'lib/socket_path.dart');

          expect(
            '${file.full} ${file.language} ${file.lines.join()} '
                '${file.tokens[1]} ${file.wslDistro}',
            '$herdr/lib/socket_path.dart dart '
                'String hcSocketPath(Map<String, String> environment) { '
                '[type 0+6] Ubuntu',
          );
        },
      );
    },
  );

  group(
    'Given the server finding socket in herdr: socket_path.dart by its name, and its line 5 by its words, more found,',
    () {
      late FakeApi api;

      setUp(() {
        api = FakeApi()
          ..filesNames[(3, herdr, 'socket')] = wire.FilesNames(
            paths: ['lib/socket_path.dart'],
            more: false,
          )
          ..filesMatches[(3, herdr, 'socket')] = wire.FilesMatches(
            matches: [
              wire.FilesMatch(
                path: 'lib/socket_path.dart',
                line: 5,
                text: "  final socket = environment['HC_SOCKET'];",
              ),
            ],
            more: true,
          );
      });

      test(
        'when Find looks for socket, '
        'then it has the file by its name and the line by its words, more found.',
        () async {
          final found = await backendOver(
            api,
          ).filesFind(const ProjectId(3), herdr, 'socket');

          expect(
            '${found.names.join()} ${found.moreNames} / '
                '${[for (final line in found.lines) '${line.path}:${line.line} ${line.text.trim()}'].join()} '
                '${found.moreLines}',
            "lib/socket_path.dart false / lib/socket_path.dart:5 final socket = environment['HC_SOCKET']; true",
          );
        },
      );
    },
  );

  group('Given the server refusing a note in a worktree no chat wrote in,', () {
    late FakeApi api;

    setUp(() => api = FakeApi()..filesNoted = null);

    test('when a note on lines 7 to 13 is sent, '
        'then it is refused in the server\'s words.', () async {
      final refused = await backendOver(api)
          .filesNote(
            const ProjectId(3),
            review,
            'lib/socket_path.dart',
            7,
            13,
            'Who reads this?',
          )
          .then<Object?>((_) => null, onError: (Object error) => error);

      expect(
        (refused as Refused).reason,
        'no chat wrote in $review: name the chat that answers your note',
      );
    });
  });

  group("Given the server's threads on herdr's files' lines,", () {
    late FakeApi api;
    late List<List<ChatThread>> lists;

    setUp(() async {
      api = FakeApi();
      lists = heard(
        backendOver(api).watchFilesNotes(const ProjectId(3), herdr),
      );
      await pumpEventQueue();
    });

    test('when its snapshot comes, chat 5\'s thread on socket_path.dart 7–13, '
        'then the app has the thread on those lines.', () async {
      api.filesNoteStreams[(3, herdr)]!.last.add(
        wire.ThreadEvent(
          kind: wire.ThreadEventKind.snapshot,
          threads: [
            wire.ChatThread(
              id: 51,
              chatId: 5,
              number: 3,
              topic: 'No XDG_RUNTIME_DIR on a Mac',
              byAgent: false,
              openedAt: DateTime.utc(2026, 11, 19, 14, 41),
              folder: herdr,
              path: 'lib/socket_path.dart',
              firstLine: 7,
              lastLine: 13,
            ),
          ],
        ),
      );
      await pumpEventQueue();

      expect(
        [
          for (final threads in lists)
            for (final thread in threads)
              '${thread.chat == const ChatId(5)} ${thread.topic} '
                  '${thread.lines?.folder} ${thread.lines?.path} '
                  '${thread.lines?.first}–${thread.lines?.last}',
        ].join(),
        'true No XDG_RUNTIME_DIR on a Mac '
        '$herdr lib/socket_path.dart 7–13',
      );
    });
  });
}
