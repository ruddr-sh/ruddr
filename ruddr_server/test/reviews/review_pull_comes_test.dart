import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../units/support/half_made_git.dart';
import 'support/review_repos.dart';
import 'support/sled_packages.dart';

/// A PR's review shows each part as it comes (S875): what GitHub says of it
/// waits for none of its code, its files for none of its packages, and one
/// PR's for none of another's. What needs a package waits for that one, and
/// is answered. Its folder, once it's there, is yours to edit.
void main() {
  withServerpod(
    'A PR\'s review shows each part as it comes',
    (sessionBuilder, _) {
      /// Waits until [events] hold the files, and gives them.
      Future<List<String>> filesOf(List<ReviewEvent> events) async {
        await until(() => filesIn(events) != null, what: 'the review\'s files');
        return filesIn(events)!;
      }

      /// Waits until the code [events] tell of is all there.
      Future<void> allCame(List<ReviewEvent> events) => until(
        () => comingIn(events)?.step == ReviewComingStep.ready,
        what: 'the review\'s packages',
      );

      /// Waits until the code [events] tell of is all there, and where it
      /// stands is told, and forgets them: what comes next is of what's next.
      Future<void> allCameAndTold(List<ReviewEvent> events) async {
        await allCame(events);
        await until(
          () => events.any((event) => event.kind == ReviewEventKind.head),
          what: 'where the review\'s code stands',
        );
        events.clear();
      }

      group(
        'Given PR acme/sleds#7, whose Dart package "runners" needs rope 4.2.0, which this PC hasn\'t,',
        () {
          late DartPackages dart;
          late SledPulls pulls;

          setUp(() async {
            dart = await DartPackages.make();
            dart.needsRope('runners', '4.2.0');
            pulls = await SledPulls.start(
              sessionBuilder,
              held: dart,
              changing: const {
                7: ['brakes', 'runners'],
              },
            );
          });

          test(
            'when its review opens, '
            'then the app is told what this PC lacks, and nothing went to the network (L725).',
            () async {
              final (pageId: _, :events) = await pulls.follow(7);
              await allCame(events);

              expect(comingIn(events)!.whyFailed, {
                'runners':
                    "runners depends on rope 4.2.0, which doesn't match any versions on this PC.",
              });
              expect(dart.ranAt('runners'), ['pub get --offline']);
            },
          );

          test(
            'when the network has it, and you try again, '
            'then runners alone went there, and is prepared (L725).',
            () async {
              dart.publishRope('4.2.0');
              final (:pageId, :events) = await pulls.follow(7);
              await allCameAndTold(events);

              pulls.world.reviews.prepareAgain(pageId);
              await allCame(events);

              expect(comingIn(events)!.failed, isEmpty);
              expect(
                [dart.ranAt('brakes'), dart.ranAt('runners')],
                [
                  ['pub get --offline'],
                  ['pub get --offline', 'pub get'],
                ],
              );
            },
          );

          test(
            'when the network hasn\'t it either, and you try again, '
            "then the app is told so in pub's own words (L725).",
            () async {
              final (:pageId, :events) = await pulls.follow(7);
              await allCameAndTold(events);

              pulls.world.reviews.prepareAgain(pageId);
              await allCame(events);

              expect(comingIn(events)!.whyFailed, {
                'runners':
                    "runners depends on rope 4.2.0 which doesn't match any versions.",
              });
            },
          );

          test(
            'when there\'s no network, and you try again, '
            "then the app is told that its site can't be reached (L725).",
            () async {
              dart.loseNetwork();
              final (:pageId, :events) = await pulls.follow(7);
              await allCameAndTold(events);

              pulls.world.reviews.prepareAgain(pageId);
              await allCame(events);

              expect(comingIn(events)!.whyFailed, {
                'runners':
                    "rope isn't on this PC, and https://pub.dev can't be reached.",
              });
            },
          );
        },
      );

      group(
        'Given PR acme/sleds#7, whose Dart package "runners" needs rope 4.2.0, which you try again and whose download goes on,',
        () {
          late DartPackages dart;
          late GivenStopwatch quiet;
          late SledPulls pulls;
          late List<ReviewEvent> events;

          setUp(() async {
            dart = await DartPackages.make();
            dart
              ..needsRope('runners', '4.2.0')
              ..publishRope('4.2.0')
              ..slowDownload('runners');
            quiet = GivenStopwatch();
            pulls = await SledPulls.start(
              sessionBuilder,
              held: dart,
              changing: const {
                7: ['runners'],
              },
              quietWatch: () => quiet,
            );
            final int pageId;
            (:pageId, :events) = await pulls.follow(7);
            await allCameAndTold(events);
            pulls.world.reviews.prepareAgain(pageId);
            await until(
              () => dart.ranAt('runners').length == 2,
              what: 'its download begun',
            );
          });

          test(
            'when it says nothing for 2 min, '
            'then it is ended, and the app is told so (L725).',
            () async {
              quiet.pass(const Duration(minutes: 2));
              await allCame(events);

              expect(comingIn(events)!.whyFailed, {
                'runners': 'Nothing came of its download for 2 minutes.',
              });
              expect(dart.goesOn('runners'), isFalse);
            },
          );

          test(
            'when it says a word after 90 s, goes on for 90 s more and ends, '
            'then runners is prepared (L725).',
            () async {
              quiet.pass(const Duration(seconds: 90));
              await quiet.untilRead();
              final before = quiet.resets;
              dart.sayWord();
              await until(() => quiet.resets > before, what: 'its word heard');
              quiet.pass(const Duration(seconds: 90));
              await quiet.untilRead();
              dart.endDownload('runners');
              await allCame(events);

              expect(comingIn(events)!.failed, isEmpty);
            },
          );
        },
      );

      group(
        'Given PR acme/sleds#7, which changes the packages "brakes", "runners" and "skids", each held as it\'s prepared,',
        () {
          late HeldPackages held;
          late SledPulls pulls;

          setUp(() async {
            held = await HeldPackages.make();
            pulls = await SledPulls.start(
              sessionBuilder,
              held: held,
              changing: const {
                7: ['brakes', 'runners', 'skids'],
              },
            );
          });

          test(
            'when you open its review, '
            'then its files show while its first package is held still.',
            () async {
              final (pageId: _, :events) = await pulls.follow(7);
              final files = await filesOf(events);

              expect(files, [
                'brakes/lib/brakes.sled',
                'runners/lib/runners.sled',
                'skids/lib/skids.sled',
              ]);
            },
          );

          test(
            'when two of its packages are held and the third waits, '
            'then the app is told so: none of three, those two under way.',
            () async {
              final (pageId: _, :events) = await pulls.follow(7);
              await held.untilBegun(2);
              await until(
                () => comingIn(events)?.preparing?.length == 2,
                what: 'both packages told',
              );
              final coming = comingIn(events)!;

              expect(
                (
                  coming.step,
                  coming.prepared,
                  coming.packages,
                  coming.preparing!.join(' '),
                ),
                (ReviewComingStep.packages, 0, 3, 'brakes runners'),
              );
            },
          );

          test(
            'when the app asks what skids is as the two packages before its own are held, and its own is let go, '
            'then it\'s answered, those two held still.',
            () async {
              final (:pageId, :events) = await pulls.follow(7);
              await filesOf(events);
              await held.untilBegun(2);
              final hover = pulls.world.reviews.hover(
                pageId,
                SledPulls.fileOf('skids'),
                ReviewSide.head,
                1,
                4,
              );
              held.letGo('skids');

              expect(await hover, contains('fn skids'));
            },
          );

          test(
            'when you unfold the lines of brakes\'s file, '
            'then they show, its package held still.',
            () async {
              final (:pageId, :events) = await pulls.follow(7);
              await filesOf(events);
              await held.untilBegun(2);
              final unfolded = await pulls.world.reviews.lines(
                pageId,
                SledPulls.fileOf('brakes'),
                ReviewSide.head,
                1,
                3,
              );

              expect(unfolded.lines, ['fn brakes() {', '  return 2', '}']);
            },
          );

          test(
            'when the package "runners" can\'t be prepared, and all are let go, '
            'then the app is told that one failed, and skids is answered still.',
            () async {
              held.fail('runners');
              final (:pageId, :events) = await pulls.follow(7);
              held.letAllGo();
              await allCame(events);
              final coming = comingIn(events)!;
              final hover = await pulls.world.reviews.hover(
                pageId,
                SledPulls.fileOf('skids'),
                ReviewSide.head,
                1,
                4,
              );

              expect(
                [coming.prepared, coming.failed, hover],
                [
                  3,
                  ['runners'],
                  contains('fn skids'),
                ],
              );
            },
          );

          test(
            'when the package "runners" can\'t be prepared, '
            'then the app is told why, in one line from what its tool said (L725).',
            () async {
              held.fail('runners');
              final (pageId: _, :events) = await pulls.follow(7);
              held.letAllGo();
              await allCame(events);

              expect(comingIn(events)!.whyFailed, {
                'runners': 'No version of runners fits.',
              });
            },
          );

          test(
            'when the package "runners" can\'t be prepared, and passes as you try again, '
            'then it alone was prepared twice, and the app is told that all three are (L725).',
            () async {
              held.fail('runners');
              final (:pageId, :events) = await pulls.follow(7);
              held.letAllGo();
              await allCameAndTold(events);
              held.mend('runners');

              pulls.world.reviews.prepareAgain(pageId);
              await allCame(events);

              final coming = comingIn(events)!;
              expect(
                [...held.begun]..sort(),
                ['brakes', 'runners', 'runners', 'skids'],
              );
              expect(
                [coming.prepared, coming.packages, coming.failed],
                [3, 3, isEmpty],
              );
            },
          );

          test(
            'when the package "runners" can\'t be prepared, and fails again as you try again, '
            'then the app is told of it and why again (L725).',
            () async {
              held.fail('runners');
              final (:pageId, :events) = await pulls.follow(7);
              held.letAllGo();
              await allCameAndTold(events);

              pulls.world.reviews.prepareAgain(pageId);
              await allCame(events);

              final coming = comingIn(events)!;
              expect(
                [coming.prepared, coming.failed, coming.whyFailed],
                [
                  3,
                  ['runners'],
                  {'runners': 'No version of runners fits.'},
                ],
              );
            },
          );

          test(
            'when the package "runners" can\'t be prepared, and you try again, '
            'then its files and where they stand aren\'t told again (L725).',
            () async {
              held.fail('runners');
              final (:pageId, :events) = await pulls.follow(7);
              held.letAllGo();
              await allCameAndTold(events);

              pulls.world.reviews.prepareAgain(pageId);
              await allCame(events);

              expect(
                {for (final event in events) event.kind},
                isNot(
                  anyOf(
                    contains(ReviewEventKind.snapshot),
                    contains(ReviewEventKind.head),
                  ),
                ),
              );
            },
          );

          test(
            'when all three are prepared, and you try again, '
            'then none is prepared twice (L725).',
            () async {
              final (:pageId, :events) = await pulls.follow(7);
              held.letAllGo();
              await allCame(events);

              pulls.world.reviews.prepareAgain(pageId);
              await pulls.world.reviews.hover(
                pageId,
                SledPulls.fileOf('skids'),
                ReviewSide.head,
                1,
                4,
              );

              expect([...held.begun]..sort(), ['brakes', 'runners', 'skids']);
            },
          );

          test(
            'when two devices follow it and both ask what brakes is, '
            'then each package was prepared once.',
            () async {
              final (:pageId, :events) = await pulls.follow(7);
              await pulls.world.reviewViewing(pageId, readsSteps: true);
              final hovers = [
                for (var device = 0; device < 2; device++)
                  pulls.world.reviews.hover(
                    pageId,
                    SledPulls.fileOf('brakes'),
                    ReviewSide.head,
                    1,
                    4,
                  ),
              ];
              held.letAllGo();
              await Future.wait(hovers);
              await allCame(events);

              expect([...held.begun]..sort(), ['brakes', 'runners', 'skids']);
            },
          );

          test(
            'when the server stops as its first two packages are held, starts again, and the app asks what skids is, '
            'then it\'s answered, its package prepared then.',
            () async {
              final (:pageId, :events) = await pulls.follow(7);
              await filesOf(events);
              await held.untilBegun(2);
              await pulls.world.restart();
              held.letAllGo();
              final hover = await pulls.world.reviews.hover(
                pageId,
                SledPulls.fileOf('skids'),
                ReviewSide.head,
                1,
                4,
              );

              expect(hover, contains('fn skids'));
            },
          );
        },
      );

      group(
        'Given PR acme/sleds#7, which changes the package "brakes", held as it\'s prepared, and what\'s asked of it waiting for it 200 ms,',
        () {
          late SledPulls pulls;
          late int pageId;

          setUp(() async {
            pulls = await SledPulls.start(
              sessionBuilder,
              held: await HeldPackages.make(),
              changing: const {
                7: ['brakes'],
              },
              packageWithin: const Duration(milliseconds: 200),
            );
            final List<ReviewEvent> events;
            (:pageId, :events) = await pulls.follow(7);
            await until(
              () => comingIn(events)?.preparing?.isNotEmpty ?? false,
              what: 'its package held',
            );
          });

          test(
            'when the app asks what brakes is, '
            'then it\'s answered from its file, its package held still.',
            () async {
              final hover = await pulls.world.reviews.hover(
                pageId,
                SledPulls.fileOf('brakes'),
                ReviewSide.head,
                1,
                4,
              );

              expect(hover, contains('fn brakes'));
            },
          );

          test(
            'when its file shows its code, and you search the review for the symbol "brakes", '
            'then it\'s found, its package held still.',
            () async {
              // A search asks the languages that run, and starts none.
              await pulls.world.reviews.code(
                pageId,
                SledPulls.fileOf('brakes'),
              );
              final found = await pulls.world.reviews.symbolsNamed(
                pageId,
                'brakes',
              );

              expect(
                [for (final symbol in found) symbol.name],
                contains('brakes'),
              );
            },
          );
        },
      );

      group(
        'Given the review of PR acme/sleds#7, whose two commits change "brakes" and "runners", all of its code there, with brakes\'s file edited and notes.txt written by you in its folder, and PRs read again every 50 ms,',
        () {
          late HeldPackages held;
          late SledPulls pulls;
          late int pageId;
          late List<ReviewEvent> events;
          late File edited;
          late File written;

          setUp(() async {
            held = await HeldPackages.make();
            held.letAllGo();
            pulls = await SledPulls.start(
              sessionBuilder,
              held: held,
              changing: const {
                7: ['brakes'],
              },
              pullEvery: const Duration(milliseconds: 50),
            );
            await pulls.push(7, 'runners');
            (:pageId, :events) = await pulls.follow(7);
            await allCame(events);
            edited = File('${pulls.folderOf(7)}/${SledPulls.fileOf('brakes')}');
            written = File('${pulls.folderOf(7)}/notes.txt');
            await edited.writeAsString('fn brakes() {\n  return 9\n}\n');
            await written.writeAsString('Try 9.\n');
          });

          /// Asks what runners is, which its folder answers once nothing of
          /// Ruddr's is under way in it (mechanics only).
          Future<void> asked() => pulls.world.reviews.hover(
            pageId,
            SledPulls.fileOf('runners'),
            ReviewSide.head,
            1,
            4,
          );

          test(
            'when the server starts again and the review is read, '
            'then what you edited and wrote is there still.',
            () async {
              await pulls.world.restart();
              await pulls.world.reviewViewing(pageId);
              await asked();

              expect(
                [
                  edited.readAsStringSync(),
                  if (written.existsSync()) written.readAsStringSync(),
                ],
                ['fn brakes() {\n  return 9\n}\n', 'Try 9.\n'],
              );
            },
          );

          test(
            'when the server starts again and the review is read, '
            'then no package is prepared again.',
            () async {
              await pulls.world.restart();
              await pulls.world.reviewViewing(pageId);
              await asked();

              expect([...held.begun]..sort(), ['brakes', 'runners']);
            },
          );

          test(
            'when its first commit merges, and its base alone moves, '
            'then what you edited and wrote is there still.',
            () async {
              await pulls.mergeFirstOf(7);
              await until(
                () => events.any(
                  (event) =>
                      event.view?.files.length == 1 &&
                      event.view!.files.single.path ==
                          SledPulls.fileOf('runners'),
                ),
                what: 'the review from its new base',
              );
              await asked();

              expect(
                [
                  edited.readAsStringSync(),
                  if (written.existsSync()) written.readAsStringSync(),
                ],
                ['fn brakes() {\n  return 9\n}\n', 'Try 9.\n'],
              );
            },
          );
        },
      );

      group(
        'Given the review of PR acme/sleds#7, which changes the package "brakes", all of its code there, and PRs read again every 50 ms,',
        () {
          late HeldPackages held;
          late SledPulls pulls;
          late List<ReviewEvent> events;

          setUp(() async {
            held = await HeldPackages.make();
            pulls = await SledPulls.start(
              sessionBuilder,
              held: held,
              changing: const {
                7: ['brakes'],
              },
              pullEvery: const Duration(milliseconds: 50),
            );
            held.letGo('brakes');
            (pageId: _, :events) = await pulls.follow(7);
            await allCame(events);
          });

          test(
            'when a push changes "runners" too, its package held as it\'s prepared, '
            'then both files show while it\'s held still.',
            () async {
              await pulls.push(7, 'runners');
              await until(
                () => events.any((event) => event.view?.files.length == 2),
                what: 'the push\'s files',
              );
              final view = events
                  .lastWhere((event) => event.view != null)
                  .view!;

              expect(
                [for (final file in view.files) file.path],
                ['brakes/lib/brakes.sled', 'runners/lib/runners.sled'],
              );
            },
          );
        },
      );

      group(
        'Given PRs acme/sleds#7, which changes "brakes" and "runners", and acme/sleds#8, which changes "skids", each package held as it\'s prepared,',
        () {
          late HeldPackages held;
          late SledPulls pulls;

          setUp(() async {
            held = await HeldPackages.make();
            pulls = await SledPulls.start(
              sessionBuilder,
              held: held,
              changing: const {
                7: ['brakes', 'runners'],
                8: ['skids'],
              },
            );
          });

          test(
            'when you open #7, then #8 while both of #7\'s packages are held, '
            'then #8\'s file shows.',
            () async {
              await pulls.follow(7);
              await held.untilBegun(2);
              final (pageId: _, :events) = await pulls.follow(8);
              final files = await filesOf(events);

              expect(files, ['skids/lib/skids.sled']);
            },
          );

          test(
            'when an agent in another project opens #7 too and drops it as its two packages are held, and they\'re let go, '
            'then both are prepared (S1003).',
            () async {
              final (pageId: _, :events) = await pulls.follow(7);
              await held.untilBegun(2);
              await openAndDropElsewhere(
                pulls.world,
                'https://github.com/acme/sleds/pull/7',
              );
              held.letAllGo();
              await allCame(events);

              expect(comingIn(events)!.prepared, 2);
            },
          );

          test(
            'when #7\'s review is dropped as its two packages are held and #8\'s waits for its turn, '
            'then #8\'s begins.',
            () async {
              await pulls.follow(7);
              await held.untilBegun(2);
              final (pageId: _, :events) = await pulls.follow(8);
              await until(
                () => comingIn(events)?.step == ReviewComingStep.packages,
                what: '#8\'s package in line',
              );
              await pulls.drop(7);
              await held.untilBegun(3);

              expect(held.begun.last, 'skids');
            },
          );
        },
      );

      group(
        'Given PR acme/sleds#7, whose conversation holds maker\'s "Ready for a look.", and git\'s fetch of its code held,',
        () {
          late HeldGit git;
          late SledPulls pulls;

          setUp(() async {
            git = await HeldGit.make();
            pulls = await SledPulls.start(
              sessionBuilder,
              held: await HeldPackages.make(),
              changing: const {
                7: ['brakes'],
              },
              git: git,
            );
            pulls.comment(7, who: 'maker', body: 'Ready for a look.');
            await git.holdLast(SledPulls.fetchOf(7));
          });

          group('when you open its review, and its conversation comes,', () {
            late ReviewGitHub github;
            late ReviewComing? coming;
            late List<String>? filesThen;
            late ReviewComing? counted;

            setUp(() async {
              final (pageId: _, :events) = await pulls.follow(7);
              await until(
                () => events.any((event) => event.github != null),
                what: 'the PR\'s conversation',
              );
              await until(() => git.held, what: 'git\'s fetch held');
              github = events
                  .firstWhere((event) => event.github != null)
                  .github!;
              coming = comingIn(events);
              filesThen = filesIn(events);
              await git.release();
              await filesOf(events);
              counted = [
                for (final event in events)
                  if (event.coming case final each? when each.objects != null)
                    each,
              ].lastOrNull;
            });

            test(
              'then it holds maker\'s words, with no file of the review yet.',
              () {
                expect(
                  [
                    [for (final talk in github.talk) talk.body],
                    filesThen,
                  ],
                  [contains('Ready for a look.'), null],
                );
              },
            );

            test('then the app is told that its code is being fetched.', () {
              expect(coming?.step, ReviewComingStep.fetch);
            });

            test(
              'then, git let go, it\'s told git\'s count of the objects it brings, to the last.',
              () {
                expect(
                  (
                    (counted?.objects ?? 0) > 0,
                    counted?.received == counted?.objects,
                  ),
                  (true, true),
                );
              },
            );
          });
        },
      );

      group(
        'Given PR acme/sleds#7, which changes the package "brakes", and no room on the disk for its review\'s folder,',
        () {
          const noRoom = "There's no room left for it on this PC.";
          late HalfMadeGit git;
          late SledPulls pulls;

          setUp(() async {
            git = await HalfMadeGit.make();
            git.fail(
              'worktree add',
              words:
                  "fatal: could not create work tree dir '/srv/reviews/review-pr-sleds-7': No space left on device",
              always: true,
            );
            final held = await HeldPackages.make();
            held.letAllGo();
            pulls = await SledPulls.start(
              sessionBuilder,
              held: held,
              changing: const {
                7: ['brakes'],
              },
              gitPath: git.path,
            );
          });

          test(
            'when you open its review on two devices, '
            'then both are told why its folder isn\'t made, its file shown (S933).',
            () async {
              final (:pageId, :events) = await pulls.follow(7);
              final others = await pulls.world.reviewViewing(
                pageId,
                readsSteps: true,
              );
              final files = [await filesOf(events), await filesOf(others)];
              await allCame(events);
              await allCame(others);

              expect(
                [comingIn(events)!.whyNoFolder, comingIn(others)!.whyNoFolder],
                [noRoom, noRoom],
              );
              expect(
                files,
                [
                  [SledPulls.fileOf('brakes')],
                  [SledPulls.fileOf('brakes')],
                ],
              );
            },
          );

          test(
            'when you open its review, '
            'then what an app from before reads of it is that all came, with no package failed (S933).',
            () async {
              final (pageId: _, :events) = await pulls.follow(7);
              await allCame(events);

              final coming = comingIn(events)!;
              expect(
                [coming.step, coming.failed, coming.whyFailed],
                [ReviewComingStep.ready, null, null],
              );
            },
          );

          test(
            'when you try again, and its making goes on, '
            'then the app is told so, and neither its files nor where they stand (S933).',
            () async {
              final (:pageId, :events) = await pulls.follow(7);
              await filesOf(events);
              await allCame(events);
              events.clear();
              git.holdFailing();
              addTearDown(git.letFail);

              pulls.world.reviews.prepareAgain(pageId);
              await until(() => git.holdsOne, what: 'its making under way');

              expect(comingIn(events)!.step, ReviewComingStep.folder);
              expect(
                {for (final event in events) event.kind},
                isNot(
                  anyOf(
                    contains(ReviewEventKind.snapshot),
                    contains(ReviewEventKind.head),
                  ),
                ),
              );
            },
          );

          test(
            'when there\'s room again, and you try again, '
            'then its folder is made, and what brakes is answered from it (S933).',
            () async {
              final (:pageId, :events) = await pulls.follow(7);
              await filesOf(events);
              await allCame(events);
              events.clear();
              git.mend();

              pulls.world.reviews.prepareAgain(pageId);
              await allCame(events);
              final hover = await pulls.world.reviews.hover(
                pageId,
                SledPulls.fileOf('brakes'),
                ReviewSide.head,
                1,
                4,
              );

              expect(comingIn(events)!.whyNoFolder, isNull);
              expect(Directory(pulls.folderOf(7)).existsSync(), isTrue);
              expect(hover, contains('fn brakes'));
            },
          );

          test(
            'when there\'s no room still, and you try again, '
            'then the app is told why again (S933).',
            () async {
              final (:pageId, :events) = await pulls.follow(7);
              await filesOf(events);
              await allCame(events);
              events.clear();

              pulls.world.reviews.prepareAgain(pageId);
              await allCame(events);

              expect(comingIn(events)!.whyNoFolder, noRoom);
            },
          );
        },
      );

      group(
        'Given PRs acme/sleds#7, which changes "brakes", and acme/sleds#8, which changes "skids", #8\'s review open, and a file of yours where the folder of #7\'s goes,',
        () {
          late SledPulls pulls;

          setUp(() async {
            final held = await HeldPackages.make();
            held.letAllGo();
            pulls = await SledPulls.start(
              sessionBuilder,
              held: held,
              changing: const {
                7: ['brakes'],
                8: ['skids'],
              },
            );
            final (pageId: _, :events) = await pulls.follow(8);
            await allCameAndTold(events);
            await File(pulls.folderOf(7)).writeAsString('Mine.\n');
          });

          test(
            'when you open #7\'s review, '
            'then the app is told that something stands there, by its name alone (S933).',
            () async {
              final (pageId: _, :events) = await pulls.follow(7);
              await allCame(events);

              expect(
                comingIn(events)!.whyNoFolder,
                'Something named review-pr-sleds-7 already stands where it goes.',
              );
            },
          );
        },
      );

      group(
        'Given PR acme/sleds#7, which changes the package "brakes", and a git that finds the place of its review\'s folder taken, under a folder named with a space,',
        () {
          late SledPulls pulls;

          setUp(() async {
            final git = await HalfMadeGit.make();
            git.fail(
              'worktree add',
              words:
                  "fatal: '/srv/Work Projects/sleds/.ruddr/review-pr-sleds-7' already exists",
              always: true,
            );
            final held = await HeldPackages.make();
            held.letAllGo();
            pulls = await SledPulls.start(
              sessionBuilder,
              held: held,
              changing: const {
                7: ['brakes'],
              },
              gitPath: git.path,
            );
          });

          test(
            'when you open its review, '
            'then the app is told so by that name alone (S933).',
            () async {
              final (pageId: _, :events) = await pulls.follow(7);
              await allCame(events);

              expect(
                comingIn(events)!.whyNoFolder,
                'Something named review-pr-sleds-7 already stands where it goes.',
              );
            },
          );
        },
      );

      group(
        'Given PR acme/sleds#7, and an app from before its steps were told,',
        () {
          late SledPulls pulls;

          setUp(() async {
            final held = await HeldPackages.make();
            pulls = await SledPulls.start(
              sessionBuilder,
              held: held,
              changing: const {
                7: ['brakes'],
              },
            );
            held.letAllGo();
          });

          test(
            'when it opens the review, and all of its code came, '
            'then its snapshot comes first, and no step is told.',
            () async {
              final pageId = await pulls.open(7);
              final events = await pulls.world.reviewViewing(pageId);
              await allCame(
                await pulls.world.reviewViewing(pageId, readsSteps: true),
              );

              expect(
                (events.first.kind, comingIn(events)),
                (ReviewEventKind.snapshot, null),
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
