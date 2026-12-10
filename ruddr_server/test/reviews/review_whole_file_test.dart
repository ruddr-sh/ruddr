import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/languages/languages.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../languages/support/fake_languages.dart';
import '../team/support/team_support.dart';
import 'support/review_pulls.dart';
import 'support/review_repos.dart';
import 'support/sled_reviews.dart';

/// A review's file between two ends (S410; review.md, Round 5: one code
/// view): read whole at each end, its text and every line's colours, from
/// one read of each, for a chat's work, a commit and a PR alike; its list
/// first, each change's line counts with it, then the code of the file
/// you open alone (review.md, Code first). A unit's and a team's own are
/// in unit_team_review_test.dart. Sled is served by the tests' fake
/// server: a word before "(" is a function's, digits a number, any other
/// word a variable.
void main() {
  withServerpod('A file between two ends', (sessionBuilder, _) {
    /// The lines of [log] that ask the tokens of the document at [uri].
    List<String> tokensAsked(String log, String uri) => [
      for (final line in serverLines(log))
        if (line.startsWith('asked ') &&
            line.endsWith(' textDocument/semanticTokens/full $uri'))
          line,
    ];

    /// [tokens] of [lines], each as (line, start, length, kind).
    List<(int, int, int, ReviewTokenKind)> tokensOn(
      List<ReviewToken> tokens,
      Set<int> lines,
    ) => [
      for (final token in tokens)
        if (lines.contains(token.line))
          (token.line, token.start, token.length, token.kind),
    ];

    /// The lines [tokens] are on.
    Set<int> linesOf(List<ReviewToken> tokens) => {
      for (final token in tokens) token.line,
    };

    group(
      'Given the review of the branch "brake", whose commit "feat: Brake at 40" makes line 40 of lib/brakes.sled, of 45 lines, "brake(40)" rather than "line 40", '
      'and line 2 of lib/grip.sled, of 5 lines, "grip 2", sled served by the fake server, which writes each call on a document to its log,',
      () {
        late String log;
        late DecisionWorld world;
        late int pageId;
        late String repository;

        setUpAll(() async {
          final scratch = await Directory.systemTemp.createTemp('sled.');
          addTearDown(() => scratch.delete(recursive: true));
          log = '${scratch.path}/server.log';
          world = await DecisionWorld.start(
            sessionBuilder,
            languages: Languages([sledLanguage(log, logAsks: true)]),
          );
          (:pageId, :repository) = await branchReview(
            world,
            branch: 'brake',
            message: 'feat: Brake at 40',
            base: {
              'lib/brakes.sled': numberedLines(45),
              'lib/grip.sled': numberedLines(5),
            },
            head: {
              'lib/brakes.sled': numberedLines(
                45,
                replaced: {40: 'brake(40)'},
              ),
              'lib/grip.sled': numberedLines(5, replaced: {2: 'grip 2'}),
            },
          );
        });

        group('when the app opens it,', () {
          late ReviewView view;
          late List<String> asked;

          setUpAll(() async {
            view = (await world.reviewViewing(pageId)).first.view!;
            asked = [
              for (final line in serverLines(log))
                if (line.contains(' textDocument/semanticTokens/full ')) line,
            ];
          });

          test(
            'then its list holds lib/brakes.sled\'s change with its line counts, from line 37 at both ends, 7 lines at each, one removed and one added, and none of its lines.',
            () {
              final change = view.files
                  .singleWhere((file) => file.path == 'lib/brakes.sled')
                  .changes
                  .single;

              expect(
                (
                  change.oldStart,
                  change.oldCount,
                  change.newStart,
                  change.newCount,
                  change.removed,
                  change.added,
                  change.lines.length,
                ),
                (37, 7, 37, 7, 1, 1, 0),
              );
            },
          );

          test(
            'then its language\'s server was asked no file\'s tokens, its list coming first.',
            () {
              expect(asked, isEmpty);
            },
          );
        });

        group('when the app opens it and shows lib/brakes.sled,', () {
          late ReviewCode? code;
          late int brakesAsked;
          late int gripAsked;

          setUpAll(() async {
            await world.reviewViewing(pageId);
            code = await world.reviews.code(pageId, 'lib/brakes.sled');
            brakesAsked = tokensAsked(
              log,
              Uri.file('$repository/lib/brakes.sled').toString(),
            ).length;
            gripAsked = tokensAsked(
              log,
              Uri.file('$repository/lib/grip.sled').toString(),
            ).length;
          });

          test(
            'then its tokens at the head hold every line of it, those its folds hold, 1 to 36, 44 and 45, as well as its change\'s.',
            () {
              expect(linesOf(code!.newTokens), {
                for (var line = 1; line <= 45; line++) line,
              });
            },
          );

          test(
            'then folded line 36, context line 39 and edited line 40 all take their semantic colours from the file\'s server.',
            () {
              expect(tokensOn(code!.newTokens, {36, 39, 40}), [
                (36, 0, 4, ReviewTokenKind.variable),
                (36, 5, 2, ReviewTokenKind.number),
                (39, 0, 4, ReviewTokenKind.variable),
                (39, 5, 2, ReviewTokenKind.number),
                (40, 0, 5, ReviewTokenKind.method),
                (40, 6, 2, ReviewTokenKind.number),
              ]);
            },
          );

          test(
            'then its server read lib/brakes.sled\'s tokens at its head once, its folds\' and its change\'s in that one read.',
            () {
              expect(brakesAsked, 1);
            },
          );

          test(
            'then lib/grip.sled\'s tokens weren\'t read, the file you open read alone.',
            () {
              expect(gripAsked, 0);
            },
          );
        });
      },
    );

    group(
      'Given the review of the branch "brake", whose commits are "feat: Brake at 10", making line 10 of lib/brakes.sled, of 45 lines, "brake(10)", '
      'and then "fix: Brake at 40", making its line 40 "brake(40)", and "refactor: Reset line 40", making it "reset 40", sled served by the fake server,',
      () {
        late DecisionWorld world;
        late int pageId;
        late String atTen;
        late String atForty;

        setUpAll(() async {
          final scratch = await Directory.systemTemp.createTemp('sled.');
          addTearDown(() => scratch.delete(recursive: true));
          world = await DecisionWorld.start(
            sessionBuilder,
            languages: Languages([sledLanguage('${scratch.path}/server.log')]),
          );
          final repository = await gitRepository(name: 'sled');
          await commitChanges(
            repository,
            'chore: Lay the brakes out',
            branch: 'main',
            at: '2026-12-09T08:00:00Z',
            files: {'lib/brakes.sled': numberedLines(45)},
          );
          atTen = await commitChanges(
            repository,
            'feat: Brake at 10',
            branch: 'brake',
            at: '2026-12-09T09:00:00Z',
            files: {
              'lib/brakes.sled': numberedLines(45, replaced: {10: 'brake(10)'}),
            },
          );
          atForty = await commitChanges(
            repository,
            'fix: Brake at 40',
            branch: 'brake',
            at: '2026-12-09T10:00:00Z',
            files: {
              'lib/brakes.sled': numberedLines(
                45,
                replaced: {10: 'brake(10)', 40: 'brake(40)'},
              ),
            },
          );
          await commitChanges(
            repository,
            'refactor: Reset line 40',
            branch: 'brake',
            at: '2026-12-09T11:00:00Z',
            files: {
              'lib/brakes.sled': numberedLines(
                45,
                replaced: {10: 'brake(10)', 40: 'reset 40'},
              ),
            },
          );
          final chat = await world.coordinatorInRepository(repository);
          pageId = (await world.reviews.openForChat(chat.chatId)).id!;
        });

        group(
          'when the app opens "fix: Brake at 40"\'s lib/brakes.sled as History does, asking its code and its texts at both ends,',
          () {
            late ReviewCode? code;
            late Map<String, String> texts;
            late ReviewFile file;

            setUpAll(() async {
              await world.reviewViewing(pageId);
              file = (await world.reviews.commitDiff(
                pageId,
                atForty,
                path: 'lib/brakes.sled',
              )).files.single;
              code = await world.reviews.code(
                pageId,
                'lib/brakes.sled',
                commit: atForty,
              );
              texts = {
                for (final text in await world.reviews.texts(pageId, [
                  file.oldBlob!,
                  file.newBlob!,
                ], commit: atForty))
                  text.blob: text.text,
              };
            });

            test(
              'then its code is read at the commit\'s parent, "feat: Brake at 10", and at itself.',
              () {
                expect((code?.base, code?.head), (atTen, atForty));
              },
            );

            test(
              'then every line of it comes with its tokens at both ends, its unchanged lines as its changed one.',
              () {
                final every = {for (var line = 1; line <= 45; line++) line};

                expect(
                  [linesOf(code!.oldTokens), linesOf(code!.newTokens)],
                  [every, every],
                );
              },
            );

            test(
              'then line 10, which it didn\'t change, calls "brake" at both ends, and line 40 reads "line 40" at its parent and calls "brake" at itself.',
              () {
                expect(
                  [
                    tokensOn(code!.oldTokens, {10, 40}),
                    tokensOn(code!.newTokens, {10, 40}),
                  ],
                  [
                    [
                      (10, 0, 5, ReviewTokenKind.method),
                      (10, 6, 2, ReviewTokenKind.number),
                      (40, 0, 4, ReviewTokenKind.variable),
                      (40, 5, 2, ReviewTokenKind.number),
                    ],
                    [
                      (10, 0, 5, ReviewTokenKind.method),
                      (10, 6, 2, ReviewTokenKind.number),
                      (40, 0, 5, ReviewTokenKind.method),
                      (40, 6, 2, ReviewTokenKind.number),
                    ],
                  ],
                );
              },
            );

            test(
              'then its texts come at both ends, the parent\'s holding "brake(10)" and "line 40", the commit\'s "brake(10)" and "brake(40)".',
              () {
                expect(
                  [texts[file.oldBlob], texts[file.newBlob]],
                  [
                    numberedLines(45, replaced: {10: 'brake(10)'}),
                    numberedLines(
                      45,
                      replaced: {10: 'brake(10)', 40: 'brake(40)'},
                    ),
                  ],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given the review of the branch "brake", whose commit "fix: Brake and grip at 1" makes brakes.sled\'s one line "brake(1)" and grip.sled\'s "grip(1)", '
      'and git\'s calls noted, sled served by the fake server,',
      () {
        late HeldGit git;
        late DecisionWorld world;
        late int pageId;
        late String commit;

        setUpAll(() async {
          final scratch = await Directory.systemTemp.createTemp('sled.');
          addTearDown(() => scratch.delete(recursive: true));
          git = await HeldGit.make();
          world = await DecisionWorld.start(
            sessionBuilder,
            git: git.git,
            gitEnvironment: git.environment,
            languages: Languages([sledLanguage('${scratch.path}/server.log')]),
          );
          final repository = await gitRepository(name: 'sled');
          await commitChanges(
            repository,
            'chore: Lay the brakes and the grip out',
            branch: 'main',
            at: '2026-12-09T08:00:00Z',
            files: {'brakes.sled': 'line 1\n', 'grip.sled': 'line 1\n'},
          );
          commit = await commitChanges(
            repository,
            'fix: Brake and grip at 1',
            branch: 'brake',
            at: '2026-12-09T09:00:00Z',
            files: {'brakes.sled': 'brake(1)\n', 'grip.sled': 'grip(1)\n'},
          );
          final chat = await world.coordinatorInRepository(repository);
          pageId = (await world.reviews.openForChat(chat.chatId)).id!;
          await world.reviewViewing(pageId);
        });

        group(
          'when History lists that commit\'s files, then opens brakes.sled under it for its lines and asks its code,',
          () {
            late ReviewCommitDiff listed;
            late ReviewCommitDiff opened;
            late ReviewCode? code;
            late List<List<String>> patches;

            setUpAll(() async {
              final before = (await git.calls()).length;
              listed = await world.reviews.commitDiff(pageId, commit);
              opened = await world.reviews.commitDiff(
                pageId,
                commit,
                path: 'brakes.sled',
              );
              code = await world.reviews.code(
                pageId,
                'brakes.sled',
                commit: commit,
              );
              patches = [
                for (final call in (await git.calls()).skip(before))
                  if (call.split(' ') case final args
                      when args.contains('diff') &&
                          !args.contains('--raw') &&
                          !args.contains('--numstat'))
                    args,
              ];
            });

            test(
              'then its list has each file\'s change with its line counts, one line at each end, and none of its lines (review-r5 v2, Loading).',
              () {
                expect(
                  [
                    for (final file in listed.files)
                      for (final change in file.changes)
                        (
                          file.path,
                          change.oldStart,
                          change.oldCount,
                          change.newStart,
                          change.newCount,
                          change.lines.length,
                        ),
                  ],
                  [
                    ('brakes.sled', 1, 1, 1, 1, 0),
                    ('grip.sled', 1, 1, 1, 1, 0),
                  ],
                );
              },
            );

            test(
              'then brakes.sled comes with its lines, "line 1" removed and "brake(1)" added.',
              () {
                expect(
                  [
                    for (final change in opened.files.single.changes)
                      for (final line in change.lines) (line.kind, line.text),
                  ],
                  [
                    (ReviewLineKind.removed, 'line 1'),
                    (ReviewLineKind.added, 'brake(1)'),
                  ],
                );
              },
            );

            test(
              'then git read the commit\'s patch once, whole, for its list, its file\'s lines and its code reading none again.',
              () {
                expect(
                  [for (final args in patches) args.contains('--')],
                  [
                    false,
                  ],
                );
              },
            );

            test(
              'then its code calls "brake" with a number at the commit.',
              () {
                expect(tokensOn(code!.newTokens, {1}), [
                  (1, 0, 5, ReviewTokenKind.method),
                  (1, 6, 1, ReviewTokenKind.number),
                ]);
              },
            );
          },
        );
      },
    );

    group(
      'Given the review of the branch "brake", whose commit "refactor: Give the brakes their language" renames brakes.txt, "brake(1)", to brakes.sled, '
      'and sled served by the fake server,',
      () {
        late DecisionWorld world;
        late int pageId;
        late String commit;

        setUpAll(() async {
          final scratch = await Directory.systemTemp.createTemp('sled.');
          addTearDown(() => scratch.delete(recursive: true));
          world = await DecisionWorld.start(
            sessionBuilder,
            languages: Languages([sledLanguage('${scratch.path}/server.log')]),
          );
          final repository = await gitRepository(name: 'sled');
          await commitChanges(
            repository,
            'feat: Write the brakes',
            branch: 'main',
            at: '2026-12-09T08:00:00Z',
            files: {'brakes.txt': 'brake(1)\n'},
          );
          commit = await commitChanges(
            repository,
            'refactor: Give the brakes their language',
            branch: 'brake',
            at: '2026-12-09T09:00:00Z',
            moves: {'brakes.txt': 'brakes.sled'},
          );
          final chat = await world.coordinatorInRepository(repository);
          pageId = (await world.reviews.openForChat(chat.chatId)).id!;
          await world.reviewViewing(pageId);
        });

        test(
          'when History opens brakes.sled under that commit and asks its code, '
          'then it calls "brake" with a number at the commit, from its server, and has no colours at its parent, as brakes.txt.',
          () async {
            final code = await world.reviews.code(
              pageId,
              'brakes.sled',
              commit: commit,
            );

            expect(
              [
                tokensOn(code!.newTokens, {1}),
                code.oldTokens,
              ],
              [
                [
                  (1, 0, 5, ReviewTokenKind.method),
                  (1, 6, 1, ReviewTokenKind.number),
                ],
                isEmpty,
              ],
            );
          },
        );
      },
    );

    group(
      'Given the review of the branch "assets", whose commit "build: Rebuild the bundle" changes lines 2 and 21 of assets/bundle.js, of 24 lines, '
      'and its line 2 of 520,000 characters at each end, its patch past what a change shows whole,',
      () {
        const path = 'assets/bundle.js';
        late DecisionWorld world;
        late int pageId;
        late String commit;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder);
          final repository = await gitRepository(name: 'bundles');
          await commitChanges(
            repository,
            'feat: Add the bundle',
            branch: 'main',
            at: '2026-12-09T08:00:00Z',
            files: {
              path: numberedLines(24, replaced: {2: 'a' * 520000, 21: 'old'}),
            },
          );
          commit = await commitChanges(
            repository,
            'build: Rebuild the bundle',
            branch: 'assets',
            at: '2026-12-09T09:00:00Z',
            files: {
              path: numberedLines(24, replaced: {2: 'b' * 520000, 21: 'new'}),
            },
          );
          final chat = await world.coordinatorInRepository(repository);
          pageId = (await world.reviews.openForChat(chat.chatId)).id!;
          await world.reviewViewing(pageId);
        });

        group(
          'when History lists that commit\'s files, then opens assets/bundle.js under it, then asks for it again as its code does,',
          () {
            late ReviewFile listed;
            late ReviewFile opened;
            late ReviewFile again;

            setUpAll(() async {
              listed = (await world.reviews.commitDiff(
                pageId,
                commit,
              )).files.single;
              opened = (await world.reviews.commitDiff(
                pageId,
                commit,
                path: path,
              )).files.single;
              again = (await world.reviews.commitDiff(
                pageId,
                commit,
                path: path,
              )).files.single;
            });

            test(
              'then its list has it folded, one change with none of its lines.',
              () {
                expect(
                  (
                    listed.folded,
                    listed.changes.length,
                    listed.changes.first.lines.length,
                  ),
                  (true, 1, 0),
                );
              },
            );

            test(
              'then each time it opens, it\'s folded still, its one change the list\'s, with all 14 of its lines, from both its hunks.',
              () {
                expect(
                  [
                    for (final file in [opened, again])
                      (
                        file.folded,
                        file.changes.length,
                        file.changes.first.id,
                        file.changes.first.lines.length,
                      ),
                  ],
                  [
                    (true, 1, listed.changes.first.id, 14),
                    (true, 1, listed.changes.first.id, 14),
                  ],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given the review of the branch "brake", whose commit "docs: Keep the brakes as an example" moves brakes.sled, "brake(1)", to brakes.txt, '
      'and sled served by the fake server,',
      () {
        late DecisionWorld world;
        late int pageId;
        late String commit;

        setUpAll(() async {
          final scratch = await Directory.systemTemp.createTemp('sled.');
          addTearDown(() => scratch.delete(recursive: true));
          world = await DecisionWorld.start(
            sessionBuilder,
            languages: Languages([sledLanguage('${scratch.path}/server.log')]),
          );
          final repository = await gitRepository(name: 'sled');
          await commitChanges(
            repository,
            'feat: Write the brakes',
            branch: 'main',
            at: '2026-12-09T08:00:00Z',
            files: {'brakes.sled': 'brake(1)\n'},
          );
          commit = await commitChanges(
            repository,
            'docs: Keep the brakes as an example',
            branch: 'brake',
            at: '2026-12-09T09:00:00Z',
            moves: {'brakes.sled': 'brakes.txt'},
          );
          final chat = await world.coordinatorInRepository(repository);
          pageId = (await world.reviews.openForChat(chat.chatId)).id!;
          await world.reviewViewing(pageId);
        });

        test(
          'when History opens brakes.txt under that commit and asks its code, '
          'then it calls "brake" with a number at its parent, from its server, and has no colours at the commit, as plain text.',
          () async {
            final code = await world.reviews.code(
              pageId,
              'brakes.txt',
              commit: commit,
            );

            expect(
              [
                tokensOn(code!.oldTokens, {1}),
                code.newTokens,
              ],
              [
                [
                  (1, 0, 5, ReviewTokenKind.method),
                  (1, 6, 1, ReviewTokenKind.number),
                ],
                isEmpty,
              ],
            );
          },
        );
      },
    );

    group(
      'Given the review of the branch "brake", whose commit "chore: Drop the brakes schema" removes lib/brakes.proto, the last, and lib/brakes.pb.dart, with no generator\'s header,',
      () {
        late DecisionWorld world;
        late int pageId;
        late String commit;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder);
          final repository = await gitRepository(name: 'brakes');
          await commitChanges(
            repository,
            'feat: Add the brakes schema and its Dart',
            branch: 'main',
            at: '2026-12-09T08:00:00Z',
            files: {
              'lib/brakes.proto': 'message Brakes {}\n',
              'lib/brakes.pb.dart': 'class Brakes {}\n',
            },
          );
          commit = await commitChanges(
            repository,
            'chore: Drop the brakes schema',
            branch: 'brake',
            at: '2026-12-09T09:00:00Z',
            files: {'lib/brakes.proto': null, 'lib/brakes.pb.dart': null},
          );
          final chat = await world.coordinatorInRepository(repository);
          pageId = (await world.reviews.openForChat(chat.chatId)).id!;
          await world.reviewViewing(pageId);
        });

        test(
          'when History lists that commit\'s files, then opens lib/brakes.pb.dart under it, '
          'then both tell lib/brakes.pb.dart as generated code.',
          () async {
            final listed = await world.reviews.commitDiff(pageId, commit);
            final opened = await world.reviews.commitDiff(
              pageId,
              commit,
              path: 'lib/brakes.pb.dart',
            );

            expect(
              [
                listed.files
                    .singleWhere((file) => file.path == 'lib/brakes.pb.dart')
                    .generated,
                opened.files.single.generated,
              ],
              [true, true],
            );
          },
        );
      },
    );

    group(
      'Given the review of the PR acme/brakes#7, its branch "pads", whose commit makes line 40 of lib/brakes.sled, of 45 lines, "brake(40)", '
      'and the review read in Ruddr\'s own clone of the repository, sled served by the fake server, a device following it,',
      () {
        late DecisionWorld world;
        late int pageId;

        setUpAll(() async {
          final scratch = await Directory.systemTemp.createTemp('sled.');
          addTearDown(() => scratch.delete(recursive: true));
          final repository = await gitRepository(name: 'brakes');
          await commitChanges(
            repository,
            'chore: Lay the brakes out',
            branch: 'main',
            at: '2026-12-09T08:00:00Z',
            files: {'lib/brakes.sled': numberedLines(45)},
          );
          await commitChanges(
            repository,
            'feat: Brake at 40',
            branch: 'pads',
            at: '2026-12-09T09:00:00Z',
            files: {
              'lib/brakes.sled': numberedLines(45, replaced: {40: 'brake(40)'}),
            },
          );
          (world, pageId) = await openPull(
            sessionBuilder,
            repository,
            number: 7,
            languages: Languages([sledLanguage('${scratch.path}/server.log')]),
          );
        });

        group(
          'when the app opens the review and shows lib/brakes.sled with its base read for a tip,',
          () {
            late ReviewView view;
            late ReviewCode? code;

            setUpAll(() async {
              view = (await world.reviewViewing(pageId)).first.view!;
              await world.reviews.hover(
                pageId,
                'lib/brakes.sled',
                ReviewSide.base,
                1,
                1,
              );
              code = await world.reviews.code(pageId, 'lib/brakes.sled');
            });

            test(
              'then the PR list has its change\'s counts before its lines.',
              () {
                final change = view.files.single.changes.single;

                expect(
                  (
                    change.oldStart,
                    change.oldCount,
                    change.newStart,
                    change.newCount,
                  ),
                  (37, 7, 37, 7),
                );
                expect(change.lines, isEmpty);
              },
            );

            test(
              'then its code is read at the PR\'s base and its head.',
              () {
                expect((code?.base, code?.head), (view.base, view.head));
              },
            );

            test(
              'then every line of it comes with its tokens at both ends, line 40 reading "line 40" at its base and calling "brake" at its head.',
              () {
                expect(
                  [
                    linesOf(code!.oldTokens).length,
                    linesOf(code!.newTokens).length,
                    tokensOn(code!.oldTokens, {40}),
                    tokensOn(code!.newTokens, {40}),
                  ],
                  [
                    45,
                    45,
                    [
                      (40, 0, 4, ReviewTokenKind.variable),
                      (40, 5, 2, ReviewTokenKind.number),
                    ],
                    [
                      (40, 0, 5, ReviewTokenKind.method),
                      (40, 6, 2, ReviewTokenKind.number),
                    ],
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
