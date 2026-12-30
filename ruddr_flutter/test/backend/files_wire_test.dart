import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/chat_thread.dart';
import 'package:ruddr_flutter/src/model/files.dart';
import 'package:ruddr_flutter/src/model/highlight.dart';
import 'package:ruddr_flutter/src/model/named_file.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/files_state.dart';

import '../support/fake_api.dart';
import 'server_backend_test.dart' show backendOver, heard;

// Code's Files on the wire (A118; S132's files endpoint): the worktrees as
// the picker folds them, a file with its tokens, Find by name and by words
// at once, a note on lines, and the threads on a worktree's files, each
// with the lines it's on.

/// kestrel's main worktree and Ruddr's review folded under it.
const kestrel = '/scratch/kestrel';
const review = '/scratch/kestrel/.ruddr/review-a117';

/// The server's whole tree of [paths], a folder's ending in `/`.
wire.FilesTreeEvent treeOf(List<String> paths) => wire.FilesTreeEvent(
  kind: wire.FilesTreeEventKind.tree,
  entries: [
    for (final each in paths)
      wire.FilesEntry(
        name: each.split('/').where((part) => part.isNotEmpty).last,
        path: each.endsWith('/') ? each.substring(0, each.length - 1) : each,
        folder: each.endsWith('/'),
      ),
  ],
);

/// [tree]'s paths in its order, a folder's ending in `/`.
String pathsOf(List<FilesEntry> tree) => [
  for (final entry in tree) '${entry.path}${entry.folder ? '/' : ''}',
].join(' ');

void main() {
  group(
    "Given a server that says what words of chat 5's name: gateway.dart's line 9, two files called tide.dart, and nothing of ref.read,",
    () {
      late FakeApi api;
      late List<Map<String, NamedFile>>? named;

      setUp(() async {
        api = FakeApi()
          ..filesNamedIn[5] = [
            wire.NamedFile(
              text: 0,
              words: 'gateway.dart:9',
              files: [
                wire.NamedPlace(
                  projectId: 3,
                  worktree: kestrel,
                  path: 'lib/gateway.dart',
                ),
              ],
              firstLine: 9,
            ),
            wire.NamedFile(
              text: 1,
              words: 'tide.dart',
              files: [
                wire.NamedPlace(
                  projectId: 3,
                  worktree: kestrel,
                  path: 'lib/tide.dart',
                ),
                wire.NamedPlace(
                  projectId: 4,
                  worktree: review,
                  path: 'test/tide.dart',
                ),
              ],
            ),
          ];
      });

      group('when two texts of its are asked of,', () {
        final first = DateTime.utc(2026, 11, 6, 15, 32);
        final second = DateTime.utc(2026, 11, 6, 15, 40);

        setUp(() async {
          named = await backendOver(api).filesNamed(const ChatId(5), [
            (at: first, words: ['gateway.dart:9', 'ref.read']),
            (at: second, words: ['tide.dart']),
          ]);
        });

        test('then one call has each its time and its words.', () {
          expect(api.calls, [
            [
              'filesNamed',
              5,
              first,
              'gateway.dart:9',
              'ref.read',
              second,
              'tide.dart',
            ],
          ]);
        });

        test(
          'then each text has the files its words name, with their line.',
          () {
            expect(named, const [
              {
                'gateway.dart:9': NamedFile([
                  (
                    project: ProjectId(3),
                    worktree: kestrel,
                    path: 'lib/gateway.dart',
                  ),
                ], first: 9),
              },
              {
                'tide.dart': NamedFile([
                  (
                    project: ProjectId(3),
                    worktree: kestrel,
                    path: 'lib/tide.dart',
                  ),
                  (
                    project: ProjectId(4),
                    worktree: review,
                    path: 'test/tide.dart',
                  ),
                ]),
              },
            ]);
          },
        );
      });
    },
  );

  test('Given a server from before it could say what words name, '
      'when words of a chat are asked of, '
      "then there's no answer, and no failure.", () async {
    final api = FakeApi()..lacks.add('files.named');

    final named = await backendOver(api).filesNamed(const ChatId(5), [
      (at: DateTime.utc(2026, 11, 6), words: ['tide.dart']),
    ]);

    expect(named, isNull);
  });

  group(
    "Given a server that says chat 8 last wrote kestrel's lib/tide.dart, and nobody its README.md,",
    () {
      late FakeApi api;

      setUp(
        () => api = FakeApi()..filesWriters[(3, kestrel, 'lib/tide.dart')] = 8,
      );

      test("when each file's writer is asked, "
          "then lib/tide.dart's is chat 8, and README.md has none.", () async {
        final backend = backendOver(api);
        final tide = await backend.filesWriter(
          const ProjectId(3),
          kestrel,
          'lib/tide.dart',
        );
        final readme = await backend.filesWriter(
          const ProjectId(3),
          kestrel,
          'README.md',
        );

        expect([tide, readme], [(chat: const ChatId(8)), (chat: null)]);
      });
    },
  );

  test('Given a server from before it could say who last wrote a file, '
      "when kestrel's lib/tide.dart's writer is asked, "
      "then there's no answer, and no failure.", () async {
    final api = FakeApi()..lacks.add('files.writer');

    final told = await backendOver(
      api,
    ).filesWriter(const ProjectId(3), kestrel, 'lib/tide.dart');

    expect(told, isNull);
  });

  group(
    "Given the server's Files for project 3: kestrel, where chat 5 works, and Ruddr's review of A117 folded under it,",
    () {
      late FakeApi api;

      setUp(() {
        api = FakeApi()
          ..filesWorktreesOf[3] = [
            wire.FilesWorktree(
              path: kestrel,
              name: 'kestrel',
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
              within: kestrel,
              chats: [],
            ),
          ];
      });

      test(
        'when its worktrees are read, '
        'then kestrel is the main one that chat 5 answers in, and the review folds under it, detached.',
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
            'kestrel projects true worktree false null 5,8 5 / '
            'review-a117 null false ruddr true $kestrel  null',
          );
        },
      );
    },
  );

  group(
    "Given kestrel's socket_path.dart on the server in WSL's Ubuntu, "
    "and its text's hash b41c, and its language's server's type String on line 1 for that hash,",
    () {
      late FakeApi api;

      setUp(() {
        api = FakeApi()
          ..filesFiles[(3, kestrel, 'lib/socket_path.dart')] = wire.FilesFile(
            worktree: kestrel,
            path: 'lib/socket_path.dart',
            full: '$kestrel/lib/socket_path.dart',
            size: 52,
            text: 'String hcSocketPath(Map<String, String> environment) {\n',
            hash: 'b41c',
            language: 'dart',
            wslDistro: 'Ubuntu',
            // Since S148 a file comes with no tokens: files.code gives them
            // (S198).
            tokens: [],
          )
          ..filesCodeOf[(
            3,
            kestrel,
            'lib/socket_path.dart',
            'b41c',
          )] = wire.FilesCode(
            tokens: [
              wire.ReviewToken(
                line: 1,
                start: 0,
                length: 6,
                kind: wire.ReviewTokenKind.type,
              ),
            ],
            symbols: [
              wire.ReviewSymbol(
                name: 'hcSocketPath',
                kind: 12,
                line: 1,
                start: 0,
                endLine: 1,
                end: 55,
                nameLine: 1,
                nameStart: 7,
                nameLength: 12,
                children: [],
              ),
            ],
            lacks: [wire.ReviewCodePart.places],
          );
      });

      test(
        'when it is read, '
        'then the app has its text\'s hash, which its tokens are asked by.',
        () async {
          final file = await backendOver(
            api,
          ).filesFile(const ProjectId(3), kestrel, 'lib/socket_path.dart');

          expect(file.hash, 'b41c');
        },
      );

      group('when its code is asked for by hash b41c,', () {
        late FilesCodeRead code;

        setUp(() async {
          code = await backendOver(api).filesCode(
            const ProjectId(3),
            kestrel,
            'lib/socket_path.dart',
            'b41c',
          );
        });

        test('then the app has the type String on line 1.', () {
          expect(code.tokens, {
            1: [const CodeToken(0, 6, CodeKind.type)],
          });
        });

        test(
          'then the app has its function hcSocketPath, named on line 1.',
          () {
            expect(
              [
                for (final symbol in code.symbols)
                  '${symbol.name} ${symbol.nameLine}:${symbol.nameStart}',
              ],
              ['hcSocketPath 1:7'],
            );
          },
        );

        test('then the app knows its server lacks places.', () {
          expect(code.lacks, {CodePart.places});
        });
      });

      test(
        'when Files shows it, '
        "then its language's server's type String refines its colours.",
        () async {
          final container = ProviderContainer(
            overrides: [backendProvider.overrideWithValue(backendOver(api))],
          );
          addTearDown(container.dispose);
          const at = (
            project: ProjectId(3),
            worktree: kestrel,
            path: 'lib/socket_path.dart',
          );
          container.listen(filesShownProvider(at), (_, _) {});
          await container.read(filesShownProvider(at).future);
          await pumpEventQueue();

          expect(container.read(filesShownProvider(at)).value?.tokens, {
            1: [const CodeToken(0, 6, CodeKind.type)],
          });
        },
      );

      test('when it is read, '
          'then the app has its text, its language and its distro.', () async {
        final file = await backendOver(
          api,
        ).filesFile(const ProjectId(3), kestrel, 'lib/socket_path.dart');

        expect(
          '${file.full} ${file.language} ${file.lines.join()} '
              '${file.wslDistro}',
          '$kestrel/lib/socket_path.dart dart '
              'String hcSocketPath(Map<String, String> environment) { '
              'Ubuntu',
        );
      });
    },
  );

  group("Given kestrel's lib/socket_path.dart watched on the server,", () {
    late FakeApi api;
    late List<String?> told;

    setUp(() async {
      api = FakeApi();
      told = heard(
        backendOver(
          api,
        ).watchFile(const ProjectId(3), kestrel, 'lib/socket_path.dart'),
      );
      await pumpEventQueue();
    });

    test(
      'when it tells the hash of its text, something the app has no kind for, and then another hash, '
      'then the app has the two hashes.',
      () async {
        api.fileStreams[(3, kestrel, 'lib/socket_path.dart')]!.last
          ..add(
            wire.FilesFileEvent(kind: wire.FilesFileEventKind.text, hash: 'a1'),
          )
          ..add(wire.FilesFileEvent(kind: wire.FilesFileEventKind.unknown))
          ..add(
            wire.FilesFileEvent(kind: wire.FilesFileEventKind.text, hash: 'b2'),
          );
        await pumpEventQueue();

        expect(told, ['a1', 'b2']);
      },
    );
  });

  test('Given a server from before it could watch a file, '
      "when kestrel's lib/socket_path.dart is watched, "
      'then it is asked once, and tells nothing, with no failure.', () async {
    final api = FakeApi()..lacks.add('files.watchFile');

    final told = <Object?>[];
    final watching = backendOver(api)
        .watchFile(const ProjectId(3), kestrel, 'lib/socket_path.dart')
        .listen(told.add, onError: told.add);
    addTearDown(watching.cancel);
    await pumpEventQueue();

    final asked = api.fileStreams[(3, kestrel, 'lib/socket_path.dart')]!.length;
    expect((asked, told.length), (1, 0));
  });

  group("Given kestrel's tree watched on the server,", () {
    late FakeApi api;
    late List<List<FilesEntry>> trees;

    setUp(() async {
      api = FakeApi();
      trees = heard(
        backendOver(api).watchFilesTree(const ProjectId(3), kestrel),
      );
      await pumpEventQueue();
    });

    test('when its whole tree comes, lib with socket_path.dart, and README.md, '
        'then the app has the folder and its two files.', () async {
      api.filesTreeStreams[(3, kestrel)]!.last.add(
        treeOf(['lib/', 'lib/socket_path.dart', 'README.md']),
      );
      await pumpEventQueue();

      expect(trees.map(pathsOf), ['lib/ lib/socket_path.dart README.md']);
    });

    test(
      'when its tree comes again whole, lib/paths.dart come and README.md gone, '
      'then the app has the new tree in place of the old.',
      () async {
        api.filesTreeStreams[(3, kestrel)]!.last
          ..add(treeOf(['lib/', 'lib/socket_path.dart', 'README.md']))
          ..add(treeOf(['lib/', 'lib/paths.dart', 'lib/socket_path.dart']));
        await pumpEventQueue();

        expect(trees.map(pathsOf), [
          'lib/ lib/socket_path.dart README.md',
          'lib/ lib/paths.dart lib/socket_path.dart',
        ]);
      },
    );

    test("when an event of a kind the app doesn't know comes after its tree, "
        'then the tree stands as it was.', () async {
      api.filesTreeStreams[(3, kestrel)]!.last
        ..add(treeOf(['lib/', 'lib/socket_path.dart']))
        ..add(wire.FilesTreeEvent(kind: wire.FilesTreeEventKind.unknown));
      await pumpEventQueue();

      expect(trees.map(pathsOf), ['lib/ lib/socket_path.dart']);
    });

    test('when the stream drops and its next opening sends the tree, '
        'then the app has the tree that opening sent.', () async {
      await api.filesTreeStreams[(3, kestrel)]!.last.close();
      await pumpEventQueue();
      api.filesTreeStreams[(3, kestrel)]!.last.add(
        treeOf(['lib/', 'lib/paths.dart']),
      );
      await pumpEventQueue();

      expect(trees.map(pathsOf), ['lib/ lib/paths.dart']);
    });
  });

  group(
    'Given the server finding socket in kestrel:socket_path.dart by its name, and its line 5 by its words, more found,',
    () {
      late FakeApi api;

      setUp(() {
        api = FakeApi()
          ..filesNames[(3, kestrel, 'socket')] = wire.FilesNames(
            paths: ['lib/socket_path.dart'],
            more: false,
          )
          ..filesMatches[(3, kestrel, 'socket')] = wire.FilesMatches(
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
          ).filesFind(const ProjectId(3), kestrel, 'socket');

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

  group(
    "Given the server finding, in review 7's folder app-sled, sled_path.dart by its name and its line 3 by its words,",
    () {
      late FakeApi api;

      setUp(() {
        api = FakeApi()
          ..reviewNames[(7, 'app-sled', 'sled')] = wire.FilesNames(
            paths: ['lib/sled_path.dart'],
            more: false,
          )
          ..reviewMatches[(7, 'app-sled', 'sled')] = wire.FilesMatches(
            matches: [
              wire.FilesMatch(
                path: 'lib/sled_path.dart',
                line: 3,
                text: "  final sled = Sled('red');",
              ),
            ],
            more: false,
          );
      });

      test('when Find looks for sled by name in that folder of the review, '
          'then it has the file by its name.', () async {
        final found = await backendOver(
          api,
        ).reviewFindNames(const PageId(7), 'app-sled', 'sled');

        expect(
          '${found.names.join()} ${found.more}',
          'lib/sled_path.dart false',
        );
      });

      test('when Find looks for sled by words in that folder of the review, '
          'then it has the line by its words.', () async {
        final found = await backendOver(
          api,
        ).reviewFindLines(const PageId(7), 'app-sled', 'sled');

        expect(
          '${[for (final line in found.lines) '${line.path}:${line.line} ${line.text.trim()}'].join()} '
              '${found.more}',
          "lib/sled_path.dart:3 final sled = Sled('red'); false",
        );
      });
    },
  );

  test("Given kestrel's review worktree, "
      'when a note on lines 7 to 13 is sent under the id w1-4, '
      'then the server is asked for it under w1-4 (A499).', () async {
    final api = FakeApi();

    await backendOver(api)
        .filesNote(
          const ProjectId(3),
          review,
          'lib/socket_path.dart',
          7,
          13,
          'Who reads this?',
          sendId: 'w1-4',
        )
        .then<void>((_) {}, onError: (Object _) {});

    expect(api.calls.last, [
      'filesNote',
      3,
      review,
      'lib/socket_path.dart',
      7,
      13,
      'Who reads this?',
      null,
      null,
      'sendId: w1-4',
    ]);
  });

  test(
    "Given kestrel's review worktree, "
    'when a note on line 7 is sent with what you noted of it, '
    'then the server is given the line as you read it, and its text\'s marks (A617).',
    () async {
      final api = FakeApi();

      await backendOver(api)
          .filesNote(
            const ProjectId(3),
            review,
            'lib/socket_path.dart',
            7,
            7,
            'Who reads this?',
            noted: const FilesNoted(lines: ['  return path;'], marks: 'AbC1'),
          )
          .then<void>((_) {}, onError: (Object _) {});

      expect(api.calls.last.last, 'noted:   return path; in AbC1');
    },
  );

  test(
    "Given kestrel's socket_path.dart on the server, thread 51 on its lines 7 to 13, and thread 52 on a line that changed since, "
    'when the file is read, '
    'then 51 stands on 7 to 13, and 52 nowhere, with its line as it was (A617).',
    () async {
      final api = FakeApi()
        ..filesFiles[(3, kestrel, 'lib/socket_path.dart')] = wire.FilesFile(
          worktree: kestrel,
          path: 'lib/socket_path.dart',
          full: '$kestrel/lib/socket_path.dart',
          size: 3,
          text: 'a;\n',
          hash: 'b41c',
          tokens: [],
          notes: [
            wire.FilesNoteLines(thread: 51, first: 7, last: 13),
            wire.FilesNoteLines(thread: 52, were: ['  return path;']),
          ],
        );

      final file = await backendOver(
        api,
      ).filesFile(const ProjectId(3), kestrel, 'lib/socket_path.dart');

      expect(file.notes, {
        const ChatThreadId(51): const FilesStanding.on((first: 7, last: 13)),
        const ChatThreadId(52): const FilesStanding.outdated([
          '  return path;',
        ]),
      });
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
        'No chat wrote in $review: name the chat that answers your note.',
      );
    });
  });

  group("Given the server's threads on kestrel's files' lines,", () {
    late FakeApi api;
    late List<List<ChatThread>> lists;

    setUp(() async {
      api = FakeApi();
      lists = heard(
        backendOver(api).watchFilesNotes(const ProjectId(3), kestrel),
      );
      await pumpEventQueue();
    });

    test('when its snapshot comes, chat 5\'s thread on socket_path.dart 7–13, '
        'then the app has the thread on those lines.', () async {
      api.filesNoteStreams[(3, kestrel)]!.last.add(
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
              folder: kestrel,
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
        '$kestrel lib/socket_path.dart 7–13',
      );
    });

    test(
      'when its snapshot comes with two threads, the first gains a reply, and a third starts, '
      'then the app has the first in its place with its reply, and the third last.',
      () async {
        wire.ChatThread on(int id, String topic, {int replies = 0}) =>
            wire.ChatThread(
              id: id,
              chatId: 5,
              number: id,
              topic: topic,
              byAgent: false,
              openedAt: DateTime.utc(2026, 11, 19, 14, 41),
              replies: replies,
              folder: kestrel,
              path: 'lib/socket_path.dart',
              firstLine: 7,
              lastLine: 13,
            );
        api.filesNoteStreams[(3, kestrel)]!.last
          ..add(
            wire.ThreadEvent(
              kind: wire.ThreadEventKind.snapshot,
              threads: [on(51, 'On a Mac'), on(52, 'On Windows')],
            ),
          )
          ..add(
            wire.ThreadEvent(
              kind: wire.ThreadEventKind.changed,
              thread: on(51, 'On a Mac', replies: 1),
            ),
          )
          ..add(
            wire.ThreadEvent(
              kind: wire.ThreadEventKind.changed,
              thread: on(53, 'In a container'),
            ),
          );
        await pumpEventQueue();

        expect(
          [
            for (final thread in lists.last)
              '${thread.topic} ${thread.replies}',
          ],
          ['On a Mac 1', 'On Windows 0', 'In a container 0'],
        );
      },
    );
  });
}
