import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/scratch_files.dart' show writeFiles;
import '../projects/support/folders.dart' show scratchFolder;
import '../team/support/team_support.dart';
import '../transcripts/support/fixtures.dart' show appendLines;
import 'review_note_lines_test.dart' show placesIn;
import 'support/review_repos.dart';
import 'support/staged_reads.dart' show toldOnceRead;
import 'support/work_events.dart';
import 'support/work_records.dart';

/// A review shows what's in its folders, whatever wrote it (S736): as its
/// agent's turn ends and as you open it, its folders are looked at as git
/// has them, and read again where they moved since, by its agent's editing
/// tool, by a command it ran, or by you. Where nothing moved, nothing more
/// is read. The records are made up.
void main() {
  withServerpod('A review\'s look at its folders', (sessionBuilder, _) {
    DateTime at(int hour, int minute) =>
        DateTime.utc(2026, 11, 15, hour, minute);

    /// Runs [command] in [folder], as an agent's shell does, and adds its
    /// call at [when] to the agent's [record].
    Future<void> byCommand(
      String command, {
      required String folder,
      required String record,
      required DateTime when,
    }) async {
      await appendLines(record, [
        claudeCommand(command, cwd: folder, at: when),
      ]);
      final result = await Process.run(
        'sh',
        ['-c', command],
        workingDirectory: folder,
      );
      if (result.exitCode != 0) throw StateError('$command: ${result.stderr}');
    }

    /// Writes [text] to the file at [path] in [folder], as an agent's
    /// editing tool does, and adds its call at [when] to the agent's
    /// [record].
    Future<void> byTool(
      String path,
      String text, {
      required String folder,
      required String record,
      required DateTime when,
    }) async {
      await appendLines(record, [
        claudeWrite('$folder/$path', cwd: folder, at: when),
      ]);
      await writeFiles(folder, {path: text});
    }

    /// The lines review [pageId]'s file at [path] adds, as a device reads
    /// them.
    Future<List<String>> addedIn(
      DecisionWorld world,
      int pageId,
      String path,
    ) async => [
      for (final change in (await world.reviews.changes(pageId, path))!.changes)
        for (final line in change.lines)
          if (line.kind == ReviewLineKind.added) line.text,
    ];

    /// The review's code as the device following it in [told] is told it
    /// next, past its first [since] events.
    Future<ReviewView> nextIn(List<ReviewEvent> told, {int since = 0}) async {
      bool moved(ReviewEvent event) => event.kind == ReviewEventKind.head;
      await until(
        () => told.skip(since).any(moved),
        within: const Duration(seconds: 30),
        what: 'the review read again',
      );
      return told.skip(since).firstWhere(moved).view!;
    }

    /// Waits until review [pageId]'s work under way is over, a look and the
    /// read it asks for: each goes after the one before it, and so does
    /// setting its box to what it takes already, which moves nothing.
    Future<void> workOver(DecisionWorld world, int pageId) async {
      await world.reviews.setBox(pageId, ReviewBox.note);
      await world.reviews.setBox(pageId, ReviewBox.note);
    }

    group(
      'Given a coordinator in "app" on the branch "picker", main holding lib/grip.dart, '
      'and its agent, at work, having written lib/picker.dart there, "line 1" to "line 3", and committed it, '
      'and a device following the review of its work,',
      () {
        late DecisionWorld world;
        late String repository;
        late String record;
        late String draw;
        late Teammate first;
        late int pageId;
        late List<ReviewEvent> told;

        setUp(() async {
          // As the server wires them: the agents' turns reach the reviews.
          world = await DecisionWorld.start(sessionBuilder, typesNotes: true);
          repository = await gitRepository(name: 'app');
          await commitChanges(
            repository,
            'feat: Grip the rope',
            branch: 'main',
            at: '2026-11-15T08:00:00Z',
            files: {'lib/grip.dart': 'fn grip() {\n  return rope\n}\n'},
          );
          draw = await commitChanges(
            repository,
            'feat: Draw the picker',
            branch: 'picker',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/picker.dart': numberedLines(3)},
          );
          first = await world.coordinatorInRepository(repository);
          record = await world.recordFor(first, [
            claudeWrite(
              '$repository/lib/picker.dart',
              cwd: repository,
              at: at(8, 50),
            ),
          ], session: 'look');
          world.chats.terminals.status(first.agent.id, 'working');
          pageId = (await world.reviews.openForChat(first.chatId)).id!;
          told = await world.reviewViewing(pageId);
          await workOver(world, pageId);
        });

        test(
          'when its agent makes line 2 "short" with a command, and ends its turn, '
          'then the review has "short" there.',
          () async {
            await byCommand(
              "sed -i 's/line 2/short/' lib/picker.dart",
              folder: repository,
              record: record,
              when: at(9, 10),
            );
            world.chats.terminals.status(first.agent.id, 'idle');
            await nextIn(told);
            final lines = await addedIn(world, pageId, 'lib/picker.dart');

            expect(lines, ['line 1', 'short', 'line 3']);
          },
        );

        test(
          'when its agent makes line 2 "short" with its editing tool, and ends its turn, '
          'then the review has "short" there.',
          () async {
            await byTool(
              'lib/picker.dart',
              'line 1\nshort\nline 3\n',
              folder: repository,
              record: record,
              when: at(9, 10),
            );
            world.chats.terminals.status(first.agent.id, 'idle');
            await nextIn(told);
            final lines = await addedIn(world, pageId, 'lib/picker.dart');

            expect(lines, ['line 1', 'short', 'line 3']);
          },
        );

        test(
          'when its agent makes line 2 "short" with its editing tool, then line 3 "tall" with a command, and ends its turn, '
          'then the review has both.',
          () async {
            await byTool(
              'lib/picker.dart',
              'line 1\nshort\nline 3\n',
              folder: repository,
              record: record,
              when: at(9, 10),
            );
            await byCommand(
              "sed -i 's/line 3/tall/' lib/picker.dart",
              folder: repository,
              record: record,
              when: at(9, 11),
            );
            world.chats.terminals.status(first.agent.id, 'idle');
            await nextIn(told);
            final lines = await addedIn(world, pageId, 'lib/picker.dart');

            expect(lines, ['line 1', 'short', 'tall']);
          },
        );

        test(
          'when its agent makes line 2 "short" with a command in one turn, and "sharp" in the next, '
          'then the review has "sharp" there.',
          () async {
            await byCommand(
              "sed -i 's/line 2/short/' lib/picker.dart",
              folder: repository,
              record: record,
              when: at(9, 10),
            );
            world.chats.terminals.status(first.agent.id, 'idle');
            await nextIn(told);
            final since = told.length;
            world.chats.terminals.status(first.agent.id, 'working');
            await byCommand(
              "sed -i 's/short/sharp/' lib/picker.dart",
              folder: repository,
              record: record,
              when: at(9, 20),
            );
            world.chats.terminals.status(first.agent.id, 'idle');
            await nextIn(told, since: since);
            final lines = await addedIn(world, pageId, 'lib/picker.dart');

            expect(lines, ['line 1', 'sharp', 'line 3']);
          },
        );

        test(
          'when its agent ends a turn, as its transcript tells, and makes line 2 "short" with a command in the next, which hc says is done before its transcript ends it, '
          'then the review has "short" there (S896).',
          () async {
            await world.transcriptEnds(first, record);
            world.chats.terminals.status(first.agent.id, 'idle');
            await workOver(world, pageId);
            final since = told.length;
            world.chats.terminals.status(first.agent.id, 'working');
            await writeFiles(repository, {
              'lib/picker.dart': 'line 1\nshort\nline 3\n',
            });
            world.chats.terminals.status(first.agent.id, 'done');
            await world.transcriptEnds(first, record);
            await nextIn(told, since: since);
            final lines = await addedIn(world, pageId, 'lib/picker.dart');

            expect(lines, ['line 1', 'short', 'line 3']);
          },
        );

        test(
          'when its agent adds lib/sled.dart with a command, and ends its turn, '
          'then the review holds it, added.',
          () async {
            await byCommand(
              'echo steer > lib/sled.dart',
              folder: repository,
              record: record,
              when: at(9, 10),
            );
            world.chats.terminals.status(first.agent.id, 'idle');
            final view = await nextIn(told);

            expect(
              [for (final file in view.files) (file.path, file.status)],
              [
                ('lib/picker.dart', ReviewFileStatus.added),
                ('lib/sled.dart', ReviewFileStatus.added),
              ],
            );
          },
        );

        test(
          'when its agent removes lib/grip.dart with a command, and ends its turn, '
          'then the review holds it, removed.',
          () async {
            await byCommand(
              'rm lib/grip.dart',
              folder: repository,
              record: record,
              when: at(9, 10),
            );
            world.chats.terminals.status(first.agent.id, 'idle');
            final view = await nextIn(told);

            expect(
              [for (final file in view.files) (file.path, file.status)],
              [
                ('lib/grip.dart', ReviewFileStatus.removed),
                ('lib/picker.dart', ReviewFileStatus.added),
              ],
            );
          },
        );

        test(
          'when its agent renames lib/grip.dart to lib/handle.dart with a command, and ends its turn, '
          'then the review holds it, renamed from lib/grip.dart.',
          () async {
            await byCommand(
              'mv lib/grip.dart lib/handle.dart',
              folder: repository,
              record: record,
              when: at(9, 10),
            );
            world.chats.terminals.status(first.agent.id, 'idle');
            final view = await nextIn(told);

            expect(
              [
                for (final file in view.files)
                  (file.path, file.status, file.from),
              ],
              [
                (
                  'lib/handle.dart',
                  ReviewFileStatus.renamed,
                  'lib/grip.dart',
                ),
                ('lib/picker.dart', ReviewFileStatus.added, null),
              ],
            );
          },
        );

        test(
          'when its agent makes line 2 "short" and commits it as "fix: Name it short", all with commands, and ends its turn, '
          'then the review ends at that commit, nothing in it left uncommitted.',
          () async {
            await byCommand(
              "sed -i 's/line 2/short/' lib/picker.dart",
              folder: repository,
              record: record,
              when: at(9, 10),
            );
            await commitChanges(
              repository,
              'fix: Name it short',
              branch: 'picker',
              at: '2026-11-15T09:11:00Z',
              files: {'lib/picker.dart': 'line 1\nshort\nline 3\n'},
            );
            world.chats.terminals.status(first.agent.id, 'idle');
            await until(
              () => told.any(
                (event) =>
                    event.view?.commits.lastOrNull?.subject ==
                    'fix: Name it short',
              ),
              within: const Duration(seconds: 30),
              what: 'the review read at the commit',
            );
            final view = told.lastWhere((event) => event.view != null).view!;

            expect(
              [for (final commit in view.commits) commit.subject],
              ['feat: Draw the picker', 'fix: Name it short'],
            );
          },
        );

        test(
          'when you make line 2 "short" in your editor, and the review opens on another device, '
          'then that device is told "short" there.',
          () async {
            await writeFiles(repository, {
              'lib/picker.dart': 'line 1\nshort\nline 3\n',
            });
            await nextIn(await world.reviewViewing(pageId));
            final lines = await addedIn(world, pageId, 'lib/picker.dart');

            expect(lines, ['line 1', 'short', 'line 3']);
          },
        );

        test(
          'when you make line 2 "short" in your editor, and open the review on that device, '
          'then it has "short" there.',
          () async {
            await writeFiles(repository, {
              'lib/picker.dart': 'line 1\nshort\nline 3\n',
            });
            await world.reviews.opened(pageId);
            await nextIn(told);
            final lines = await addedIn(world, pageId, 'lib/picker.dart');

            expect(lines, ['line 1', 'short', 'line 3']);
          },
        );

        test(
          'and your note n1 on line 2, '
          'when its agent makes that line "short" with a command, and ends its turn, '
          'then n1 is outdated, on no lines.',
          () async {
            await world.pages.note(
              pageId,
              version: 0,
              path: 'lib/picker.dart:2',
              element: '',
              address: draw,
              text: 'A shorter name?',
            );
            await byCommand(
              "sed -i 's/line 2/short/' lib/picker.dart",
              folder: repository,
              record: record,
              when: at(9, 10),
            );
            final since = told.length;
            world.chats.terminals.status(first.agent.id, 'idle');
            await nextIn(told, since: since);
            final state = await toldOnceRead(
              told,
              (state) => placesIn(state).any((place) => place.$2 == null),
              since: since,
            );

            expect(placesIn(state), [('n1', null, ReviewSide.head)]);
          },
        );
      },
    );

    group(
      'Given a coordinator in "app" on the branch "picker", its agent, at work, having committed picker.txt there, "line 1" to "line 3", '
      'and a device following the review of its work, every git run noted,',
      () {
        late DecisionWorld world;
        late HeldGit git;
        late String repository;
        late String record;
        late Teammate first;
        late int pageId;
        late List<ReviewEvent> told;

        /// Waits until the look its agent's turn's end asked, noted past the
        /// first [since] calls, is over, and any read it asked for.
        Future<void> lookedAt({required int since}) async {
          await until(
            () async => (await git.calls())
                .skip(since)
                .any((call) => call.contains(' status ')),
            within: const Duration(seconds: 30),
            what: 'the folder looked at',
          );
          await workOver(world, pageId);
        }

        setUp(() async {
          git = await HeldGit.make();
          world = await DecisionWorld.start(
            sessionBuilder,
            typesNotes: true,
            git: git.git,
            gitEnvironment: git.environment,
          );
          repository = await gitRepository(name: 'app');
          await commitChanges(
            repository,
            'feat: Draw the picker',
            branch: 'picker',
            at: '2026-11-15T09:00:00Z',
            files: {'picker.txt': numberedLines(3)},
          );
          first = await world.coordinatorInRepository(repository);
          record = await world.recordFor(first, [
            claudeWrite(
              '$repository/picker.txt',
              cwd: repository,
              at: at(8, 50),
            ),
          ], session: 'look-nothing');
          world.chats.terminals.status(first.agent.id, 'working');
          pageId = (await world.reviews.openForChat(first.chatId)).id!;
          told = await world.reviewViewing(pageId);
          await lookedAt(since: 0);
        });

        test(
          'when its agent writes notes.md in a folder outside the repository, and ends its turn, '
          'then git looks at app once, and reads nothing.',
          () async {
            final scratch = await scratchFolder('scratch');
            final since = (await git.calls()).length;
            await byTool(
              'notes.md',
              'Notes\n',
              folder: scratch,
              record: record,
              when: at(9, 10),
            );
            world.chats.terminals.status(first.agent.id, 'idle');
            await lookedAt(since: since);
            final ran = [
              for (final call in (await git.calls()).skip(since))
                if (call.contains(repository)) call.split(' ')[2],
            ];

            expect(ran, ['status']);
          },
        );

        test(
          'when its agent ends its turn with `npm run dev` left running, hc saying "1 shell still running", and the server then ends, hc saying it rests, '
          'then git looks at app once (S896).',
          () async {
            final since = (await git.calls()).length;
            world.chats.terminals.status(
              first.agent.id,
              'working',
              msg: '1 shell still running',
            );
            await world.transcriptEnds(first, record);
            await lookedAt(since: since);
            world.chats.terminals.status(first.agent.id, 'idle');
            await until(
              () =>
                  world.chats.agents
                      .recordOf(first.chatId)
                      ?.liveTerminal
                      ?.status ==
                  AgentState.idle,
              what: 'hc\'s word that it rests',
            );
            await workOver(world, pageId);
            final ran = [
              for (final call in (await git.calls()).skip(since))
                if (call.contains(repository)) call.split(' ')[2],
            ];

            expect(ran, ['status']);
          },
        );

        test(
          'when its agent formats picker.txt with a command that writes the same words, and ends its turn, '
          'then the device is told no other code.',
          () async {
            final since = (await git.calls()).length;
            await byCommand(
              'cp picker.txt formatted && mv formatted picker.txt',
              folder: repository,
              record: record,
              when: at(9, 10),
            );
            world.chats.terminals.status(first.agent.id, 'idle');
            await lookedAt(since: since);

            expect(
              [
                for (final event in told)
                  if (event.kind == ReviewEventKind.head) event.view!.head,
              ],
              isEmpty,
            );
          },
        );
      },
    );

    group(
      'Given the branch "sync" of "app", checked out in the worktree app-sync, lib/sync.dart committed on it, "line 1" to "line 3", '
      'and its review, opened by a coordinator in "app" with `ruddr review open --branch sync`, its agent at work, '
      'and a device following it,',
      () {
        late DecisionWorld world;
        late String repository;
        late String worktree;
        late String record;
        late Teammate first;
        late int pageId;
        late List<ReviewEvent> told;

        setUp(() async {
          world = await DecisionWorld.start(sessionBuilder, typesNotes: true);
          repository = await gitRepository(name: 'app');
          worktree = '$repository-sync';
          await gitIn(repository, [
            'worktree',
            'add',
            '-q',
            '-b',
            'sync',
            worktree,
          ]);
          await commitChanges(
            worktree,
            'feat: Sync the grip',
            branch: 'sync',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/sync.dart': numberedLines(3)},
          );
          first = await world.coordinatorInRepository(repository);
          record = await world.recordFor(first, [
            claudeCommand('git status', cwd: worktree, at: at(9, 1)),
          ], session: 'look-local');
          world.chats.terminals.status(first.agent.id, 'working');
          await world.reviews.openFor(
            first.token,
            null,
            cwd: repository,
            branch: 'sync',
          );
          pageId = (await world.pageRowsOf(first)).single.id!;
          told = await world.reviewViewing(pageId);
          await workOver(world, pageId);
        });

        test(
          'when its agent makes line 2 "short" there with a command, not committed, and ends its turn, '
          'then the review has "short" there.',
          () async {
            await byCommand(
              "sed -i 's/line 2/short/' lib/sync.dart",
              folder: worktree,
              record: record,
              when: at(9, 10),
            );
            world.chats.terminals.status(first.agent.id, 'idle');
            await nextIn(told);
            final lines = await addedIn(world, pageId, 'lib/sync.dart');

            expect(lines, ['line 1', 'short', 'line 3']);
          },
        );
      },
    );

    group(
      'Given the branch "sync" of "app", checked out nowhere, lib/sync.dart committed on it, "line 1" to "line 3", '
      'and its review, opened by a coordinator in "app" with `ruddr review open --branch sync`, its agent at work, '
      'and a device following it,',
      () {
        late DecisionWorld world;
        late String repository;
        late String record;
        late Teammate first;
        late int pageId;
        late List<ReviewEvent> told;

        setUp(() async {
          world = await DecisionWorld.start(sessionBuilder, typesNotes: true);
          repository = await gitRepository(name: 'app');
          await gitIn(repository, ['switch', '-q', '-c', 'sync']);
          await commitChanges(
            repository,
            'feat: Sync the grip',
            branch: 'sync',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/sync.dart': numberedLines(3)},
          );
          await gitIn(repository, ['switch', '-q', 'main']);
          first = await world.coordinatorInRepository(repository);
          record = await world.recordFor(first, [
            claudeCommand('git status', cwd: repository, at: at(9, 1)),
          ], session: 'look-nowhere');
          world.chats.terminals.status(first.agent.id, 'working');
          await world.reviews.openFor(
            first.token,
            null,
            cwd: repository,
            branch: 'sync',
          );
          pageId = (await world.pageRowsOf(first)).single.id!;
          // Its folder stands, which is told too.
          await world.reviewOnceWhole(pageId);
          told = await world.reviewViewing(pageId);
          await workOver(world, pageId);
        });

        test(
          'when its agent checks it out in the worktree app-sync, makes line 2 "short" there, both with commands, not committed, and ends its turn, '
          'then the review has "short" there.',
          () async {
            final worktree = '$repository-sync';
            await byCommand(
              'git worktree add -q $worktree sync',
              folder: repository,
              record: record,
              when: at(9, 10),
            );
            await byCommand(
              "sed -i 's/line 2/short/' lib/sync.dart",
              folder: worktree,
              record: record,
              when: at(9, 11),
            );
            world.chats.terminals.status(first.agent.id, 'idle');
            await nextIn(told);
            final lines = await addedIn(world, pageId, 'lib/sync.dart');

            expect(lines, ['line 1', 'short', 'line 3']);
          },
        );
      },
    );

    group(
      'Given a coordinator in "app" on the branch "picker", its agent at work, its one commit there adding lib/picker.dart, '
      'and no review of it, '
      'and a device following Code\'s Work, where its row counts that file,',
      () {
        late DecisionWorld world;
        late String repository;
        late String record;
        late Teammate first;
        late List<WorkEvent> work;

        setUp(() async {
          world = await DecisionWorld.start(sessionBuilder, typesNotes: true);
          repository = await gitRepository(name: 'app');
          await commitChanges(
            repository,
            'feat: Draw the picker',
            branch: 'picker',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/picker.dart': numberedLines(3)},
          );
          first = await world.coordinatorInRepository(repository);
          record = await world.recordFor(first, [
            claudeWrite(
              '$repository/lib/picker.dart',
              cwd: repository,
              at: at(8, 50),
            ),
          ], session: 'look-work');
          world.chats.terminals.status(first.agent.id, 'working');
          work = await followingWork(
            world.reviews.work(world.projectOf(first)),
          );
        });

        test(
          'when its agent adds lib/sled.dart with a command, and ends its turn, '
          'then its row counts both.',
          () async {
            await byCommand(
              'echo steer > lib/sled.dart',
              folder: repository,
              record: record,
              when: at(9, 10),
            );
            final since = work.length;
            world.chats.terminals.status(first.agent.id, 'idle');
            await until(
              () => work
                  .skip(since)
                  .any((event) => event.kind == WorkEventKind.changed),
              within: const Duration(seconds: 30),
              what: 'its row read again',
            );

            expect(rowsHeld(work).values.single.files, 2);
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
