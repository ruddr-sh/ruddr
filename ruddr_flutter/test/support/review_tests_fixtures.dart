import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/highlight.dart'
    show CodeKind, CodeToken;
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/model/review_tests.dart';

import 'review_fixtures.dart';

/// The review's tests as sentences (A364; review.md, *Tests as
/// sentences*), made up over the review fixture's picker, as page 94 draws
/// them: `picker_test.dart`, whose Given over two models changed its setup
/// and holds a new group of two tests, a reworded test and a new one, then
/// a new Given that sets nothing up; and `models_test.dart`, added whole
/// with two tests. Every title and line is made up.
abstract final class TestsPage {
  static const pickerTest = ReviewPage.pickerTest;
  static const modelsTest = 'ruddr_flutter/test/model/models_test.dart';

  /// The titles of picker_test.dart's calls, at the head.
  static const twoModels = 'Given a picker with two models,';
  static const nothingPicked = 'with nothing picked yet,';
  static const keptOne = 'when one is picked, then it is the one kept.';
  static const keptOnce =
      'when the same one is picked twice, then it is kept once.';
  static const modelPicked = 'with a model picked,';
  static const pickedAgain = 'when it is picked again, then nothing changes.';
  static const pickedAgainWas =
      'when it is picked again, then it returns early.';
  static const another = 'when another is picked, then it replaces the first.';
  static const noModels = 'Given a picker with no models,';
  static const throws = 'when one is picked, then it throws a StateError.';

  /// models_test.dart's.
  static const modelsList = 'Given the models list,';
  static const read = 'when it is read, then every model has an id.';
  static const promoted =
      'when a model is promoted, then its tab follows the latest.';

  /// The line of the test over no models that expects its throw.
  static const throwsExpect =
      '      expect(() => Picker([]).pick(atlas), throwsStateError);';

  /// picker_test.dart's one change: its Given's setup on three lines, a new
  /// group of two tests, a test reworded, a new test, and a new Given.
  static final pickerChange = pickerChangeExpecting(throwsExpect);

  /// picker_test.dart's one change, its test over no models expecting its
  /// throw on [throwing]'s line, by its [id].
  static ReviewChange pickerChangeExpecting(
    String throwing, {
    String id = 'c4',
  }) => ReviewChange(
    id: id,
    oldStart: 3,
    oldCount: 12,
    newStart: 3,
    newCount: 35,
    commits: [ReviewPage.second],
    lines: [
      _kept(3, 3, 'void main() {'),
      _kept(4, 4, "  group('$twoModels', () {"),
      _kept(5, 5, '    late Picker picker;'),
      _removed(6, '    setUp(() => picker = Picker([atlas, birch]));'),
      _added(6, '    setUp(() {'),
      _added(7, '      picker = Picker([atlas, birch]);'),
      _added(8, '    });'),
      _added(9, "    group('$nothingPicked', () {"),
      _added(10, "      test('$keptOne', () {"),
      _added(11, '        picker.pick(atlas);'),
      _added(12, '        expect(picker.picked, atlas);'),
      _added(13, '      });'),
      _added(14, "      test('$keptOnce', () {"),
      _added(15, '        picker.pick(atlas);'),
      _added(16, '        picker.pick(atlas);'),
      _added(17, '        expect(picker.kept, [atlas]);'),
      _added(18, '      });'),
      _added(19, '    });'),
      _kept(7, 20, "    group('$modelPicked', () {"),
      _kept(8, 21, '      setUp(() => picker.pick(atlas));'),
      _removed(9, "      test('$pickedAgainWas', () {"),
      _removed(10, '        expect(picker.pick(atlas), isFalse);'),
      _added(22, "      test('$pickedAgain', () {"),
      _added(23, '        picker.pick(atlas);'),
      _added(24, '        expect(picker.picked, atlas);'),
      _kept(11, 25, '      });'),
      _added(26, "      test('$another', () {"),
      _added(27, '        picker.pick(birch);'),
      _added(28, '        expect(picker.picked, birch);'),
      _added(29, '      });'),
      _kept(12, 30, '    });'),
      _kept(13, 31, '  });'),
      _added(32, "  group('$noModels', () {"),
      _added(33, "    test('$throws', () {"),
      _added(34, throwing),
      _added(35, '    });'),
      _added(36, '  });'),
      _kept(14, 37, '}'),
    ],
  );

  /// models_test.dart, added whole.
  static final modelsChange = ReviewChange(
    id: 'c5',
    newStart: 1,
    newCount: 13,
    commits: [ReviewPage.second],
    lines: [
      _added(1, "import 'package:test/test.dart';"),
      _added(2, ''),
      _added(3, 'void main() {'),
      _added(4, "  group('$modelsList', () {"),
      _added(5, '    final models = Models.all();'),
      _added(6, "    test('$read', () {"),
      _added(
        7,
        '      expect(models.every((model) => model.id.isNotEmpty), isTrue);',
      ),
      _added(8, '    });'),
      _added(9, "    test('$promoted', () {"),
      _added(10, '      expect(models.promoted.tab, Tab.latest);'),
      _added(11, '    });'),
      _added(12, '  });'),
      _added(13, '}'),
    ],
  );

  /// The sentence of picker_test.dart's reworded test, at the head.
  static const pickedAgainSentence = '$twoModels $modelPicked $pickedAgain';

  /// picker_test.dart as the server compares it (S518).
  static final pickerTests = ReviewTestFile(
    path: pickerTest,
    added: 4,
    reworded: 1,
    calls: [
      const ReviewTestCall(
        key: 'group $twoModels',
        kind: ReviewTestKind.group,
        status: ReviewTestStatus.unchanged,
        title: twoModels,
        sentence: twoModels,
        setsUp: true,
        line: 4,
        end: 31,
        oldLine: 4,
        oldEnd: 13,
        added: 26,
        removed: 3,
        ownAdded: 2,
        ownRemoved: 1,
        parts: ['c4@3-6'],
      ),
      const ReviewTestCall(
        key: 'group $twoModels/$nothingPicked',
        parent: 0,
        kind: ReviewTestKind.group,
        status: ReviewTestStatus.added,
        title: nothingPicked,
        sentence: '$twoModels $nothingPicked',
        line: 9,
        end: 19,
        added: 8,
        ownAdded: 1,
        parts: ['c4@7,17'],
      ),
      const ReviewTestCall(
        key: 'test $twoModels/$nothingPicked/$keptOne',
        parent: 1,
        kind: ReviewTestKind.test,
        status: ReviewTestStatus.added,
        title: keptOne,
        sentence: '$twoModels $nothingPicked $keptOne',
        expects: 1,
        line: 10,
        end: 13,
        added: 3,
        parts: ['c4@8-11'],
      ),
      const ReviewTestCall(
        key: 'test $twoModels/$nothingPicked/$keptOnce',
        parent: 1,
        kind: ReviewTestKind.test,
        status: ReviewTestStatus.added,
        title: keptOnce,
        sentence: '$twoModels $nothingPicked $keptOnce',
        expects: 1,
        line: 14,
        end: 18,
        added: 4,
        parts: ['c4@12-16'],
      ),
      const ReviewTestCall(
        key: 'group $twoModels/$modelPicked',
        parent: 0,
        kind: ReviewTestKind.group,
        status: ReviewTestStatus.unchanged,
        title: modelPicked,
        sentence: '$twoModels $modelPicked',
        setsUp: true,
        line: 20,
        end: 30,
        oldLine: 7,
        oldEnd: 12,
        added: 6,
        removed: 2,
      ),
      ReviewTestCall(
        key: 'test $twoModels/$modelPicked/$pickedAgain',
        parent: 4,
        kind: ReviewTestKind.test,
        status: ReviewTestStatus.reworded,
        title: pickedAgain,
        sentence: pickedAgainSentence,
        was: '$twoModels $modelPicked $pickedAgainWas',
        words: [
          for (final word
              in '$twoModels $modelPicked when it is picked again, then'.split(
                ' ',
              ))
            (word: word, change: ReviewTestWordChange.kept),
          (word: 'it', change: ReviewTestWordChange.removed),
          (word: 'returns', change: ReviewTestWordChange.removed),
          (word: 'early.', change: ReviewTestWordChange.removed),
          (word: 'nothing', change: ReviewTestWordChange.added),
          (word: 'changes.', change: ReviewTestWordChange.added),
        ],
        expects: 1,
        line: 22,
        end: 25,
        oldLine: 9,
        oldEnd: 11,
        added: 2,
        removed: 2,
        parts: const ['c4@20-24'],
      ),
      const ReviewTestCall(
        key: 'test $twoModels/$modelPicked/$another',
        parent: 4,
        kind: ReviewTestKind.test,
        status: ReviewTestStatus.added,
        title: another,
        sentence: '$twoModels $modelPicked $another',
        expects: 1,
        line: 26,
        end: 29,
        added: 3,
        parts: ['c4@26-29'],
      ),
      const ReviewTestCall(
        key: 'group $noModels',
        kind: ReviewTestKind.group,
        status: ReviewTestStatus.added,
        title: noModels,
        sentence: noModels,
        line: 32,
        end: 36,
        added: 3,
        ownAdded: 1,
        parts: ['c4@32,36'],
      ),
      const ReviewTestCall(
        key: 'test $noModels/$throws',
        parent: 7,
        kind: ReviewTestKind.test,
        status: ReviewTestStatus.added,
        title: throws,
        sentence: '$noModels $throws',
        expects: 1,
        line: 33,
        end: 35,
        added: 2,
        parts: ['c4@33-35'],
      ),
    ],
  );

  /// models_test.dart as the server compares it (S518).
  static const modelsTests = ReviewTestFile(
    path: modelsTest,
    added: 2,
    calls: [
      ReviewTestCall(
        key: 'group $modelsList',
        kind: ReviewTestKind.group,
        status: ReviewTestStatus.added,
        title: modelsList,
        sentence: modelsList,
        setsUp: true,
        line: 4,
        end: 12,
        added: 8,
        ownAdded: 2,
        parts: ['c5@3-4,11'],
      ),
      ReviewTestCall(
        key: 'test $modelsList/$read',
        parent: 0,
        kind: ReviewTestKind.test,
        status: ReviewTestStatus.added,
        title: read,
        sentence: '$modelsList $read',
        expects: 1,
        line: 6,
        end: 8,
        added: 2,
        parts: ['c5@5-7'],
      ),
      ReviewTestCall(
        key: 'test $modelsList/$promoted',
        parent: 0,
        kind: ReviewTestKind.test,
        status: ReviewTestStatus.added,
        title: promoted,
        sentence: '$modelsList $promoted',
        expects: 1,
        line: 9,
        end: 11,
        added: 2,
        parts: ['c5@8-10'],
      ),
    ],
    outside: ['c5@0-2,12'],
  );

  /// What the mark of picker_test.dart's call titled [title] reviews: a
  /// test's body, a group's own lines, as parts of its change.
  static Set<String> partsOf(String title) => {
    for (final call in pickerTests.calls)
      if (call.title == title) ...call.parts,
  };

  /// The review's tests, read at its head.
  static final tests = ReviewTests(
    head: ReviewPage.second,
    files: [pickerTests, modelsTests],
  );

  /// The review with its two test files beside the picker, standing with
  /// [marked] reviewed and the [parts] marked through tests' marks,
  /// picker_test.dart changed as [picker] has it, and folded as too long
  /// to show whole (S202) when [pickerFolded], models_test.dart when
  /// [modelsFolded].
  static Review reviewOf({
    Set<String> marked = const {},
    Set<String> parts = const {},
    ReviewChange? picker,
    bool pickerFolded = false,
    bool modelsFolded = false,
  }) {
    final base = ReviewPage.stateOf(marked: marked, testChanges: const ['c4']);
    ReviewRow rowOf(String key, List<String> changes) => ReviewRow(
      key: key,
      group: changes.every(marked.contains)
          ? ReviewGroup.reviewed
          : ReviewGroup.toReview,
      changes: changes.length,
      marked: changes.where(marked.contains).length,
    );
    return ReviewPage.reviewOf(
      files: [
        const ReviewFile(
          path: ReviewPage.picker,
          changes: [ReviewPage.pickChange, ReviewPage.keepChange],
        ),
        ReviewFile(
          path: pickerTest,
          folded: pickerFolded,
          changes: [picker ?? pickerChange],
        ),
        ReviewFile(
          path: modelsTest,
          status: ReviewFileStatus.added,
          folded: modelsFolded,
          changes: [modelsChange],
        ),
      ],
      state: ReviewState(
        head: base.head,
        seenHead: base.seenHead,
        marked: marked,
        parts: parts,
        files: [
          rowOf(ReviewPage.picker, const ['c1', 'c2']),
          rowOf(pickerTest, const ['c4']),
          rowOf(modelsTest, const ['c5']),
        ],
        commits: [
          rowOf(ReviewPage.first, const ['c1']),
          rowOf(ReviewPage.second, const ['c1', 'c2', 'c4', 'c5']),
        ],
      ),
    );
  }

  /// The review's backend, its tests read as [tests], the review standing
  /// as [review], and picker_test.dart reading [atHead] at the head with
  /// [tokens] there, as its language's server reads them.
  static FakeBackend backend({
    Review? review,
    ReviewTests? tests,
    List<String>? atHead,
    CodeTokens tokens = const {},
  }) => ReviewPage.backend(
    review: review ?? reviewOf(),
    files: {(ReviewPage.id, pickerTest, CodeSide.head): ?atHead},
    tokens: {(ReviewPage.id, pickerTest, CodeSide.head): tokens},
  )..reviewTestsGiven[ReviewPage.id] = tests ?? TestsPage.tests;
}

/// picker_test.dart as a review removes from it (A364; S518): the Given
/// "a closed picker," with its own line and its two tests, and the label
/// "Picker integration" with its one test, each test a removed call of its
/// own under the call that held it; "Given a picker," and its test stay as
/// they were. Every title and line is made up.
abstract final class RemovedTests {
  static const closed = 'Given a closed picker,';
  static const saysSo = 'when it opens, then it says so.';
  static const keptNothing = 'when it closes, then nothing is kept.';
  static const integration = 'Picker integration';
  static const passes = 'Given a harness, when it runs, then it passes.';

  /// The removed Given's first line, at the base.
  static const closedLine = "  group('$closed', () {";

  /// The one change: lines 9 to 22 at the base removed.
  static final change = ReviewChange(
    id: 'c4',
    oldStart: 3,
    oldCount: 21,
    newStart: 3,
    newCount: 7,
    commits: [ReviewPage.second],
    lines: [
      _kept(3, 3, 'void main() {'),
      _kept(4, 4, "  group('Given a picker,', () {"),
      _kept(5, 5, "    test('when it opens, then it lists its models.', () {"),
      _kept(6, 6, '      expect(picker.models, hasLength(2));'),
      _kept(7, 7, '    });'),
      _kept(8, 8, '  });'),
      _removed(9, closedLine),
      _removed(10, '    final picker = Picker.closed();'),
      _removed(11, "    test('$saysSo', () {"),
      _removed(12, "      expect(picker.says, 'closed');"),
      _removed(13, '    });'),
      _removed(14, "    test('$keptNothing', () {"),
      _removed(15, '      expect(picker.kept, isEmpty);'),
      _removed(16, '    });'),
      _removed(17, '  });'),
      _removed(18, "  harness('$integration', () {"),
      _removed(19, "    test('$passes', () {"),
      _removed(20, '      expect(harnessRuns(), isTrue);'),
      _removed(21, '    });'),
      _removed(22, '  });'),
      _kept(23, 9, '}'),
    ],
  );

  /// picker_test.dart as the server compares it.
  static const file = ReviewTestFile(
    path: TestsPage.pickerTest,
    removed: 3,
    calls: [
      ReviewTestCall(
        key: 'group Given a picker,',
        kind: ReviewTestKind.group,
        status: ReviewTestStatus.unchanged,
        title: 'Given a picker,',
        sentence: 'Given a picker,',
        line: 4,
        end: 8,
        oldLine: 4,
        oldEnd: 8,
      ),
      ReviewTestCall(
        key: 'test Given a picker,/when it opens, then it lists its models.',
        parent: 0,
        kind: ReviewTestKind.test,
        status: ReviewTestStatus.unchanged,
        title: 'when it opens, then it lists its models.',
        sentence: 'Given a picker, when it opens, then it lists its models.',
        expects: 1,
        line: 5,
        end: 7,
        oldLine: 5,
        oldEnd: 7,
      ),
      ReviewTestCall(
        key: 'removed group $closed',
        kind: ReviewTestKind.group,
        status: ReviewTestStatus.removed,
        title: closed,
        sentence: closed,
        leaves: ['$closed $saysSo', '$closed $keptNothing'],
        setsUp: true,
        oldLine: 9,
        oldEnd: 17,
        removed: 6,
        ownRemoved: 2,
        parts: ['c4@6-7'],
      ),
      ReviewTestCall(
        key: 'removed test $closed/$saysSo',
        parent: 2,
        kind: ReviewTestKind.test,
        status: ReviewTestStatus.removed,
        title: saysSo,
        sentence: '$closed $saysSo',
        leaves: ['$closed $saysSo'],
        expects: 1,
        oldLine: 11,
        oldEnd: 13,
        removed: 2,
        parts: ['c4@8-9'],
      ),
      ReviewTestCall(
        key: 'removed test $closed/$keptNothing',
        parent: 2,
        kind: ReviewTestKind.test,
        status: ReviewTestStatus.removed,
        title: keptNothing,
        sentence: '$closed $keptNothing',
        leaves: ['$closed $keptNothing'],
        expects: 1,
        oldLine: 14,
        oldEnd: 16,
        removed: 2,
        parts: ['c4@11-12'],
      ),
      ReviewTestCall(
        key: 'removed label $integration',
        kind: ReviewTestKind.label,
        status: ReviewTestStatus.removed,
        title: integration,
        sentence: integration,
        leaves: [passes],
        oldLine: 18,
        oldEnd: 22,
        removed: 3,
        ownRemoved: 1,
        parts: ['c4@15'],
      ),
      ReviewTestCall(
        key: 'removed test $integration/$passes',
        parent: 5,
        kind: ReviewTestKind.test,
        status: ReviewTestStatus.removed,
        title: passes,
        sentence: passes,
        leaves: [passes],
        expects: 1,
        oldLine: 19,
        oldEnd: 21,
        removed: 2,
        parts: ['c4@16-17'],
      ),
    ],
  );

  /// The review's backend, its picker_test.dart removing them.
  static FakeBackend backend() => TestsPage.backend(
    review: TestsPage.reviewOf(picker: change),
    tests: const ReviewTests(head: ReviewPage.second, files: [file]),
  );
}

/// picker_test.dart as a review moves its test "when one is picked, then it
/// is kept." out of "Given a picker," into "Given a full picker,", and
/// changes the picker's setup there, the test then reading in its new
/// group (A364): the Given it left keeps its setup alone, no test of its
/// own. Every title and line is made up.
abstract final class MovedTests {
  static const picker = 'Given a picker,';
  static const full = 'Given a full picker,';
  static const kept = 'when one is picked, then it is kept.';

  /// The one change: the setup rewritten, the test moved.
  static final change = ReviewChange(
    id: 'c4',
    oldStart: 3,
    oldCount: 13,
    newStart: 3,
    newCount: 13,
    commits: [ReviewPage.second],
    lines: [
      _kept(3, 3, 'void main() {'),
      _kept(4, 4, "  group('$picker', () {"),
      _removed(5, '    final picker = Picker();'),
      _removed(6, "    test('$kept', () {"),
      _removed(7, '      expect(picker.pick(atlas), atlas);'),
      _removed(8, '    });'),
      _added(5, '    final picker = Picker(models: [atlas]);'),
      _kept(9, 6, '  });'),
      _kept(10, 7, "  group('$full', () {"),
      _kept(11, 8, "    test('when it opens, then it lists them.', () {"),
      _kept(12, 9, '      expect(full.models, isNotEmpty);'),
      _kept(13, 10, '    });'),
      _added(11, "    test('$kept', () {"),
      _added(12, '      expect(picker.pick(atlas), atlas);'),
      _added(13, '    });'),
      _kept(14, 14, '  });'),
      _kept(15, 15, '}'),
    ],
  );

  /// picker_test.dart as the server compares it.
  static const file = ReviewTestFile(
    path: TestsPage.pickerTest,
    reworded: 1,
    calls: [
      ReviewTestCall(
        key: 'group $picker',
        kind: ReviewTestKind.group,
        status: ReviewTestStatus.unchanged,
        title: picker,
        sentence: picker,
        setsUp: true,
        line: 4,
        end: 6,
        oldLine: 4,
        oldEnd: 9,
        added: 1,
        removed: 3,
        ownAdded: 1,
        ownRemoved: 1,
        parts: ['c4@2,6'],
      ),
      ReviewTestCall(
        key: 'group $full',
        kind: ReviewTestKind.group,
        status: ReviewTestStatus.unchanged,
        title: full,
        sentence: full,
        line: 7,
        end: 14,
        oldLine: 10,
        oldEnd: 14,
        added: 2,
      ),
      ReviewTestCall(
        key: 'test $full/when it opens, then it lists them.',
        parent: 1,
        kind: ReviewTestKind.test,
        status: ReviewTestStatus.unchanged,
        title: 'when it opens, then it lists them.',
        sentence: '$full when it opens, then it lists them.',
        expects: 1,
        line: 8,
        end: 10,
        oldLine: 11,
        oldEnd: 13,
      ),
      ReviewTestCall(
        key: 'test $full/$kept',
        parent: 1,
        kind: ReviewTestKind.test,
        status: ReviewTestStatus.reworded,
        title: kept,
        sentence: '$full $kept',
        was: '$picker $kept',
        expects: 1,
        line: 11,
        end: 13,
        oldLine: 6,
        oldEnd: 8,
        added: 2,
        removed: 2,
        parts: ['c4@3-4,12-13'],
      ),
    ],
  );

  /// The review's backend, its picker_test.dart moving the test.
  static FakeBackend backend() => TestsPage.backend(
    review: TestsPage.reviewOf(picker: change),
    tests: const ReviewTests(head: ReviewPage.second, files: [file]),
  );
}

/// picker_test.dart as a review rewords the title of its one test, "when
/// it is read, then it is kept." to "… kept whole.", its change its title's
/// line alone, the test's other lines read around it at the head with the
/// tokens its language's server gives them (A364): `kept` on line 5 read
/// as a method's name, as no grammar would. Every title and line is made
/// up.
abstract final class AroundTests {
  static const was = 'when it is read, then it is kept.';
  static const now = 'when it is read, then it is kept whole.';

  /// The test's line read around its change, and the word on it its
  /// language's server reads as a method's name.
  static const aroundLine = '    final kept = Picker.read();';
  static const named = 'kept';

  /// picker_test.dart at the head.
  static const atHead = [
    "import 'package:test/test.dart';",
    '',
    'void main() {',
    "  test('$now', () {",
    aroundLine,
    '    expect(kept.whole, isTrue);',
    '  });',
    '}',
  ];

  /// Its tokens at the head: `kept`, on line 5, a method's name.
  static const tokens = {
    5: [CodeToken(10, 4, CodeKind.method)],
  };

  /// The one change: the test's title's line rewritten.
  static final change = ReviewChange(
    id: 'c4',
    oldStart: 4,
    oldCount: 1,
    newStart: 4,
    newCount: 1,
    commits: [ReviewPage.second],
    lines: [
      _removed(4, "  test('$was', () {"),
      _added(4, "  test('$now', () {"),
    ],
  );

  /// picker_test.dart as the server compares it.
  static const file = ReviewTestFile(
    path: TestsPage.pickerTest,
    reworded: 1,
    calls: [
      ReviewTestCall(
        key: 'test $now',
        kind: ReviewTestKind.test,
        status: ReviewTestStatus.reworded,
        title: now,
        sentence: now,
        was: was,
        expects: 1,
        line: 4,
        end: 7,
        oldLine: 4,
        oldEnd: 7,
        added: 1,
        removed: 1,
        parts: ['c4'],
      ),
    ],
  );

  /// The review's backend, its picker_test.dart rewording the test.
  static FakeBackend backend() => TestsPage.backend(
    review: TestsPage.reviewOf(picker: change),
    tests: const ReviewTests(head: ReviewPage.second, files: [file]),
    atHead: atHead,
    tokens: tokens,
  );
}

/// A line of a made-up change around its lines, at [old] and [now].
ReviewLine _kept(int old, int now, String text) => ReviewLine(
  kind: ReviewLineKind.context,
  oldLine: old,
  newLine: now,
  text: text,
);

/// A line the second commit added, at [now].
ReviewLine _added(int now, String text) => ReviewLine(
  kind: ReviewLineKind.added,
  newLine: now,
  text: text,
  commit: ReviewPage.second,
);

/// A line the second commit removed, at [old].
ReviewLine _removed(int old, String text) => ReviewLine(
  kind: ReviewLineKind.removed,
  oldLine: old,
  text: text,
  commit: ReviewPage.second,
);
