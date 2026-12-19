import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/model/state.dart';
import 'package:ruddr_flutter/src/shell/on_its_way.dart' show onItsWayAfter;
import 'package:ruddr_flutter/src/theme/motion.dart';
import 'package:url_launcher/url_launcher.dart' show LaunchMode;

import '../support/links.dart';
import '../support/pages.dart';
import '../support/review_details.dart';
import '../support/review_fixtures.dart';
import '../support/review_lists.dart' show reviewCommitOf;
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import 'review_code_test.dart' show keepFirst, pickFirst, testFirst;
import 'team_review_test.dart' show added, openTeamReview;

// The review's details as page 4 drew them (A136; review-speed/p1 (6)): a
// changed line's changed words on a stronger ground; a change the code goes
// to flashing once; Open in VS Code in the code's head and in the
// definition's peek; and the peek following a name, listing its usages at
// its declaration and a class's implementations, a click on a place going
// there, Back returning.

/// The picker's lines the first change adds, after the one it removes.
const pickedLine = '    final picked = ref.watch(pickedProvider);';
const listedLine = '    return ModelList(models, picked: picked);';
const removedLine = '    return ModelList(models);';

/// The picker's lines the second change adds, with nothing removed.
const keepLine = '    state = model;';

/// The picker's line 5, before its first change, folded above it: its
/// import of `Model`.
const importLine = "import '../model/model.dart' show Model;";

/// The picker's line 25, between its changes, folded: a use of `Model`.
const fallbackLine = "  static const fallback = Model('none');";

/// The picker at its head, its line 5 [importLine] and its line 25
/// [fallbackLine].
final pickerLines = [
  for (final (at, line) in ReviewPage.pickerAtHead.indexed)
    switch (at) {
      4 => importLine,
      24 => fallbackLine,
      _ => line,
    },
];

/// The picker's test's second change, its lines 30 to 33, which the second
/// commit wrote: a model the tests pick, `FakeModel`, implementing `Model`
/// on its line 30.
const fakeModelLine = 'class FakeModel implements Model {';
const fakeModelChange = ReviewChange(
  id: 'c4',
  oldStart: 4,
  newStart: 30,
  newCount: 4,
  commits: [ReviewPage.second],
  lines: [
    ReviewLine(
      kind: ReviewLineKind.added,
      newLine: 30,
      text: fakeModelLine,
      commit: ReviewPage.second,
    ),
    ReviewLine(
      kind: ReviewLineKind.added,
      newLine: 31,
      text: '  @override',
      commit: ReviewPage.second,
    ),
    ReviewLine(
      kind: ReviewLineKind.added,
      newLine: 32,
      text: "  String get name => 'fake';",
      commit: ReviewPage.second,
    ),
    ReviewLine(
      kind: ReviewLineKind.added,
      newLine: 33,
      text: '}',
      commit: ReviewPage.second,
    ),
  ],
);

/// Where `ModelList`, on the picker's line 13, is defined: a class of
/// `model_list.dart`, which the review doesn't change, holding a list of
/// `Model`s on its line 6.
const modelList = 'ruddr_flutter/lib/src/shell/model_list.dart';
const modelListDefined = (
  path: modelList,
  side: CodeSide.head,
  line: 3,
  start: 6,
  length: 9,
  text: 'class ModelList extends StatelessWidget {',
);
const modelListLines = [
  "import '../model/model.dart';",
  '',
  'class ModelList extends StatelessWidget {',
  '  const ModelList(this.models, {super.key, this.picked});',
  '',
  '  final List<Model> models;',
  '  final Model? picked;',
  '}',
];

/// Where `model` is declared, `pick`'s parameter on the picker's line 41,
/// as its own definition there says.
const modelDeclared = (
  page: ReviewPage.id,
  path: ReviewPage.picker,
  side: CodeSide.head,
  line: 41,
  start: 18,
);

/// Where `Model`, on the picker's line 41, is defined: a class of
/// `lib/model.dart`, which the review doesn't change.
const modelClass = 'ruddr_flutter/lib/src/model/model.dart';
const modelClassDefined = (
  path: modelClass,
  side: CodeSide.head,
  line: 3,
  start: 6,
  length: 5,
  text: 'class Model {',
);

/// Where `Model` is declared, on `lib/model.dart`'s line 3.
const modelClassDeclared = (
  page: ReviewPage.id,
  path: modelClass,
  side: CodeSide.head,
  line: 3,
  start: 6,
);

/// `lib/model.dart` at the head, as the review reads it there.
const modelClassLines = [
  '// A model to pick.',
  '',
  'class Model {',
  '  const Model(this.name);',
  '',
  '  final String name;',
  '}',
];

/// A use of a name on the picker's line [line], at [start], its text
/// [text], which the review changes when [changed].
CodeUse useOn(int line, int start, String text, {bool changed = false}) => (
  place: (
    path: ReviewPage.picker,
    side: CodeSide.head,
    line: line,
    start: start,
    length: 5,
    text: text,
  ),
  changed: changed,
  generated: false,
);

/// The picker's review read in kestrel's folder in WSL, its picker as
/// [pickerLines] has it, its test with a second change,
/// [fakeModelChange]; its language knowing where `model`, `Model` and
/// `ModelList` are defined, `model`'s usages, `Model`'s on the picker's
/// lines 5, 25 and 41, and `Model`'s one implementation, the test's
/// `FakeModel`.
/// What the picker's language says uses `model` and `Model`, and
/// implements `Model`: model's 3 usages on the picker's lines 42 to 44,
/// Model's on its lines 5, 25 and 41, and Model's implementation on its
/// test's line 30.
final Map<(CodeUses, ReviewPosition), List<CodeUse>> modelUses = {
  (CodeUses.usages, modelDeclared): [
    useOn(42, 8, '    if (model == state) return;', changed: true),
    useOn(43, 12, keepLine, changed: true),
    useOn(44, 10, '    _keep(model);'),
  ],
  (CodeUses.usages, modelClassDeclared): [
    useOn(5, 35, importLine),
    useOn(25, 26, fallbackLine),
    useOn(41, 12, '  void pick(Model model) {', changed: true),
  ],
  (CodeUses.implementations, modelClassDeclared): [
    (
      place: (
        path: ReviewPage.pickerTest,
        side: CodeSide.head,
        line: 30,
        start: 6,
        length: 9,
        text: fakeModelLine,
      ),
      changed: true,
      generated: false,
    ),
  ],
};

/// The review's picker and test, read by their language, which says what
/// uses and implements its names as [uses] has it, [modelUses] by default.
FakeBackend detailsBackend({
  Map<(CodeUses, ReviewPosition), List<CodeUse>>? uses,
}) => ReviewPage.backend(
  review: reviewOnDisk(
    files: const [
      ReviewFile(
        path: ReviewPage.picker,
        changes: [ReviewPage.pickChange, ReviewPage.keepChange],
      ),
      ReviewFile(
        path: ReviewPage.pickerTest,
        changes: [ReviewPage.testChange, fakeModelChange],
      ),
    ],
    state: ReviewPage.stateOf(testChanges: const ['c3', 'c4']),
  ).withCode(ReviewPage.picker, ReviewPage.pickerCode),
  definitions: {
    ...ReviewPage.definitions,
    modelDeclared: [ReviewPage.modelDefined],
    (
      page: ReviewPage.id,
      path: ReviewPage.picker,
      side: CodeSide.head,
      line: 41,
      start: 12,
    ): [
      modelClassDefined,
    ],
    modelClassDeclared: [modelClassDefined],
    (
      page: ReviewPage.id,
      path: ReviewPage.picker,
      side: CodeSide.head,
      line: 13,
      start: 11,
    ): [
      modelListDefined,
    ],
    (
      page: ReviewPage.id,
      path: modelList,
      side: CodeSide.head,
      line: 6,
      start: 13,
    ): [
      modelClassDefined,
    ],
  },
  files: {
    (ReviewPage.id, modelClass, CodeSide.head): modelClassLines,
    (ReviewPage.id, modelList, CodeSide.head): modelListLines,
    (ReviewPage.id, ReviewPage.picker, CodeSide.head): pickerLines,
  },
  uses: uses ?? modelUses,
);

/// The picker's line 42, which uses `model`.
const line42 = '    if (model == state) return;';

/// The definition of `model`, on line 42, open under its line.
Future<void> openModelPeek(WidgetTester tester, FakeBackend backend) async {
  await startWithReview(tester, backend);
  await openReviewExpanded(tester);
  await ctrlClickWord(tester, line42, 'model');
}

/// `Model`'s usages listed in the peek under line 42, followed there from
/// `model`'s definition to `Model`'s and then to where it's declared.
Future<void> listModelUsages(WidgetTester tester, FakeBackend backend) async {
  await openModelPeek(tester, backend);
  await clickPeekWord(tester, 41, 'Model');
  await clickPeekWord(tester, 3, 'Model');
}

/// The read of the lines between the picker's changes, its fold's.
const foldRead = '${ReviewPage.picker} head 15–40';

/// Where the team's work is read, its coordinator's folder in WSL, and
/// where A110's code is, its member's worktree.
const teamFolder = '/home/you/code/pebble_sync';
const a110Worktree = '/home/you/code/pebble_sync-implementer';

/// Sync v2's team's work read in [teamFolder] through WSL's Ubuntu:
/// `retry.dart`, which landed on sync-v2, and A110's `card.dart`, not
/// landed, read in [a110Worktree].
FakeBackend teamBackend() => TeamReview.backend(
  review: TeamReview.reviewOf(
    path: teamFolder,
    wslDistro: 'Ubuntu',
    folders: const [
      ReviewFolder(
        key: '',
        name: 'pebble_sync',
        branch: 'sync-v2',
        base: TeamReview.base,
        head: TeamReview.landed,
        started: true,
        path: teamFolder,
      ),
      ReviewFolder(
        key: 'A110',
        name: 'A110',
        branch: 'sync-v2',
        base: TeamReview.landed,
        head: TeamReview.a110,
        path: a110Worktree,
      ),
    ],
    units: const [
      ReviewUnit(
        key: 'A110',
        name: 'A110',
        title: 'A card opens around your pointer',
        member: 'implementer',
        reviewer: 'reviewer',
        status: UnitStatus.review,
        round: 2,
      ),
    ],
    files: [
      ReviewFile(
        path: 'lib/sync/retry.dart',
        folderPath: 'lib/sync/retry.dart',
        changes: [
          added('r1', ['retryOnce(upload);'], TeamReview.landed),
        ],
      ),
      ReviewFile(
        path: 'A110/lib/src/shell/card.dart',
        folderKey: 'A110',
        folderPath: 'lib/src/shell/card.dart',
        changes: [
          added('a1', ['card.show();'], TeamReview.a110),
        ],
      ),
    ],
    commits: [
      ReviewCommit(
        sha: TeamReview.landed,
        subject: 'feat: Retry each upload once',
        author: 'coordinator',
        at: DateTime(2026, 11, 6, 15),
        files: const ['lib/sync/retry.dart'],
        changes: const ['r1'],
      ),
      ReviewCommit(
        sha: TeamReview.a110,
        key: 'A110@${TeamReview.a110}',
        folderKey: 'A110',
        subject: 'A110, its patch',
        author: 'implementer',
        at: DateTime(2026, 11, 6, 17),
        files: const ['A110/lib/src/shell/card.dart'],
      ),
    ],
  ),
);

/// Open in VS Code in the code's head.
Finder get headVsCode => inReview(find.bySemanticsLabel('Open in VS Code'));

void main() {
  readsSemantics();

  group(
    "Given the picker's review given the window, none of its changes marked,",
    () {
      late FakeBackend backend;

      setUp(() => backend = ReviewPage.backend());

      testWidgets(
        'when it opens, '
        "then the line the first change adds after the one it removes shows ', picked: picked' changed, the line it adds before it shows itself changed whole, and the removed line none.",
        (tester) async {
          await startWithReview(tester, backend);

          await openReviewExpanded(tester);

          expect(
            (
              listed: wordsMarkedOn(tester, listedLine).join('|'),
              picked: wordsMarkedOn(tester, pickedLine).join('|'),
              removed: wordsMarkedOn(tester, removedLine).join('|'),
            ),
            (
              listed: ', picked: picked',
              picked: 'final picked = ref.watch(pickedProvider);',
              removed: '',
            ),
          );
        },
      );

      testWidgets('when it opens, '
          'then the lines the second change only adds show no word changed.', (
        tester,
      ) async {
        await startWithReview(tester, backend);

        await openReviewExpanded(tester);

        expect([
          ...wordsMarkedOn(tester, '    if (model == state) return;'),
          ...wordsMarkedOn(tester, keepLine),
        ], isEmpty);
      });

      testWidgets(
        'when Space is pressed after a click on the code and the frames pass as the code goes on to the second change, '
        "then the second change's first line flashes once as the code lands and settles to no flash.",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.tap(inReviewCode(find.text(pickFirst)));
          await tester.pump();

          await tester.sendKeyEvent(LogicalKeyboardKey.space);
          final flashes = await flashesAsFramesPass(
            tester,
            keepFirst,
            frames: 16,
            step: Motion.full.short ~/ 4,
          );

          expect(
            (once: flashesOnce(flashes), last: flashes.last),
            (once: true, last: 0.0),
          );
        },
      );
    },
  );

  testWidgets(
    "Given the picker's review given the window, none of its changes marked, the system's animations off, "
    'when Space is pressed after a click on the code and the frames pass, '
    "then the second change's first line shows at every frame, with no flash.",
    (tester) async {
      setReducedMotion(tester);
      await startWithReview(tester, ReviewPage.backend());
      await openReviewExpanded(tester);
      await tester.tap(inReviewCode(find.text(pickFirst)));
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      final flashes = await flashesAsFramesPass(
        tester,
        keepFirst,
        frames: 6,
        step: Motion.full.short,
      );

      expect(flashes, everyElement(0));
    },
  );

  group(
    "Given the picker's review given the window, none of its changes marked, its first change in front of you as the review opens,",
    () {
      late FakeBackend backend;

      setUp(() => backend = ReviewPage.backend());

      testWidgets(
        "when the picker's test is opened from the list and the frames pass as the code goes there, "
        "then the code shows the test's first change, and its first line never flashes.",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await tester.tap(inReviewList(find.text('picker_test.dart')));
          final flashes = await flashesAsFramesPass(
            tester,
            testFirst,
            frames: 16,
            step: Motion.full.short ~/ 4,
          );

          expect(
            (
              shown: flashes.last != null,
              flashed: flashes.any((flash) => (flash ?? 0) > 0),
            ),
            (shown: true, flashed: false),
          );
        },
      );

      testWidgets(
        "when the picker's test and after it the picker are opened from the list, The change after is clicked, and the frames pass as the code goes on, "
        "then the picker's second change's first line flashes once as the code lands and settles to no flash.",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.tap(inReviewList(find.text('picker_test.dart')));
          await letPageSettle(tester);
          await tester.tap(inReviewList(find.text('picker.dart')));
          await letPageSettle(tester);

          await tester.tap(inReview(find.bySemanticsLabel('The change after')));
          final flashes = await flashesAsFramesPass(
            tester,
            keepFirst,
            frames: 16,
            step: Motion.full.short ~/ 4,
          );

          expect(
            (once: flashesOnce(flashes), last: flashes.last),
            (once: true, last: 0.0),
          );
        },
      );
    },
  );

  group(
    "Given the picker's review given the window, read in kestrel's folder in WSL,",
    () {
      late FakeBackend backend;
      late OpenedLinks links;

      setUp(() {
        backend = detailsBackend();
        links = OpenedLinks();
      });

      testWidgets(
        "when Open in VS Code in the code's head is clicked, "
        'then VS Code opens the picker through WSL at the first line its first change adds.',
        (tester) async {
          await startWithReview(tester, backend, overrides: [links.override]);
          await openReviewExpanded(tester);

          await tester.tap(headVsCode);
          await letPageSettle(tester);

          expect(links.opened, [
            (
              Uri.parse(
                'vscode://vscode-remote/wsl+Ubuntu$reviewFolder/'
                '${ReviewPage.picker}:12',
              ),
              LaunchMode.externalApplication,
            ),
          ]);
        },
      );

      testWidgets(
        'when model on line 42 is clicked with Ctrl held and then Open in VS Code in its definition, '
        'then VS Code opens the picker through WSL at line 41, where model is declared.',
        (tester) async {
          await startWithReview(tester, backend, overrides: [links.override]);
          await openReviewExpanded(tester);
          await ctrlClickWord(
            tester,
            '    if (model == state) return;',
            'model',
          );

          await tester.tap(peekAction('Open in VS Code'));
          await letPageSettle(tester);

          expect(links.opened, [
            (
              Uri.parse(
                'vscode://vscode-remote/wsl+Ubuntu$reviewFolder/'
                '${ReviewPage.picker}:41',
              ),
              LaunchMode.externalApplication,
            ),
          ]);
        },
      );
    },
  );

  group(
    "Given Sync v2's team's work given the window, read in its coordinator's folder in WSL, retry.dart landed on sync-v2 and A110's card.dart not landed, read in its member's worktree,",
    () {
      late FakeBackend backend;
      late OpenedLinks links;

      setUp(() {
        backend = teamBackend();
        links = OpenedLinks();
      });

      testWidgets(
        "when Landed since main and then Open in VS Code in the code's head are clicked, "
        "then VS Code opens retry.dart in the coordinator's folder through WSL at its first line.",
        (tester) async {
          await openTeamReview(tester, backend, overrides: [links.override]);
          await tester.tap(
            inReview(find.bySemanticsLabel('Landed since main, 1')),
          );
          await letPageSettle(tester);

          await tester.tap(headVsCode);
          await letPageSettle(tester);

          expect(links.opened, [
            (
              Uri.parse(
                'vscode://vscode-remote/wsl+Ubuntu$teamFolder/'
                'lib/sync/retry.dart:1',
              ),
              LaunchMode.externalApplication,
            ),
          ]);
        },
      );

      testWidgets(
        "when A110's row and then Open in VS Code in the code's head are clicked, "
        "then VS Code opens card.dart in A110's member's worktree through WSL at its first line.",
        (tester) async {
          await openTeamReview(tester, backend, overrides: [links.override]);
          await tester.tap(
            inReviewList(find.text('A110 A card opens around your pointer')),
          );
          await letPageSettle(tester);

          await tester.tap(headVsCode);
          await letPageSettle(tester);

          expect(links.opened, [
            (
              Uri.parse(
                'vscode://vscode-remote/wsl+Ubuntu$a110Worktree/'
                'lib/src/shell/card.dart:1',
              ),
              LaunchMode.externalApplication,
            ),
          ]);
        },
      );
    },
  );

  group(
    "Given model's definition open under the picker's line 42, its language knowing no usage of model and no implementation of Model,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = detailsBackend(
          uses: {
            (CodeUses.usages, modelDeclared): const [],
            (CodeUses.implementations, modelClassDeclared): const [],
          },
        ),
      );

      testWidgets(
        "when model, where it's declared on the peek's line 41, is clicked, "
        'then the peek says model has no usages (A251).',
        (tester) async {
          await openModelPeek(tester, backend);

          await clickPeekWord(tester, 41, 'model');

          expect(inPeek(find.text('model has no usages')), findsOneWidget);
        },
      );

      testWidgets(
        "when model, where it's declared on the peek's line 41, is clicked, and j goes to the picker's next change, "
        'then the peek still says model has no usages, with Back (A251).',
        (tester) async {
          await openModelPeek(tester, backend);
          await clickPeekWord(tester, 41, 'model');

          await tester.sendKeyEvent(LogicalKeyboardKey.keyJ);
          await letPageSettle(tester);

          expect(
            (
              pill: pillOf(tester),
              none: inPeek(find.text('model has no usages')).evaluate().length,
              back: inPeek(find.bySemanticsLabel('Back')).evaluate().length,
            ),
            (pill: '2 of 2', none: 1, back: 1),
          );
        },
      );

      testWidgets(
        "when Model on the peek's line 41 and then Implementations are clicked, "
        'then the peek says Model has no implementations (A251).',
        (tester) async {
          await openModelPeek(tester, backend);
          await clickPeekWord(tester, 41, 'Model');

          await tester.tap(peekAction('Implementations'));
          await letPageSettle(tester);

          expect(
            inPeek(find.text('Model has no implementations')),
            findsOneWidget,
          );
        },
      );
    },
  );

  group(
    "Given model's definition open under the picker's line 42, its language knowing model's usages, Model's on the picker's lines 5, 25 and 41, and Model's implementation on its test's line 30,",
    () {
      late FakeBackend backend;

      setUp(() => backend = detailsBackend());

      testWidgets(
        "when model, where it's declared on the peek's line 41, is clicked, "
        "then the peek lists model's 3 usages, each where it is, whether the review changes it, and its line.",
        (tester) async {
          await openModelPeek(tester, backend);

          await clickPeekWord(tester, 41, 'model');

          expect(
            (head: peekHeadOf(tester), uses: peekUsesOf(tester).join('|')),
            (
              head: '3 usages of model',
              uses:
                  'picker.dart:42 changed if (model == state) return;|'
                  'picker.dart:43 changed state = model;|'
                  'picker.dart:44 _keep(model);',
            ),
          );
        },
      );

      testWidgets(
        "when model, where it's declared on the peek's line 41, is clicked while its usages are on their way, and the wait holds, "
        "then the peek shows still bars where its usages will come, which a screen reader reads as finding model's usages.",
        (tester) async {
          await openModelPeek(tester, backend);
          final held = Completer<void>();
          addTearDown(held.complete);
          backend.reviewUsesHeld[(CodeUses.usages, modelDeclared)] =
              held.future;

          await tapPeekWord(tester, 41, 'model');
          await tester.pump();
          await tester.pump(onItsWayAfter);
          await tester.pump();

          expect(
            (
              bars: barsIn(theDefinition).evaluate().isNotEmpty,
              said: inPeek(
                find.bySemanticsLabel("Finding model's usages"),
              ).evaluate().length,
            ),
            (bars: true, said: 1),
          );
        },
      );

      testWidgets(
        "when model, where it's declared on the peek's line 41, and then Back are clicked, "
        "then the peek shows model's definition again.",
        (tester) async {
          await openModelPeek(tester, backend);
          await clickPeekWord(tester, 41, 'model');

          await tester.tap(peekAction('Back'));
          await letPageSettle(tester);

          expect(
            peekHeadOf(tester),
            'Definition ${ReviewPage.picker}:41 this repo',
          );
        },
      );

      testWidgets(
        "when model, where it's declared on the peek's line 41, then its usage on line 43 are clicked, and the frames pass as the code goes there, "
        "then the peek closes, and the second change's lines flash once as the code lands and settle to no flash.",
        (tester) async {
          await openModelPeek(tester, backend);
          await clickPeekWord(tester, 41, 'model');

          await tester.tap(inPeek(find.text('picker.dart:43')));
          final flashes = await flashesAsFramesPass(
            tester,
            keepLine,
            frames: 16,
            step: Motion.full.short ~/ 4,
          );

          expect(
            (
              peek: theDefinition.evaluate().length,
              once: flashesOnce(flashes),
              last: flashes.last,
            ),
            (peek: 0, once: true, last: 0.0),
          );
        },
      );

      testWidgets(
        "when Model on the peek's line 41, then Model where it's declared on its line 3, then its usage on the picker's line 25 are clicked, and the frames pass as the code goes there, "
        'then the lines between the changes open, and line 25 flashes once as the code lands and settles to no flash.',
        (tester) async {
          await openModelPeek(tester, backend);
          await clickPeekWord(tester, 41, 'Model');
          await clickPeekWord(tester, 3, 'Model');

          await tester.tap(inPeek(find.text('picker.dart:25')));
          final flashes = await flashesAsFramesPass(
            tester,
            fallbackLine,
            frames: 24,
            step: Motion.full.short ~/ 4,
          );

          expect(
            (once: flashesOnce(flashes), last: flashes.last),
            (once: true, last: 0.0),
          );
        },
      );

      testWidgets(
        "when Model on the peek's line 41, then Model where it's declared on its line 3, then its usage on the picker's line 5 are clicked, and the frames pass as the code goes there, "
        'then the lines above the first change open, and line 5 flashes once as the code lands and settles to no flash, as a line between the changes does (review.md, *Round 5*: every run of lines folds and opens the same way).',
        (tester) async {
          await openModelPeek(tester, backend);
          await clickPeekWord(tester, 41, 'Model');
          await clickPeekWord(tester, 3, 'Model');

          await tester.tap(inPeek(find.text('picker.dart:5')));
          final flashes = await flashesAsFramesPass(
            tester,
            importLine,
            frames: 24,
            step: Motion.full.short ~/ 4,
          );

          expect(
            (once: flashesOnce(flashes), last: flashes.last),
            (once: true, last: 0.0),
          );
        },
      );

      testWidgets("when Model on the peek's line 41 is clicked, "
          "then the peek follows it to its class's definition in model.dart.", (
        tester,
      ) async {
        await openModelPeek(tester, backend);

        await clickPeekWord(tester, 41, 'Model');

        expect(
          (head: peekHeadOf(tester), lines: definitionLines(tester)[2]),
          (
            head: 'Definition $modelClass:3 this repo',
            lines: '@3 class Model {',
          ),
        );
      });

      testWidgets(
        "when Model on the peek's line 41 and then Implementations are clicked, "
        "then the peek lists Model's 1 implementation, in the picker's test.",
        (tester) async {
          await openModelPeek(tester, backend);
          await clickPeekWord(tester, 41, 'Model');

          await tester.tap(peekAction('Implementations'));
          await letPageSettle(tester);

          expect(
            (head: peekHeadOf(tester), uses: peekUsesOf(tester).join('|')),
            (
              head: '1 implementation of Model',
              uses: 'picker_test.dart:30 changed $fakeModelLine',
            ),
          );
        },
      );

      testWidgets(
        "when the picker's row in the list, model on line 42 with Ctrl held, Model on the peek's line 41, Implementations and its implementation are clicked, and the frames pass as the code goes there, "
        "then the peek closes, and the test's second change, where FakeModel is, flashes once as the code lands and settles to no flash.",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.tap(inReviewList(find.text('picker.dart')));
          await letPageSettle(tester);
          await ctrlClickWord(
            tester,
            '    if (model == state) return;',
            'model',
          );
          await clickPeekWord(tester, 41, 'Model');
          await tester.tap(peekAction('Implementations'));
          await letPageSettle(tester);

          await tester.tap(inPeek(find.text('picker_test.dart:30')));
          final flashes = await flashesAsFramesPass(
            tester,
            fakeModelLine,
            frames: 24,
            step: Motion.full.short ~/ 4,
          );

          expect(
            (
              peek: theDefinition.evaluate().length,
              once: flashesOnce(flashes),
              last: flashes.last,
            ),
            (peek: 0, once: true, last: 0.0),
          );
        },
      );
    },
  );

  testWidgets(
    "Given the picker's review given the window, its first commit's changes shown from History, ModelList's definition open under the picker's line 13, its language knowing Model's usages on the picker's lines 5, 25 and 41, "
    "when Model on the peek's line 6, then Model where it's declared on its line 3, then its usage on the picker's line 41, in the second change the first commit's view leaves out, are clicked, and the frames pass as the code goes there, "
    'then the second change flashes once as the code lands and settles to no flash.',
    (tester) async {
      await startWithReview(tester, detailsBackend());
      await openReviewExpanded(tester);
      await tester.tap(inReviewList(find.text('Commits')));
      await letPageSettle(tester);
      await reviewCommitOf(tester, 'Pick a model by its name');
      await ctrlClickWord(tester, listedLine, 'ModelList');
      await clickPeekWord(tester, 6, 'Model');
      await clickPeekWord(tester, 3, 'Model');

      await tester.tap(inPeek(find.text('picker.dart:41')));
      final flashes = await flashesAsFramesPass(
        tester,
        keepFirst,
        frames: 24,
        step: Motion.full.short ~/ 4,
      );

      expect(
        (once: flashesOnce(flashes), last: flashes.last),
        (once: true, last: 0.0),
      );
    },
  );

  group(
    "Given the picker's review given the window, its language knowing model's and Model's usages, the lines between the picker's changes slow to come,",
    () {
      late FakeBackend backend;
      late Completer<void> held;

      setUp(() {
        backend = detailsBackend();
        // Sync, so that its completing in a test resumes the read there,
        // in the test's own clock, though it was made out of it.
        held = Completer<void>.sync();
        backend.reviewLinesHeldAt[foldRead] = held.future;
        addTearDown(() {
          if (!held.isCompleted) held.complete();
        });
      });

      testWidgets(
        "when Model's usage on line 25 is clicked from its usages in the peek, the picker's test's row in the list is clicked, and the lines then come, "
        "then the code stays on the picker's test.",
        (tester) async {
          await listModelUsages(tester, backend);
          await tester.tap(inPeek(find.text('picker.dart:25')));
          await letPageSettle(tester);

          await tester.tap(inReviewList(find.text('picker_test.dart')));
          await letPageSettle(tester);
          held.complete();
          await letPageSettle(tester);

          expect(
            (
              test: codeLine(fakeModelLine).evaluate().length,
              picker: codeLine(keepFirst).evaluate().length,
            ),
            (test: 1, picker: 0),
          );
        },
      );

      testWidgets(
        "when Model's usage on line 25 is clicked from its usages in the peek, model on line 42 is clicked with Ctrl held, and the lines then come as the frames pass, "
        "then model's definition stands open, and line 25 never flashes.",
        (tester) async {
          await listModelUsages(tester, backend);
          await tester.tap(inPeek(find.text('picker.dart:25')));
          await letPageSettle(tester);

          await ctrlClickWord(tester, line42, 'model');
          held.complete();
          final flashes = await flashesAsFramesPass(
            tester,
            fallbackLine,
            frames: 24,
            step: Motion.full.short ~/ 4,
          );

          expect(
            (
              head: peekHeadOf(tester),
              flashed: flashes.any((flash) => (flash ?? 0) > 0),
            ),
            (
              head: 'Definition ${ReviewPage.picker}:41 this repo',
              flashed: false,
            ),
          );
        },
      );

      testWidgets(
        "when Model's usage on line 25 is clicked from its usages in the peek, model on line 42 with Ctrl held and then model where it's declared on the peek's line 41 are clicked, and the lines then come as the frames pass, "
        "then the peek lists model's usages, and line 25 never flashes.",
        (tester) async {
          await listModelUsages(tester, backend);
          await tester.tap(inPeek(find.text('picker.dart:25')));
          await letPageSettle(tester);

          await ctrlClickWord(tester, line42, 'model');
          await clickPeekWord(tester, 41, 'model');
          held.complete();
          final flashes = await flashesAsFramesPass(
            tester,
            fallbackLine,
            frames: 24,
            step: Motion.full.short ~/ 4,
          );

          expect(
            (
              head: peekHeadOf(tester),
              flashed: flashes.any((flash) => (flash ?? 0) > 0),
            ),
            (head: '3 usages of model', flashed: false),
          );
        },
      );

      testWidgets(
        "when Model's usage on line 25 is clicked from its usages in the peek, model on line 42 with Ctrl held and then the peek's Close are clicked, and the lines then come as the frames pass, "
        'then no peek stands, and line 25 never flashes.',
        (tester) async {
          await listModelUsages(tester, backend);
          await tester.tap(inPeek(find.text('picker.dart:25')));
          await letPageSettle(tester);

          await ctrlClickWord(tester, line42, 'model');
          await tester.tap(peekAction('Close'));
          held.complete();
          final flashes = await flashesAsFramesPass(
            tester,
            fallbackLine,
            frames: 24,
            step: Motion.full.short ~/ 4,
          );

          expect(
            (
              peek: theDefinition.evaluate().length,
              flashed: flashes.any((flash) => (flash ?? 0) > 0),
            ),
            (peek: 0, flashed: false),
          );
        },
      );
    },
  );

  testWidgets(
    "Given the picker's review docked beside the chat, the picker's code open, its language knowing model's and Model's usages, the lines between the picker's changes slow to come, "
    "when Model's usage on line 25 is clicked from its usages in the peek, the list's button is clicked, and the lines then come, "
    'then the list stands alone, with no code.',
    (tester) async {
      final backend = detailsBackend();
      final held = Completer<void>();
      addTearDown(() {
        if (!held.isCompleted) held.complete();
      });
      backend.reviewLinesHeldAt[foldRead] = held.future;
      await startWithReview(tester, backend);
      await openReviewDocked(tester);
      await ctrlClickWord(tester, line42, 'model');
      await clickPeekWord(tester, 41, 'Model');
      await clickPeekWord(tester, 3, 'Model');
      await tester.tap(inPeek(find.text('picker.dart:25')));
      await letPageSettle(tester);

      await tester.tap(listButton);
      await letPageSettle(tester);
      held.complete();
      await letPageSettle(tester);

      expect(
        (
          list: reviewList.evaluate().length,
          code: reviewCode.evaluate().length,
        ),
        (list: 1, code: 0),
      );
    },
  );
}
