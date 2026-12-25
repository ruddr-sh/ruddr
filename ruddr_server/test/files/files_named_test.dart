import 'dart:io';

import 'package:ruddr_server/src/files/named_files.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../backups/support/backup_world.dart' show writeFiles;
import '../integration/test_tools/serverpod_test_tools.dart';
import '../projects/support/folders.dart';
import '../reviews/support/review_repos.dart';
import '../reviews/support/work_records.dart';
import '../team/support/team_support.dart';
import 'support/files_world.dart';

/// Which words of a message name files (S741; files.named): each code mark
/// or link that writes a file's path or its whole name, with where that
/// file is, as Files opens it, and the lines it gives. The folder is the
/// one the chat worked in as it wrote; the file, of several with one name,
/// the one its calls touched last. It says what stands as it's asked.
void main() {
  withServerpod('Files named in a message', (sessionBuilder, _) {
    /// 20 November 2026, 09:[minute] UTC.
    DateTime at(int minute) => DateTime.utc(2026, 11, 20, 9, minute);

    /// What [words], in one message of chat [chatId] written [when], name:
    /// each one's files, by their worktree's own name and their path there.
    Future<Map<String, List<String>>> namesIn(
      FilesWorld world,
      int chatId,
      List<String> words, {
      required DateTime when,
    }) async => {
      for (final named in await world.files.named(chatId, [
        NamedText(words: words, at: when),
      ]))
        named.words: [
          for (final file in named.files)
            '${file.worktree.split('/').last}: ${file.path}',
        ],
    };

    group(
      'Given atlas, a repository holding README.md, lib/harbor.dart, and in packages/tide a README.md, lib/harbor.dart and lib/tide.dart, '
      'and a Claude chat in it whose calls touched no file,',
      () {
        late FilesWorld world;
        late String atlas;
        late int chatId;

        setUpAll(() async {
          world = await FilesWorld.start(sessionBuilder);
          atlas = await gitRepository(name: 'atlas');
          await commitChanges(
            atlas,
            'feat: Tides',
            branch: 'main',
            at: '2026-11-20T08:00:00Z',
            files: {
              'README.md': 'Atlas\n',
              'lib/harbor.dart': 'class Harbor {}\n',
              'packages/tide/README.md': 'Tide\n',
              'packages/tide/lib/harbor.dart': 'class Quay {}\n',
              'packages/tide/lib/tide.dart': 'class Tide {}\n',
            },
          );
          chatId = (await world.chatIn(atlas)).chatId;
        });

        test(
          'when a message names a file by its full path, as Codex\'s links do, '
          'then it is that file.',
          () async {
            final link = '$atlas/lib/harbor.dart';

            final named = await namesIn(world, chatId, [link], when: at(0));

            expect(named, {
              link: ['atlas: lib/harbor.dart'],
            });
          },
        );

        test(
          'when a message names a file by a file:// address, as Antigravity\'s links do, '
          'then it is that file.',
          () async {
            final link = 'file://$atlas/README.md';

            final named = await namesIn(world, chatId, [link], when: at(0));

            expect(named, {
              link: ['atlas: README.md'],
            });
          },
        );

        test(
          'when a message names a file by its path from the top, '
          'then it is that file.',
          () async {
            final named = await namesIn(world, chatId, [
              'packages/tide/lib/tide.dart',
            ], when: at(0));

            expect(named, {
              'packages/tide/lib/tide.dart': [
                'atlas: packages/tide/lib/tide.dart',
              ],
            });
          },
        );

        test(
          'when a message names a file by its path from its package\'s folder, '
          'then it is that file.',
          () async {
            final named = await namesIn(world, chatId, [
              'lib/tide.dart',
            ], when: at(0));

            expect(named, {
              'lib/tide.dart': ['atlas: packages/tide/lib/tide.dart'],
            });
          },
        );

        test(
          'when a message names a file by its bare name, '
          'then it is that file.',
          () async {
            final named = await namesIn(world, chatId, [
              'tide.dart',
            ], when: at(0));

            expect(named, {
              'tide.dart': ['atlas: packages/tide/lib/tide.dart'],
            });
          },
        );

        test(
          'when a message gives a bare name that two files have, neither at the top, '
          'then it is both, the shortest path first.',
          () async {
            final named = await namesIn(world, chatId, [
              'harbor.dart',
            ], when: at(0));

            expect(named, {
              'harbor.dart': [
                'atlas: lib/harbor.dart',
                'atlas: packages/tide/lib/harbor.dart',
              ],
            });
          },
        );

        test(
          'when a message gives a bare name that a file at the top has too, '
          'then it is the top\'s alone.',
          () async {
            final named = await namesIn(world, chatId, [
              'README.md',
            ], when: at(0));

            expect(named, {
              'README.md': ['atlas: README.md'],
            });
          },
        );

        test(
          'when a message names a file with a range of lines, '
          'then the answer holds the range\'s first and last lines.',
          () async {
            final named = await world.files.named(chatId, [
              NamedText(words: ['lib/harbor.dart:4-9'], at: at(0)),
            ]);

            expect(
              [
                for (final each in named)
                  (each.words, each.firstLine, each.lastLine),
              ],
              [('lib/harbor.dart:4-9', 4, 9)],
            );
          },
        );

        test(
          'when two messages are asked of, the second alone naming a file, '
          'then the answer says that it is in the second.',
          () async {
            final named = await world.files.named(chatId, [
              NamedText(words: ['ebb'], at: at(0)),
              NamedText(words: ['tide.dart'], at: at(1)),
            ]);

            expect(
              [for (final each in named) (each.text, each.words)],
              [(1, 'tide.dart')],
            );
          },
        );

        test(
          'when a message\'s words are a decision\'s address, a field\'s, a folder, a web page and part of a file\'s name, '
          'then none names a file.',
          () async {
            final named = await namesIn(world, chatId, [
              'team/p1',
              'ref.read',
              'packages/tide',
              'https://atlas.example/README.md',
              'arbor.dart',
              'ide/lib/tide.dart',
            ], when: at(0));

            expect(named, isEmpty);
          },
        );
      },
    );

    group(
      'Given atlas, with harbor.dart in lib and in packages/tide/lib, '
      'and a chat whose calls edited lib\'s at 09:01 and read packages/tide\'s at 09:03,',
      () {
        late FilesWorld world;
        late String atlas;
        late int chatId;

        setUp(() async {
          world = await FilesWorld.start(sessionBuilder);
          atlas = await gitRepository(name: 'atlas');
          await commitChanges(
            atlas,
            'feat: Harbors',
            branch: 'main',
            at: '2026-11-20T08:00:00Z',
            files: {
              'lib/harbor.dart': 'class Harbor {}\n',
              'packages/tide/lib/harbor.dart': 'class Quay {}\n',
            },
          );
          final chat = await world.chatIn(atlas);
          chatId = chat.chatId;
          await world.chats.recordFor(chat.agent, [
            claudeWrite('$atlas/lib/harbor.dart', cwd: atlas, at: at(1)),
            claudeRead(
              '$atlas/packages/tide/lib/harbor.dart',
              cwd: atlas,
              at: at(3),
            ),
          ], session: 'harbors');
        });

        test(
          'when a message of 09:02 gives the bare name, '
          'then it is lib\'s alone.',
          () async {
            final named = await namesIn(world, chatId, [
              'harbor.dart',
            ], when: at(2));

            expect(named, {
              'harbor.dart': ['atlas: lib/harbor.dart'],
            });
          },
        );

        test(
          'when a message of 09:04 gives the bare name, '
          'then it is packages/tide\'s alone.',
          () async {
            final named = await namesIn(world, chatId, [
              'harbor.dart',
            ], when: at(4));

            expect(named, {
              'harbor.dart': ['atlas: packages/tide/lib/harbor.dart'],
            });
          },
        );

        test(
          'when a message of 09:04 gives lib/harbor.dart, the path of one from the top, '
          'then it is that one, though the other was touched last.',
          () async {
            final named = await namesIn(world, chatId, [
              'lib/harbor.dart',
            ], when: at(4));

            expect(named, {
              'lib/harbor.dart': ['atlas: lib/harbor.dart'],
            });
          },
        );

        test(
          'when a message of 09:00, before both calls, gives the bare name, '
          'then it is both.',
          () async {
            final named = await namesIn(world, chatId, [
              'harbor.dart',
            ], when: at(0));

            expect(named, {
              'harbor.dart': [
                'atlas: lib/harbor.dart',
                'atlas: packages/tide/lib/harbor.dart',
              ],
            });
          },
        );

        test(
          'when packages/tide is deleted and a message of 09:04 gives the bare name, '
          'then it names none, not lib\'s.',
          () async {
            await Directory('$atlas/packages/tide').delete(recursive: true);

            final named = await namesIn(world, chatId, [
              'harbor.dart',
            ], when: at(4));

            expect(named, isEmpty);
          },
        );
      },
    );

    group(
      'Given atlas and its worktree atlas-tide beside it, both holding lib/harbor.dart and lib/quay.dart, '
      'and a chat in atlas whose calls edited atlas-tide\'s lib/harbor.dart at 09:01,',
      () {
        late FilesWorld world;
        late String atlas;
        late String beside;
        late int chatId;

        setUp(() async {
          world = await FilesWorld.start(sessionBuilder);
          atlas = await gitRepository(name: 'atlas');
          await commitChanges(
            atlas,
            'feat: Harbors',
            branch: 'main',
            at: '2026-11-20T08:00:00Z',
            files: {
              'lib/harbor.dart': 'class Harbor {}\n',
              'lib/quay.dart': 'class Quay {}\n',
            },
          );
          beside = '${Directory(atlas).parent.path}/atlas-tide';
          await gitIn(atlas, ['worktree', 'add', '-q', '-b', 'tide', beside]);
          final chat = await world.chatIn(atlas);
          chatId = chat.chatId;
          await world.chats.recordFor(chat.agent, [
            claudeWrite('$beside/lib/harbor.dart', cwd: atlas, at: at(1)),
          ], session: 'beside');
        });

        test(
          'when a message of 09:02 names both files by their paths from the top, '
          'then lib/harbor.dart is atlas-tide\'s, where it was touched, and lib/quay.dart atlas\'s, its chat\'s folder.',
          () async {
            final named = await namesIn(world, chatId, [
              'lib/harbor.dart',
              'lib/quay.dart',
            ], when: at(2));

            expect(named, {
              'lib/harbor.dart': ['atlas-tide: lib/harbor.dart'],
              'lib/quay.dart': ['atlas: lib/quay.dart'],
            });
          },
        );

        test(
          'when a message names atlas-tide\'s .git, the file git keeps there, '
          'then it names none.',
          () async {
            final named = await namesIn(world, chatId, [
              '$beside/.git',
            ], when: at(2));

            expect(named, isEmpty);
          },
        );

        test(
          'when atlas-tide is removed and a message of 09:02 gives the bare name, '
          'then it is atlas\'s, the chat\'s folder.',
          () async {
            await gitIn(atlas, ['worktree', 'remove', '--force', beside]);

            final named = await namesIn(world, chatId, [
              'harbor.dart',
            ], when: at(2));

            expect(named, {
              'harbor.dart': ['atlas: lib/harbor.dart'],
            });
          },
        );

        test(
          'when atlas-tide is removed and a message gives the full path there, '
          'then it names none, as no chat started in it.',
          () async {
            await gitIn(atlas, ['worktree', 'remove', '--force', beside]);

            final named = await namesIn(world, chatId, [
              '$beside/lib/harbor.dart',
            ], when: at(2));

            expect(named, isEmpty);
          },
        );
      },
    );

    group(
      'Given atlas and its worktree atlas-tide beside it, tide.md at the top of both, '
      'and a chat started in atlas whose commands ran in atlas-tide from 09:01 and in atlas again from 09:05, '
      'and another chat started in atlas-tide,',
      () {
        late FilesWorld world;
        late String atlas;
        late String beside;
        late int chatId;

        setUp(() async {
          world = await FilesWorld.start(sessionBuilder);
          atlas = await gitRepository(name: 'atlas');
          await commitChanges(
            atlas,
            'docs: Tides',
            branch: 'main',
            at: '2026-11-20T08:00:00Z',
            files: {'tide.md': 'Ebb\n'},
          );
          beside = '${Directory(atlas).parent.path}/atlas-tide';
          await gitIn(atlas, ['worktree', 'add', '-q', '-b', 'tide', beside]);
          final chat = await world.chatIn(atlas);
          chatId = chat.chatId;
          await world.chats.recordFor(chat.agent, [
            claudeCommand('dart format lib', cwd: beside, at: at(1)),
            claudeCommand('dart analyze', cwd: atlas, at: at(5)),
          ], session: 'moves');
          await world.chatIn(beside);
        });

        test(
          'when a message of 09:03 names tide.md, '
          'then it is atlas-tide\'s, where the chat worked then.',
          () async {
            final named = await namesIn(world, chatId, [
              'tide.md',
            ], when: at(3));

            expect(named, {
              'tide.md': ['atlas-tide: tide.md'],
            });
          },
        );

        test(
          'when a message of 09:06 names tide.md, '
          'then it is atlas\'s.',
          () async {
            final named = await namesIn(world, chatId, [
              'tide.md',
            ], when: at(6));

            expect(named, {
              'tide.md': ['atlas: tide.md'],
            });
          },
        );

        test(
          'when atlas-tide is removed and a message of 09:03 names tide.md by its bare name and by its full path there, '
          'then both are atlas\'s, the repository\'s own folder.',
          () async {
            final full = '$beside/tide.md';
            await gitIn(atlas, ['worktree', 'remove', '--force', beside]);

            final named = await namesIn(world, chatId, [
              'tide.md',
              full,
            ], when: at(3));

            expect(named, {
              'tide.md': ['atlas: tide.md'],
              full: ['atlas: tide.md'],
            });
          },
        );
      },
    );

    group(
      'Given atlas, whose .gitignore holds .ruddr/, packages/tide/lib/tide.dart in it and in its worktree .ruddr/team-tide, '
      'and a chat in atlas whose calls edited the worktree\'s,',
      () {
        late FilesWorld world;
        late String atlas;
        late String within;
        late int chatId;

        setUp(() async {
          world = await FilesWorld.start(sessionBuilder);
          atlas = await gitRepository(name: 'atlas');
          await commitChanges(
            atlas,
            'feat: Tides',
            branch: 'main',
            at: '2026-11-20T08:00:00Z',
            files: {
              '.gitignore': '.ruddr/\n',
              'packages/tide/lib/tide.dart': 'class Tide {}\n',
            },
          );
          within = '$atlas/.ruddr/team-tide';
          await gitIn(atlas, ['worktree', 'add', '-q', '-b', 'tide', within]);
          final chat = await world.chatIn(atlas);
          chatId = chat.chatId;
          await world.chats.recordFor(chat.agent, [
            claudeWrite(
              '$within/packages/tide/lib/tide.dart',
              cwd: atlas,
              at: at(1),
            ),
          ], session: 'within');
        });

        test(
          'when the worktree is removed and a message names tide.dart by its bare name, from its package\'s folder and from the top, '
          'then each is atlas\'s.',
          () async {
            await gitIn(atlas, ['worktree', 'remove', '--force', within]);

            final named = await namesIn(world, chatId, [
              'tide.dart',
              'lib/tide.dart',
              'packages/tide/lib/tide.dart',
            ], when: at(2));

            expect(named, {
              'tide.dart': ['atlas: packages/tide/lib/tide.dart'],
              'lib/tide.dart': ['atlas: packages/tide/lib/tide.dart'],
              'packages/tide/lib/tide.dart': [
                'atlas: packages/tide/lib/tide.dart',
              ],
            });
          },
        );

        test(
          'when a chat starts in the worktree, it is removed, and a message gives the full path there, '
          'then it is atlas\'s.',
          () async {
            final full = '$within/packages/tide/lib/tide.dart';
            await world.chatIn(within);
            await gitIn(atlas, ['worktree', 'remove', '--force', within]);

            final named = await namesIn(world, chatId, [full], when: at(2));

            expect(named, {
              full: ['atlas: packages/tide/lib/tide.dart'],
            });
          },
        );
      },
    );

    group(
      'Given atlas, with harbor.dart in lib and in packages/tide/lib, '
      'and a chat in it whose commands ran in packages/tide as it edited that one,',
      () {
        late FilesWorld world;
        late String atlas;
        late int chatId;

        setUp(() async {
          world = await FilesWorld.start(sessionBuilder);
          atlas = await gitRepository(name: 'atlas');
          await commitChanges(
            atlas,
            'feat: Harbors',
            branch: 'main',
            at: '2026-11-20T08:00:00Z',
            files: {
              'lib/harbor.dart': 'class Harbor {}\n',
              'packages/tide/lib/harbor.dart': 'class Quay {}\n',
            },
          );
          final chat = await world.chatIn(atlas);
          chatId = chat.chatId;
          await world.chats.recordFor(chat.agent, [
            claudeWrite(
              '$atlas/packages/tide/lib/harbor.dart',
              cwd: '$atlas/packages/tide',
              at: at(1),
            ),
          ], session: 'package');
        });

        test(
          'when packages/tide is deleted and a message names its harbor.dart by its bare name and by its full path, '
          'then none names a file, not lib\'s.',
          () async {
            await Directory('$atlas/packages/tide').delete(recursive: true);

            final named = await namesIn(world, chatId, [
              'harbor.dart',
              '$atlas/packages/tide/lib/harbor.dart',
            ], when: at(2));

            expect(named, isEmpty);
          },
        );
      },
    );

    group(
      'Given atlas and harbor, each a project of its own holding lib/harbor.dart, harbor\'s worktree harbor-tide beside it, a scratch folder with a lib/harbor.dart of its own, '
      'and a chat of atlas\'s whose commands ran in harbor-tide as it edited its harbor.dart,',
      () {
        late FilesWorld world;
        late String harbor;
        late String tide;
        late String spare;
        late int harborId;
        late int chatId;

        setUp(() async {
          world = await FilesWorld.start(sessionBuilder);
          final atlas = await gitRepository(name: 'atlas');
          harbor = await gitRepository(name: 'harbor');
          for (final repository in [atlas, harbor]) {
            await commitChanges(
              repository,
              'feat: Harbors',
              branch: 'main',
              at: '2026-11-20T08:00:00Z',
              files: {'lib/harbor.dart': 'class Harbor {}\n'},
            );
          }
          tide = '${Directory(harbor).parent.path}/harbor-tide';
          await gitIn(harbor, ['worktree', 'add', '-q', '-b', 'tide', tide]);
          spare = await scratchFolder('spare');
          await writeFiles(spare, {'lib/harbor.dart': 'class Spare {}\n'});
          harborId = world.projectOf(await world.chatIn(harbor));
          final chat = await world.chatIn(atlas);
          chatId = chat.chatId;
          await world.chats.recordFor(chat.agent, [
            claudeWrite('$tide/lib/harbor.dart', cwd: tide, at: at(1)),
          ], session: 'elsewhere');
        });

        test(
          'when harbor-tide is removed and a message names its harbor.dart by its bare name and by its full path, '
          'then none names a file, not atlas\'s.',
          () async {
            await gitIn(harbor, ['worktree', 'remove', '--force', tide]);

            final named = await namesIn(world, chatId, [
              'harbor.dart',
              '$tide/lib/harbor.dart',
            ], when: at(2));

            expect(named, isEmpty);
          },
        );

        test(
          'when a chat starts in harbor-tide, it is removed, and a message gives the full path there, '
          'then it is harbor\'s, in harbor\'s project.',
          () async {
            await world.chatIn(tide);
            await gitIn(harbor, ['worktree', 'remove', '--force', tide]);

            final named = await world.files.named(chatId, [
              NamedText(words: ['$tide/lib/harbor.dart'], at: at(2)),
            ]);

            expect(
              [
                for (final each in named)
                  for (final file in each.files)
                    (file.projectId, file.worktree, file.path),
              ],
              [(harborId, harbor, 'lib/harbor.dart')],
            );
          },
        );

        test(
          'when the scratch folder is deleted and a message gives the full path in it, '
          'then it names no file.',
          () async {
            await Directory(spare).delete(recursive: true);

            final named = await namesIn(world, chatId, [
              '$spare/lib/harbor.dart',
            ], when: at(2));

            expect(named, isEmpty);
          },
        );
      },
    );

    group(
      'Given atlas, holding packages/tide/lib/tide.dart, its files kept as Files shows them, '
      'and a chat in it,',
      () {
        late FilesWorld world;
        late int chatId;

        setUpAll(() async {
          world = await FilesWorld.start(sessionBuilder);
          final atlas = await gitRepository(name: 'atlas');
          await writeFiles(atlas, {
            'packages/tide/lib/tide.dart': 'class Tide {}\n',
          });
          final chat = await world.chatIn(atlas);
          chatId = chat.chatId;
          await world.files.tree(world.projectOf(chat), atlas, '');
        });

        test(
          'when a message gives the bare name, '
          'then it is that file.',
          () async {
            final named = await namesIn(world, chatId, [
              'tide.dart',
            ], when: at(0));

            expect(named, {
              'tide.dart': ['atlas: packages/tide/lib/tide.dart'],
            });
          },
        );
      },
    );

    group(
      'Given sled, a project in no repository, holding lib/sled.dart and, in a dot-folder, .cache/old.txt, '
      'and a chat in it,',
      () {
        late FilesWorld world;
        late int chatId;

        setUpAll(() async {
          world = await FilesWorld.start(sessionBuilder);
          final sled = await scratchFolder('sled');
          await writeFiles(sled, {
            'lib/sled.dart': 'class Sled {}\n',
            '.cache/old.txt': 'old\n',
          });
          chatId = (await world.chatIn(sled)).chatId;
        });

        test(
          'when a message names both, each by its bare name and its path, '
          'then lib/sled.dart is that file and .cache/old.txt none, as Files reads none there.',
          () async {
            final named = await namesIn(world, chatId, [
              'sled.dart',
              'lib/sled.dart',
              'old.txt',
              '.cache/old.txt',
            ], when: at(0));

            expect(named, {
              'sled.dart': ['sled: lib/sled.dart'],
              'lib/sled.dart': ['sled: lib/sled.dart'],
            });
          },
        );
      },
    );

    group(
      'Given atlas, holding garden/notes.txt and notes.txt, '
      'and a chat started in its garden folder,',
      () {
        late FilesWorld world;
        late int chatId;

        setUpAll(() async {
          world = await FilesWorld.start(sessionBuilder);
          final atlas = await gitRepository(name: 'atlas');
          await commitChanges(
            atlas,
            'docs: Notes',
            branch: 'main',
            at: '2026-11-20T08:00:00Z',
            files: {
              'garden/beds/plan.txt': 'Beds\n',
              'garden/notes.txt': 'Garden\n',
              'notes.txt': 'Top\n',
            },
          );
          chatId = (await world.chatIn('$atlas/garden')).chatId;
        });

        test(
          'when a message names beds/plan.txt and notes.txt, paths from that folder, as Grok writes them, '
          'then both are garden\'s.',
          () async {
            final named = await namesIn(world, chatId, [
              'beds/plan.txt',
              'notes.txt',
            ], when: at(0));

            expect(named, {
              'beds/plan.txt': ['atlas: garden/beds/plan.txt'],
              'notes.txt': ['atlas: garden/notes.txt'],
            });
          },
        );
      },
    );

    group(
      'Given atlas, whose .gitignore holds .env, build/ and .ruddr/, with a file in each and .ruddr/scratch/tide.md, '
      'and a chat in it,',
      () {
        late FilesWorld world;
        late String atlas;
        late int projectId;
        late int chatId;

        setUpAll(() async {
          world = await FilesWorld.start(sessionBuilder);
          atlas = await gitRepository(name: 'atlas');
          await commitChanges(
            atlas,
            'chore: Ignore what is made',
            branch: 'main',
            at: '2026-11-20T08:00:00Z',
            files: {'.gitignore': '.env\nbuild/\n.ruddr/\n'},
          );
          await writeFiles(atlas, {
            '.env': 'KEY=ebb\n',
            'build/out.txt': 'made\n',
            '.ruddr/scratch/tide.md': 'High at nine\n',
          });
          final chat = await world.chatIn(atlas);
          chatId = chat.chatId;
          projectId = world.projectOf(chat);
        });

        test(
          'when a message names .ruddr/scratch/tide.md, '
          'then it is that file.',
          () async {
            final named = await namesIn(world, chatId, [
              '.ruddr/scratch/tide.md',
            ], when: at(0));

            expect(named, {
              '.ruddr/scratch/tide.md': ['atlas: .ruddr/scratch/tide.md'],
            });
          },
        );

        test(
          'when a message names .env, build/out.txt and .git/config, by their paths and their full paths, '
          'then none names a file.',
          () async {
            final named = await namesIn(world, chatId, [
              '.env',
              'build/out.txt',
              '.git/config',
              '$atlas/.env',
              '$atlas/build/out.txt',
              '$atlas/.git/config',
            ], when: at(0));

            expect(named, isEmpty);
          },
        );

        test(
          'when Files opens .ruddr/scratch/tide.md, '
          'then it has its text.',
          () async {
            final file = await world.files.file(
              projectId,
              atlas,
              '.ruddr/scratch/tide.md',
            );

            expect(file.text, 'High at nine\n');
          },
        );

        test(
          'when you save a change to .ruddr/scratch/tide.md, '
          'then it is refused, as one Files reads alone.',
          () async {
            final saved = world.files.save(
              projectId,
              atlas,
              '.ruddr/scratch/tide.md',
              'High at nine\n',
              const [],
            );

            await expectLater(
              saved,
              throwsA(
                isA<AgentException>().having(
                  (error) => error.message,
                  'its words',
                  '.ruddr/scratch/tide.md is one Ruddr keeps in $atlas, '
                      'which git ignores: Files reads it, and leaves it as '
                      'it is',
                ),
              ),
            );
          },
        );
      },
    );

    group(
      'Given atlas and harbor, each a project of its own, harbor holding docs/tides.md, '
      'and atlas\'s docs a link to harbor\'s docs, which git ignores there, and its spare a link to a folder of no project holding sail.md, '
      'and a chat in atlas,',
      () {
        late FilesWorld world;
        late int harborId;
        late int chatId;

        setUpAll(() async {
          world = await FilesWorld.start(sessionBuilder);
          final atlas = await gitRepository(name: 'atlas');
          final harbor = await gitRepository(name: 'harbor');
          await commitChanges(
            atlas,
            'chore: Ignore the links',
            branch: 'main',
            at: '2026-11-20T08:00:00Z',
            files: {'.gitignore': '/docs\n/spare\n'},
          );
          await commitChanges(
            harbor,
            'docs: Tides',
            branch: 'main',
            at: '2026-11-20T08:00:00Z',
            files: {'docs/tides.md': 'Ebb\n'},
          );
          final spare = await scratchFolder('spare');
          await writeFiles(spare, {'sail.md': 'Sails\n'});
          await Link('$atlas/docs').create('$harbor/docs');
          await Link('$atlas/spare').create(spare);
          harborId = world.projectOf(await world.chatIn(harbor));
          chatId = (await world.chatIn(atlas)).chatId;
        });

        test(
          'when a message names docs/tides.md, '
          'then it is harbor\'s file, in harbor\'s project.',
          () async {
            final named = await world.files.named(chatId, [
              NamedText(words: ['docs/tides.md'], at: at(0)),
            ]);

            expect(
              [
                for (final each in named)
                  for (final file in each.files)
                    (
                      file.projectId,
                      file.worktree.split('/').last,
                      file.path,
                    ),
              ],
              [(harborId, 'harbor', 'docs/tides.md')],
            );
          },
        );

        test(
          'when a message names spare/sail.md, '
          'then it names no file.',
          () async {
            final named = await namesIn(world, chatId, [
              'spare/sail.md',
            ], when: at(0));

            expect(named, isEmpty);
          },
        );
      },
    );

    group(
      'Given atlas, holding ebb.dart, and a chat in it with a message that names ebb.dart and flow.dart, asked of once,',
      () {
        late FilesWorld world;
        late String atlas;
        late int chatId;

        setUp(() async {
          world = await FilesWorld.start(sessionBuilder);
          atlas = await gitRepository(name: 'atlas');
          await writeFiles(atlas, {'ebb.dart': 'class Ebb {}\n'});
          chatId = (await world.chatIn(atlas)).chatId;
          await namesIn(world, chatId, [
            'ebb.dart',
            'flow.dart',
          ], when: at(0));
        });

        test(
          'when ebb.dart is deleted, flow.dart is made in lib, and it is asked of again, '
          'then flow.dart alone names a file.',
          () async {
            await File('$atlas/ebb.dart').delete();
            await writeFiles(atlas, {'lib/flow.dart': 'class Flow {}\n'});

            final named = await namesIn(world, chatId, [
              'ebb.dart',
              'flow.dart',
            ], when: at(0));

            expect(named, {
              'flow.dart': ['atlas: lib/flow.dart'],
            });
          },
        );
      },
    );

    group('Given atlas, holding README.md, and a chat in it,', () {
      late FilesWorld world;
      late int chatId;

      setUpAll(() async {
        world = await FilesWorld.start(sessionBuilder);
        final atlas = await gitRepository(name: 'atlas');
        await writeFiles(atlas, {'README.md': 'Atlas\n'});
        chatId = (await world.chatIn(atlas)).chatId;
      });

      test(
        'when one text more than it takes at once is asked of, '
        'then it is refused, saying how many it takes.',
        () async {
          final asked = world.files.named(chatId, [
            for (var text = 0; text <= NamedFiles.mostTexts; text++)
              NamedText(words: ['README.md'], at: at(0)),
          ]);

          await expectLater(asked, throwsA(_tooMuch));
        },
      );

      test(
        'when a text of one word more than it takes is asked of, '
        'then it is refused, saying how many it takes.',
        () async {
          final asked = world.files.named(chatId, [
            NamedText(
              words: [
                for (var word = 0; word <= NamedFiles.mostWords; word++)
                  'tide$word.md',
              ],
              at: at(0),
            ),
          ]);

          await expectLater(asked, throwsA(_tooMuch));
        },
      );
    });

    test(
      'Given a chat in no project, in a folder of its own that holds notes.md, '
      'when a message of its names notes.md, '
      'then it names no file, as the chat has no Files.',
      () async {
        final home = await scratchFolder('ana');
        final world = await FilesWorld.start(sessionBuilder, home: home);
        final chat = await coordinatorOfNoProject(world.chats);
        await writeFiles('$home/.ruddr/agents/no_project/${chat.chatId}', {
          'notes.md': 'Notes\n',
        });

        final named = await namesIn(world, chat.chatId, [
          'notes.md',
        ], when: at(0));

        expect(named, isEmpty);
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}

/// The refusal of more than it takes at once.
final _tooMuch = isA<AgentException>()
    .having((error) => error.kind, 'its kind', AgentErrorKind.invalid)
    .having(
      (error) => error.message,
      'its words',
      'asked which words name files in too much at once: at most '
          '${NamedFiles.mostTexts} texts, and ${NamedFiles.mostWords} words '
          'of each. Ask in parts',
    );
