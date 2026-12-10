import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/languages/languages.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../languages/support/fake_languages.dart';
import '../team/support/team_support.dart';
import 'support/review_repos.dart';
import 'support/work_records.dart';

/// A review's code (S116; review.md, Built in Ruddr; SPEC §27, D15): each
/// file's tokens at both ends, as the app's highlight kinds, and each
/// change's enclosing symbol, from its language's server, through the
/// abstract LSP; definition and hover asked per position. Here the
/// language is sled, served by the tests' fake server.
void main() {
  withServerpod('A review\'s code', (sessionBuilder, _) {
    /// lib/sled.sled: "brake" calls "slow", which returns [returned].
    String sledReturning(String returned) =>
        'fn brake(speed) {\n'
        '  return slow(speed)\n'
        '}\n'
        'fn slow(grip) {\n'
        '  return $returned\n'
        '}\n';

    group(
      'Given the review of the branch "bleed", whose commit "feat: Bleed the brakes" makes "slow" in lib/sled.sled return "bled" rather than 1, and adds a line to README.md, sled served by the fake server,',
      () {
        late Directory scratch;
        late DecisionWorld world;
        late int pageId;

        setUp(() async {
          scratch = await Directory.systemTemp.createTemp('sled.');
          addTearDown(() => scratch.delete(recursive: true));
          world = await DecisionWorld.start(
            sessionBuilder,
            languages: Languages([sledLanguage('${scratch.path}/server.log')]),
          );
          final repository = await gitRepository(name: 'sled');
          await commitChanges(
            repository,
            'chore: Lay the sled out',
            branch: 'main',
            at: '2026-11-15T08:00:00Z',
            files: {
              'lib/sled.sled': sledReturning('1'),
              'README.md': 'Sled\n',
            },
          );
          await commitChanges(
            repository,
            'feat: Bleed the brakes',
            branch: 'bleed',
            at: '2026-11-15T09:00:00Z',
            files: {
              'lib/sled.sled': sledReturning('"bled"'),
              'README.md': 'Sled\nIt bleeds.\n',
            },
          );
          final first = await world.coordinatorInRepository(repository);
          pageId = (await world.reviews.openForChat(first.chatId)).id!;
        });

        group('when the app reads it, and shows lib/sled.sled and README.md,', () {
          late ReviewView view;
          late List<ReviewCode> codes;

          setUp(() async {
            final events = await world.reviewViewing(pageId);
            view = events.first.view!;
            codes = [
              for (final path in ['lib/sled.sled', 'README.md'])
                ?await world.reviews.code(pageId, path),
            ];
          });

          test(
            'then lib/sled.sled\'s code alone comes, at the review\'s base and head, README.md having no language.',
            () {
              expect(
                [for (final code in codes) (code.path, code.base, code.head)],
                [('lib/sled.sled', view.base, view.head)],
              );
            },
          );

          test(
            'then its changed line\'s tokens come at the head, by its number there, as the app\'s highlight kinds, and none at its base, not written yet.',
            () {
              final code = codes.single;

              expect(
                [
                  [
                    for (final token in code.oldTokens)
                      if (token.line == 5)
                        (token.start, token.length, token.kind),
                  ],
                  [
                    for (final token in code.newTokens)
                      if (token.line == 5)
                        (token.start, token.length, token.kind),
                  ],
                ],
                [
                  <(int, int, ReviewTokenKind)>[],
                  [
                    (2, 6, ReviewTokenKind.keyword),
                    (9, 6, ReviewTokenKind.string),
                  ],
                ],
              );
            },
          );

          test(
            'then its tokens at the head are of every line of it, "brake"\'s first line too, which no change shows (review-r5 v2).',
            () {
              final code = codes.single;

              expect(
                {for (final token in code.newTokens) token.line},
                {
                  1,
                  2,
                  4,
                  5,
                },
              );
            },
          );

          test('then the base has no tokens before its folder is written.', () {
            expect(codes.single.oldTokens, isEmpty);
          });

          test('then its change\'s enclosing symbol is "slow".', () {
            final change = view.files
                .singleWhere((file) => file.path == 'lib/sled.sled')
                .changes
                .single;

            expect(codes.single.symbols, {change.id: 'slow'});
          });
        });

        test(
          'when a hover on "slow" is asked at its base, which writes its base\'s folder, and the app shows lib/sled.sled, '
          'then its changed line\'s tokens come at its base too, its number there.',
          () async {
            await world.reviews.hover(
              pageId,
              'lib/sled.sled',
              ReviewSide.base,
              4,
              3,
            );

            final code = (await world.reviews.code(pageId, 'lib/sled.sled'))!;

            expect(
              [
                for (final token in code.oldTokens)
                  if (token.line == 5) (token.start, token.length, token.kind),
              ],
              [(2, 6, ReviewTokenKind.keyword), (9, 1, ReviewTokenKind.number)],
            );
          },
        );

        test(
          'when the app asks where "slow", called in "brake" at the head, is defined, '
          'then it is "slow"\'s name in lib/sled.sled at the head, with its line.',
          () async {
            final places = await world.reviews.definition(
              pageId,
              'lib/sled.sled',
              ReviewSide.head,
              2,
              10,
            );

            expect(
              [
                for (final place in places)
                  (
                    place.path,
                    place.side,
                    place.line,
                    place.start,
                    place.length,
                    place.text,
                  ),
              ],
              [
                (
                  'lib/sled.sled',
                  ReviewSide.head,
                  4,
                  3,
                  4,
                  'fn slow(grip) {',
                ),
              ],
            );
          },
        );

        test(
          'when the app asks where "slow", called in "brake" at the base, is defined, '
          'then it is "slow"\'s name in lib/sled.sled at the base.',
          () async {
            final places = await world.reviews.definition(
              pageId,
              'lib/sled.sled',
              ReviewSide.base,
              2,
              10,
            );

            expect(
              [
                for (final place in places)
                  (place.path, place.side, place.line, place.start),
              ],
              [('lib/sled.sled', ReviewSide.base, 4, 3)],
            );
          },
        );

        test(
          'when the app asks for a hover on "slow"\'s call at the head, '
          'then it is the server\'s Markdown.',
          () async {
            final hover = await world.reviews.hover(
              pageId,
              'lib/sled.sled',
              ReviewSide.head,
              2,
              10,
            );

            expect(hover, '```sled\nfn slow\n```');
          },
        );

        test(
          'when the app asks where something in README.md is defined, '
          'then nothing is, as it has no language.',
          () async {
            final places = await world.reviews.definition(
              pageId,
              'README.md',
              ReviewSide.head,
              2,
              3,
            );

            expect(places, isEmpty);
          },
        );
      },
    );

    group(
      'Given the review of the branch "flip", whose first commit makes "slow" in lib/sled.sled return "first" rather than 1, and its second 2, sled served by the fake server, logging what it\'s asked, a device following it showing lib/sled.sled, its code read,',
      () {
        late DecisionWorld world;
        late String repository;
        late String first;
        late int pageId;
        late List<ReviewEvent> following;
        late String log;

        setUpAll(() async {
          final scratch = await Directory.systemTemp.createTemp('sled.');
          addTearDown(() => scratch.delete(recursive: true));
          log = '${scratch.path}/server.log';
          world = await DecisionWorld.start(
            sessionBuilder,
            languages: Languages([sledLanguage(log, logAsks: true)]),
          );
          repository = await gitRepository(name: 'sled');
          String slowReturning(String returned) =>
              'fn slow(grip) {\n  return $returned\n}\n';
          await commitChanges(
            repository,
            'chore: Lay the sled out',
            branch: 'main',
            at: '2026-11-15T08:00:00Z',
            files: {'lib/sled.sled': slowReturning('1')},
          );
          first = await commitChanges(
            repository,
            'feat: Say first',
            branch: 'flip',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/sled.sled': slowReturning('"first"')},
          );
          await commitChanges(
            repository,
            'feat: Say 2',
            branch: 'flip',
            at: '2026-11-15T10:00:00Z',
            files: {'lib/sled.sled': slowReturning('2')},
          );
          final coordinator = await world.coordinatorInRepository(repository);
          pageId = (await world.reviews.openForChat(coordinator.chatId)).id!;
          following = await world.reviewViewing(pageId);
          await world.reviews.code(pageId, 'lib/sled.sled');
        });

        /// How many times the fake server was asked for a document's tokens.
        int tokensAsked() => [
          for (final line in serverLines(log))
            if (line.contains(' textDocument/semanticTokens/full ')) line,
        ].length;

        group(
          'when main takes its first commit, the review read again from it, a hover on "slow" asked at the new base, which writes its folder, the device shows lib/sled.sled again, and a second device then shows it too,',
          () {
            late ReviewView moved;
            late ReviewCode shown;
            late ReviewCode again;
            late ReviewView opened;
            late int asked;

            setUpAll(() async {
              await gitIn(repository, ['branch', '-f', 'main', first]);
              await until(
                () => following.any(
                  (event) =>
                      event.kind == ReviewEventKind.head &&
                      event.view!.base == first,
                ),
                within: const Duration(seconds: 30),
              );
              moved = following
                  .firstWhere((event) => event.kind == ReviewEventKind.head)
                  .view!;
              await world.reviews.hover(
                pageId,
                'lib/sled.sled',
                ReviewSide.base,
                1,
                3,
              );
              shown = (await world.reviews.code(pageId, 'lib/sled.sled'))!;
              asked = tokensAsked();
              final second = await world.reviewViewing(pageId);
              opened = second.first.view!;
              again = (await world.reviews.code(
                second.first.view!.pageId,
                'lib/sled.sled',
              ))!;
            });

            test(
              'then its code is read at the new base, its line 2 returning "first", a string, and its change\'s symbol by the change\'s id now.',
              () {
                expect(
                  [
                    shown.base,
                    [
                      for (final token in shown.oldTokens)
                        if (token.line == 2)
                          (token.start, token.length, token.kind),
                    ],
                    shown.symbols,
                  ],
                  [
                    first,
                    [
                      (2, 6, ReviewTokenKind.keyword),
                      (9, 7, ReviewTokenKind.string),
                    ],
                    {moved.files.single.changes.single.id: 'slow'},
                  ],
                );
              },
            );

            test(
              'then the second device is given the same code from memory, its server asked for no tokens more.',
              () {
                expect(
                  [opened.base, again.toJson(), tokensAsked()],
                  [first, shown.toJson(), asked],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given the review of the branch "pads", whose commit makes "slow" in lib/b.sled return 2 and "brake" in lib/a.sled return 0, sled served by the fake server, logging what it\'s asked, a device following it showing lib/a.sled, its code read,',
      () {
        late DecisionWorld world;
        late String repository;
        late int pageId;
        late List<ReviewEvent> following;
        late String log;

        setUp(() async {
          final scratch = await Directory.systemTemp.createTemp('sled.');
          addTearDown(() => scratch.delete(recursive: true));
          log = '${scratch.path}/server.log';
          world = await DecisionWorld.start(
            sessionBuilder,
            languages: Languages([sledLanguage(log, logAsks: true)]),
          );
          repository = await gitRepository(name: 'sled');
          await commitChanges(
            repository,
            'chore: Lay the sled out',
            branch: 'main',
            at: '2026-11-15T08:00:00Z',
            files: {
              'lib/a.sled': 'fn brake(speed) {\n  return slow(speed)\n}\n',
              'lib/b.sled': 'fn slow(grip) {\n  return 1\n}\n',
            },
          );
          await commitChanges(
            repository,
            'feat: Fit the pads',
            branch: 'pads',
            at: '2026-11-15T09:00:00Z',
            files: {
              'lib/a.sled': 'fn brake(speed) {\n  return 0\n}\n',
              'lib/b.sled': 'fn slow(grip) {\n  return 2\n}\n',
            },
          );
          final coordinator = await world.coordinatorInRepository(repository);
          pageId = (await world.reviews.openForChat(coordinator.chatId)).id!;
          following = await world.reviewViewing(pageId);
          await world.reviews.code(pageId, 'lib/a.sled');
        });

        /// How many times the fake server was asked for lib/a.sled's tokens.
        int aTokensAsked() => [
          for (final line in serverLines(log))
            if (line.contains(' textDocument/semanticTokens/full ') &&
                line.endsWith('/lib/a.sled'))
              line,
        ].length;

        test(
          'when the device shows lib/a.sled again, '
          'then its code comes from memory, its server asked for its tokens once.',
          () async {
            await world.reviews.code(pageId, 'lib/a.sled');

            expect(aTokensAsked(), 1);
          },
        );

        test(
          'when a commit making "slow" return 3, in lib/b.sled alone, lands, the review reads it, and the device shows lib/a.sled again, '
          'then its server is asked for its tokens again, its folder having moved, its blob not.',
          () async {
            final moved = await commitChanges(
              repository,
              'feat: Bite harder',
              branch: 'pads',
              at: '2026-11-15T10:00:00Z',
              files: {'lib/b.sled': 'fn slow(grip) {\n  return 3\n}\n'},
            );
            await until(
              () => following.any(
                (event) =>
                    event.kind == ReviewEventKind.head &&
                    event.view!.head == moved,
              ),
              within: const Duration(seconds: 30),
            );
            await world.reviews.code(pageId, 'lib/a.sled');

            expect(aTokensAsked(), 2);
          },
        );
      },
    );

    group(
      'Given the review of a chat\'s work over two folders, app on the branch "picker" adding lib/picker.sled, and its worktree app-sled on "sled" adding lib/sled.sled, sled served by the fake server, logging what it\'s asked, a device following it, both files\' code read (S161),',
      () {
        late DecisionWorld world;
        late String app;
        late int pageId;
        late List<ReviewEvent> following;
        late String log;

        /// How many times the fake server was asked for lib/sled.sled's
        /// tokens.
        int sledTokensAsked() => [
          for (final line in serverLines(log))
            if (line.contains(' textDocument/semanticTokens/full ') &&
                line.endsWith('/lib/sled.sled'))
              line,
        ].length;

        setUp(() async {
          final scratch = await Directory.systemTemp.createTemp('sled.');
          addTearDown(() => scratch.delete(recursive: true));
          log = '${scratch.path}/server.log';
          world = await DecisionWorld.start(
            sessionBuilder,
            languages: Languages([sledLanguage(log, logAsks: true)]),
          );
          app = await gitRepository(name: 'app');
          final sled = '${Directory(app).parent.path}/app-sled';
          await commitChanges(
            app,
            'feat: Add the picker',
            branch: 'picker',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/picker.sled': 'fn pick() {\n  return 1\n}\n'},
          );
          await gitIn(app, [
            'worktree',
            'add',
            '-q',
            '-b',
            'sled',
            sled,
            'main',
          ]);
          await commitChanges(
            sled,
            'feat: Add the sled',
            branch: 'sled',
            at: '2026-11-15T09:30:00Z',
            files: {'lib/sled.sled': 'fn slow() {\n  return 2\n}\n'},
          );
          final coordinator = await world.coordinatorInRepository(app);
          await world.recordFor(coordinator, [
            claudeWrite(
              '$app/lib/picker.sled',
              cwd: app,
              at: DateTime.utc(2026, 11, 15, 8, 50),
            ),
            claudeWrite(
              '$sled/lib/sled.sled',
              cwd: app,
              at: DateTime.utc(2026, 11, 15, 9, 20),
            ),
          ], session: 'two-folders');
          pageId = (await world.reviews.openForChat(coordinator.chatId)).id!;
          following = await world.reviewViewing(pageId);
          await world.reviews.code(pageId, 'lib/picker.sled');
          await world.reviews.code(pageId, '../app-sled/lib/sled.sled');
        });

        group(
          'when a commit lands in app alone, the review reads it, and the device shows lib/sled.sled again,',
          () {
            late int asked;

            setUp(() async {
              final moved = await commitChanges(
                app,
                'feat: Pick 3',
                branch: 'picker',
                at: '2026-11-15T10:00:00Z',
                files: {'lib/picker.sled': 'fn pick() {\n  return 3\n}\n'},
              );
              await until(
                () => following.any(
                  (event) =>
                      event.kind == ReviewEventKind.head &&
                      event.view!.head == moved,
                ),
                within: const Duration(seconds: 30),
              );
              await world.reviews.code(pageId, '../app-sled/lib/sled.sled');

              asked = sledTokensAsked();
            });

            test(
              'then its code comes from memory, its server asked for its tokens once, app-sled\'s head having stayed.',
              () {
                expect(asked, 1);
              },
            );
          },
        );
      },
    );

    group(
      'Given the review of the branch "bleed", whose commit makes "slow" in lib/sled.sled return "bled" rather than 1, sled served by the fake server, a device following it, and Pause all holding the language servers before its code was read (S161),',
      () {
        late DecisionWorld world;
        late int pageId;

        setUp(() async {
          final scratch = await Directory.systemTemp.createTemp('sled.');
          addTearDown(() => scratch.delete(recursive: true));
          world = await DecisionWorld.start(
            sessionBuilder,
            languages: Languages([sledLanguage('${scratch.path}/server.log')]),
          );
          final repository = await gitRepository(name: 'sled');
          await commitChanges(
            repository,
            'chore: Lay the sled out',
            branch: 'main',
            at: '2026-11-15T08:00:00Z',
            files: {'lib/sled.sled': sledReturning('1')},
          );
          await commitChanges(
            repository,
            'feat: Bleed the brakes',
            branch: 'bleed',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/sled.sled': sledReturning('"bled"')},
          );
          final coordinator = await world.coordinatorInRepository(repository);
          pageId = (await world.reviews.openForChat(coordinator.chatId)).id!;
          await world.reviewViewing(pageId);
          await world.decisions.servers.pauseAll();
        });

        test(
          'when the device shows lib/sled.sled, '
          'then no code comes yet, none read for it.',
          () async {
            final code = await world.reviews.code(pageId, 'lib/sled.sled');

            expect(code, isNull);
          },
        );

        test(
          'when the device shows lib/sled.sled, Resume all runs, and the device shows it again, '
          'then its code comes, "bled" a string at the head.',
          () async {
            await world.reviews.code(pageId, 'lib/sled.sled');
            world.decisions.servers.resumeAll();
            final code = await world.reviews.code(pageId, 'lib/sled.sled');

            expect(
              [
                for (final token in code?.newTokens ?? const <ReviewToken>[])
                  if (token.line == 5) (token.start, token.kind),
              ],
              [(2, ReviewTokenKind.keyword), (9, ReviewTokenKind.string)],
            );
          },
        );
      },
    );

    group(
      'Given the review of the branch "strip", whose commit removes lib/old.sled, sled served by the fake server, a device following it, a hover on "slow" asked at its base, which wrote its base\'s folder, and Pause all holding the language servers since (S161),',
      () {
        late DecisionWorld world;
        late int pageId;

        setUp(() async {
          final scratch = await Directory.systemTemp.createTemp('sled.');
          addTearDown(() => scratch.delete(recursive: true));
          world = await DecisionWorld.start(
            sessionBuilder,
            languages: Languages([sledLanguage('${scratch.path}/server.log')]),
          );
          final repository = await gitRepository(name: 'sled');
          await commitChanges(
            repository,
            'chore: Lay the sled out',
            branch: 'main',
            at: '2026-11-15T08:00:00Z',
            files: {
              'lib/sled.sled': sledReturning('1'),
              'lib/old.sled': 'fn slow(grip) {\n  return 0\n}\n',
            },
          );
          await commitChanges(
            repository,
            'chore: Strip the old sled',
            branch: 'strip',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/old.sled': null},
          );
          final coordinator = await world.coordinatorInRepository(repository);
          pageId = (await world.reviews.openForChat(coordinator.chatId)).id!;
          await world.reviewViewing(pageId);
          await world.reviews.hover(
            pageId,
            'lib/old.sled',
            ReviewSide.base,
            1,
            4,
          );
          await world.decisions.servers.pauseAll();
        });

        test(
          'when the device shows lib/old.sled, '
          'then no code comes yet, its base not read.',
          () async {
            final code = await world.reviews.code(pageId, 'lib/old.sled');

            expect(code, isNull);
          },
        );
      },
    );

    group(
      'Given the review of the branch "bleed", whose commit makes "slow" in lib/sled.sled return "bled" rather than 1, sled served by the fake server, '
      'a device following it, and lib/sled.sled shown, its code read with its base not exported (S161, rule A),',
      () {
        late DecisionWorld world;
        late int pageId;
        late List<ReviewEvent> following;
        late ReviewCode before;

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
            'chore: Lay the sled out',
            branch: 'main',
            at: '2026-11-15T08:00:00Z',
            files: {'lib/sled.sled': sledReturning('1')},
          );
          await commitChanges(
            repository,
            'feat: Bleed the brakes',
            branch: 'bleed',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/sled.sled': sledReturning('"bled"')},
          );
          final coordinator = await world.coordinatorInRepository(repository);
          pageId = (await world.reviews.openForChat(coordinator.chatId)).id!;
          following = await world.reviewViewing(pageId);
          before = (await world.reviews.code(pageId, 'lib/sled.sled'))!;
        });

        group(
          'when a hover on "slow" is asked at the base, which exports it, and the device shows lib/sled.sled again,',
          () {
            late ReviewCode after;
            late ReviewState? told;

            setUpAll(() async {
              await world.reviews.hover(
                pageId,
                'lib/sled.sled',
                ReviewSide.base,
                4,
                4,
              );
              await until(
                () => following.any(
                  (event) =>
                      event.kind == ReviewEventKind.state &&
                      (event.state!.resolvedBases ?? const []).isNotEmpty,
                ),
                within: const Duration(seconds: 30),
              );
              told = following
                  .lastWhere((event) => event.kind == ReviewEventKind.state)
                  .state;
              after = (await world.reviews.code(pageId, 'lib/sled.sled'))!;
            });

            test(
              'then the first code said its base unresolved, and the second resolved, with the base\'s tokens.',
              () {
                expect(
                  [before.baseResolved, after.baseResolved, after.oldTokens],
                  [false, true, isNotEmpty],
                );
              },
            );

            test(
              'then the device was told a state naming that base exported, by its commit.',
              () {
                expect(told?.resolvedBases, [after.base]);
              },
            );

            group(
              'when the server then restarts, and a device follows the review again,',
              () {
                late ReviewState? snapshot;

                setUpAll(() async {
                  await world.restart();
                  final events = await world.reviewViewing(pageId);
                  snapshot = events.first.state;
                });

                test(
                  'then its snapshot names the base exported, read from its folder on disk.',
                  () {
                    expect(snapshot?.resolvedBases, [after.base]);
                  },
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given the review of the branch "shift", whose commit makes "slow" in lib/b.sled return 2, slow being called by "brake" in lib/a.sled, sled served by the fake server and git holding a read when asked, a device following it,',
      () {
        late HeldGit git;
        late DecisionWorld world;
        late String repository;
        late String shift;
        late int pageId;
        late List<ReviewEvent> following;

        setUpAll(() async {
          final scratch = await Directory.systemTemp.createTemp('sled.');
          addTearDown(() => scratch.delete(recursive: true));
          git = await HeldGit.make();
          world = await DecisionWorld.start(
            sessionBuilder,
            languages: Languages([sledLanguage('${scratch.path}/server.log')]),
            git: git.git,
            gitEnvironment: git.environment,
          );
          repository = await gitRepository(name: 'sled');
          await commitChanges(
            repository,
            'chore: Lay the sled out',
            branch: 'main',
            at: '2026-11-15T08:00:00Z',
            files: {
              'lib/a.sled': 'fn brake(speed) {\n  return slow(speed)\n}\n',
              'lib/b.sled': 'fn slow(grip) {\n  return 1\n}\n',
            },
          );
          shift = await commitChanges(
            repository,
            'feat: Return 2',
            branch: 'shift',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/b.sled': 'fn slow(grip) {\n  return 2\n}\n'},
          );
          final coordinator = await world.coordinatorInRepository(repository);
          pageId = (await world.reviews.openForChat(coordinator.chatId)).id!;
          following = await world.reviewViewing(pageId);
        });

        group(
          'when the app asks for lib/b.sled\'s line 1 at the head, its read held at git, a commit moving slow to line 3 lands, the review reads it and the device shows lib/b.sled, and the held read then goes on,',
          () {
            late String moved;
            late ReviewLines held;
            late List<ReviewPlace> places;

            setUpAll(() async {
              // Its first text at the head, read from its blobs' listing
              // (S172).
              await git.holdListing(shift);
              final asked = world.reviews.lines(
                pageId,
                'lib/b.sled',
                ReviewSide.head,
                1,
                1,
              );
              await until(() => git.held);
              moved = await commitChanges(
                repository,
                'feat: Move slow down',
                branch: 'shift',
                at: '2026-11-15T10:00:00Z',
                files: {
                  'lib/b.sled': '// moved\n\nfn slow(grip) {\n  return 3\n}\n',
                },
              );
              await until(
                () => following.any(
                  (event) =>
                      event.kind == ReviewEventKind.head &&
                      event.view!.head == moved,
                ),
                within: const Duration(seconds: 30),
              );
              await world.reviews.code(pageId, 'lib/b.sled');
              await git.release();
              held = await asked;
              places = await world.reviews.definition(
                pageId,
                'lib/a.sled',
                ReviewSide.head,
                2,
                9,
              );
            });

            test(
              'then the held read names the head it was read at, with its line there.',
              () {
                expect(
                  [held.head, held.lines],
                  [
                    shift,
                    ['fn slow(grip) {'],
                  ],
                );
              },
            );

            test(
              'then slow, called in lib/a.sled at the head, is defined on lib/b.sled\'s line 3, the new head\'s.',
              () {
                expect(
                  [
                    for (final place in places)
                      (place.path, place.side, place.line),
                  ],
                  [('lib/b.sled', ReviewSide.head, 3)],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given the review of the branch "lift", whose commit moves "slow" in lib/b.sled from line 3 to line 1, slow being called by "brake" in lib/a.sled, sled served by the fake server, a device following it showing lib/b.sled, its code read,',
      () {
        late DecisionWorld world;
        late String repository;
        late String atMain;
        late int pageId;
        late List<ReviewEvent> following;

        setUpAll(() async {
          final scratch = await Directory.systemTemp.createTemp('sled.');
          addTearDown(() => scratch.delete(recursive: true));
          world = await DecisionWorld.start(
            sessionBuilder,
            languages: Languages([sledLanguage('${scratch.path}/server.log')]),
          );
          repository = await gitRepository(name: 'sled');
          atMain = '// slow\n\nfn slow(grip) {\n  return 1\n}\n';
          await commitChanges(
            repository,
            'chore: Lay the sled out',
            branch: 'main',
            at: '2026-11-15T08:00:00Z',
            files: {
              'lib/a.sled': 'fn brake(speed) {\n  return slow(speed)\n}\n',
              'lib/b.sled': atMain,
            },
          );
          await commitChanges(
            repository,
            'feat: Lift slow',
            branch: 'lift',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/b.sled': 'fn slow(grip) {\n  return 1\n}\n'},
          );
          final coordinator = await world.coordinatorInRepository(repository);
          pageId = (await world.reviews.openForChat(
            coordinator.chatId,
          )).id!;
          following = await world.reviewViewing(pageId);
          await world.reviews.code(pageId, 'lib/b.sled');
        });

        group(
          'when a commit putting lib/b.sled back as main has it lands, and the review reads it,',
          () {
            late List<ReviewPlace> places;

            setUpAll(() async {
              final back = await commitChanges(
                repository,
                'revert: Put slow back',
                branch: 'lift',
                at: '2026-11-15T10:00:00Z',
                files: {'lib/b.sled': atMain},
              );
              await until(
                () => following.any(
                  (event) =>
                      event.kind == ReviewEventKind.head &&
                      event.view!.head == back,
                ),
                within: const Duration(seconds: 30),
              );
              places = await world.reviews.definition(
                pageId,
                'lib/a.sled',
                ReviewSide.head,
                2,
                9,
              );
            });

            test(
              'then slow, called in lib/a.sled at the head, is defined on lib/b.sled\'s line 3, the new head\'s.',
              () {
                expect(
                  [
                    for (final place in places)
                      (place.path, place.side, place.line),
                  ],
                  [('lib/b.sled', ReviewSide.head, 3)],
                );
              },
            );
          },
        );
      },
    );
    group(
      'Given a review removing slow from lib/sled.sled so brake starts at line 1, with its base not exported,',
      () {
        late DecisionWorld world;
        late int page;
        late String change;

        setUpAll(() async {
          final scratch = await Directory.systemTemp.createTemp('s161-base.');
          addTearDown(() => scratch.delete(recursive: true));
          world = await DecisionWorld.start(
            sessionBuilder,
            languages: Languages([sledLanguage('${scratch.path}/server.log')]),
          );
          final repository = await gitRepository(name: 'sled');
          await commitChanges(
            repository,
            'chore: Add slow and brake',
            branch: 'main',
            at: '2026-11-15T08:00:00Z',
            files: {
              'lib/sled.sled':
                  'fn slow(grip) {\n  return 1\n}\nfn brake(speed) {\n  return 2\n}\n',
            },
          );
          await commitChanges(
            repository,
            'refactor: Remove slow',
            branch: 'strip',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/sled.sled': 'fn brake(speed) {\n  return 2\n}\n'},
          );
          final chat = await world.coordinatorInRepository(repository);
          page = (await world.reviews.openForChat(chat.chatId)).id!;
          final events = await world.reviewViewing(page);
          change = events.first.view!.files.single.changes.single.id;
        });

        group(
          'when its code is read, a hover on slow exports the base, and its code is read again,',
          () {
            late ReviewCode before;
            late ReviewCode after;
            late bool exportedBefore;
            late bool exportedAfter;

            setUpAll(() async {
              before = (await world.reviews.code(page, 'lib/sled.sled'))!;
              final base = Directory(
                '${world.directory}/reviews/bases/$page/${before.base}',
              );
              exportedBefore = base.existsSync();
              await world.reviews.hover(
                page,
                'lib/sled.sled',
                ReviewSide.base,
                1,
                3,
              );
              after = (await world.reviews.code(page, 'lib/sled.sled'))!;
              exportedAfter = base.existsSync();
            });

            test(
              'then the initial removal has no semantic base tokens and leaves the base unexported.',
              () {
                expect(before.oldTokens, isEmpty);
                expect(exportedBefore, isFalse);
              },
            );

            test(
              'then the initial removal uses brake, the head symbol at newStart.',
              () {
                expect(before.symbols, {change: 'brake'});
              },
            );

            test(
              'then the exported base provides the removed return statement\'s tokens on the next read.',
              () {
                expect(exportedAfter, isTrue);
                expect(
                  [
                    for (final token in after.oldTokens)
                      if (token.line == 2)
                        (token.start, token.length, token.kind),
                  ],
                  [
                    (2, 6, ReviewTokenKind.keyword),
                    (9, 1, ReviewTokenKind.number),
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
