import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/projects/folder_work.dart';
import 'package:ruddr_server/src/reviews/review_git.dart';
import 'package:ruddr_server/src/team/worktrees.dart';
import 'package:ruddr_server/src/units/landing.dart';
import 'package:ruddr_server/src/units/review_worktrees.dart';
import 'package:test/test.dart';

import 'chats/support/chat_world.dart' show scratchGit;
import 'hc/support/waits.dart';
import 'projects/support/folders.dart';
import 'reviews/support/review_repos.dart' show gitIn;
import 'support/executables.dart';
import 'team/support/team_support.dart' show failureOf;
import 'units/support/half_made_git.dart';
import 'units/support/land_gates.dart';

/// Git reads the record of each worktree of a repository as it makes,
/// lists or removes any and as it fetches, and dies on one half made
/// (S703). The server's own never meet one of the server's, whichever part
/// of it asks: a review's, a land's, a shown review's, a member's. One
/// another program is making is waited for, and what failed run once more.
/// None waits for another's files to be laid out, nor for a fetch.
void main() {
  group(
    'Given atlas, a git repository whose notes.txt reads "one", and a git that keeps each worktree it adds half made for a moment,',
    () {
      late String atlas;
      late HalfMadeGit git;

      setUp(() async {
        atlas = await _repository('atlas', notes: 'one\n');
        git = await HalfMadeGit.make();
      });

      group(
        'when unit S1\'s review, a land of S2, a review shown in Code and a member in atlas\'s lib, for its branch map, each ask for a worktree of atlas at once,',
        () {
          late List<String> made;
          late List<String> notes;

          setUp(() async {
            final reviews = _reviewWorktrees(git);
            final shown = _reviewWorktrees(git);
            final members = Worktrees(git: git.path, environment: scratchGit);
            final lib = await Directory('$atlas/lib').create();
            final head = await gitIn(atlas, ['rev-parse', 'HEAD']);
            final (:path, :home) = await reviews.landPathOf(
              atlas,
              '0123456789abcdef',
            );
            made = await Future.wait([
              reviews.prepare(atlas, 'S1', const []).then((made) => made.path),
              reviews
                  .prepareLand(
                    atlas,
                    path,
                    ['S2'],
                    head,
                    const [],
                    home: home,
                  )
                  .then((made) => made.path),
              shown.prepareAt(
                atlas,
                'team-1-S1',
                head,
                what: ReviewWorktrees.reviewOf(const ['S1']),
              ),
              members.add(lib.path, 'map'),
            ]).timeout(hangAfter);
            notes = [
              for (final path in made)
                await File('$path/notes.txt').readAsString(),
            ];
          });

          test('then each gets its own, with atlas\'s files.', () {
            expect(made, [
              '$atlas/.ruddr/review-s1',
              '$atlas/.ruddr/land_0123456789abcdef',
              '$atlas/.ruddr/team-1-S1',
              '$atlas-map',
            ]);
            expect(notes, ['one\n', 'one\n', 'one\n', 'one\n']);
          });

          test('then git never died on one half made.', () {
            expect(git.died, isEmpty);
          });
        },
      );

      group(
        'when unit S1\'s review asks for a worktree of atlas, and while it\'s half made atlas\'s worktrees are listed, for a land and for Files,',
        () {
          late String? holder;
          late List<String> listed;

          setUp(() async {
            final made = _reviewWorktrees(git).prepare(atlas, 'S1', const []);
            await until(() => git.halfMade, what: 'S1\'s worktree half made');
            (holder, listed) = await (
              Landing(
                git: git.path,
                environment: scratchGit,
              ).holderOf(atlas, 'main'),
              ReviewGit(
                    git: git.path,
                    environment: scratchGit,
                  )
                  .worktreesOf(atlas)
                  .then((all) => [for (final each in all) each.path]),
            ).wait.timeout(hangAfter);
            await made;
          });

          test('then the land is told atlas has main checked out.', () {
            expect(holder, atlas);
          });

          test('then Files is told of atlas and S1\'s worktree.', () {
            expect(listed, [atlas, '$atlas/.ruddr/review-s1']);
          });

          test('then git never died on one half made.', () {
            expect(git.died, isEmpty);
          });
        },
      );

      group(
        'when atlas\'s worktrees are listed for Files, and as git reads them unit S1\'s review asks for one,',
        () {
          late List<String> listed;
          late String made;

          setUp(() async {
            final list = ReviewGit(
              git: git.path,
              environment: scratchGit,
            ).worktreesOf(atlas);
            await until(() => git.listing, what: 'the list under way');
            final (
              :path,
              head: _,
              trees: _,
              migrations: _,
            ) = await _reviewWorktrees(
              git,
            ).prepare(atlas, 'S1', const []).timeout(hangAfter);
            made = await File('$path/notes.txt').readAsString();
            listed = [for (final each in await list) each.path];
          });

          test('then Files is told of atlas alone.', () {
            expect(listed, [atlas]);
          });

          test('then S1\'s worktree is made.', () {
            expect(made, 'one\n');
          });

          test('then git never died on one half made.', () {
            expect(git.died, isEmpty);
          });
        },
      );

      group(
        'when the land of S2 asks for its worktree of atlas, and while it\'s half made all that land made is forgotten,',
        () {
          setUp(() async {
            final worktrees = _reviewWorktrees(git);
            final (:path, :home) = await worktrees.landPathOf(
              atlas,
              '0123456789abcdef',
            );
            final made = worktrees.prepareLand(
              atlas,
              path,
              ['S2'],
              await gitIn(atlas, ['rev-parse', 'HEAD']),
              const [],
              home: home,
            );
            await until(() => git.halfMade, what: 'S2\'s worktree half made');
            await worktrees
                .forgetLand(atlas, '0123456789abcdef', ['S2'])
                .timeout(hangAfter);
            await made;
          });

          test(
            'then nothing is left of its worktree, nor in git\'s list.',
            () async {
              expect(await _listed(atlas), [atlas]);
              expect(
                await Directory(
                  '$atlas/.ruddr/land_0123456789abcdef',
                ).exists(),
                isFalse,
              );
            },
          );
        },
      );

      group(
        'and the land of S2\'s worktree of atlas, made before, '
        'when unit S1\'s review asks for one, and while it\'s half made that land\'s is removed,',
        () {
          const land = '0123456789abcdef';

          setUp(() async {
            final lands = _reviewWorktrees();
            final (:path, :home) = await lands.landPathOf(atlas, land);
            await lands.prepareLand(
              atlas,
              path,
              ['S2'],
              await gitIn(atlas, ['rev-parse', 'HEAD']),
              const [],
              home: home,
            );
            final made = _reviewWorktrees(git).prepare(atlas, 'S1', const []);
            await until(() => git.halfMade, what: 'S1\'s worktree half made');
            await _reviewWorktrees(
              git,
            ).removeLand(atlas, land, ['S2']).timeout(hangAfter);
            await made;
          });

          test('then atlas has S1\'s worktree alone.', () async {
            expect(await _listed(atlas), [atlas, '$atlas/.ruddr/review-s1']);
          });

          test('then git never died on one half made.', () {
            expect(git.died, isEmpty);
          });
        },
      );

      group(
        'when unit S1\'s review is asked twice at once, with a patch making notes.txt "two",',
        () {
          late List<String> paths;

          setUp(() async {
            final patch = await _patchTo(atlas, 'two\n');
            final worktrees = _reviewWorktrees(git);
            final made = await Future.wait([
              worktrees.prepare(atlas, 'S1', [patch]),
              worktrees.prepare(atlas, 'S1', [patch]),
            ]).timeout(hangAfter);
            paths = [for (final each in made) each.path];
          });

          test(
            'then both get its one worktree, the patch applied once.',
            () async {
              expect(paths, [
                '$atlas/.ruddr/review-s1',
                '$atlas/.ruddr/review-s1',
              ]);
              expect(
                await File('${paths.first}/notes.txt').readAsString(),
                'two\n',
              );
            },
          );
        },
      );
    },
  );

  group(
    'Given atlas, a git repository whose remote\'s main is a commit ahead of it, and a git that keeps each worktree it adds half made for a moment,',
    () {
      late String atlas;
      late String ahead;
      late HalfMadeGit git;

      setUp(() async {
        final remote = await _repository('remote', notes: 'one\n');
        atlas = await scratchFolder('atlas');
        await gitIn(remote, ['clone', '-q', remote, atlas]);
        await gitIn(remote, ['commit', '-q', '--allow-empty', '-m', 'Two']);
        ahead = await gitIn(remote, ['rev-parse', 'HEAD']);
        git = await HalfMadeGit.make();
      });

      test(
        'when unit S1\'s review asks for a worktree of atlas, and while it\'s half made a land fetches main, '
        'then the remote\'s commit is in atlas.',
        () async {
          final made = _reviewWorktrees(git).prepare(atlas, 'S1', const []);
          await until(() => git.halfMade, what: 'S1\'s worktree half made');
          await Landing(
            git: git.path,
            environment: scratchGit,
          ).fetch(atlas, 'main').timeout(hangAfter);
          await made;

          expect(await gitIn(atlas, ['cat-file', '-t', ahead]), 'commit');
        },
      );

      group(
        'when a land fetches main from a remote that is gone,',
        () {
          late Object? failure;

          setUp(() async {
            await gitIn(atlas, ['remote', 'set-url', 'origin', '/nowhere']);
            try {
              await Landing(
                git: git.path,
                environment: scratchGit,
              ).fetch(atlas, 'main').timeout(hangAfter);
              failure = null;
            } on LandException catch (error) {
              failure = error;
            }
          });

          test('then it fails with git\'s words.', () {
            expect(
              '$failure',
              contains('\'/nowhere\' does not appear to be a git repository'),
            );
          });

          test('then it was asked once.', () {
            expect(git.died, hasLength(1));
          });
        },
      );
    },
  );

  group(
    'Given atlas, a git repository with one commit, and a worktree of it that another program has half made,',
    () {
      late String atlas;
      late HalfMadeGit git;
      late Directory half;

      setUp(() async {
        atlas = await _repository('atlas', notes: 'one\n');
        git = await HalfMadeGit.make();
        half = Directory('$atlas/.git/worktrees/theirs');
        await half.create(recursive: true);
        for (final MapEntry(key: name, value: text) in {
          'locked': 'initializing\n',
          'gitdir': '/nowhere/.git\n',
          'commondir': '',
        }.entries) {
          await File('${half.path}/$name').writeAsString(text);
        }
      });

      /// Makes the other program's worktree whole once git died on it.
      Future<void> madeWhole() async {
        await until(() => git.died.isNotEmpty, what: 'git dying on it');
        await File('${half.path}/commondir').writeAsString('../..\n');
      }

      test(
        'when unit S1\'s review asks for a worktree, and the other is whole once git died on it, '
        'then S1\'s is made.',
        () async {
          final made = _reviewWorktrees(git).prepare(atlas, 'S1', const []);
          await madeWhole();
          final path = (await made.timeout(hangAfter)).path;

          expect(await File('$path/notes.txt').readAsString(), 'one\n');
        },
      );

      test(
        'when a member asks for a worktree of map, and the other is whole once git died on it, '
        'then map\'s is made.',
        () async {
          final made = Worktrees(
            git: git.path,
            environment: scratchGit,
          ).add(atlas, 'map');
          await madeWhole();
          final path = await made.timeout(hangAfter);

          expect(await File('$path/notes.txt').readAsString(), 'one\n');
        },
      );

      test(
        'when a land asks which worktree has main, and the other is whole once git died on it, '
        'then it\'s told atlas.',
        () async {
          final holder = Landing(
            git: git.path,
            environment: scratchGit,
          ).holderOf(atlas, 'main');
          await madeWhole();

          expect(await holder.timeout(hangAfter), atlas);
        },
      );
    },
  );

  group(
    'Given atlas, a git repository whose notes.txt reads "one", a patch making it "two", and a git that fails with "fatal: no space left",',
    () {
      late String atlas;
      late String patch;
      late HalfMadeGit git;

      setUp(() async {
        atlas = await _repository('atlas', notes: 'one\n');
        patch = await _patchTo(atlas, 'two\n');
        git = await HalfMadeGit.make();
      });

      test(
        'when it fails once as unit S1\'s review asks for a worktree, '
        'then S1\'s is made, the patch applied.',
        () async {
          git.fail(
            'worktree add',
            words: 'fatal: no space left',
            always: false,
          );
          final made = await _reviewWorktrees(git).prepare(atlas, 'S1', [
            patch,
          ]);

          expect(await File('${made.path}/notes.txt').readAsString(), 'two\n');
        },
      );

      test(
        'when it fails each time as unit S1\'s review asks for a worktree, '
        'then the review is told git\'s words, and of no patch.',
        () async {
          git.fail('worktree add', words: 'fatal: no space left', always: true);

          expect(
            await _failureOf(
              () => _reviewWorktrees(git).prepare(atlas, 'S1', [patch]),
            ),
            (message: 'fatal: no space left', patch: null),
          );
        },
      );

      test(
        'when it fails each time as the patch is applied in S1\'s worktree, '
        'then the review is told git\'s words, and of no patch.',
        () async {
          git.fail(
            'apply --index',
            words: 'fatal: no space left',
            always: true,
          );

          expect(
            await _failureOf(
              () => _reviewWorktrees(git).prepare(atlas, 'S1', [patch]),
            ),
            (message: 'fatal: no space left', patch: null),
          );
        },
      );

      test(
        'when it fails each time as the patch is tried on atlas\'s HEAD, '
        'then the try is told git\'s words, and of no patch.',
        () async {
          git.fail(
            'apply --cached',
            words: 'fatal: no space left',
            always: true,
          );

          expect(
            await _failureOf(
              () => _reviewWorktrees(git).check(
                atlas,
                [patch],
                what: ReviewWorktrees.reviewOf(const ['S1']),
              ),
            ),
            (message: 'fatal: no space left', patch: null),
          );
        },
      );

      test(
        'when it fails each time as a land asks which worktree has main, '
        'then the land is told git\'s words, never that none has it.',
        () async {
          git.fail(
            'worktree list',
            words: 'fatal: no space left',
            always: true,
          );

          await expectLater(
            Landing(
              git: git.path,
              environment: scratchGit,
            ).holderOf(atlas, 'main'),
            throwsA(
              isA<LandException>().having(
                (error) => error.message,
                'message',
                'fatal: no space left',
              ),
            ),
          );
        },
      );

      test(
        'and a member\'s worktree of map, made before, '
        'when it fails each time as the member asks which worktree has map, '
        'then the member is told git\'s words, never that another has its folder.',
        () async {
          final worktrees = Worktrees(git: git.path, environment: scratchGit);
          await worktrees.add(atlas, 'map');
          git.fail(
            'worktree list',
            words: 'fatal: no space left',
            always: true,
          );

          final failure = await failureOf(() => worktrees.add(atlas, 'map'));

          expect(
            failure,
            isA<AgentException>()
                .having((error) => error.kind, 'kind', AgentErrorKind.failed)
                .having(
                  (error) => error.message,
                  'message',
                  contains('fatal: no space left'),
                ),
          );
        },
      );
    },
  );

  group(
    'Given atlas, a git repository with the file notes.txt and a folder guide,',
    () {
      late String atlas;

      setUp(() async {
        atlas = await _repository('atlas', notes: 'one\n');
        await Directory('$atlas/guide').create();
        await File('$atlas/guide/one.txt').writeAsString('One.\n');
        await gitIn(atlas, ['add', 'guide']);
        await gitIn(atlas, ['commit', '-q', '-m', 'A folder']);
      });

      test(
        'when a patch makes the folder guide a file, and git says "fatal: no space left" to each apply in S1\'s worktree, '
        'then the review is told git\'s words, and of no patch.',
        () async {
          await gitIn(atlas, ['rm', '-q', '-r', 'guide']);
          await File('$atlas/guide').writeAsString('Read me.\n');
          await gitIn(atlas, ['add', 'guide']);
          final patch = '${Directory(atlas).parent.path}/guide.patch';
          await File(
            patch,
          ).writeAsString('${await gitIn(atlas, ['diff', '--cached'])}\n');
          await gitIn(atlas, ['reset', '-q', '--hard']);
          final git = await HalfMadeGit.make();
          git.fail(
            'apply --index',
            words: 'fatal: no space left',
            always: true,
          );

          expect(
            await _failureOf(
              () => _reviewWorktrees(git).prepare(atlas, 'S1', [patch]),
            ),
            (message: 'fatal: no space left', patch: null),
          );
        },
      );

      /// Whether what stops a patch adding a file at [path] is said to be
      /// of the patch, by S1's review and by a try on atlas's HEAD.
      Future<List<bool>> ofThePatch(String path) async {
        final patch = '${Directory(atlas).parent.path}/${path.hashCode}.patch';
        await File(patch).writeAsString(
          'diff --git a/$path b/$path\n'
          'new file mode 100644\n'
          'index 0000000..257cc56\n'
          '--- /dev/null\n'
          '+++ b/$path\n'
          '@@ -0,0 +1 @@\n'
          '+foo\n',
        );
        final worktrees = _reviewWorktrees();
        final review = await _failureOf(
          () => worktrees.prepare(atlas, 'S1', [patch]),
        );
        final tried = await worktrees.conflictOf(
          atlas,
          [patch],
          what: ReviewWorktrees.reviewOf(const ['S1']),
        );
        return [review.patch == patch, tried?.patch == patch];
      }

      test(
        'when a patch adds the file guide, '
        'then the review and the try are told of the patch.',
        () async {
          expect(await ofThePatch('guide'), [true, true]);
        },
      );

      test(
        'when a patch adds a file in notes.txt, as if it were a folder, '
        'then the review and the try are told of the patch.',
        () async {
          expect(await ofThePatch('notes.txt/one'), [true, true]);
        },
      );

      test(
        'when a patch adds a file in .git, '
        'then the review and the try are told of the patch.',
        () async {
          expect(await ofThePatch('.git/x'), [true, true]);
        },
      );

      test(
        'when a patch adds a file outside the repository, '
        'then the review and the try are told of the patch.',
        () async {
          expect(await ofThePatch('../x'), [true, true]);
        },
      );
    },
  );

  group(
    'Given atlas, a git repository, and a worktree of map made in it without its files,',
    () {
      late String atlas;

      setUp(() async {
        atlas = await _repository('atlas', notes: 'one\n');
        await gitIn(atlas, [
          'worktree',
          'add',
          '-q',
          '--no-checkout',
          '-b',
          'map',
          '$atlas-map',
        ]);
      });

      test(
        'when a member asks for it, as again once a stop cut its add short, '
        'then it has atlas\'s files.',
        () async {
          final path = await Worktrees(
            environment: scratchGit,
          ).add(atlas, 'map');

          expect(await File('$path/notes.txt').readAsString(), 'one\n');
        },
      );

      test(
        'when someone writes their own notes.txt in it, and a member asks for it, '
        'then theirs stands.',
        () async {
          await File('$atlas-map/notes.txt').writeAsString('mine\n');

          final path = await Worktrees(
            environment: scratchGit,
          ).add(atlas, 'map');

          expect(await File('$path/notes.txt').readAsString(), 'mine\n');
        },
      );

      test(
        'when it\'s locked, as git locks one it\'s still making, and a member asks for it, '
        'then nothing is laid out in it.',
        () async {
          await gitIn(atlas, ['worktree', 'lock', '$atlas-map']);

          final path = await Worktrees(
            environment: scratchGit,
          ).add(atlas, 'map');

          expect(await File('$path/notes.txt').exists(), isFalse);
        },
      );
    },
  );

  test(
    'Given a land\'s worktree of atlas, and a hundred files of its check\'s beside it, '
    'when the land is removed and forgotten at once, '
    'then neither fails, and nothing of it is left.',
    () async {
      const land = '0123456789abcdef';
      final atlas = await _repository('atlas', notes: 'one\n');
      final worktrees = _reviewWorktrees();
      final (:path, :home) = await worktrees.landPathOf(atlas, land);
      await worktrees.prepareLand(
        atlas,
        path,
        ['S2'],
        await gitIn(atlas, ['rev-parse', 'HEAD']),
        const [],
        home: home,
      );
      for (var at = 0; at < 100; at++) {
        await File('$path.$at.log').writeAsString('log\n');
      }

      final gone = Future.wait([
        worktrees.removeLand(atlas, land, ['S2']),
        worktrees.forgetLand(atlas, land, ['S2']),
      ]);
      await gone.timeout(hangAfter);
      final left = [
        for (final entry in Directory('$atlas/.ruddr').listSync())
          if (entry.path.contains(land)) entry.path,
      ];

      expect(left, isEmpty);
    },
  );

  group(
    'Given atlas, a git repository whose post-checkout hook waits at a gate in unit S1\'s review worktree alone,',
    () {
      late String atlas;
      late String scripts;

      setUp(() async {
        atlas = await _repository('atlas', notes: 'one\n');
        scripts = await gatedFolder();
        writeExecutable(
          '$atlas/.git/hooks/post-checkout',
          '#!/bin/sh\n'
              'case "\$PWD" in */review-s1) touch $scripts/held; read go < $scripts/gate;; esac\n',
        );
      });

      group(
        'when S1\'s worktree is asked, and while its files are laid out, held there, a land\'s and a member\'s are asked and atlas\'s are listed,',
        () {
          late List<bool> made;
          late String? holder;

          setUp(() async {
            final worktrees = _reviewWorktrees();
            final first = worktrees.prepare(atlas, 'S1', const []);
            await until(
              () => File('$scripts/held').existsSync(),
              what: 'S1\'s worktree held as it\'s laid out',
            );
            // S1's goes on whatever these do, so a wait that comes back
            // ends here, not in the teardown.
            try {
              final (:path, :home) = await worktrees.landPathOf(
                atlas,
                '0123456789abcdef',
              );
              final land = await worktrees
                  .prepareLand(
                    atlas,
                    path,
                    ['S2'],
                    await gitIn(atlas, ['rev-parse', 'HEAD']),
                    const [],
                    home: home,
                  )
                  .timeout(hangAfter);
              final member = await Worktrees(
                environment: scratchGit,
              ).add(atlas, 'map').timeout(hangAfter);
              made = [
                for (final path in [land.path, member])
                  await File('$path/notes.txt').exists(),
              ];
              holder = await Landing(
                environment: scratchGit,
              ).holderOf(atlas, 'main').timeout(hangAfter);
            } finally {
              await say(scripts, 'go');
            }
            await first.timeout(hangAfter);
          });

          test('then the land\'s and the member\'s are made meanwhile.', () {
            expect(made, [true, true]);
          });

          test('then the list is given meanwhile.', () {
            expect(holder, atlas);
          });
        },
      );
    },
  );

  group(
    'Given atlas, a git repository whose post-checkout hook notes what git tells it,',
    () {
      late String atlas;
      late File noted;

      setUp(() async {
        atlas = await _repository('atlas', notes: 'one\n');
        noted = File('${Directory(atlas).parent.path}/noted');
        writeExecutable(
          '$atlas/.git/hooks/post-checkout',
          '#!/bin/sh\n'
              'echo "\$PWD \$* \${GIT_DIR-in no git folder}" >> ${noted.path}\n',
        );
      });

      test(
        'when a member asks for a worktree of map, '
        'then the hook is told there that it\'s new, by its zeros, as git\'s own worktree add tells it.',
        () async {
          final path = await Worktrees(
            environment: scratchGit,
          ).add(atlas, 'map');
          final told = await noted.readAsString();
          final head = await gitIn(atlas, ['rev-parse', 'HEAD']);

          expect(told, '$path ${'0' * 40} $head 1 in no git folder\n');
        },
      );
    },
  );

  group(
    'Given atlas, a git repository whose notes.txt is checked out by a filter, and the filter broken,',
    () {
      late String atlas;
      late Worktrees worktrees;
      late Object? failure;

      setUp(() async {
        atlas = await _repository('atlas', notes: 'one\n');
        await File('$atlas/.gitattributes').writeAsString(
          'notes.txt filter=sled\n',
        );
        await gitIn(atlas, ['config', 'filter.sled.clean', 'cat']);
        await gitIn(atlas, ['config', 'filter.sled.smudge', 'cat']);
        await gitIn(atlas, ['config', 'filter.sled.required', 'true']);
        await gitIn(atlas, ['add', '.gitattributes']);
        await gitIn(atlas, ['commit', '-q', '-m', 'Filter the notes']);
        await gitIn(atlas, ['config', 'filter.sled.smudge', 'false']);
        worktrees = Worktrees(environment: scratchGit);
      });

      group('when a member asks for a worktree of map,', () {
        setUp(() async {
          failure = await failureOf(() => worktrees.add(atlas, 'map'));
        });

        test('then it\'s told git\'s words.', () {
          expect(
            failure,
            isA<AgentException>()
                .having((error) => error.kind, 'kind', AgentErrorKind.failed)
                .having(
                  (error) => error.message,
                  'message',
                  contains('filter \'false\' failed'),
                ),
          );
        });

        test('then none is left half laid out.', () async {
          expect(await _listed(atlas), [atlas]);
          expect(await Directory('$atlas-map').exists(), isFalse);
        });
      });
    },
  );

  group(
    'Given atlas, a git repository with notes.txt changed and not committed, and the folder of unit S1\'s review worktree there, git\'s file for it gone,',
    () {
      late String atlas;

      setUp(() async {
        atlas = await _repository('atlas', notes: 'one\n');
        await File('$atlas/notes.txt').writeAsString('yours\n');
        await Directory('$atlas/.ruddr/review-s1').create(recursive: true);
        await File('$atlas/.ruddr/review-s1/left.txt').writeAsString('left\n');
      });

      group('when S1\'s review asks for its worktree,', () {
        late String path;

        setUp(() async {
          path = (await _reviewWorktrees().prepare(
            atlas,
            'S1',
            const [],
          )).path;
        });

        test('then atlas\'s notes.txt is as you left it.', () async {
          expect(await File('$atlas/notes.txt').readAsString(), 'yours\n');
        });

        test('then S1\'s worktree is made anew.', () async {
          expect(await _listed(atlas), [atlas, path]);
          expect(await File('$path/notes.txt').readAsString(), 'one\n');
          expect(await File('$path/left.txt').exists(), isFalse);
        });
      });
    },
  );
}

/// The reviews' and the lands' worktrees, their git [git] when given, their
/// work counted apart from any other test's.
ReviewWorktrees _reviewWorktrees([HalfMadeGit? git]) => ReviewWorktrees(
  git: git?.path ?? 'git',
  environment: scratchGit,
  work: FolderWork(),
);

/// A git repository named [name], on main, whose one commit writes [notes]
/// as notes.txt (mechanics only).
Future<String> _repository(String name, {required String notes}) async {
  final repository = await scratchFolder(name);
  await gitIn(repository, ['init', '-q', '-b', 'main']);
  await File('$repository/notes.txt').writeAsString(notes);
  await gitIn(repository, ['add', 'notes.txt']);
  await gitIn(repository, ['commit', '-q', '-m', 'One']);
  return repository;
}

/// A patch, beside [repository], making its notes.txt read [notes], its
/// files left as they were (mechanics only).
Future<String> _patchTo(String repository, String notes) async {
  final file = File('$repository/notes.txt');
  final before = await file.readAsString();
  await file.writeAsString(notes);
  final patch = File('${Directory(repository).parent.path}/changes.patch');
  await patch.writeAsString('${await gitIn(repository, ['diff'])}\n');
  await file.writeAsString(before);
  return patch.path;
}

/// The worktrees git lists of [repository], by their paths.
Future<List<String>> _listed(String repository) async => [
  for (final line in (await gitIn(repository, [
    'worktree',
    'list',
    '--porcelain',
  ])).split('\n'))
    if (line.startsWith('worktree ')) line.substring('worktree '.length),
];

/// What [work] of the worktrees fails with: its words, and the patch they
/// are of.
Future<({String message, String? patch})> _failureOf(
  Future<Object?> Function() work,
) async {
  try {
    await work();
  } on ReviewWorktreeException catch (error) {
    return (message: error.message, patch: error.patch);
  }
  throw StateError('it didn\'t fail');
}
