import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart' show claudePrompt, claudeReply;
import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../projects/support/folders.dart' show scratchFolder;
import '../team/support/team_support.dart';
import '../transcripts/support/counted_reads.dart';
import 'support/pull_on_github.dart';
import 'support/review_repos.dart';
import 'support/work_events.dart';
import 'support/work_records.dart';

/// A chat's work in a folder starts when the chat does (S1001; the owner,
/// 2026-12-29: "Why two?", of a row of 197 files weeks older than its chat):
/// what stood there by then, committed or not, isn't its work until something
/// changes it. What changed since counts as S130 has it, whoever changed it.
void main() {
  withServerpod('A chat\'s work since it began', (sessionBuilder, _) {
    /// A server whose reviews follow its chats, as `run` wires them, what stood
    /// in a folder before a chat began left out of its work where
    /// [chatsBegin], as the version before never did; its git traced in
    /// [trace], when given.
    Future<DecisionWorld> worldOf({required bool chatsBegin, File? trace}) =>
        DecisionWorld.start(
          sessionBuilder,
          typesNotes: true,
          chatsBegin: chatsBegin,
          gitEnvironment: {'GIT_TRACE': ?trace?.path},
        );

    /// [at] as git takes a commit's time.
    String gitTime(DateTime at) => '${at.millisecondsSinceEpoch ~/ 1000} +0000';

    /// A minute after [chat] was made: a commit's time since then.
    String since(DecisionWorld world, Teammate chat) => gitTime(
      world.chats.agents
          .chat(chat.chatId)!
          .createdAt
          .add(const Duration(minutes: 1)),
    );

    /// A chat made now in [repository], once a file written on this disk is
    /// dated after it: the disk's clock moves some milliseconds at a time.
    Future<Teammate> chatIn(DecisionWorld world, String repository) async {
      final chat = await world.coordinatorInRepository(repository);
      final made = world.chats.agents.chat(chat.chatId)!.createdAt;
      final probe = File('${await scratchFolder('clock')}/probe');
      await until(
        () {
          probe.writeAsStringSync('now');
          return probe.statSync().modified.isAfter(made);
        },
        what: 'the disk\'s clock past the chat\'s start',
      );
      return chat;
    }

    /// The row of [chat]'s work, as the app that follows its project's gets
    /// it; null for none.
    Future<WorkRow?> rowOf(DecisionWorld world, Teammate chat) async =>
        rowsHeld(
          await followingWork(world.reviews.work(world.projectOf(chat))),
        )['chat:${chat.chatId}'];

    /// The review of [chat]'s work, opened as its row opens it.
    Future<ReviewView> workOf(DecisionWorld world, Teammate chat) async {
      final page = await world.reviews.openForChat(chat.chatId);
      return (await world.reviewViewing(page.id!)).first.view!;
    }

    List<String> filesIn(ReviewView view) => [
      for (final file in view.files) file.path,
    ];

    List<String> commitsIn(ReviewView view) => [
      for (final commit in view.commits) commit.subject,
    ];

    /// "app", its main holding lib/sled.dart since 30 November.
    Future<String> app() async {
      final repository = await gitRepository(name: 'app');
      await commitChanges(
        repository,
        'chore: Lay the sled out',
        branch: 'main',
        at: '2026-11-30T08:00:00Z',
        files: {'lib/sled.dart': numberedLines(3)},
      );
      return repository;
    }

    group(
      'Given "app" on the branch "picker", whose commit of 1 December adds lib/picker.dart, with lib/sled.dart changed there and notes/tide.md never added, and a chat begun in it after all three,',
      () {
        late DecisionWorld world;
        late String repository;
        late Teammate chat;

        setUp(() async {
          world = await worldOf(chatsBegin: true);
          repository = await app();
          await commitChanges(
            repository,
            'feat: Draw the picker',
            branch: 'picker',
            at: '2026-12-01T09:00:00Z',
            files: {'lib/picker.dart': numberedLines(3)},
          );
          await writeIn(repository, 'lib/sled.dart', numberedLines(4));
          await writeIn(repository, 'notes/tide.md', 'High at nine.\n');
          chat = await chatIn(world, repository);
        });

        test(
          'when the app follows its project\'s work, '
          'then the chat has no row there.',
          () async {
            final row = await rowOf(world, chat);

            expect(row, isNull);
          },
        );

        test(
          'when the app opens the review of its work, '
          'then it is refused, naming its branch\'s review for what stood there.',
          () async {
            final refused = await failureOf(
              () => world.reviews.openForChat(chat.chatId),
            );

            expect(
              refused,
              isA<AgentException>().having(
                (refused) => refused.message,
                'message',
                contains('`ruddr review open --branch <name>`'),
              ),
            );
          },
        );

        test(
          'when its agent opens the review of the branch "picker" itself, '
          'then it holds all three files.',
          () async {
            await world.reviews.openFor(chat.token, null, branch: 'picker');
            final page = (await world.pageRowsOf(chat)).single;
            final view = (await world.reviewViewing(page.id!)).first.view!;

            expect(
              filesIn(view),
              unorderedEquals([
                'lib/picker.dart',
                'lib/sled.dart',
                'notes/tide.md',
              ]),
            );
          },
        );

        test(
          'when its agent commits lib/rail.dart, and the app follows its project\'s work, '
          'then its row holds one file, committed.',
          () async {
            await commitChanges(
              repository,
              'feat: Lay the rail',
              branch: 'picker',
              at: since(world, chat),
              files: {'lib/rail.dart': numberedLines(2)},
            );
            final row = await rowOf(world, chat);

            expect(
              [
                row?.files,
                [for (final folder in row!.folders) folder.uncommitted],
              ],
              [
                1,
                [false],
              ],
            );
          },
        );

        test(
          'when its agent commits lib/rail.dart, and the app opens the review of its work, '
          'then it holds that file and that commit alone.',
          () async {
            await commitChanges(
              repository,
              'feat: Lay the rail',
              branch: 'picker',
              at: since(world, chat),
              files: {'lib/rail.dart': numberedLines(2)},
            );
            final view = await workOf(world, chat);

            expect(
              [filesIn(view), commitsIn(view)],
              [
                ['lib/rail.dart'],
                ['feat: Lay the rail'],
              ],
            );
          },
        );

        test(
          'when its agent commits notes/tide.md as it stood, and the app opens the review of its work, '
          'then it holds that file alone.',
          () async {
            await commitChanges(
              repository,
              'docs: Note the tide',
              branch: 'picker',
              at: since(world, chat),
              files: {'notes/tide.md': 'High at nine.\n'},
            );
            final view = await workOf(world, chat);

            expect(filesIn(view), ['notes/tide.md']);
          },
        );

        test(
          'when a command of its agent changes lib/picker.dart, committed before it began, and the app opens the review of its work, '
          'then it holds that file whole, as its branch changed it.',
          () async {
            await writeIn(repository, 'lib/picker.dart', numberedLines(5));
            final view = await workOf(world, chat);

            expect(
              [
                filesIn(view),
                view.files.single.changes.fold(
                  0,
                  (added, change) => added + change.added,
                ),
              ],
              [
                ['lib/picker.dart'],
                5,
              ],
            );
          },
        );

        test(
          'when a command of its agent changes lib/sled.dart again, and the app opens the review of its work, '
          'then it holds that file alone, not committed.',
          () async {
            await writeIn(repository, 'lib/sled.dart', numberedLines(5));
            final view = await workOf(world, chat);

            expect(
              [for (final file in view.files) (file.path, file.uncommitted)],
              [('lib/sled.dart', true)],
            );
          },
        );

        test(
          'when notes/tide.md is written again, and the app opens the review of its work, '
          'then it holds that file alone.',
          () async {
            await writeIn(repository, 'notes/tide.md', 'High at ten.\n');
            final view = await workOf(world, chat);

            expect(filesIn(view), ['notes/tide.md']);
          },
        );

        test(
          'when its agent renames lib/picker.dart, committed before it began, to lib/box.dart, and the app opens the review of its work, '
          'then it holds lib/box.dart alone.',
          () async {
            await gitIn(repository, ['mv', 'lib/picker.dart', 'lib/box.dart']);
            final view = await workOf(world, chat);

            expect(filesIn(view), ['lib/box.dart']);
          },
        );

        test(
          'when main, gone on since, is merged into its branch, and the app follows its project\'s work, '
          'then the chat has no row there.',
          () async {
            await commitOn(
              repository,
              'feat: Moor at the dock',
              branch: 'main',
              at: since(world, chat),
              files: {'lib/dock.dart': numberedLines(2)},
            );
            await gitIn(
              repository,
              ['merge', '-q', '--no-edit', 'main'],
              at: since(world, chat),
            );
            final row = await rowOf(world, chat);

            expect(row, isNull);
          },
        );
      },
    );

    group(
      'Given "app" on the branch "picker", whose commit of 1 December renames lib/sled.dart to lib/box.dart, and a chat begun in it after,',
      () {
        late DecisionWorld world;
        late String repository;
        late Teammate chat;

        setUp(() async {
          world = await worldOf(chatsBegin: true);
          repository = await app();
          await commitChanges(
            repository,
            'refactor: Call it a box',
            branch: 'picker',
            at: '2026-12-01T09:00:00Z',
            moves: {'lib/sled.dart': 'lib/box.dart'},
          );
          chat = await chatIn(world, repository);
        });

        test(
          'when a command of its agent changes lib/box.dart, and the app opens the review of its work, '
          'then it holds that file, renamed from lib/sled.dart.',
          () async {
            await writeIn(repository, 'lib/box.dart', numberedLines(4));
            final view = await workOf(world, chat);

            expect(
              [for (final file in view.files) (file.path, file.from)],
              [('lib/box.dart', 'lib/sled.dart')],
            );
          },
        );

        test(
          'when its agent commits a change of lib/box.dart, and the app follows its project\'s work, '
          'then its row holds that file.',
          () async {
            await commitChanges(
              repository,
              'feat: Lengthen the box',
              branch: 'picker',
              at: since(world, chat),
              files: {'lib/box.dart': numberedLines(4)},
            );
            final row = await rowOf(world, chat);

            expect(row?.files, 1);
          },
        );
      },
    );

    group(
      'Given "app" on the branch "picker", whose commit of 1 December renames lib/sled.dart to lib/box.dart, and whose commit of 2 December adds another lib/sled.dart, and a chat begun in it after,',
      () {
        late DecisionWorld world;
        late String repository;
        late Teammate chat;

        setUp(() async {
          world = await worldOf(chatsBegin: true);
          repository = await app();
          await commitChanges(
            repository,
            'refactor: Call it a box',
            branch: 'picker',
            at: '2026-12-01T09:00:00Z',
            moves: {'lib/sled.dart': 'lib/box.dart'},
          );
          await commitChanges(
            repository,
            'feat: Keep the old name',
            branch: 'picker',
            at: '2026-12-02T09:00:00Z',
            files: {'lib/sled.dart': 'export box\n'},
          );
          chat = await chatIn(world, repository);
        });

        test(
          'when a command of its agent changes lib/box.dart, and the app opens the review of its work, '
          'then it holds that file alone.',
          () async {
            await writeIn(repository, 'lib/box.dart', numberedLines(4));
            final view = await workOf(world, chat);

            expect(filesIn(view), ['lib/box.dart']);
          },
        );
      },
    );

    group(
      'Given "app" on the branch "picker", whose commit of 1 December changes line 2 of lib/deck.dart, and whose commit of 2 December changes its line 15 and adds lib/rail.dart, and a chat begun in it after,',
      () {
        late DecisionWorld world;
        late String repository;
        late Teammate chat;

        setUp(() async {
          world = await worldOf(chatsBegin: true);
          repository = await gitRepository(name: 'app');
          await commitChanges(
            repository,
            'chore: Lay the deck out',
            branch: 'main',
            at: '2026-11-30T08:00:00Z',
            files: {'lib/deck.dart': numberedLines(20)},
          );
          await commitChanges(
            repository,
            'feat: Oil the deck',
            branch: 'picker',
            at: '2026-12-01T09:00:00Z',
            files: {
              'lib/deck.dart': numberedLines(20, replaced: {2: 'oiled 2'}),
            },
          );
          await commitChanges(
            repository,
            'feat: Rail the deck',
            branch: 'picker',
            at: '2026-12-02T09:00:00Z',
            files: {
              'lib/deck.dart': numberedLines(
                20,
                replaced: {2: 'oiled 2', 15: 'railed 15'},
              ),
              'lib/rail.dart': numberedLines(2),
            },
          );
          chat = await chatIn(world, repository);
        });

        test(
          'when its agent takes the change of line 15 out of the last commit, and the app opens the review of its work, '
          'then it holds lib/deck.dart alone.',
          () async {
            await writeIn(
              repository,
              'lib/deck.dart',
              numberedLines(20, replaced: {2: 'oiled 2'}),
            );
            await gitIn(
              repository,
              ['commit', '-q', '-a', '--amend', '--no-edit'],
              at: since(world, chat),
            );
            final view = await workOf(world, chat);

            expect(filesIn(view), ['lib/deck.dart']);
          },
        );

        test(
          'when its agent drops the last commit with `git reset`, and the app opens the review of its work, '
          'then it holds lib/deck.dart alone.',
          () async {
            await gitIn(
              repository,
              ['reset', '-q', '--hard', 'HEAD~1'],
              at: since(world, chat),
            );
            final view = await workOf(world, chat);

            expect(filesIn(view), ['lib/deck.dart']);
          },
        );

        test(
          'when its agent makes the branch "steer" from it, and the app follows its project\'s work, '
          'then the chat has no row there.',
          () async {
            await gitIn(repository, ['switch', '-q', '-c', 'steer']);
            final row = await rowOf(world, chat);

            expect(row, isNull);
          },
        );
      },
    );

    test(
      'Given "app" on main, whose branch "tide" adds notes/tide.md by a commit of 1 December, and a chat begun in it after, '
      'when its agent makes the branch "steer" from main and pulls "tide" into it, and the app opens the review of its work, '
      'then it holds notes/tide.md.',
      () async {
        final world = await worldOf(chatsBegin: true);
        final repository = await app();
        await commitChanges(
          repository,
          'docs: Note the tide',
          branch: 'tide',
          at: '2026-12-01T09:00:00Z',
          files: {'notes/tide.md': 'High at nine.\n'},
        );
        await gitIn(repository, ['switch', '-q', 'main']);
        final chat = await chatIn(world, repository);
        await gitIn(repository, ['switch', '-q', '-c', 'steer']);
        await gitIn(repository, ['merge', '-q', '--ff-only', 'tide']);
        final view = await workOf(world, chat);

        expect(filesIn(view), ['notes/tide.md']);
      },
    );

    test(
      'Given "app" on the branch "picker", whose commit of 1 December adds lib/rail.dart, a chat\'s work read there, a commit of 2 December that lengthens that file since, and a second chat begun after it, '
      'when the second one\'s agent drops that commit with `git reset`, and the app opens the review of its work, '
      'then it holds lib/rail.dart.',
      () async {
        final world = await worldOf(chatsBegin: true);
        final repository = await app();
        await commitChanges(
          repository,
          'feat: Lay the rail',
          branch: 'picker',
          at: '2026-12-01T09:00:00Z',
          files: {'lib/rail.dart': numberedLines(2)},
        );
        final first = await chatIn(world, repository);
        await followingWork(world.reviews.work(world.projectOf(first)));
        await commitChanges(
          repository,
          'feat: Lengthen the rail',
          branch: 'picker',
          at: '2026-12-02T09:00:00Z',
          files: {'lib/rail.dart': numberedLines(4)},
        );
        final second = await world.coordinatorBeside(first);
        await gitIn(
          repository,
          ['reset', '-q', '--hard', 'HEAD~1'],
          at: since(world, second),
        );
        final view = await workOf(world, second);

        expect(filesIn(view), ['lib/rail.dart']);
      },
    );

    test(
      'Given "app" on the branch "picker", whose commit of 1 December adds notes/tide.md with no newline at its end, and a chat begun in it after, '
      'when its agent adds that newline to the commit, and the app opens the review of its work, '
      'then it holds that file.',
      () async {
        final world = await worldOf(chatsBegin: true);
        final repository = await app();
        await commitChanges(
          repository,
          'docs: Note the tide',
          branch: 'picker',
          at: '2026-12-01T09:00:00Z',
          files: {'notes/tide.md': 'High at nine.'},
        );
        final chat = await chatIn(world, repository);
        await writeIn(repository, 'notes/tide.md', 'High at nine.\n');
        await gitIn(
          repository,
          ['commit', '-q', '-a', '--amend', '--no-edit'],
          at: since(world, chat),
        );
        final view = await workOf(world, chat);

        expect(filesIn(view), ['notes/tide.md']);
      },
    );

    test(
      'Given "app" on the branch "picker", whose commit of 1 December changes lib/deck.dart, main having renamed that file to lib/floor.dart since, and a chat begun in it after, '
      'when its agent rebases the branch onto main, and the app follows its project\'s work, '
      'then the chat has no row there.',
      () async {
        final world = await worldOf(chatsBegin: true);
        final repository = await gitRepository(name: 'app');
        await commitChanges(
          repository,
          'chore: Lay the deck out',
          branch: 'main',
          at: '2026-11-30T08:00:00Z',
          files: {'lib/deck.dart': numberedLines(20)},
        );
        await commitChanges(
          repository,
          'feat: Rail the deck',
          branch: 'picker',
          at: '2026-12-01T09:00:00Z',
          files: {
            'lib/deck.dart': numberedLines(20, replaced: {10: 'railed 10'}),
          },
        );
        await gitIn(repository, ['switch', '-q', 'main']);
        await commitChanges(
          repository,
          'refactor: Call it a floor',
          branch: 'main',
          at: '2026-12-02T09:00:00Z',
          moves: {'lib/deck.dart': 'lib/floor.dart'},
        );
        await gitIn(repository, ['switch', '-q', 'picker']);
        final chat = await chatIn(world, repository);
        await gitIn(
          repository,
          ['rebase', '-q', 'main'],
          at: since(world, chat),
        );
        final row = await rowOf(world, chat);

        expect(row, isNull);
      },
    );

    test(
      'Given "app" on the branch "picker", whose commit of 1 December changes line 10 of lib/deck.dart and adds lib/rail.dart, main having changed that line otherwise since, and a chat begun in it after, '
      'when its agent merges main, the branch\'s line kept, and the app opens the review of its work, '
      'then it holds lib/deck.dart alone.',
      () async {
        final world = await worldOf(chatsBegin: true);
        final repository = await gitRepository(name: 'app');
        await commitChanges(
          repository,
          'chore: Lay the deck out',
          branch: 'main',
          at: '2026-11-30T08:00:00Z',
          files: {'lib/deck.dart': numberedLines(20)},
        );
        await commitChanges(
          repository,
          'feat: Rail the deck',
          branch: 'picker',
          at: '2026-12-01T09:00:00Z',
          files: {
            'lib/deck.dart': numberedLines(20, replaced: {10: 'railed 10'}),
            'lib/rail.dart': numberedLines(2),
          },
        );
        await commitOn(
          repository,
          'fix: Plane the deck',
          branch: 'main',
          at: '2026-12-02T09:00:00Z',
          files: {
            'lib/deck.dart': numberedLines(20, replaced: {10: 'planed 10'}),
          },
        );
        final chat = await chatIn(world, repository);
        await gitIn(
          repository,
          ['merge', '-q', '-X', 'ours', '--no-edit', 'main'],
          at: since(world, chat),
        );
        final view = await workOf(world, chat);

        expect(filesIn(view), ['lib/deck.dart']);
      },
    );

    group(
      'Given "app" on the branch "picker", whose commit of 1 December changes line 10 of lib/deck.dart and adds notes/tide.md and lib/rail.dart, main having changed line 7 of lib/deck.dart since, and two chats begun in it after, git traced,',
      () {
        late DecisionWorld world;
        late File trace;
        late String repository;
        late Teammate chat;
        late Teammate other;

        setUp(() async {
          trace = File('${await scratchFolder('trace')}/git.trace');
          world = await worldOf(chatsBegin: true, trace: trace);
          repository = await gitRepository(name: 'app');
          await commitChanges(
            repository,
            'chore: Lay the deck out',
            branch: 'main',
            at: '2026-11-30T08:00:00Z',
            files: {'lib/deck.dart': numberedLines(20)},
          );
          await commitChanges(
            repository,
            'feat: Rail the deck',
            branch: 'picker',
            at: '2026-12-01T09:00:00Z',
            files: {
              'lib/deck.dart': numberedLines(20, replaced: {10: 'railed 10'}),
              'notes/tide.md': 'High at nine.\n',
              'lib/rail.dart': numberedLines(2),
            },
          );
          await commitOn(
            repository,
            'fix: Plane the deck',
            branch: 'main',
            at: '2026-12-02T09:00:00Z',
            files: {
              'lib/deck.dart': numberedLines(20, replaced: {7: 'planed 7'}),
            },
          );
          chat = await chatIn(world, repository);
          other = await world.coordinatorBeside(chat);
        });

        group(
          'when the first one\'s agent rebases the branch onto main, and the app follows their project\'s work,',
          () {
            late Map<String, WorkRow> rows;

            setUp(() async {
              await gitIn(
                repository,
                ['rebase', '-q', 'main'],
                at: since(world, other),
              );
              rows = rowsHeld(
                await followingWork(
                  world.reviews.work(world.projectOf(chat)),
                ),
              );
            });

            test('then neither has a row there.', () {
              expect(rows, isEmpty);
            });

            test(
              'then git read where it stood, and carried that onto main, once for both.',
              () {
                expect(
                  [
                    _readsIn(trace, 'git log -g ').length,
                    _readsIn(trace, 'git merge-tree ').length,
                  ],
                  [1, 1],
                );
              },
            );
          },
        );

        test(
          'when the first one\'s agent rebases the branch onto main and commits it all again as one, and the app follows their project\'s work, '
          'then neither has a row there.',
          () async {
            await gitIn(
              repository,
              ['rebase', '-q', 'main'],
              at: since(world, other),
            );
            await gitIn(repository, ['reset', '-q', '--soft', 'main']);
            await gitIn(
              repository,
              ['commit', '-q', '-m', 'feat: Rail it all'],
              at: since(world, other),
            );
            final events = await followingWork(
              world.reviews.work(world.projectOf(chat)),
            );

            expect(rowsHeld(events), isEmpty);
          },
        );

        test(
          'when the first one\'s agent merges main and commits lib/cabin.dart, and the app opens the review of its work, '
          'then it holds lib/cabin.dart alone.',
          () async {
            await gitIn(
              repository,
              ['merge', '-q', '--no-edit', 'main'],
              at: since(world, other),
            );
            await commitChanges(
              repository,
              'feat: Build the cabin',
              branch: 'picker',
              at: since(world, other),
              files: {'lib/cabin.dart': numberedLines(2)},
            );
            final view = await workOf(world, chat);

            expect(filesIn(view), ['lib/cabin.dart']);
          },
        );

        test(
          'when the first one\'s agent pulls in a commit of 30 November that adds lib/anchor.dart, and the app opens the review of its work, '
          'then it holds lib/anchor.dart alone.',
          () async {
            await commitOn(
              repository,
              'feat: Drop the anchor',
              branch: 'picker',
              at: '2026-11-30T09:00:00Z',
              files: {'lib/anchor.dart': numberedLines(2)},
            );
            await gitIn(repository, ['reset', '-q', '--hard']);
            final view = await workOf(world, chat);

            expect(filesIn(view), ['lib/anchor.dart']);
          },
        );

        test(
          'when the first one\'s agent changes lib/rail.dart in that commit, and the app opens the review of its work, '
          'then it holds lib/rail.dart alone.',
          () async {
            await writeIn(repository, 'lib/rail.dart', numberedLines(4));
            await gitIn(
              repository,
              ['commit', '-q', '-a', '--amend', '--no-edit'],
              at: since(world, other),
            );
            final view = await workOf(world, chat);

            expect(filesIn(view), ['lib/rail.dart']);
          },
        );

        test(
          'when the first one\'s agent rebases the branch onto main and changes lib/deck.dart in that commit, and the app opens the review of its work, '
          'then it holds lib/deck.dart alone.',
          () async {
            await gitIn(
              repository,
              ['rebase', '-q', 'main'],
              at: since(world, other),
            );
            await writeIn(
              repository,
              'lib/deck.dart',
              numberedLines(
                20,
                replaced: {7: 'planed 7', 10: 'railed twice 10'},
              ),
            );
            await gitIn(
              repository,
              ['commit', '-q', '-a', '--amend', '--no-edit'],
              at: since(world, other),
            );
            final view = await workOf(world, chat);

            expect(filesIn(view), ['lib/deck.dart']);
          },
        );
      },
    );

    group(
      'Given "app" on the branch "picker", whose commit of 15 November adds lib/picker.dart, with notes/tide.md never added, and a chat made after them that a session was brought into, begun on 1 November,',
      () {
        late DecisionWorld world;
        late Teammate chat;

        setUp(() async {
          world = await worldOf(chatsBegin: true);
          final repository = await gitRepository(name: 'app');
          await commitChanges(
            repository,
            'feat: Draw the picker',
            branch: 'picker',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/picker.dart': numberedLines(3)},
          );
          await writeIn(repository, 'notes/tide.md', 'High at nine.\n');
          chat = await chatIn(world, repository);
          await world.recordFor(chat, [
            claudePrompt('p1', 'Draw it.', DateTime.utc(2026, 11, 1, 9)),
          ], session: 's1001-brought');
        });

        test(
          'when the app opens the review of its work, '
          'then it holds both files.',
          () async {
            final view = await workOf(world, chat);

            expect(
              filesIn(view),
              unorderedEquals(['lib/picker.dart', 'notes/tide.md']),
            );
          },
        );

        test(
          'when it starts fresh, its new session begun on 1 December, and the app opens the review of its work, '
          'then it holds both files.',
          () async {
            await world.recordFor(chat, [
              claudePrompt('p2', 'Go on.', DateTime.utc(2026, 12, 1, 9)),
            ], session: 's1001-fresh');
            final view = await workOf(world, chat);

            expect(
              filesIn(view),
              unorderedEquals(['lib/picker.dart', 'notes/tide.md']),
            );
          },
        );
      },
    );

    group(
      'Given "app" on the branch "picker", a chat made in it that waits its turn, lib/rail.dart committed there meanwhile, and the app following its project\'s work, its row holding that file,',
      () {
        late DecisionWorld world;
        late Teammate chat;
        late List<WorkEvent> work;

        setUp(() async {
          world = await worldOf(chatsBegin: true);
          final repository = await app();
          await gitIn(repository, ['switch', '-q', '-c', 'picker']);
          chat = await chatIn(world, repository);
          await commitChanges(
            repository,
            'feat: Lay the rail',
            branch: 'picker',
            at: since(world, chat),
            files: {'lib/rail.dart': numberedLines(2)},
          );
          work = await followingWork(
            world.reviews.work(world.projectOf(chat)),
          );
          if (rowsHeld(work)['chat:${chat.chatId}']?.files != 1) {
            throw StateError('its row holds no lib/rail.dart to lose');
          }
        });

        test(
          'when its first session begins after that commit, and its agent ends its turn with nothing changed there, '
          'then its row goes.',
          () async {
            final record = await world.recordFor(chat, [
              claudePrompt(
                'p1',
                'Look at it.',
                world.chats.agents
                    .chat(chat.chatId)!
                    .createdAt
                    .add(const Duration(minutes: 2)),
              ),
            ], session: 's1001-waited');
            await world.working(chat, record, 'Say how it stands.');
            await world.turnEnds(chat, record);
            await until(
              () => work.any((event) => event.kind == WorkEventKind.removed),
              what: 'its row read again',
            );

            expect(rowsHeld(work), isEmpty);
          },
        );
      },
    );

    group(
      'Given "app" on the branch "picker", whose commits of 15 November and 2 December add lib/picker.dart and lib/rail.dart, and two chats in it, begun on 1 November and on 1 December, git traced,',
      () {
        late DecisionWorld world;
        late File trace;
        late Teammate before;
        late Teammate after;

        setUp(() async {
          trace = File('${await scratchFolder('trace')}/git.trace');
          world = await worldOf(chatsBegin: true, trace: trace);
          final repository = await gitRepository(name: 'app');
          await commitChanges(
            repository,
            'feat: Draw the picker',
            branch: 'picker',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/picker.dart': numberedLines(3)},
          );
          await commitChanges(
            repository,
            'feat: Lay the rail',
            branch: 'picker',
            at: '2026-12-02T09:00:00Z',
            files: {'lib/rail.dart': numberedLines(2)},
          );
          before = await chatIn(world, repository);
          after = await world.coordinatorBeside(before);
          await world.recordFor(before, [
            claudePrompt('p1', 'Draw it.', DateTime.utc(2026, 11, 1, 9)),
          ], session: 's1001-before');
          await world.recordFor(after, [
            claudePrompt('p2', 'Lay it.', DateTime.utc(2026, 12, 1, 9)),
          ], session: 's1001-after');
        });

        test(
          'when the app opens the review of each one\'s work, '
          'then the first\'s holds both files, and the second\'s lib/rail.dart alone.',
          () async {
            final first = await workOf(world, before);
            final second = await workOf(world, after);

            expect(
              [filesIn(first), filesIn(second)],
              [
                unorderedEquals(['lib/picker.dart', 'lib/rail.dart']),
                ['lib/rail.dart'],
              ],
            );
          },
        );

        test(
          'when the app follows their project\'s work, '
          'then git read where the folder\'s branch stood once, for both.',
          () async {
            await followingWork(world.reviews.work(world.projectOf(before)));

            expect(_readsIn(trace, 'git log -g '), hasLength(1));
          },
        );
      },
    );

    group(
      'Given "app" on the branch "picker", whose commit of 1 December, "feat: Draw the picker", adds lib/picker.dart, '
      'and a chat begun in it after, whose agent committed "feat: Lay the rail", adding lib/rail.dart, '
      'and the review of its work open from the version before, holding both, with your note on line 2 of lib/rail.dart,',
      () {
        late DecisionWorld world;
        late int pageId;

        setUp(() async {
          world = await worldOf(chatsBegin: false);
          final repository = await app();
          await commitChanges(
            repository,
            'feat: Draw the picker',
            branch: 'picker',
            at: '2026-12-01T09:00:00Z',
            files: {'lib/picker.dart': numberedLines(3)},
          );
          final chat = await chatIn(world, repository);
          final rail = await commitChanges(
            repository,
            'feat: Lay the rail',
            branch: 'picker',
            at: since(world, chat),
            files: {'lib/rail.dart': numberedLines(3)},
          );
          pageId = (await world.reviews.openForChat(chat.chatId)).id!;
          await world.reviewViewing(pageId);
          await world.pages.note(
            pageId,
            version: 0,
            path: 'lib/rail.dart:2',
            element: '',
            address: rail,
            text: 'Why two rails?',
          );
        });

        group(
          'when the server starts again on this version, and the app reads the review,',
          () {
            late ReviewEvent read;

            setUp(() async {
              await world.restart(chatsBegin: true);
              read = (await world.reviewViewing(pageId)).first;
            });

            test('then it holds lib/rail.dart alone.', () {
              expect(filesIn(read.view!), ['lib/rail.dart']);
            });

            test('then "feat: Lay the rail" is its one commit.', () {
              expect(commitsIn(read.view!), ['feat: Lay the rail']);
            });

            test('then your note stands on its line.', () {
              expect(
                [
                  for (final place
                      in read.state!.lines ?? const <ReviewNoteLines>[])
                    (place.note, place.path, place.side),
                ],
                [('n1', 'lib/rail.dart:2', ReviewSide.head)],
              );
            });
          },
        );
      },
    );

    group(
      'Given "app" on the branch "picker", with notes/tide.md never added, '
      'and a chat begun in it after, whose agent committed lib/rail.dart, opened the review of its work and closed it, on the version before,',
      () {
        late DecisionWorld world;
        late Teammate chat;

        setUp(() async {
          world = await worldOf(chatsBegin: false);
          final repository = await app();
          await gitIn(repository, ['switch', '-q', '-c', 'picker']);
          await writeIn(repository, 'notes/tide.md', 'High at nine.\n');
          chat = await chatIn(world, repository);
          await commitChanges(
            repository,
            'feat: Lay the rail',
            branch: 'picker',
            at: since(world, chat),
            files: {'lib/rail.dart': numberedLines(2)},
          );
          await world.reviews.openFor(chat.token, null);
          final page = (await world.pageRowsOf(chat)).single;
          await world.reviews.closeFor(chat.token, page.topic);
        });

        test(
          'when the server starts again on this version, and the app follows its project\'s work, '
          'then the chat has no row there.',
          () async {
            await world.restart(chatsBegin: true);
            final row = await rowOf(world, chat);

            expect(row, isNull);
          },
        );
      },
    );

    group(
      'Given "app" on the branch "picker", whose commit of 1 December adds lib/picker.dart, '
      'and two chats begun in it after, each with a transcript of a megabyte, the first of whose agent wrote lib/rail.dart and committed it, '
      'and both rows kept by the version before, git traced,',
      () {
        late DecisionWorld world;
        late File trace;
        late Teammate first;
        late Teammate second;
        late int length;

        setUp(() async {
          trace = File('${await scratchFolder('trace')}/git.trace');
          world = await worldOf(chatsBegin: false, trace: trace);
          final repository = await app();
          await commitChanges(
            repository,
            'feat: Draw the picker',
            branch: 'picker',
            at: '2026-12-01T09:00:00Z',
            files: {'lib/picker.dart': numberedLines(3)},
          );
          first = await chatIn(world, repository);
          second = await world.coordinatorBeside(first);
          final at = DateTime.now().toUtc();
          final long = claudeReply('long', 'a' * 1024 * 1024, at, tokens: 1000);
          final path = await world.recordFor(first, [
            claudePrompt('p1', 'Lay the rail.', at),
            long,
            claudeWrite(
              '$repository/lib/rail.dart',
              cwd: repository,
              at: at,
            ),
          ], session: 's1001-first');
          await world.recordFor(second, [
            claudePrompt('p2', 'Look at it.', at),
            long,
          ], session: 's1001-second');
          length = await File(path).length();
          await commitChanges(
            repository,
            'feat: Lay the rail',
            branch: 'picker',
            at: since(world, second),
            files: {'lib/rail.dart': numberedLines(2)},
          );
          final told = <WorkEvent>[];
          final following = world.reviews
              .work(world.projectOf(first))
              .listen(told.add);
          await until(
            () => told.any((event) => event.kind == WorkEventKind.read),
            what: 'both rows read by the version before',
          );
          await following.cancel();
        });

        group(
          'when the server starts again on this version, and the app follows their project\'s work,',
          () {
            late List<WorkEvent> events;
            late CountedReads reads;
            late List<String> logs;

            setUp(() async {
              final before = _readsIn(trace, 'git log -g ').length;
              reads = CountedReads(only: (path) => path.endsWith('.jsonl'));
              await reads.run(() async {
                await world.restart(chatsBegin: true);
                events = await followingWork(
                  world.reviews.work(world.projectOf(first)),
                );
              });
              logs = _readsIn(trace, 'git log -g ').skip(before).toList();
            });

            test(
              'then the first\'s row holds one file, and the second has none.',
              () {
                expect(
                  {
                    for (final MapEntry(:key, :value) in rowsHeld(
                      events,
                    ).entries)
                      key: value.files,
                  },
                  {'chat:${first.chatId}': 1},
                );
              },
            );

            test(
              'then no more was read of either\'s transcript than its first lines.',
              () {
                expect(reads.bytes, lessThan(length ~/ 10));
              },
            );

            test(
              'then git read where the folder\'s branch stood once, for both.',
              () {
                expect(logs, hasLength(1));
              },
            );
          },
        );
      },
    );

    group(
      'Given a pull request whose commit of 29 November changes lib/sled.dart, its review open on a chat begun after it,',
      () {
        late PullOnGitHub pull;

        setUp(() async {
          pull = await pullOnGitHub(
            sessionBuilder,
            author: 'juno',
            description: null,
            typesNotes: true,
            commits: [
              (message: 'feat: Steer the sled', lines: {2: 'steered 2'}),
            ],
          );
          await pull.open();
        });

        test(
          'when the server starts again on this version, and the app follows its project\'s work, '
          'then the pull request\'s row holds that file.',
          () async {
            await pull.world.restart(chatsBegin: true);
            final events = await followingWork(
              pull.world.reviews.work(pull.world.projectOf(pull.first)),
            );
            final row = 'pr:${pull.pageId}';
            await until(
              () => rowsHeld(events).containsKey(row),
              what: 'the pull request\'s row',
            );

            expect(rowsHeld(events)[row]!.files, 1);
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}

/// The runs of git that [trace] holds which start with [words], as GIT_TRACE
/// wrote them.
List<String> _readsIn(File trace, String words) => [
  if (trace.existsSync())
    for (final line in trace.readAsLinesSync())
      if (line.contains('trace: built-in: $words')) line,
];
