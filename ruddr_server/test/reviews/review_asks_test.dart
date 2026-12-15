import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/languages/languages.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../languages/support/fake_languages.dart';
import '../languages/support/noted_servers.dart';
import 'support/review_repos.dart';
import 'support/sled_reviews.dart';
import '../support/sessions.dart';

/// A review's asks (S172; review-speed/p1, 5): answered from the document
/// its server holds, with no git once its text was read, in its server's
/// one queue, where an ask goes before the code reads that haven't begun;
/// and its read-aheads, Ctrl+hover's, each cancelling the one before it,
/// which answers none at once, even while git reads its text or its
/// place's line. Sled is served by the tests' fake server.
void main() {
  withServerpod('A review\'s asks', (sessionBuilder, endpoints) {
    /// lib/held.sled, whose tokens the fake server holds: it returns HOLD.
    const heldSled = 'fn hold(grip) {\n  return HOLD\n}\n';

    /// The lines of [log] that ask [method] of the document at [uri].
    List<String> asked(List<String> lines, String method, String uri) => [
      for (final line in lines)
        if (line.startsWith('asked ') && line.endsWith(' $method $uri')) line,
    ];

    group(
      'Given the review of the branch "bleed", whose commit "feat: Bleed the brakes" makes "slow" in lib/sled.sled return "bled" rather than 1, '
      'and sled served by the fake server, which writes each call on a document to its log, git\'s commands traced, '
      'and lib/sled.sled\'s code read as the app shows it, and a tip on "slow" at its head\'s line 2 asked once,',
      () {
        late String log;
        late File trace;
        late String repository;
        late int pageId;

        /// How many git commands ran so far.
        int gitRuns() => trace.existsSync()
            ? trace
                  .readAsLinesSync()
                  .where((line) => line.contains('trace: built-in: git '))
                  .length
            : 0;

        setUpAll(() async {
          final scratch = await Directory.systemTemp.createTemp('sled.');
          addTearDown(() => scratch.delete(recursive: true));
          log = '${scratch.path}/server.log';
          trace = File('${scratch.path}/git.trace');
          final world = await DecisionWorld.start(
            sessionBuilder,
            languages: Languages([sledLanguage(log, logAsks: true)]),
            gitEnvironment: {'GIT_TRACE': trace.path},
          );
          RuddrServices.decisions = world.decisions;
          addTearDown(() => RuddrServices.decisions = null);
          (:pageId, :repository) = await branchReview(
            world,
            branch: 'bleed',
            message: 'feat: Bleed the brakes',
            base: {'lib/sled.sled': sledReturning('1')},
            head: {'lib/sled.sled': sledReturning('"bled"')},
          );
          await followedThrough(endpoints, sessionBuilder, pageId);
          await endpoints.reviews.code(
            asOwner(sessionBuilder),
            pageId,
            'lib/sled.sled',
          );
          await endpoints.reviews.hover(
            asOwner(sessionBuilder),
            pageId,
            'lib/sled.sled',
            ReviewSide.head,
            2,
            9,
          );
        });

        group('when the tip on "slow" is asked again,', () {
          late String? tip;
          late int git;
          late int given;
          late int tips;
          late int treeReads;

          setUpAll(() async {
            final uri = Uri.file('$repository/lib/sled.sled').toString();
            int sent() => serverLines(log)
                .where((line) => line.startsWith('open ') && line.contains(uri))
                .length;
            final gitBefore = gitRuns();
            final sentBefore = sent();
            final tipsBefore = asked(
              serverLines(log),
              'textDocument/hover',
              uri,
            ).length;
            final tree = CountedReads('$repository/lib/sled.sled');
            tip = await tree.run(
              () => endpoints.reviews.hover(
                asOwner(sessionBuilder),
                pageId,
                'lib/sled.sled',
                ReviewSide.head,
                2,
                9,
              ),
            );
            treeReads = tree.reads;
            git = gitRuns() - gitBefore;
            given = sent() - sentBefore;
            tips =
                asked(serverLines(log), 'textDocument/hover', uri).length -
                tipsBefore;
          });

          test('then it says "fn slow".', () {
            expect(tip, '```sled\nfn slow\n```');
          });

          test('then its server answered it, asked it once.', () {
            expect(tips, 1);
          });

          test('then git ran no command for it.', () {
            expect(git, 0);
          });

          test(
            'then its server was given no text for it: the document held it already.',
            () {
              expect(given, 0);
            },
          );

          test(
            'then the working tree\'s lib/sled.sled isn\'t read for it: the document stays as it was.',
            () {
              expect(treeReads, 0);
            },
          );
        });
      },
    );

    group(
      'Given the review of the branch "bleed", whose commit "feat: Bleed the brakes" makes "slow" in lib/sled.sled return "bled" rather than 1 and adds lib/held.sled, which returns HOLD, '
      'and sled served by the fake server, which holds the tokens of a text holding HOLD until the gate is there and writes each call on a document to its log, '
      'and the readings the review gives its server noted,',
      () {
        late String log;
        late String gate;
        late NotedServers noted;
        late String repository;
        late int pageId;

        setUpAll(() async {
          final scratch = await Directory.systemTemp.createTemp('sled.');
          addTearDown(() => scratch.delete(recursive: true));
          log = '${scratch.path}/server.log';
          gate = '${scratch.path}/gate';
          addTearDown(() => File(gate).writeAsString(''));
          noted = NotedServers();
          final world = await DecisionWorld.start(
            sessionBuilder,
            languages: Languages([
              sledLanguage(
                log,
                logAsks: true,
                tokensHeld: (text: 'HOLD', gate: gate),
              ),
            ]),
            serve: (language, root) => noted.serve(language, [root]),
          );
          RuddrServices.decisions = world.decisions;
          addTearDown(() => RuddrServices.decisions = null);
          (:pageId, :repository) = await branchReview(
            world,
            branch: 'bleed',
            message: 'feat: Bleed the brakes',
            base: {'lib/sled.sled': sledReturning('1')},
            head: {
              'lib/sled.sled': sledReturning('"bled"'),
              'lib/held.sled': heldSled,
            },
          );
          await followedThrough(endpoints, sessionBuilder, pageId);
        });

        group(
          'when the app shows lib/held.sled, its tokens held, then shows lib/sled.sled, then asks a tip on "slow" at its head\'s line 2, each given to the server\'s queue in turn, and the gate opens,',
          () {
            late String sledUri;
            late List<String> lines;
            late String? tip;

            setUpAll(() async {
              sledUri = Uri.file('$repository/lib/sled.sled').toString();
              int readings() => noted.given
                  .where((given) => given == (call: 'reading', uri: sledUri))
                  .length;
              final holding = endpoints.reviews.code(
                asOwner(sessionBuilder),
                pageId,
                'lib/held.sled',
              );
              await until(
                () => serverLines(
                  log,
                ).any((line) => line.startsWith('held tokens ')),
              );
              final coding = endpoints.reviews.code(
                asOwner(sessionBuilder),
                pageId,
                'lib/sled.sled',
              );
              await until(() => readings() == 1);
              final tipping = endpoints.reviews.hover(
                asOwner(sessionBuilder),
                pageId,
                'lib/sled.sled',
                ReviewSide.head,
                2,
                9,
              );
              await until(() => readings() == 2);
              await File(
                log,
              ).writeAsString('gate opened\n', mode: FileMode.append);
              await File(gate).writeAsString('');
              tip = await tipping;
              await coding;
              await holding;
              lines = serverLines(log);
            });

            test(
              'then its server is asked the tip before lib/sled.sled\'s tokens, though they were asked for first.',
              () {
                final tipAt = lines.indexOf(
                  asked(lines, 'textDocument/hover', sledUri).single,
                );
                final tokensAt = lines.indexOf(
                  asked(
                    lines,
                    'textDocument/semanticTokens/full',
                    sledUri,
                  ).single,
                );

                expect(tipAt, lessThan(tokensAt));
              },
            );

            test(
              'then its server is asked the tip only once lib/held.sled\'s tokens are let go.',
              () {
                expect(
                  lines.indexOf('gate opened'),
                  lessThan(
                    lines.indexOf(
                      asked(lines, 'textDocument/hover', sledUri).single,
                    ),
                  ),
                );
              },
            );

            test('then the tip says "fn slow".', () {
              expect(tip, '```sled\nfn slow\n```');
            });
          },
        );
      },
    );

    group(
      'Given the review of the branch "bleed", whose commit "feat: Bleed the brakes" makes "slow" in lib/sled.sled return "bled" rather than 1 and adds lib/held.sled, which returns HOLD, '
      'and sled served by the fake server, which holds the tokens of a text holding HOLD until the gate is there and writes each call on a document to its log, '
      'and the readings the review gives its server noted,',
      () {
        late String log;
        late String gate;
        late NotedServers noted;
        late String repository;
        late int pageId;

        setUpAll(() async {
          final scratch = await Directory.systemTemp.createTemp('sled.');
          addTearDown(() => scratch.delete(recursive: true));
          log = '${scratch.path}/server.log';
          gate = '${scratch.path}/gate';
          addTearDown(() => File(gate).writeAsString(''));
          noted = NotedServers();
          final world = await DecisionWorld.start(
            sessionBuilder,
            languages: Languages([
              sledLanguage(
                log,
                logAsks: true,
                tokensHeld: (text: 'HOLD', gate: gate),
              ),
            ]),
            serve: (language, root) => noted.serve(language, [root]),
          );
          RuddrServices.decisions = world.decisions;
          addTearDown(() => RuddrServices.decisions = null);
          (:pageId, :repository) = await branchReview(
            world,
            branch: 'bleed',
            message: 'feat: Bleed the brakes',
            base: {'lib/sled.sled': sledReturning('1')},
            head: {
              'lib/sled.sled': sledReturning('"bled"'),
              'lib/held.sled': heldSled,
            },
          );
          await followedThrough(endpoints, sessionBuilder, pageId);
        });

        group(
          'when the app shows lib/held.sled, its tokens held, reads a tip on "slow" ahead, then one on "brake" ahead, each given to the server\'s queue, and the gate opens,',
          () {
            late String sledUri;
            late String? first;
            late bool heldStill;
            late String? second;
            late List<String> lines;

            setUpAll(() async {
              sledUri = Uri.file('$repository/lib/sled.sled').toString();
              int readings() => noted.given
                  .where((given) => given == (call: 'reading', uri: sledUri))
                  .length;
              var held = true;
              final holding = endpoints.reviews
                  .code(asOwner(sessionBuilder), pageId, 'lib/held.sled')
                  .whenComplete(() => held = false);
              await until(
                () => serverLines(
                  log,
                ).any((line) => line.startsWith('held tokens ')),
              );
              final reading = endpoints.reviews.hover(
                asOwner(sessionBuilder),
                pageId,
                'lib/sled.sled',
                ReviewSide.head,
                2,
                9,
                ahead: true,
              );
              await until(() => readings() == 1);
              final next = endpoints.reviews.hover(
                asOwner(sessionBuilder),
                pageId,
                'lib/sled.sled',
                ReviewSide.head,
                1,
                3,
                ahead: true,
              );
              await until(() => readings() == 2);
              first = await reading;
              heldStill = held;
              await File(gate).writeAsString('');
              second = await next;
              await holding;
              lines = serverLines(log);
            });

            test(
              'then the tip on "slow" answers none, while lib/held.sled\'s read is still held.',
              () {
                expect((first, heldStill), (null, true));
              },
            );

            test('then its server is asked one tip alone.', () {
              expect(asked(lines, 'textDocument/hover', sledUri), hasLength(1));
            });

            test('then the tip on "brake" says "fn brake".', () {
              expect(second, '```sled\nfn brake\n```');
            });
          },
        );
      },
    );

    group(
      'Given the review of the branch "bleed", whose commit "feat: Bleed the brakes" makes "slow" in lib/sled.sled return "bled" rather than 1, '
      'and sled served by the fake server, which holds a tip on "slow" until the gate is there and writes each call cancelled to its log, '
      'and the readings the review gives its server noted,',
      () {
        late String log;
        late String gate;
        late NotedServers noted;
        late String repository;
        late int pageId;

        setUp(() async {
          final scratch = await Directory.systemTemp.createTemp('sled.');
          addTearDown(() => scratch.delete(recursive: true));
          log = '${scratch.path}/server.log';
          gate = '${scratch.path}/gate';
          addTearDown(() => File(gate).writeAsString(''));
          noted = NotedServers();
          final world = await DecisionWorld.start(
            sessionBuilder,
            languages: Languages([
              sledLanguage(
                log,
                logCancels: true,
                hoversHeld: (word: 'slow', gate: gate),
              ),
            ]),
            serve: (language, root) => noted.serve(language, [root]),
          );
          RuddrServices.decisions = world.decisions;
          addTearDown(() => RuddrServices.decisions = null);
          (:pageId, :repository) = await branchReview(
            world,
            branch: 'bleed',
            message: 'feat: Bleed the brakes',
            base: {'lib/sled.sled': sledReturning('1')},
            head: {'lib/sled.sled': sledReturning('"bled"')},
          );
          await followedThrough(endpoints, sessionBuilder, pageId);
        });

        group(
          'when the app reads a tip on "slow" ahead, held by its server, then one on "brake" ahead,',
          () {
            late String? first;
            late String? second;
            late int cancels;

            setUp(() async {
              final reading = endpoints.reviews.hover(
                asOwner(sessionBuilder),
                pageId,
                'lib/sled.sled',
                ReviewSide.head,
                2,
                9,
                ahead: true,
              );
              await until(
                () => serverLines(
                  log,
                ).any((line) => line.startsWith('held hover ')),
              );
              second = await endpoints.reviews.hover(
                asOwner(sessionBuilder),
                pageId,
                'lib/sled.sled',
                ReviewSide.head,
                1,
                3,
                ahead: true,
              );
              first = await reading;
              await until(
                () =>
                    serverLines(log).any((line) => line.startsWith('cancel ')),
              );
              cancels = serverLines(
                log,
              ).where((line) => line.startsWith('cancel ')).length;
            });

            test('then the first answers none.', () {
              expect(first, isNull);
            });

            test('then the server is told to cancel the first ask once.', () {
              expect(cancels, 1);
            });

            test(
              'then the second says "fn brake" while the first is still held.',
              () {
                expect(second, '```sled\nfn brake\n```');
              },
            );
          },
        );

        group(
          'when the app reads a tip on "slow" ahead, held by its server, then asks one on "brake" as the pointer rests there, and the gate opens,',
          () {
            late List<String?> tips;
            late int cancels;

            setUp(() async {
              final sledUri = Uri.file('$repository/lib/sled.sled').toString();
              final reading = endpoints.reviews.hover(
                asOwner(sessionBuilder),
                pageId,
                'lib/sled.sled',
                ReviewSide.head,
                2,
                9,
                ahead: true,
              );
              await until(
                () => serverLines(
                  log,
                ).any((line) => line.startsWith('held hover ')),
              );
              final resting = endpoints.reviews.hover(
                asOwner(sessionBuilder),
                pageId,
                'lib/sled.sled',
                ReviewSide.head,
                1,
                3,
              );
              await until(
                () =>
                    noted.given
                        .where(
                          (given) => given == (call: 'reading', uri: sledUri),
                        )
                        .length ==
                    2,
              );
              await File(gate).writeAsString('');
              tips = [await reading, await resting];
              cancels = serverLines(
                log,
              ).where((line) => line.startsWith('cancel ')).length;
            });

            test('then both tips come, "fn slow" and "fn brake".', () {
              expect(tips, ['```sled\nfn slow\n```', '```sled\nfn brake\n```']);
            });

            test('then the server is told to cancel neither ask.', () {
              expect(cancels, 0);
            });
          },
        );

        test(
          'when the app asks a tip on "slow" at the head, held by its server once asked, a commit making "slow" return "worn" lands and a device is told it, and the gate opens, '
          'then the tip answers none: the head it was asked at moved before its server answered (S185).',
          () async {
            final tipping = endpoints.reviews.hover(
              asOwner(sessionBuilder),
              pageId,
              'lib/sled.sled',
              ReviewSide.head,
              2,
              9,
            );
            await until(
              () => serverLines(
                log,
              ).any((line) => line.startsWith('held hover ')),
            );
            final following = await followedThrough(
              endpoints,
              sessionBuilder,
              pageId,
            );
            final worn = await commitChanges(
              repository,
              'fix: Wear the brakes',
              branch: 'bleed',
              at: '2026-11-15T10:00:00Z',
              files: {'lib/sled.sled': sledReturning('"worn"')},
            );
            await until(
              () => following.any(
                (event) =>
                    event.kind == ReviewEventKind.head &&
                    event.view!.head == worn,
              ),
              within: const Duration(seconds: 30),
            );
            await File(gate).writeAsString('');
            final tip = await tipping;

            expect(tip, isNull);
          },
        );

        test(
          'when the app reads a tip on "slow" ahead at the head, held by its server once asked, and a commit making "slow" return "worn" lands and a device is told it, '
          'then the tip answers none, its server told to cancel it before the gate opens (S185).',
          () async {
            final reading = endpoints.reviews.hover(
              asOwner(sessionBuilder),
              pageId,
              'lib/sled.sled',
              ReviewSide.head,
              2,
              9,
              ahead: true,
            );
            await until(
              () => serverLines(
                log,
              ).any((line) => line.startsWith('held hover ')),
            );
            final following = await followedThrough(
              endpoints,
              sessionBuilder,
              pageId,
            );
            final worn = await commitChanges(
              repository,
              'fix: Wear the brakes',
              branch: 'bleed',
              at: '2026-11-15T10:00:00Z',
              files: {'lib/sled.sled': sledReturning('"worn"')},
            );
            await until(
              () => following.any(
                (event) =>
                    event.kind == ReviewEventKind.head &&
                    event.view!.head == worn,
              ),
              within: const Duration(seconds: 30),
            );
            final tip = await reading;
            await until(
              () => serverLines(log).any((line) => line.startsWith('cancel ')),
            );
            final cancels = serverLines(
              log,
            ).where((line) => line.startsWith('cancel ')).length;

            expect([tip, cancels], [null, 1]);
          },
        );
      },
    );

    group(
      'Given the review of the branch "bleed", whose commit "feat: Bleed the brakes" makes "slow" in lib/sled.sled return "bled" rather than 1 and adds lib/held.sled, which returns HOLD, '
      'and sled served by the fake server, which holds the tokens of a text holding HOLD until the gate is there and writes each call on a document to its log, '
      'and the readings the review gives its server noted, and a device following it,',
      () {
        late String log;
        late String gate;
        late NotedServers noted;
        late String repository;
        late int pageId;
        late List<ReviewEvent> following;

        setUpAll(() async {
          final scratch = await Directory.systemTemp.createTemp('sled.');
          addTearDown(() => scratch.delete(recursive: true));
          log = '${scratch.path}/server.log';
          gate = '${scratch.path}/gate';
          addTearDown(() => File(gate).writeAsString(''));
          noted = NotedServers();
          final world = await DecisionWorld.start(
            sessionBuilder,
            languages: Languages([
              sledLanguage(
                log,
                logAsks: true,
                tokensHeld: (text: 'HOLD', gate: gate),
              ),
            ]),
            serve: (language, root) => noted.serve(language, [root]),
          );
          RuddrServices.decisions = world.decisions;
          addTearDown(() => RuddrServices.decisions = null);
          (:pageId, :repository) = await branchReview(
            world,
            branch: 'bleed',
            message: 'feat: Bleed the brakes',
            base: {'lib/sled.sled': sledReturning('1')},
            head: {
              'lib/sled.sled': sledReturning('"bled"'),
              'lib/held.sled': heldSled,
            },
          );
          following = await followedThrough(endpoints, sessionBuilder, pageId);
        });

        group(
          'when the app shows lib/held.sled, its tokens held, asks a tip on "slow" at the head, given to the server\'s queue, '
          'and a commit making "slow" return "worn" lands and the device is told it, and the gate opens,',
          () {
            late String sledUri;
            late String? tip;
            late ReviewCode? code;
            late List<String> lines;

            setUpAll(() async {
              sledUri = Uri.file('$repository/lib/sled.sled').toString();
              final holding = endpoints.reviews.code(
                asOwner(sessionBuilder),
                pageId,
                'lib/held.sled',
              );
              await until(
                () => serverLines(
                  log,
                ).any((line) => line.startsWith('held tokens ')),
              );
              final tipping = endpoints.reviews.hover(
                asOwner(sessionBuilder),
                pageId,
                'lib/sled.sled',
                ReviewSide.head,
                2,
                9,
              );
              await until(
                () => noted.given.contains((call: 'reading', uri: sledUri)),
              );
              final worn = await commitChanges(
                repository,
                'fix: Wear the brakes',
                branch: 'bleed',
                at: '2026-11-15T10:00:00Z',
                files: {'lib/sled.sled': sledReturning('"worn"')},
              );
              await until(
                () => following.any(
                  (event) =>
                      event.kind == ReviewEventKind.head &&
                      event.view!.head == worn,
                ),
                within: const Duration(seconds: 30),
              );
              await File(gate).writeAsString('');
              tip = await tipping;
              code = await holding;
              lines = serverLines(log);
            });

            test(
              'then the tip answers none: the head it was asked at moved as it waited.',
              () {
                expect(tip, isNull);
              },
            );

            test(
              'then lib/held.sled\'s code answers none: the head it was read at moved as it waited (S185).',
              () {
                expect(code, isNull);
              },
            );

            test('then its server is asked no tip.', () {
              expect(asked(lines, 'textDocument/hover', sledUri), isEmpty);
            });
          },
        );
      },
    );

    group(
      'Given the review of the branch "bleed", whose commit "feat: Bleed the brakes" makes "slow" in lib/sled.sled return 2 rather than 1, '
      'and sled served by the fake server, and git holding the next listing of main\'s files, the review\'s base,',
      () {
        late HeldGit git;
        late int pageId;

        setUpAll(() async {
          final scratch = await Directory.systemTemp.createTemp('sled.');
          addTearDown(() => scratch.delete(recursive: true));
          git = await HeldGit.make();
          final world = await DecisionWorld.start(
            sessionBuilder,
            git: git.git,
            gitEnvironment: git.environment,
            languages: Languages([sledLanguage('${scratch.path}/server.log')]),
          );
          RuddrServices.decisions = world.decisions;
          addTearDown(() => RuddrServices.decisions = null);
          final review = await branchReview(
            world,
            branch: 'bleed',
            message: 'feat: Bleed the brakes',
            base: {'lib/sled.sled': sledReturning('1')},
            head: {'lib/sled.sled': sledReturning('2')},
          );
          pageId = review.pageId;
          await followedThrough(endpoints, sessionBuilder, pageId);
          await git.holdListing(
            await gitIn(review.repository, ['rev-parse', 'main']),
          );
        });

        group(
          'when the app reads a tip on "slow" at the base ahead, its text held in git, then one on "brake" at the head ahead, and git lets go after the second answered,',
          () {
            late bool baseAnswered;
            late String? baseTip;
            late String? headTip;

            setUpAll(() async {
              var answered = false;
              final base = endpoints.reviews
                  .hover(
                    asOwner(sessionBuilder),
                    pageId,
                    'lib/sled.sled',
                    ReviewSide.base,
                    2,
                    9,
                    ahead: true,
                  )
                  .whenComplete(() => answered = true);
              await until(() => git.held);
              try {
                headTip = await endpoints.reviews.hover(
                  asOwner(sessionBuilder),
                  pageId,
                  'lib/sled.sled',
                  ReviewSide.head,
                  1,
                  3,
                  ahead: true,
                );
                baseAnswered = answered;
              } finally {
                await git.release();
              }
              baseTip = await base;
            });

            test('then the head\'s says "fn brake".', () {
              expect(headTip, '```sled\nfn brake\n```');
            });

            test(
              'then the base\'s answers none, before git lets go.',
              () {
                expect((baseAnswered, baseTip), (true, null));
              },
            );
          },
        );
      },
    );

    group(
      'Given the review of the branch "bleed", whose commit "feat: Bleed the brakes" makes "slow" in lib/slow.sled return 2 rather than 1, where lib/brake.sled\'s "brake" calls it, '
      'and sled served by the fake server, a tip on "brake" at the head asked once, and git holding its next read of texts,',
      () {
        late HeldGit git;
        late int pageId;

        setUpAll(() async {
          final scratch = await Directory.systemTemp.createTemp('sled.');
          addTearDown(() => scratch.delete(recursive: true));
          git = await HeldGit.make();
          final world = await DecisionWorld.start(
            sessionBuilder,
            git: git.git,
            gitEnvironment: git.environment,
            languages: Languages([sledLanguage('${scratch.path}/server.log')]),
          );
          RuddrServices.decisions = world.decisions;
          addTearDown(() => RuddrServices.decisions = null);
          final review = await branchReview(
            world,
            branch: 'bleed',
            message: 'feat: Bleed the brakes',
            base: {
              'lib/brake.sled': 'fn brake(speed) {\n  return slow(speed)\n}\n',
              'lib/slow.sled': 'fn slow(grip) {\n  return 1\n}\n',
            },
            head: {'lib/slow.sled': 'fn slow(grip) {\n  return 2\n}\n'},
          );
          pageId = review.pageId;
          await followedThrough(endpoints, sessionBuilder, pageId);
          await endpoints.reviews.hover(
            asOwner(sessionBuilder),
            pageId,
            'lib/brake.sled',
            ReviewSide.head,
            1,
            3,
          );
          await git.holdLast('--batch');
        });

        group(
          'when the app reads the definition of "slow" in lib/brake.sled ahead, its place\'s line held in git, then a tip on "brake" ahead, and git lets go after the tip answered,',
          () {
            late bool definitionAnswered;
            late List<ReviewPlace> places;
            late String? tip;

            setUpAll(() async {
              var answered = false;
              final definition = endpoints.reviews
                  .definition(
                    asOwner(sessionBuilder),
                    pageId,
                    'lib/brake.sled',
                    ReviewSide.head,
                    2,
                    9,
                    ahead: true,
                  )
                  .whenComplete(() => answered = true);
              await until(() => git.held);
              try {
                tip = await endpoints.reviews.hover(
                  asOwner(sessionBuilder),
                  pageId,
                  'lib/brake.sled',
                  ReviewSide.head,
                  1,
                  3,
                  ahead: true,
                );
                definitionAnswered = answered;
              } finally {
                await git.release();
              }
              places = await definition;
            });

            test('then the tip says "fn brake".', () {
              expect(tip, '```sled\nfn brake\n```');
            });

            test(
              'then the definition answers no place, before git lets go.',
              () {
                expect((definitionAnswered, places.length), (true, 0));
              },
            );
          },
        );
      },
    );

    group(
      'Given the review of the branch "bleed", whose commit "feat: Bleed the brakes" makes "slow" in lib/sled.sled return "bled" rather than 1 and adds lib/held.sled, which returns HOLD, its base not exported yet, '
      'and sled served by the fake server, which holds the tokens of a text holding HOLD until the gate is there, and a device following it,',
      () {
        late String log;
        late String gate;
        late int pageId;
        late List<ReviewEvent> following;

        setUpAll(() async {
          final scratch = await Directory.systemTemp.createTemp('sled.');
          addTearDown(() => scratch.delete(recursive: true));
          log = '${scratch.path}/server.log';
          gate = '${scratch.path}/gate';
          addTearDown(() => File(gate).writeAsString(''));
          final world = await DecisionWorld.start(
            sessionBuilder,
            languages: Languages([
              sledLanguage(log, tokensHeld: (text: 'HOLD', gate: gate)),
            ]),
          );
          RuddrServices.decisions = world.decisions;
          addTearDown(() => RuddrServices.decisions = null);
          (:pageId, repository: _) = await branchReview(
            world,
            branch: 'bleed',
            message: 'feat: Bleed the brakes',
            base: {'lib/sled.sled': sledReturning('1')},
            head: {
              'lib/sled.sled': sledReturning('"bled"'),
              'lib/held.sled': heldSled,
            },
          );
          following = await followedThrough(endpoints, sessionBuilder, pageId);
        });

        group(
          'when the app shows lib/held.sled, its code read with the base not exported and its tokens held, a tip on "slow" is asked at the base, which exports it, '
          'and the device is told the base exported, the gate opens, and the app shows lib/held.sled again,',
          () {
            late ReviewCode? held;
            late ReviewCode? again;

            setUpAll(() async {
              final holding = endpoints.reviews.code(
                asOwner(sessionBuilder),
                pageId,
                'lib/held.sled',
              );
              await until(
                () => serverLines(
                  log,
                ).any((line) => line.startsWith('held tokens ')),
              );
              final tipping = endpoints.reviews.hover(
                asOwner(sessionBuilder),
                pageId,
                'lib/sled.sled',
                ReviewSide.base,
                2,
                9,
              );
              await until(
                () => following.any(
                  (event) =>
                      event.kind == ReviewEventKind.state &&
                      (event.state!.resolvedBases ?? const []).isNotEmpty,
                ),
                within: const Duration(seconds: 30),
              );
              await File(gate).writeAsString('');
              held = await holding;
              await tipping;
              again = await endpoints.reviews.code(
                asOwner(sessionBuilder),
                pageId,
                'lib/held.sled',
              );
            });

            test(
              'then the held code answers none: its base was exported as it read, its one check of it moved (S161, S185).',
              () {
                expect(held, isNull);
              },
            );

            test('then the code read again says its base resolved.', () {
              expect(again?.baseResolved, isTrue);
            });
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
