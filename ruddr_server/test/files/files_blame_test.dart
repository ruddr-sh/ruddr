import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../reviews/support/review_repos.dart';
import '../team/support/team_support.dart';
import 'support/files_world.dart';
import '../support/sessions.dart';

/// A worktree's file's blame in Files (S199; review.md, Round 4, Files,
/// in Code), as its text stands, through Files' endpoint: each line names
/// its commit, who wrote it, when, and its subject, a line its HEAD lacks
/// as not committed yet; a file outside git has none. The repositories are
/// made up, each commit by "Test".
void main() {
  withServerpod('A file\'s blame in Files', (sessionBuilder, endpoints) {
    /// [blame]'s lines as the tests read them: each one's commit's sha,
    /// whether it's committed, its author, its date and its subject.
    List<(String, bool, String?, DateTime?, String?)> linesOf(
      ReviewBlame blame,
    ) => [
      for (final place in blame.lines)
        (
          blame.commits[place].sha,
          blame.commits[place].uncommitted,
          blame.commits[place].author,
          blame.commits[place].at,
          blame.commits[place].subject,
        ),
    ];

    group(
      'Given app, whose lib/sled.sled "chore: Lay the sled out" wrote at 8:00 with brake, on lines 1 to 3, and "feat: Stop the sled" grew at 9:00 with stop, on lines 4 to 6, its line 2 written over and not committed, '
      'and its notes.txt, which git doesn\'t track,',
      () {
        late String app;
        late int projectId;
        late String laid;
        late String stopped;

        setUpAll(() async {
          final world = await FilesWorld.start(sessionBuilder);
          RuddrServices.files = world.files;
          addTearDown(() => RuddrServices.files = null);
          app = await gitRepository();
          laid = await commitChanges(
            app,
            'chore: Lay the sled out',
            branch: 'main',
            at: '2026-11-25T08:00:00Z',
            files: {'lib/sled.sled': 'fn brake() {\n  return 0\n}\n'},
          );
          stopped = await commitChanges(
            app,
            'feat: Stop the sled',
            branch: 'main',
            at: '2026-11-25T09:00:00Z',
            files: {
              'lib/sled.sled':
                  'fn brake() {\n  return 0\n}\n'
                  'fn stop() {\n  return 1\n}\n',
            },
          );
          await File('$app/lib/sled.sled').writeAsString(
            'fn brake() {\n  return 2\n}\n'
            'fn stop() {\n  return 1\n}\n',
          );
          await File('$app/notes.txt').writeAsString('Sleds go downhill.\n');
          projectId = world.projectOf(await world.chatIn(app));
        });

        /// The blame Files gives of [path], as it stands.
        Future<ReviewBlame?> blameOf(String path) async {
          final file = await endpoints.files.file(
            asOwner(sessionBuilder),
            projectId,
            app,
            path,
          );
          return endpoints.files.blame(
            asOwner(sessionBuilder),
            projectId,
            app,
            path,
            file.hash!,
          );
        }

        test(
          'when the app asks for lib/sled.sled\'s blame, '
          'then its lines 1 and 3 name the first commit, by Test at 8:00, its line 2 is not committed yet, with no author, date or subject, '
          'and its lines 4 to 6 name the second, by Test at 9:00, each with its subject.',
          () async {
            final blame = await blameOf('lib/sled.sled');

            final eight = DateTime.utc(2026, 11, 25, 8);
            final nine = DateTime.utc(2026, 11, 25, 9);
            const laidSubject = 'chore: Lay the sled out';
            const stopSubject = 'feat: Stop the sled';
            expect(
              [
                for (final (sha, uncommitted, author, at, subject) in linesOf(
                  blame!,
                ))
                  (uncommitted ? null : sha, uncommitted, author, at, subject),
              ],
              [
                (laid, false, 'Test', eight, laidSubject),
                (null, true, null, null, null),
                (laid, false, 'Test', eight, laidSubject),
                for (var line = 4; line <= 6; line++)
                  (stopped, false, 'Test', nine, stopSubject),
              ],
            );
          },
        );

        test(
          'when the app asks for notes.txt\'s blame, '
          'then it has none: no lines and no commits.',
          () async {
            final blame = await blameOf('notes.txt');

            expect([blame?.lines, blame?.commits], [isEmpty, isEmpty]);
          },
        );

        test(
          'when the app asks for lib/sled.sled\'s blame by a hash that\'s no longer its text\'s, '
          'then there is none for it, so the app asks again by its new one.',
          () async {
            final blame = await endpoints.files.blame(
              asOwner(sessionBuilder),
              projectId,
              app,
              'lib/sled.sled',
              'f' * 64,
            );

            expect(blame, isNull);
          },
        );
      },
    );

    group(
      'Given app, whose notes.txt "docs: Add the notes" committed with a byte-order mark before its first line, standing as committed,',
      () {
        late String app;
        late int projectId;
        late String noted;

        setUpAll(() async {
          final world = await FilesWorld.start(sessionBuilder);
          RuddrServices.files = world.files;
          addTearDown(() => RuddrServices.files = null);
          app = await gitRepository();
          noted = await commitChanges(
            app,
            'docs: Add the notes',
            branch: 'main',
            at: '2026-11-25T08:00:00Z',
            files: {'notes.txt': '\ufeffSleds go downhill.\nThey stop.\n'},
          );
          projectId = world.projectOf(await world.chatIn(app));
        });

        test(
          'when the app asks for notes.txt\'s blame, '
          'then both its lines name that commit, none of them not committed yet.',
          () async {
            final file = await endpoints.files.file(
              asOwner(sessionBuilder),
              projectId,
              app,
              'notes.txt',
            );
            final blame = await endpoints.files.blame(
              asOwner(sessionBuilder),
              projectId,
              app,
              'notes.txt',
              file.hash!,
            );

            expect(
              [
                for (final place in blame!.lines)
                  (
                    blame.commits[place].sha,
                    blame.commits[place].uncommitted,
                  ),
              ],
              [(noted, false), (noted, false)],
            );
          },
        );
      },
    );

    group(
      'Given app, whose lib/sled.sled "chore: Lay the sled out" committed, Files reading git through one that holds an answer,',
      () {
        late String app;
        late int projectId;
        late HeldGit git;

        setUpAll(() async {
          git = await HeldGit.make();
          final world = await FilesWorld.start(
            sessionBuilder,
            git: git.git,
            gitEnvironment: git.environment,
          );
          RuddrServices.files = world.files;
          addTearDown(() => RuddrServices.files = null);
          app = await gitRepository();
          await commitChanges(
            app,
            'chore: Lay the sled out',
            branch: 'main',
            at: '2026-11-25T08:00:00Z',
            files: {'lib/sled.sled': 'fn brake() {\n  return 0\n}\n'},
          );
          projectId = world.projectOf(await world.chatIn(app));
        });

        group(
          'when the app asks lib/sled.sled\'s blame while git\'s answer is held, then its text,',
          () {
            late String heldCall;
            late FilesFile file;
            late bool blameCameFirst;

            setUpAll(() async {
              final hash = (await endpoints.files.file(
                asOwner(sessionBuilder),
                projectId,
                app,
                'lib/sled.sled',
              )).hash!;
              await git.holdAnswer('lib/sled.sled', command: 'blame');
              var blameCame = false;
              final blamed = endpoints.files
                  .blame(
                    asOwner(sessionBuilder),
                    projectId,
                    app,
                    'lib/sled.sled',
                    hash,
                  )
                  .whenComplete(() => blameCame = true);
              await until(
                () => git.held,
                what: 'git\'s answer for lib/sled.sled held',
              );
              heldCall = (await git.calls()).lastWhere(
                (call) => call.endsWith(' lib/sled.sled'),
              );
              file = await endpoints.files.file(
                asOwner(sessionBuilder),
                projectId,
                app,
                'lib/sled.sled',
              );
              blameCameFirst = blameCame;
              await git.release();
              await blamed;
            });

            test('then the answer held is git\'s blame of lib/sled.sled.', () {
              expect(heldCall.split(' '), contains('blame'));
            });

            test('then its text comes while the blame waits.', () {
              expect(
                [blameCameFirst, file.text],
                [false, 'fn brake() {\n  return 0\n}\n'],
              );
            });
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
