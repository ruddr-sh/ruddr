import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/sessions.dart';
import 'support/sled_reviews.dart';

/// A review's tests as sentences (S518; review.md, *Tests as sentences*;
/// review-tests/p1 A): both ends of each test file a reader reads are read
/// as outlines and compared, each test new, reworded, regrouped, unchanged
/// or removed, each group new, renamed or unchanged, with its lines; and a
/// test's mark reviews its parts of the review's changes, a change across
/// two tests once both are marked.
void main() {
  withServerpod('A review\'s tests', (sessionBuilder, endpoints) {
    /// The call of [file] titled [title], at the head or removed.
    ReviewTestCall callOf(ReviewTestFile file, String title) =>
        file.calls.singleWhere((call) => call.title == title);

    group(
      'Given the review of a branch whose test file renames the Given "a picker with two models," to "three models,", rewords its first test, leaves its second as it was, adds a third, nests "when it opens, then it says so." of "Given an empty picker," in a new when, and removes "when it closes, then nothing is kept.", and whose lib/picker.dart changes too,',
      () {
        const base = '''
import 'package:test/test.dart';

void main() {
  group('Given a picker with two models,', () {
    late List<String> models;

    setUp(() {
      models = ['opus', 'sonnet'];
    });

    test('when it opens, then it lists both.', () {
      expect(models, hasLength(2));
    });

    test('when one is picked, then it is kept.', () {
      expect(models.first, 'opus');
    });
  });

  group('Given an empty picker,', () {
    test('when it opens, then it says so.', () {
      expect(<String>[], isEmpty);
    });

    test('when it closes, then nothing is kept.', () {
      expect(<String>[], isEmpty);
    });
  });
}
''';
        const head = '''
import 'package:test/test.dart';

void main() {
  group('Given a picker with three models,', () {
    late List<String> models;

    setUp(() {
      models = ['opus', 'sonnet', 'haiku'];
    });

    test('when it opens, then it lists all three.', () {
      expect(models, hasLength(3));
      expect(models.last, 'haiku');
    });

    test('when one is picked, then it is kept.', () {
      expect(models.first, 'opus');
    });

    test('when two are picked, then the last is kept.', () {
      expect(models.last, 'haiku');
    });
  });

  group('Given an empty picker,', () {
    group('when it opens,', () {
      test('then it says so.', () {
        expect(<String>[], isEmpty);
      });
    });
  });
}
''';
        late int pageId;

        setUpAll(() async {
          final world = await DecisionWorld.start(sessionBuilder);
          RuddrServices.decisions = world.decisions;
          addTearDown(() => RuddrServices.decisions = null);
          final review = await branchReview(
            world,
            branch: 'picker',
            message: 'feat: Pick from three models',
            base: {
              'test/picker_test.dart': base,
              'lib/picker.dart': 'const models = 2;\n',
            },
            head: {
              'test/picker_test.dart': head,
              'lib/picker.dart': 'const models = 3;\n',
            },
          );
          pageId = review.pageId;
        });

        group('when the app reads the review\'s tests,', () {
          late ReviewTests tests;

          setUpAll(() async {
            tests = await endpoints.reviews.tests(
              asOwner(sessionBuilder),
              pageId,
            );
          });

          test(
            'then they are the test file\'s alone, lib/picker.dart read by no reader.',
            () {
              expect(
                [for (final file in tests.files) file.path],
                ['test/picker_test.dart'],
              );
            },
          );

          test(
            'then the head calls appear in outline order with their kinds of change, followed by the removed test.',
            () {
              final calls = tests.files.single.calls;

              expect(
                [
                  for (final call in calls)
                    (
                      call.kind,
                      call.status,
                      call.parent == null ? null : calls[call.parent!].title,
                      call.title,
                    ),
                ],
                [
                  (
                    ReviewTestKind.group,
                    ReviewTestStatus.renamed,
                    null,
                    'Given a picker with three models,',
                  ),
                  (
                    ReviewTestKind.test,
                    ReviewTestStatus.reworded,
                    'Given a picker with three models,',
                    'when it opens, then it lists all three.',
                  ),
                  (
                    ReviewTestKind.test,
                    ReviewTestStatus.reworded,
                    'Given a picker with three models,',
                    'when one is picked, then it is kept.',
                  ),
                  (
                    ReviewTestKind.test,
                    ReviewTestStatus.added,
                    'Given a picker with three models,',
                    'when two are picked, then the last is kept.',
                  ),
                  (
                    ReviewTestKind.group,
                    ReviewTestStatus.unchanged,
                    null,
                    'Given an empty picker,',
                  ),
                  (
                    ReviewTestKind.group,
                    ReviewTestStatus.added,
                    'Given an empty picker,',
                    'when it opens,',
                  ),
                  (
                    ReviewTestKind.test,
                    ReviewTestStatus.regrouped,
                    'when it opens,',
                    'then it says so.',
                  ),
                  (
                    ReviewTestKind.test,
                    ReviewTestStatus.removed,
                    'Given an empty picker,',
                    'when it closes, then nothing is kept.',
                  ),
                ],
              );
            },
          );

          test(
            'then the test the renamed Given rewords untouched reads its sentence now and before, "two" struck and "three" added.',
            () {
              final call = callOf(
                tests.files.single,
                'when one is picked, then it is kept.',
              );

              expect(
                [
                  call.sentence,
                  call.was,
                  for (final word in call.words!)
                    if (word.change != ReviewTestWordChange.kept)
                      (word.change, word.word),
                ],
                [
                  'Given a picker with three models, when one is picked, then it is kept.',
                  'Given a picker with two models, when one is picked, then it is kept.',
                  (ReviewTestWordChange.removed, 'two'),
                  (ReviewTestWordChange.added, 'three'),
                ],
              );
            },
          );

          test(
            'then the reworded first test strikes "two" and "both." and adds "three", "all" and "three.".',
            () {
              final call = callOf(
                tests.files.single,
                'when it opens, then it lists all three.',
              );

              expect(
                [
                  for (final word in call.words!)
                    if (word.change != ReviewTestWordChange.kept)
                      (word.change, word.word),
                ],
                [
                  (ReviewTestWordChange.removed, 'two'),
                  (ReviewTestWordChange.added, 'three'),
                  (ReviewTestWordChange.removed, 'both.'),
                  (ReviewTestWordChange.added, 'all'),
                  (ReviewTestWordChange.added, 'three.'),
                ],
              );
            },
          );

          test(
            'then the removed test is listed with its sentence, and its lines at the base.',
            () {
              final call = callOf(
                tests.files.single,
                'when it closes, then nothing is kept.',
              );

              expect(
                [
                  call.leaves,
                  call.oldLine,
                  call.oldEnd,
                  call.line,
                  call.removed,
                ],
                [
                  [
                    'Given an empty picker, when it closes, then nothing is kept.',
                  ],
                  25,
                  27,
                  null,
                  2,
                ],
              );
            },
          );

          test(
            'then the file counts one new test, two reworded, one regrouped and one removed.',
            () {
              final file = tests.files.single;

              expect(
                [file.added, file.reworded, file.regrouped, file.removed],
                [1, 2, 1, 1],
              );
            },
          );

          test(
            'then the reworded first test counts its range\'s lines, its own and its title\'s, its closing bracket aside, and its two expects.',
            () {
              final call = callOf(
                tests.files.single,
                'when it opens, then it lists all three.',
              );

              expect(
                [
                  (call.added, call.removed),
                  (call.ownAdded, call.ownRemoved),
                  (call.titleAdded, call.titleRemoved),
                  call.expects,
                ],
                [(3, 2), (2, 1), (1, 1), 2],
              );
            },
          );

          test(
            'then the renamed Given counts its setUp\'s changed line as its own, and sets up.',
            () {
              final call = callOf(
                tests.files.single,
                'Given a picker with three models,',
              );

              expect(
                [call.ownAdded, call.ownRemoved, call.setsUp],
                [1, 1, true],
              );
            },
          );
        });
      },
    );

    group(
      'Given the review of a branch whose test file changes a line in the middle of its long run\'s test, and a line of each of the two tests of "Given a short run,", four lines apart,',
      () {
        const base = '''
import 'package:test/test.dart';

void main() {
  test('Given a long run, when it ends, then it is kept.', () {
    final run = <int>[];
    run.add(1);
    run.add(2);
    run.add(3);
    run.add(4);
    run.add(5);
    run.add(6);
    run.add(7);
    run.add(8);
    expect(run, hasLength(8));
  });

  group('Given a short run,', () {
    test('when it ends, then it is kept.', () {
      expect(<int>[1], hasLength(1));
    });

    test('when it stops, then nothing is kept.', () {
      expect(<int>[], isEmpty);
    });
  });
}
''';
        const head = '''
import 'package:test/test.dart';

void main() {
  test('Given a long run, when it ends, then it is kept.', () {
    final run = <int>[];
    run.add(1);
    run.add(2);
    run.add(3);
    run.add(40);
    run.add(5);
    run.add(6);
    run.add(7);
    run.add(8);
    expect(run, hasLength(8));
  });

  group('Given a short run,', () {
    test('when it ends, then it is kept.', () {
      expect(<int>[2], hasLength(1));
    });

    test('when it stops, then nothing is kept.', () {
      expect(<int>[], hasLength(0));
    });
  });
}
''';
        late int pageId;
        late List<ReviewEvent> events;
        Future<ReviewTestFile> readTests() async =>
            (await endpoints.reviews.tests(
              asOwner(sessionBuilder),
              pageId,
            )).files.single;

        /// The review's changes' ids, as the app's view has them, in order.
        List<String> changes() => [
          for (final change in events.first.view!.files.single.changes)
            change.id,
        ];

        /// Marks, or with [marked] false takes back, the marks of the calls
        /// titled [titles], as the app does.
        Future<void> markTests(
          ReviewTestFile file,
          List<String> titles, {
          bool marked = true,
        }) => endpoints.reviews.markTests(
          asOwner(sessionBuilder),
          pageId,
          'test/run_test.dart',
          [for (final title in titles) callOf(file, title).key],
          marked,
        );

        /// The review's state the app is told last, once [count] states
        /// came after the snapshot.
        Future<ReviewState> stateAfter(int count) async {
          await until(
            () => events.where((event) => event.state != null).length > count,
            what: '$count states after the snapshot',
          );
          return events.lastWhere((event) => event.state != null).state!;
        }

        setUp(() async {
          final world = await DecisionWorld.start(sessionBuilder);
          RuddrServices.decisions = world.decisions;
          addTearDown(() => RuddrServices.decisions = null);
          final review = await branchReview(
            world,
            branch: 'runs',
            message: 'test: Run longer',
            base: {'test/run_test.dart': base},
            head: {'test/run_test.dart': head},
          );
          pageId = review.pageId;
          events = await followedThrough(endpoints, sessionBuilder, pageId);
        });

        test(
          'when the app reads the file\'s tests, '
          'then the long run\'s test owns its change whole, and each of the short run\'s tests its removed line and its added one of the change across both, after its three lines around.',
          () async {
            final file = await readTests();
            final [long, across] = changes();

            expect(
              [
                for (final title in [
                  'Given a long run, when it ends, then it is kept.',
                  'when it ends, then it is kept.',
                  'when it stops, then nothing is kept.',
                ])
                  callOf(file, title).parts,
              ],
              [
                [long],
                ['$across@3-4'],
                ['$across@8-9'],
              ],
            );
          },
        );

        test(
          'when the app marks the long run\'s test, '
          'then its change, wholly inside it, is marked, and no part.',
          () async {
            final file = await readTests();
            final told = events.where((event) => event.state != null).length;
            await markTests(file, [
              'Given a long run, when it ends, then it is kept.',
            ]);
            final state = await stateAfter(told);

            expect(
              [state.marked, state.parts],
              [
                [changes().first],
                isEmpty,
              ],
            );
          },
        );

        test(
          'when the app marks the short run\'s first test, '
          'then the change across both its tests isn\'t marked, and its part in the first is.',
          () async {
            final file = await readTests();
            final told = events.where((event) => event.state != null).length;
            await markTests(file, ['when it ends, then it is kept.']);
            final state = await stateAfter(told);

            expect(
              [state.marked, state.parts],
              [isEmpty, callOf(file, 'when it ends, then it is kept.').parts],
            );
          },
        );

        test(
          'when the app marks the short run\'s first test and follows with its second, '
          'then the change across both is marked, and no part is left.',
          () async {
            final file = await readTests();
            final told = events.where((event) => event.state != null).length;
            await markTests(file, ['when it ends, then it is kept.']);
            await markTests(file, ['when it stops, then nothing is kept.']);
            final state = await stateAfter(told + 1);

            expect(
              [state.marked, state.parts],
              [
                [changes().last],
                isEmpty,
              ],
            );
          },
        );

        test(
          'when the app marks both the short run\'s tests and takes the second\'s mark back, '
          'then the change across them isn\'t marked, and the first\'s part still is.',
          () async {
            final file = await readTests();
            final told = events.where((event) => event.state != null).length;
            await markTests(file, [
              'when it ends, then it is kept.',
              'when it stops, then nothing is kept.',
            ]);
            await markTests(file, [
              'when it stops, then nothing is kept.',
            ], marked: false);
            final state = await stateAfter(told + 1);

            expect(
              [state.marked, state.parts],
              [isEmpty, callOf(file, 'when it ends, then it is kept.').parts],
            );
          },
        );

        test(
          'when the app marks both the short run\'s tests and takes the change\'s mark back, '
          'then neither the change nor any part of it is marked.',
          () async {
            final file = await readTests();
            final told = events.where((event) => event.state != null).length;
            await markTests(file, [
              'when it ends, then it is kept.',
              'when it stops, then nothing is kept.',
            ]);
            await endpoints.reviews.mark(asOwner(sessionBuilder), pageId, [
              changes().last,
            ], false);
            final state = await stateAfter(told + 1);

            expect([state.marked, state.parts], [isEmpty, isEmpty]);
          },
        );

        test(
          'when the app marks the Given "a short run,", '
          'then the change across its two tests is marked, and the long run\'s change isn\'t.',
          () async {
            final file = await readTests();
            final told = events.where((event) => event.state != null).length;
            await markTests(file, ['Given a short run,']);
            final state = await stateAfter(told);

            expect(
              [state.marked, state.parts],
              [
                [changes().last],
                isEmpty,
              ],
            );
          },
        );

        test(
          'when the app marks the file and takes the short run\'s second test\'s mark back, '
          'then the long run\'s change stays marked, the change across the short run\'s tests isn\'t, and the first\'s part still is.',
          () async {
            final file = await readTests();
            final told = events.where((event) => event.state != null).length;
            await endpoints.reviews.markFile(
              asOwner(sessionBuilder),
              pageId,
              'test/run_test.dart',
              true,
            );
            await markTests(file, [
              'when it stops, then nothing is kept.',
            ], marked: false);
            final state = await stateAfter(told + 1);

            expect(
              [state.marked, state.parts],
              [
                [changes().first],
                callOf(file, 'when it ends, then it is kept.').parts,
              ],
            );
          },
        );

        test('when the app marks a call the file doesn\'t have, '
            'then it is refused, naming it.', () async {
          final failure = await endpoints.reviews
              .markTests(
                asOwner(sessionBuilder),
                pageId,
                'test/run_test.dart',
                ['test Given a long run, when it never ends.'],
                true,
              )
              .then<Object?>((_) => null, onError: (Object error) => error);

          expect(
            (failure as AgentException?)?.message,
            'test/run_test.dart has no test call test Given a long run, when it never ends.',
          );
        });
      },
    );

    group(
      'Given the review of a branch whose one change writes its sample size 3 at the file\'s top and in its first test, and the second test\'s expect, a line apart, read by the app with its file marked,',
      () {
        const base = '''
const sampleSize = 2;

void main() {
  test('Given a run, when it stops, then it keeps the samples.', () {
    expect(sampleSize, 2);
  });

  test('Given an empty run, when it stops, then it is discarded.', () {
    expect([], isEmpty);
  });
}
''';
        late int pageId;
        late List<ReviewEvent> events;
        late ReviewTestFile file;
        late String change;

        Future<void> markTests(String title, {required bool marked}) =>
            endpoints.reviews.markTests(
              asOwner(sessionBuilder),
              pageId,
              'test/run_test.dart',
              [callOf(file, title).key],
              marked,
            );

        /// The review's state the app is told last, once [count] states
        /// came after the snapshot.
        Future<ReviewState> stateAfter(int count) async {
          await until(
            () => events.where((event) => event.state != null).length > count,
            what: '$count states after the snapshot',
          );
          return events.lastWhere((event) => event.state != null).state!;
        }

        setUp(() async {
          final world = await DecisionWorld.start(sessionBuilder);
          RuddrServices.decisions = world.decisions;
          addTearDown(() => RuddrServices.decisions = null);
          final review = await branchReview(
            world,
            branch: 'samples',
            message: 'test: Take three samples',
            base: {'test/run_test.dart': base},
            head: {
              'test/run_test.dart': base
                  .replaceFirst('sampleSize = 2', 'sampleSize = 3')
                  .replaceFirst(
                    'expect(sampleSize, 2)',
                    'expect(sampleSize, 3)',
                  )
                  .replaceFirst('[], isEmpty', '[], hasLength(0)'),
            },
          );
          pageId = review.pageId;
          events = await followedThrough(endpoints, sessionBuilder, pageId);
          change = events.first.view!.files.single.changes.single.id;
          file = (await endpoints.reviews.tests(
            asOwner(sessionBuilder),
            pageId,
          )).files.single;
          final told = events.where((event) => event.state != null).length;
          await endpoints.reviews.markFile(
            asOwner(sessionBuilder),
            pageId,
            'test/run_test.dart',
            true,
          );
          await stateAfter(told);
        });

        test(
          'when the app takes the second test\'s mark back, '
          'then its change isn\'t marked, and the first test\'s part and the top line\'s still are.',
          () async {
            final told = events.where((event) => event.state != null).length;
            await markTests(
              'Given an empty run, when it stops, then it is discarded.',
              marked: false,
            );
            final state = await stateAfter(told);

            expect(
              [state.marked, state.parts],
              [
                isEmpty,
                [
                  ...callOf(
                    file,
                    'Given a run, when it stops, then it keeps the samples.',
                  ).parts,
                  ...file.outside,
                ],
              ],
            );
          },
        );

        test(
          'when the app takes the second test\'s mark back and marks it again, '
          'then its change is marked whole again, and no part is left.',
          () async {
            final told = events.where((event) => event.state != null).length;
            await markTests(
              'Given an empty run, when it stops, then it is discarded.',
              marked: false,
            );
            await markTests(
              'Given an empty run, when it stops, then it is discarded.',
              marked: true,
            );
            final state = await stateAfter(told + 1);

            expect(
              [state.marked, state.parts],
              [
                [change],
                isEmpty,
              ],
            );
          },
        );
      },
    );

    group(
      'Given the review of a branch whose test file removes the Given "a closed picker," with its two tests, and the label "Picker integration" with its one test, and keeps "Given a picker,",',
      () {
        late int pageId;

        setUpAll(() async {
          final world = await DecisionWorld.start(sessionBuilder);
          RuddrServices.decisions = world.decisions;
          addTearDown(() => RuddrServices.decisions = null);
          final review = await branchReview(
            world,
            branch: 'closed',
            message: 'test: Drop the closed picker',
            base: {
              'test/picker_test.dart': '''
import 'package:test/test.dart';

void main() {
  group('Given a picker,', () {
    test('when it opens, then it lists its models.', () {
      expect(2, isPositive);
    });
  });

  group('Given a closed picker,', () {
    final picker = Picker.closed();

    test('when it opens, then it says so.', () {
      expect(picker.says, 'closed');
    });

    test('when it closes, then nothing is kept.', () {
      expect(picker.kept, isEmpty);
    });
  });

  harness('Picker integration', () {
    test('Given a harness, when it runs, then it passes.', () {
      expect(harnessRuns(), isTrue);
    });
  });
}
''',
            },
            head: {
              'test/picker_test.dart': '''
import 'package:test/test.dart';

void main() {
  group('Given a picker,', () {
    test('when it opens, then it lists its models.', () {
      expect(2, isPositive);
    });
  });
}
''',
            },
          );
          pageId = review.pageId;
        });

        group('when the app reads the review\'s tests,', () {
          late ReviewTestFile file;

          setUpAll(() async {
            file = (await endpoints.reviews.tests(
              asOwner(sessionBuilder),
              pageId,
            )).files.single;
          });

          test(
            'then each removed test comes as a removed call of its own under its group\'s or its label\'s, with its lines at the base (A364).',
            () {
              final calls = file.calls;

              expect(
                [
                  for (final call in calls)
                    if (call.status == ReviewTestStatus.removed)
                      (
                        call.kind,
                        call.parent == null ? null : calls[call.parent!].title,
                        call.title,
                        call.oldLine,
                        call.oldEnd,
                      ),
                ],
                [
                  (
                    ReviewTestKind.group,
                    null,
                    'Given a closed picker,',
                    10,
                    20,
                  ),
                  (
                    ReviewTestKind.test,
                    'Given a closed picker,',
                    'when it opens, then it says so.',
                    13,
                    15,
                  ),
                  (
                    ReviewTestKind.test,
                    'Given a closed picker,',
                    'when it closes, then nothing is kept.',
                    17,
                    19,
                  ),
                  (ReviewTestKind.label, null, 'Picker integration', 22, 26),
                  (
                    ReviewTestKind.test,
                    'Picker integration',
                    'Given a harness, when it runs, then it passes.',
                    23,
                    25,
                  ),
                ],
              );
            },
          );

          test(
            'then each removed call owns rows of the change of its own, the group its own line alone, none shared (A364).',
            () {
              // Each removed call's rows of the change, from its parts.
              List<int> rowsOf(ReviewTestCall call) => [
                for (final part in call.parts)
                  for (final run in part.split('@').last.split(','))
                    for (
                      var row = int.parse(run.split('-').first);
                      row <= int.parse(run.split('-').last);
                      row++
                    )
                      row,
              ];
              final removed = [
                for (final call in file.calls)
                  if (call.status == ReviewTestStatus.removed) call,
              ];
              final all = [for (final call in removed) ...rowsOf(call)];

              expect(
                [
                  for (final call in removed) (call.title, rowsOf(call).length),
                ],
                [
                  ('Given a closed picker,', 2),
                  ('when it opens, then it says so.', 2),
                  ('when it closes, then nothing is kept.', 2),
                  ('Picker integration', 1),
                  ('Given a harness, when it runs, then it passes.', 2),
                ],
              );
              expect(all.length - all.toSet().length, 0);
            },
          );

          test('then the file counts three tests removed.', () {
            expect(file.removed, 3);
          });
        });
      },
    );

    group(
      'Given the review of a branch whose test file inlines its one Given, "a run,", into its test with the sentence unchanged,',
      () {
        late int pageId;

        setUpAll(() async {
          final world = await DecisionWorld.start(sessionBuilder);
          RuddrServices.decisions = world.decisions;
          addTearDown(() => RuddrServices.decisions = null);
          final review = await branchReview(
            world,
            branch: 'inline',
            message: 'test: Inline the only Given',
            base: {
              'test/run_test.dart': '''
import 'package:test/test.dart';

void main() {
  group('Given a run,', () {
    test('when it stops, then it is kept.', () {
      expect(42, isPositive);
    });
  });
}
''',
            },
            head: {
              'test/run_test.dart': '''
import 'package:test/test.dart';

void main() {
  test('Given a run, when it stops, then it is kept.', () {
    expect(42, isPositive);
  });
}
''',
            },
          );
          pageId = review.pageId;
        });

        group('when the app reads the review\'s tests,', () {
          late ReviewTestFile file;

          setUpAll(() async {
            file = (await endpoints.reviews.tests(
              asOwner(sessionBuilder),
              pageId,
            )).files.single;
          });

          test(
            'then its test is regrouped, and its Given removed with no test of its own, so the file counts one regrouped test and none removed.',
            () {
              expect(
                [
                  [
                    for (final call in file.calls)
                      [call.title, call.status, call.leaves],
                  ],
                  file.regrouped,
                  file.removed,
                ],
                [
                  [
                    [
                      'Given a run, when it stops, then it is kept.',
                      ReviewTestStatus.regrouped,
                      null,
                    ],
                    ['Given a run,', ReviewTestStatus.removed, isEmpty],
                  ],
                  1,
                  0,
                ],
              );
            },
          );
        });
      },
    );

    group(
      'Given the review of a branch that changes lib/picker.dart alone,',
      () {
        late int pageId;

        setUpAll(() async {
          final world = await DecisionWorld.start(sessionBuilder);
          RuddrServices.decisions = world.decisions;
          addTearDown(() => RuddrServices.decisions = null);
          final review = await branchReview(
            world,
            branch: 'picker',
            message: 'feat: Pick from three models',
            base: {'lib/picker.dart': 'const models = 2;\n'},
            head: {'lib/picker.dart': 'const models = 3;\n'},
          );
          pageId = review.pageId;
        });

        group('when the app reads the review\'s tests,', () {
          late ReviewTests tests;

          setUpAll(() async {
            tests = await endpoints.reviews.tests(
              asOwner(sessionBuilder),
              pageId,
            );
          });

          test('then there are none: the review shows no Tests.', () {
            expect(tests.files, isEmpty);
          });
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
