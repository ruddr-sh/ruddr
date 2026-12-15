import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/languages/languages.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../languages/support/fake_languages.dart';
import '../team/support/team_support.dart';
import 'support/review_repos.dart';
import 'support/sled_reviews.dart';
import '../support/sessions.dart';

/// A commit's file as History opens it, its blame and its hovers read at
/// that commit, as its code is (S440; review.md, Commits, rule 3; S410):
/// its blame at the commit itself, a hover at its first parent for a
/// removed line and at itself for the rest, its file generated code or
/// not as that commit's diff lists it, which a hover lists no more once
/// History listed it, and a blame git refused read again; asked with no
/// commit, as an app before S440 asks, both read at the review's ends, as
/// before. Sled
/// is served by the tests' fake server: a hover on a word that a `fn`
/// declares says that declaration.
void main() {
  withServerpod('A commit\'s blame and hovers', (sessionBuilder, endpoints) {
    /// lib/sled.sled on main: brake, from line 1 to 3, then glide and
    /// coast, from line 4 to 9, which no commit changes, so git reads its
    /// move as one.
    const sledOnMain =
        'fn brake(speed) {\n'
        '  return 0\n'
        '}\n'
        'fn glide(speed) {\n'
        '  return speed\n'
        '}\n'
        'fn coast(speed) {\n'
        '  return speed\n'
        '}\n';

    /// lib/sled.sled after "feat: Stop the sled": [sledOnMain], then stop,
    /// from line 10 to 12, which calls brake on line 11.
    const sledOnStop =
        '${sledOnMain}fn stop() {\n'
        '  brake(1)\n'
        '}\n';

    /// lib/sleigh.sled after "refactor: Call brake slow": [sledOnStop], its
    /// brake renamed slow on lines 1 and 11.
    final sleighOnSlow = sledOnStop.replaceAll('brake', 'slow');

    /// The sha of the commit [blame] names for each of its lines.
    List<String> shasOf(ReviewBlame blame) => [
      for (final place in blame.lines) blame.commits[place].sha,
    ];

    group(
      'Given the review of the branch "stop", lib/sled.sled\'s brake laid out on main by "chore: Lay the sled out", "feat: Stop the sled" adding stop, which calls brake on its line 11, '
      'and "refactor: Call brake slow" moving it to lib/sleigh.sled and renaming brake slow on its lines 1 and 11, sled served by the fake server, and git\'s commands traced,',
      () {
        late File trace;
        late int pageId;
        late String laid;
        late String stopped;
        late String slowed;

        setUpAll(() async {
          final scratch = await Directory.systemTemp.createTemp('sled.');
          addTearDown(() => scratch.delete(recursive: true));
          trace = File('${scratch.path}/git.trace');
          final world = await DecisionWorld.start(
            sessionBuilder,
            languages: Languages([
              sledLanguage('${scratch.path}/server.log'),
            ]),
            gitEnvironment: {'GIT_TRACE': trace.path},
          );
          RuddrServices.decisions = world.decisions;
          addTearDown(() => RuddrServices.decisions = null);
          final repository = await gitRepository(name: 'sled');
          laid = await commitChanges(
            repository,
            'chore: Lay the sled out',
            branch: 'main',
            at: '2026-12-12T08:00:00Z',
            files: {'lib/sled.sled': sledOnMain},
          );
          stopped = await commitChanges(
            repository,
            'feat: Stop the sled',
            branch: 'stop',
            at: '2026-12-12T09:00:00Z',
            files: {'lib/sled.sled': sledOnStop},
          );
          slowed = await commitChanges(
            repository,
            'refactor: Call brake slow',
            branch: 'stop',
            at: '2026-12-12T10:00:00Z',
            moves: {'lib/sled.sled': 'lib/sleigh.sled'},
            files: {'lib/sleigh.sled': sleighOnSlow},
          );
          final chat = await world.coordinatorInRepository(repository);
          pageId = (await world.reviews.openForChat(chat.chatId)).id!;
          await followedThrough(endpoints, sessionBuilder, pageId);
        });

        group(
          'when History asks lib/sled.sled\'s blame at "feat: Stop the sled",',
          () {
            late ReviewBlame? blame;

            setUpAll(() async {
              blame = await endpoints.reviews.blame(
                asOwner(sessionBuilder),
                pageId,
                'lib/sled.sled',
                commit: stopped,
              );
            });

            test(
              'then its lines 1 to 9 name main\'s commit, line 1 too, which "refactor: Call brake slow" rewrote after, and its lines 10 to 12 "feat: Stop the sled", line 11 too.',
              () {
                expect(shasOf(blame!), [
                  for (var line = 1; line <= 9; line++) laid,
                  for (var line = 10; line <= 12; line++) stopped,
                ]);
              },
            );

            test('then it was blamed at "feat: Stop the sled".', () {
              expect(blame!.head, stopped);
            });
          },
        );

        group(
          'when History asks lib/sleigh.sled\'s blame at "refactor: Call brake slow" twice,',
          () {
            late List<ReviewBlame?> blames;
            late int blamed;

            setUpAll(() async {
              int blamesRun() => trace
                  .readAsLinesSync()
                  .where(
                    (line) =>
                        line.contains('trace: built-in: git blame ') &&
                        line.contains(' $slowed ') &&
                        line.contains('lib/sleigh.sled'),
                  )
                  .length;
              final before = trace.existsSync() ? blamesRun() : 0;
              blames = [
                for (var ask = 1; ask <= 2; ask++)
                  await endpoints.reviews.blame(
                    asOwner(sessionBuilder),
                    pageId,
                    'lib/sleigh.sled',
                    commit: slowed,
                  ),
              ];
              blamed = blamesRun() - before;
            });

            test(
              'then both name its commit on lines 1 and 11, main\'s on lines 2 to 9, and "feat: Stop the sled"\'s on lines 10 and 12.',
              () {
                final lines = [
                  slowed,
                  for (var line = 2; line <= 9; line++) laid,
                  stopped,
                  slowed,
                  stopped,
                ];

                expect(
                  [shasOf(blames[0]!), shasOf(blames[1]!)],
                  [
                    lines,
                    lines,
                  ],
                );
              },
            );

            test('then git blamed it once, the second read from memory.', () {
              expect(blamed, 1);
            });
          },
        );

        test(
          'when a device asks lib/sled.sled\'s blame with no commit, as an app before S440 asks, '
          'then it\'s blamed at the review\'s head, which holds no lib/sled.sled, and has no lines.',
          () async {
            final blame = await endpoints.reviews.blame(
              asOwner(sessionBuilder),
              pageId,
              'lib/sled.sled',
            );

            expect([blame!.head, blame.lines], [slowed, isEmpty]);
          },
        );

        test(
          'when History asks a hover on line 11\'s "brake" of lib/sled.sled at "feat: Stop the sled", '
          'then it says brake\'s declaration, read at that commit.',
          () async {
            final tip = await endpoints.reviews.hover(
              asOwner(sessionBuilder),
              pageId,
              'lib/sled.sled',
              ReviewSide.head,
              11,
              2,
              commit: stopped,
            );

            expect(tip, '```sled\nfn brake\n```');
          },
        );

        test(
          'when History asks a hover on the removed line 11\'s "brake" of lib/sleigh.sled at "refactor: Call brake slow", '
          'then it says brake\'s declaration, read at its parent, "feat: Stop the sled", where the file was lib/sled.sled.',
          () async {
            final tip = await endpoints.reviews.hover(
              asOwner(sessionBuilder),
              pageId,
              'lib/sleigh.sled',
              ReviewSide.base,
              11,
              2,
              commit: slowed,
            );

            expect(tip, '```sled\nfn brake\n```');
          },
        );

        test(
          'when a device asks a hover on line 11 of lib/sleigh.sled at the review\'s head with no commit, as an app before S440 asks, '
          'then it says slow\'s declaration, read at the review\'s head.',
          () async {
            final tip = await endpoints.reviews.hover(
              asOwner(sessionBuilder),
              pageId,
              'lib/sleigh.sled',
              ReviewSide.head,
              11,
              2,
            );

            expect(tip, '```sled\nfn slow\n```');
          },
        );

        group(
          'when History opens lib/sleigh.sled under "refactor: Call brake slow", listing the commit\'s files and asking its code, '
          'then asks a hover on its removed line 11\'s "brake" twice,',
          () {
            late List<String?> tips;
            late int listings;

            setUpAll(() async {
              await endpoints.reviews.commitDiff(
                asOwner(sessionBuilder),
                pageId,
                slowed,
              );
              await endpoints.reviews.code(
                asOwner(sessionBuilder),
                pageId,
                'lib/sleigh.sled',
                commit: slowed,
              );
              int listed() => trace
                  .readAsLinesSync()
                  .where(
                    (line) =>
                        line.contains('trace: built-in: git diff ') &&
                        line.contains('--numstat') &&
                        line.contains(slowed),
                  )
                  .length;
              final before = listed();
              tips = [
                for (var ask = 1; ask <= 2; ask++)
                  await endpoints.reviews.hover(
                    asOwner(sessionBuilder),
                    pageId,
                    'lib/sleigh.sled',
                    ReviewSide.base,
                    11,
                    2,
                    commit: slowed,
                  ),
              ];
              listings = listed() - before;
            });

            test(
              'then both say brake\'s declaration, read at its parent.',
              () {
                expect(tips, [
                  '```sled\nfn brake\n```',
                  '```sled\nfn brake\n```',
                ]);
              },
            );

            test(
              'then git lists none of the commit\'s files again, as History\'s list read them (review.md, Round 5, Loading).',
              () {
                expect(listings, 0);
              },
            );
          },
        );
      },
    );

    group(
      'Given the review of the branch "gen", lib/sled.sled\'s stop calling brake on its line 5, "fix: Return 2 by hand" changing brake, '
      'and "chore: Generate the sled" writing the generator\'s header atop the file, so the review sets it apart as generated code, sled served by the fake server,',
      () {
        late int pageId;
        late String byHand;

        setUpAll(() async {
          final scratch = await Directory.systemTemp.createTemp('sled.');
          addTearDown(() => scratch.delete(recursive: true));
          final world = await DecisionWorld.start(
            sessionBuilder,
            languages: Languages([
              sledLanguage('${scratch.path}/server.log'),
            ]),
          );
          RuddrServices.decisions = world.decisions;
          addTearDown(() => RuddrServices.decisions = null);
          String sled(String returns) =>
              'fn brake(speed) {\n'
              '  return $returns\n'
              '}\n'
              'fn stop() {\n'
              '  brake(1)\n'
              '}\n';
          final repository = await gitRepository(name: 'sled');
          await commitChanges(
            repository,
            'chore: Lay the sled out',
            branch: 'main',
            at: '2026-12-12T08:00:00Z',
            files: {'lib/sled.sled': sled('1')},
          );
          byHand = await commitChanges(
            repository,
            'fix: Return 2 by hand',
            branch: 'gen',
            at: '2026-12-12T09:00:00Z',
            files: {'lib/sled.sled': sled('2')},
          );
          await commitChanges(
            repository,
            'chore: Generate the sled',
            branch: 'gen',
            at: '2026-12-12T10:00:00Z',
            files: {
              'lib/sled.sled':
                  '// AUTOMATICALLY GENERATED CODE DO NOT MODIFY\n${sled('2')}',
            },
          );
          final chat = await world.coordinatorInRepository(repository);
          pageId = (await world.reviews.openForChat(chat.chatId)).id!;
          await followedThrough(endpoints, sessionBuilder, pageId);
        });

        test(
          'when History asks a hover on line 5\'s "brake" of lib/sled.sled at "fix: Return 2 by hand", '
          'then it says brake\'s declaration, the file written by hand at that commit.',
          () async {
            final tip = await endpoints.reviews.hover(
              asOwner(sessionBuilder),
              pageId,
              'lib/sled.sled',
              ReviewSide.head,
              5,
              2,
              commit: byHand,
            );

            expect(tip, '```sled\nfn brake\n```');
          },
        );

        test(
          'when a device asks a hover on line 6\'s "brake" of lib/sled.sled at the review\'s head with no commit, '
          'then it says none, as for any generated file.',
          () async {
            final tip = await endpoints.reviews.hover(
              asOwner(sessionBuilder),
              pageId,
              'lib/sled.sled',
              ReviewSide.head,
              6,
              2,
            );

            expect(tip, isNull);
          },
        );
      },
    );

    group(
      'Given the review of the branch "stop", whose commit "feat: Stop the sled" adds stop to lib/sled.sled after main\'s brake, its repository\'s blame told to skip the revisions a file lists that isn\'t written yet, '
      'and lib/sled.sled\'s blame at that commit asked once, which git refused,',
      () {
        late File skipped;
        late int pageId;
        late String laid;
        late String stopped;
        late ReviewBlame? refused;

        setUpAll(() async {
          final scratch = await Directory.systemTemp.createTemp('sled.');
          addTearDown(() => scratch.delete(recursive: true));
          skipped = File('${scratch.path}/ignored-revs');
          final world = await DecisionWorld.start(sessionBuilder);
          RuddrServices.decisions = world.decisions;
          addTearDown(() => RuddrServices.decisions = null);
          final repository = await gitRepository(name: 'sled');
          laid = await commitChanges(
            repository,
            'chore: Lay the sled out',
            branch: 'main',
            at: '2026-12-12T08:00:00Z',
            files: {'lib/sled.sled': 'fn brake(speed) {\n  return 0\n}\n'},
          );
          stopped = await commitChanges(
            repository,
            'feat: Stop the sled',
            branch: 'stop',
            at: '2026-12-12T09:00:00Z',
            files: {
              'lib/sled.sled':
                  'fn brake(speed) {\n  return 0\n}\n'
                  'fn stop() {\n  brake(1)\n}\n',
            },
          );
          await gitIn(repository, [
            'config',
            'blame.ignoreRevsFile',
            skipped.path,
          ]);
          final chat = await world.coordinatorInRepository(repository);
          pageId = (await world.reviews.openForChat(chat.chatId)).id!;
          refused = await endpoints.reviews.blame(
            asOwner(sessionBuilder),
            pageId,
            'lib/sled.sled',
            commit: stopped,
          );
        });

        group(
          'when the file it lists is written, empty, and History asks that blame again,',
          () {
            late ReviewBlame? blame;

            setUpAll(() async {
              await skipped.writeAsString('');
              blame = await endpoints.reviews.blame(
                asOwner(sessionBuilder),
                pageId,
                'lib/sled.sled',
                commit: stopped,
              );
            });

            test(
              'then the refused one had no lines, and this one names main\'s commit on lines 1 to 3 and "feat: Stop the sled" on lines 4 to 6.',
              () {
                expect(
                  [shasOf(refused!), shasOf(blame!)],
                  [
                    <String>[],
                    [laid, laid, laid, stopped, stopped, stopped],
                  ],
                );
              },
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
