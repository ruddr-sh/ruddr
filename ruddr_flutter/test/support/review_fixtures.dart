import 'dart:async';

import 'package:clock/clock.dart';
import 'package:ruddr_client/review_notes.dart' show reviewItselfPath;

import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/backend/reconnecting.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show Chat;
import 'package:ruddr_flutter/src/model/files.dart' show FilesFile;
import 'package:ruddr_flutter/src/model/highlight.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/model/state.dart' show StateView, UnitStatus;
import 'package:ruddr_flutter/src/model/thread.dart';

import 'decision_fixtures.dart';
import 'fixtures.dart';
import 'page_fixtures.dart';
import 'state_page_fixtures.dart';

/// A review of Design pages' branch (A101; round 2 of design page 4): two
/// files of the app's model picker, made up, the first with two changes
/// 26 lines apart, the second added whole, and the two commits that wrote
/// them. Nothing of any repository is read.
abstract final class ReviewPage {
  static const id = PageId(7);

  /// Design pages, whose agent answers the review's notes.
  static final chat = PagesPage.chat;

  static const picker = 'ruddr_flutter/lib/src/shell/picker.dart';
  static const pickerTest = 'ruddr_flutter/test/shell/picker_test.dart';

  static const base = 'b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0';
  static const first = 'a1a1a1a1a1a1a1a1a1a1a1a1a1a1a1a1a1a1a1a1';
  static const second = 'c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2';

  /// A third commit, which lands on the branch as you review it.
  static const third = 'd3d3d3d3d3d3d3d3d3d3d3d3d3d3d3d3d3d3d3d3';

  /// What the picker was called at the review's base, before the branch
  /// renamed it.
  static const oldPicker = 'ruddr_flutter/lib/src/shell/old_picker.dart';

  /// The picker renamed from [oldPicker], with its two changes.
  static const renamedPicker = ReviewFile(
    path: picker,
    from: oldPicker,
    status: ReviewFileStatus.renamed,
    changes: [pickChange, keepChange],
  );

  /// The review's row, beside its page: a review of the chat's branch,
  /// its notes going together until Send notes.
  static final row = AgentPage(
    id: id,
    project: PagesPage.page.project,
    topic: 'review-picker',
    chat: chat.id,
    file: '',
    latestVersion: 0,
    kind: PageKind.review,
    openedAt: DateTime(2026, 11, 6, 13, 40),
    notes: PageNotes.together,
  );

  /// The picker's first change, around its build: a line the first commit
  /// takes out and one it puts in, then one the second commit wrote.
  static const pickChange = ReviewChange(
    id: 'c1',
    oldStart: 10,
    oldCount: 4,
    newStart: 10,
    newCount: 5,
    commits: [first, second],
    lines: [
      ReviewLine(
        kind: ReviewLineKind.context,
        oldLine: 10,
        newLine: 10,
        text: '  Widget build(BuildContext context, WidgetRef ref) {',
      ),
      ReviewLine(
        kind: ReviewLineKind.context,
        oldLine: 11,
        newLine: 11,
        text: '    final models = ref.watch(modelsProvider);',
      ),
      ReviewLine(
        kind: ReviewLineKind.removed,
        oldLine: 12,
        text: '    return ModelList(models);',
        commit: first,
      ),
      ReviewLine(
        kind: ReviewLineKind.added,
        newLine: 12,
        text: '    final picked = ref.watch(pickedProvider);',
        commit: first,
      ),
      ReviewLine(
        kind: ReviewLineKind.added,
        newLine: 13,
        text: '    return ModelList(models, picked: picked);',
        commit: second,
      ),
      ReviewLine(
        kind: ReviewLineKind.context,
        oldLine: 13,
        newLine: 14,
        text: '  }',
      ),
    ],
  );

  /// The picker's second change, 26 lines after the first, which the
  /// second commit wrote: two lines into its pick.
  static const keepChange = ReviewChange(
    id: 'c2',
    oldStart: 40,
    oldCount: 3,
    newStart: 41,
    newCount: 5,
    commits: [second],
    lines: [
      ReviewLine(
        kind: ReviewLineKind.context,
        oldLine: 40,
        newLine: 41,
        text: '  void pick(Model model) {',
      ),
      ReviewLine(
        kind: ReviewLineKind.added,
        newLine: 42,
        text: '    if (model == state) return;',
        commit: second,
      ),
      ReviewLine(
        kind: ReviewLineKind.added,
        newLine: 43,
        text: '    state = model;',
        commit: second,
      ),
      ReviewLine(
        kind: ReviewLineKind.context,
        oldLine: 41,
        newLine: 44,
        text: '    _keep(model);',
      ),
      ReviewLine(
        kind: ReviewLineKind.context,
        oldLine: 42,
        newLine: 45,
        text: '  }',
      ),
    ],
  );

  /// [change] as it stands once [lines] lines were written over it.
  static ReviewChange pushedDown(ReviewChange change, int lines) =>
      ReviewChange(
        id: change.id,
        oldStart: change.oldStart,
        oldCount: change.oldCount,
        newStart: change.newStart + lines,
        newCount: change.newCount,
        commits: change.commits,
        lines: [
          for (final line in change.lines)
            ReviewLine(
              kind: line.kind,
              oldLine: line.oldLine,
              newLine: switch (line.newLine) {
                final line? => line + lines,
                null => null,
              },
              text: line.text,
              commit: line.commit,
            ),
        ],
      );

  /// The picker's 45 lines at the review's head, as its two changes leave
  /// them, the others made up, each saying its number.
  static final pickerAtHead = [
    for (var number = 1; number <= 45; number++)
      switch (number) {
        10 => '  Widget build(BuildContext context, WidgetRef ref) {',
        11 => '    final models = ref.watch(modelsProvider);',
        12 => '    final picked = ref.watch(pickedProvider);',
        13 => '    return ModelList(models, picked: picked);',
        14 || 45 => '  }',
        41 => '  void pick(Model model) {',
        42 => '    if (model == state) return;',
        43 => '    state = model;',
        44 => '    _keep(model);',
        _ => "  // The picker's line $number.",
      },
  ];

  /// The line that opens the picker's class, PickerView.
  static const pickerClassLine = 'class PickerView extends ConsumerWidget {';

  /// The picker's 45 lines at the head, its line 9 opening its class
  /// ([pickerClassLine]), whose scope [pickerScopes] reads.
  static final pickerInClass = [
    for (final (at, line) in pickerAtHead.indexed)
      at + 1 == 9 ? pickerClassLine : line,
  ];

  /// The picker's symbols at the head as Dart's server reads them, when
  /// its line 9 opens its class ([pickerInClass]): PickerView, from its
  /// line 9 to its last, holding build, lines 10 to 14, and pick, lines 41
  /// to 45.
  static const pickerScopes = [
    CodeSymbol(
      name: 'PickerView',
      kind: 5,
      line: 9,
      endLine: 45,
      nameLine: 9,
      nameStart: 6,
      nameLength: 10,
      children: [
        CodeSymbol(
          name: 'build',
          kind: 6,
          line: 10,
          start: 2,
          endLine: 14,
          nameLine: 10,
          nameStart: 9,
          nameLength: 5,
        ),
        CodeSymbol(
          name: 'pick',
          kind: 6,
          line: 41,
          start: 2,
          endLine: 45,
          nameLine: 41,
          nameStart: 7,
          nameLength: 4,
        ),
      ],
    ),
  ];

  /// The picker's code as Dart's language server reads it (A102): the
  /// tokens of its changes' lines at both ends, and each change's
  /// enclosing symbol.
  static const pickerCode = ReviewFileCode(
    head: {
      10: [
        CodeToken(2, 6, CodeKind.type),
        CodeToken(9, 5, CodeKind.method),
        CodeToken(15, 12, CodeKind.type),
        CodeToken(28, 7, CodeKind.parameter),
        CodeToken(37, 9, CodeKind.type),
        CodeToken(47, 3, CodeKind.parameter),
      ],
      11: [
        CodeToken(4, 5, CodeKind.keyword),
        CodeToken(10, 6, CodeKind.variable),
        CodeToken(19, 3, CodeKind.parameter),
        CodeToken(23, 5, CodeKind.method),
        CodeToken(29, 14, CodeKind.variable),
      ],
      12: [
        CodeToken(4, 5, CodeKind.keyword),
        CodeToken(10, 6, CodeKind.variable),
        CodeToken(19, 3, CodeKind.parameter),
        CodeToken(23, 5, CodeKind.method),
        CodeToken(29, 14, CodeKind.variable),
      ],
      13: [
        CodeToken(4, 6, CodeKind.keyword),
        CodeToken(11, 9, CodeKind.type),
        CodeToken(21, 6, CodeKind.variable),
        CodeToken(29, 6, CodeKind.parameter),
        CodeToken(37, 6, CodeKind.variable),
      ],
      41: [
        CodeToken(2, 4, CodeKind.keyword),
        CodeToken(7, 4, CodeKind.method),
        CodeToken(12, 5, CodeKind.type),
        CodeToken(18, 5, CodeKind.parameter),
      ],
      42: [
        CodeToken(4, 2, CodeKind.keyword),
        CodeToken(8, 5, CodeKind.parameter),
        CodeToken(17, 5, CodeKind.property),
        CodeToken(24, 6, CodeKind.keyword),
      ],
      43: [
        CodeToken(4, 5, CodeKind.property),
        CodeToken(12, 5, CodeKind.parameter),
      ],
      44: [
        CodeToken(4, 5, CodeKind.method),
        CodeToken(10, 5, CodeKind.parameter),
      ],
    },
    base: {
      10: [
        CodeToken(2, 6, CodeKind.type),
        CodeToken(9, 5, CodeKind.method),
        CodeToken(15, 12, CodeKind.type),
        CodeToken(28, 7, CodeKind.parameter),
        CodeToken(37, 9, CodeKind.type),
        CodeToken(47, 3, CodeKind.parameter),
      ],
      11: [
        CodeToken(4, 5, CodeKind.keyword),
        CodeToken(10, 6, CodeKind.variable),
        CodeToken(19, 3, CodeKind.parameter),
        CodeToken(23, 5, CodeKind.method),
        CodeToken(29, 14, CodeKind.variable),
      ],
      12: [
        CodeToken(4, 6, CodeKind.keyword),
        CodeToken(11, 9, CodeKind.type),
        CodeToken(21, 6, CodeKind.variable),
      ],
      40: [
        CodeToken(2, 4, CodeKind.keyword),
        CodeToken(7, 4, CodeKind.method),
        CodeToken(12, 5, CodeKind.type),
        CodeToken(18, 5, CodeKind.parameter),
      ],
      41: [
        CodeToken(4, 5, CodeKind.method),
        CodeToken(10, 5, CodeKind.parameter),
      ],
    },
    symbols: {'c1': 'PickerView.build', 'c2': 'PickerView.pick'},
  );

  /// The tokens of the picker's lines at the head, as a read of them
  /// gives: its changes' lines', and the comments its other lines are.
  static final pickerTokensAtHead = <int, List<CodeToken>>{
    for (final (at, line) in pickerAtHead.indexed)
      if (line.startsWith('  //'))
        at + 1: [CodeToken(2, line.length - 2, CodeKind.comment)],
    ...pickerCode.head,
  };

  /// Where `model`, on line 42, is defined: the parameter of `pick`, on
  /// line 41, a line the picker's second change shows.
  static const modelDefined = (
    path: picker,
    side: CodeSide.head,
    line: 41,
    start: 18,
    length: 5,
    text: '  void pick(Model model) {',
  );

  /// Where `Widget`, on line 10, is defined: in Flutter's SDK, outside the
  /// review's repository.
  static const widgetDefined = (
    path: '/sdk/flutter/packages/flutter/lib/src/widgets/framework.dart',
    side: CodeSide.head,
    line: 312,
    start: 15,
    length: 6,
    text: 'abstract class Widget extends DiagnosticableTree {',
  );

  /// What Dart's language server says of `watch`, on line 12.
  static const watchSaid =
      '```dart\nT watch<T>(ProviderListenable<T> provider)\n```\n\n'
      'Returns the value of a provider, and rebuilds as it changes.';

  /// Where each name the picker's tests ask of is defined, by its position.
  static final definitions = <ReviewPosition, List<ReviewDefinition>>{
    (page: id, path: picker, side: CodeSide.head, line: 42, start: 8): [
      modelDefined,
    ],
    (page: id, path: picker, side: CodeSide.head, line: 10, start: 2): [
      widgetDefined,
    ],
  };

  /// What the picker's language says of ModelList, as the first change
  /// takes out the line that names it, at the review's base.
  static const modelListSaid =
      '```dart\nclass ModelList extends StatelessWidget\n```';

  /// What the picker's language says of each name, by its position.
  static final hovers = <ReviewPosition, String>{
    (page: id, path: picker, side: CodeSide.head, line: 12, start: 23):
        watchSaid,
    (page: id, path: picker, side: CodeSide.base, line: 12, start: 11):
        modelListSaid,
  };

  /// The picker's test, added whole by the second commit.
  static const testChange = ReviewChange(
    id: 'c3',
    newStart: 1,
    newCount: 3,
    commits: [second],
    lines: [
      ReviewLine(
        kind: ReviewLineKind.added,
        newLine: 1,
        text: 'void main() {',
        commit: second,
      ),
      ReviewLine(
        kind: ReviewLineKind.added,
        newLine: 2,
        text: "  test('Given a model picked, …', () {});",
        commit: second,
      ),
      ReviewLine(
        kind: ReviewLineKind.added,
        newLine: 3,
        text: '}',
        commit: second,
      ),
    ],
  );

  /// The first commit. Its time, as every time of History's below, is the
  /// time zone's own, the hour the review shows, so that each reads the
  /// same on a machine in any zone (S412).
  static final firstCommit = ReviewCommit(
    sha: first,
    subject: 'feat: Pick a model by its name',
    author: 'app-implementer',
    at: DateTime(2026, 11, 6, 13, 10),
    files: const [picker],
    changes: const ['c1'],
    parents: const [base],
  );

  /// The second commit, after the first, its message on two paragraphs.
  static final secondCommit = ReviewCommit(
    sha: second,
    subject: 'fix: Keep the picked model once',
    author: 'app-implementer',
    at: DateTime(2026, 11, 6, 13, 30),
    files: const [picker, pickerTest],
    changes: const ['c1', 'c2', 'c3'],
    parents: const [first],
    message:
        'fix: Keep the picked model once\n\n'
        'Picking the model you have keeps nothing.',
  );

  /// Where it stands with [marked] reviewed, the picker's row [pickerGroup]
  /// and the commits since your review [since], those GitHub lacks
  /// [notOnGitHub] by their keys (S793), your last review at
  /// [seenAt] standing where [seen] says on History's line, each note
  /// where the server [places] it now (S284), and the newest of GitHub's
  /// comments you've seen come at [gitHubSeenAt] (A763): each file and commit
  /// to review while a change of it is left, else reviewed.
  static ReviewState stateOf({
    Set<String> marked = const {},
    ReviewGroup? pickerGroup,
    List<String> since = const [],
    String? seenHead = second,
    Set<String> changed = const {},
    List<String> testChanges = const ['c3'],
    DateTime? seenAt,
    List<ReviewSeen> seen = const [],
    Map<String, ReviewNotePlace> places = const {},
    Set<String> notOnGitHub = const {},
    DateTime? gitHubSeenAt,
  }) {
    ReviewGroup groupOf(List<String> changes) => changes.every(marked.contains)
        ? ReviewGroup.reviewed
        : ReviewGroup.toReview;
    ReviewRow rowOf(String key, List<String> changes, {ReviewGroup? group}) =>
        ReviewRow(
          key: key,
          group: group ?? groupOf(changes),
          changes: changes.length,
          marked: changes.where(marked.contains).length,
        );
    return ReviewState(
      head: second,
      seenHead: seenHead,
      seenAt: seenAt,
      seen: seen,
      marked: marked,
      since: since,
      notOnGitHub: notOnGitHub,
      changed: changed,
      places: places,
      gitHubSeenAt: gitHubSeenAt,
      files: [
        rowOf(picker, const ['c1', 'c2'], group: pickerGroup),
        rowOf(pickerTest, testChanges),
      ],
      commits: [
        rowOf(first, const ['c1']),
        rowOf(second, ['c1', 'c2', ...testChanges]),
      ],
    );
  }

  /// The review, standing at [state], as [stateOf] makes it when null;
  /// with [files], those in place of the picker and its test, and with
  /// [commits], those in place of its two; its branch force-pushed as
  /// [pushes] say; its code on disk at [path], none unless given; a chat's
  /// work in [folders], none unless given. A PR's, of [source] pr, has its
  /// [url] and [title], and its own parts as gh read them, [github] (S258).
  static Review reviewOf({
    ReviewState? state,
    List<ReviewFile>? files,
    List<ReviewCommit>? commits,
    List<ReviewPush> pushes = const [],
    String? path,
    List<ReviewFolder> folders = const [],
    ReviewSource source = ReviewSource.branch,
    String? url,
    String? title,
    ReviewGitHub? github,
  }) => Review(
    page: id,
    source: source,
    url: url,
    title: title,
    github: github,
    branch: 'picker',
    baseBranch: 'main',
    base: base,
    head: second,
    files:
        files ??
        const [
          ReviewFile(path: picker, changes: [pickChange, keepChange]),
          ReviewFile(
            path: pickerTest,
            status: ReviewFileStatus.added,
            changes: [testChange],
          ),
        ],
    commits: commits ?? [firstCommit, secondCommit],
    pushes: pushes,
    state: state ?? stateOf(),
    path: path,
    folders: folders,
  );

  // Go to (A155; review.md, *Round 4*, Go to): the repository's symbols
  // its language servers find, a file of it the review doesn't change, and
  // the folder its code is in on disk, every word made up.

  /// Where the review's code is on disk, the worktree Files' find looks in.
  static const folder = '/home/you/code/kestrel';

  /// A file of the repository the review doesn't change, and its text at
  /// the head.
  static const modelPicker = 'ruddr_flutter/lib/src/shell/model_picker.dart';
  static const modelPickerAtHead = [
    "import 'package:flutter_riverpod/flutter_riverpod.dart';",
    '',
    'class ModelPicker extends ConsumerWidget {',
    '  const ModelPicker({super.key});',
    '}',
  ];

  /// The picker's pick, a method of PickedModel at its line 41, and the
  /// class ModelPicker at line 3 of [modelPicker], as Dart's server finds
  /// them by their names.
  static const pickSymbol = (
    name: 'pick',
    kind: 6,
    container: 'PickedModel',
    place: (
      place: (
        path: picker,
        side: CodeSide.head,
        line: 41,
        start: 7,
        length: 4,
        text: '  void pick(Model model) {',
      ),
      changed: true,
      generated: false,
    ),
  );
  static const modelPickerSymbol = (
    name: 'ModelPicker',
    kind: 5,
    container: null,
    place: (
      place: (
        path: modelPicker,
        side: CodeSide.head,
        line: 3,
        start: 6,
        length: 11,
        text: 'class ModelPicker extends ConsumerWidget {',
      ),
      changed: false,
      generated: false,
    ),
  );

  // History (A154; review.md, *Round 4*, Commits):
  // your last review on the picker's line, a force push onto its first
  // commit, and the second commit's own diff, every word made up.

  /// When you last looked at the review, its first commit then its head.
  static final seenAt = DateTime(2026, 11, 6, 13, 20);

  /// Your last review, after the first commit.
  static const seenAfterFirst = ReviewSeen(head: first, after: first);

  /// The head the branch had before it was force-pushed.
  static const pushedOver = 'e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5';

  /// The force push that put the second commit after the first in place of
  /// the two commits up to [pushedOver].
  static final pushOntoFirst = ReviewPush(
    at: DateTime(2026, 11, 6, 13, 28),
    was: pushedOver,
    head: second,
    onto: first,
    replaced: [
      ReviewCommit(
        sha: 'f4f4f4f4f4f4f4f4f4f4f4f4f4f4f4f4f4f4f4f4',
        subject: 'fix: Keep the model',
        author: 'Dana Reyes',
        at: DateTime(2026, 11, 6, 13, 14),
      ),
      ReviewCommit(
        sha: pushedOver,
        subject: 'test: Pick the model twice',
        author: 'Dana Reyes',
        at: DateTime(2026, 11, 6, 13, 16),
      ),
    ],
  );

  /// What the second commit alone changed, from the first (S200): the
  /// picker's return, its pick's two lines, and its test.
  static const secondDiff = ReviewCommitDiff(
    key: second,
    sha: second,
    parent: first,
    files: [
      ReviewFile(
        path: picker,
        changes: [
          ReviewChange(
            id: 'second-1',
            oldStart: 12,
            oldCount: 2,
            newStart: 12,
            newCount: 3,
            commits: [second],
            lines: [
              ReviewLine(
                kind: ReviewLineKind.context,
                oldLine: 12,
                newLine: 12,
                text: '    final picked = ref.watch(pickedProvider);',
              ),
              ReviewLine(
                kind: ReviewLineKind.added,
                newLine: 13,
                text: '    return ModelList(models, picked: picked);',
                commit: second,
              ),
              ReviewLine(
                kind: ReviewLineKind.context,
                oldLine: 13,
                newLine: 14,
                text: '  }',
              ),
            ],
          ),
          ReviewChange(
            id: 'second-2',
            oldStart: 40,
            oldCount: 2,
            newStart: 41,
            newCount: 4,
            commits: [second],
            lines: [
              ReviewLine(
                kind: ReviewLineKind.context,
                oldLine: 40,
                newLine: 41,
                text: '  void pick(Model model) {',
              ),
              ReviewLine(
                kind: ReviewLineKind.added,
                newLine: 42,
                text: '    if (model == state) return;',
                commit: second,
              ),
              ReviewLine(
                kind: ReviewLineKind.added,
                newLine: 43,
                text: '    state = model;',
                commit: second,
              ),
              ReviewLine(
                kind: ReviewLineKind.context,
                oldLine: 41,
                newLine: 44,
                text: '    _keep(model);',
              ),
            ],
          ),
        ],
      ),
      ReviewFile(
        path: pickerTest,
        status: ReviewFileStatus.added,
        changes: [testChange],
      ),
    ],
  );

  /// The review with the changes [same] names one same change (S201;
  /// [ReviewChange.same]), as the server tells the same change in several
  /// places, standing at [state], as [reviewOf] has it.
  static Review withSame(Set<String> same, {ReviewState? state}) => reviewOf(
    state: state,
    files: [
      for (final file in reviewOf().files)
        ReviewFile(
          path: file.path,
          status: file.status,
          changes: [
            for (final change in file.changes)
              if (same.contains(change.id))
                ReviewChange(
                  id: change.id,
                  oldStart: change.oldStart,
                  oldCount: change.oldCount,
                  newStart: change.newStart,
                  newCount: change.newCount,
                  commits: change.commits,
                  lines: change.lines,
                  same: 'same',
                )
              else
                change,
          ],
        ),
    ],
  );

  /// The review once the third commit landed, its head, as [files] say it
  /// changed the branch, or with its files as they were; each note where
  /// the server [places] it there (S284); a PR's, as [source], [url],
  /// [title] and [github] say it is, the newest of GitHub's comments you've
  /// seen come at [gitHubSeenAt] (A763).
  static Review atThird({
    List<ReviewFile>? files,
    Map<String, ReviewNotePlace> places = const {},
    ReviewSource source = ReviewSource.branch,
    String? url,
    String? title,
    ReviewGitHub? github,
    DateTime? gitHubSeenAt,
  }) {
    final old = reviewOf();
    return Review(
      page: id,
      source: source,
      url: url,
      title: title,
      github: github,
      branch: old.branch,
      baseBranch: old.baseBranch,
      base: base,
      head: third,
      files: files ?? old.files,
      commits: old.commits,
      state: ReviewState(
        head: third,
        seenHead: second,
        files: old.state.files,
        commits: old.state.commits,
        places: places,
        gitHubSeenAt: gitHubSeenAt,
      ),
    );
  }

  /// The picker's 42 lines at the first commit, before the second wrote
  /// its return, line 13, and its pick's two lines, 42 and 43.
  static final pickerAtFirst = [
    for (final (at, line) in pickerAtHead.indexed)
      if (at != 12 && at != 41 && at != 42) line,
  ];

  /// The blobs History's files of the second commit name their texts by,
  /// at the first commit and at it (S410).
  static const pickerAtFirstBlob = 'first:picker';
  static const pickerAtSecondBlob = 'second:picker';
  static const testAtSecondBlob = 'second:picker_test';

  /// What the second commit alone changed, as History reads it whole at
  /// both ends (S410; A296): [secondDiff]'s files, naming their texts at
  /// the first commit and at it by their blobs ([secondTexts]).
  static final secondDiffWhole = ReviewCommitDiff(
    key: second,
    sha: second,
    parent: first,
    files: [
      ReviewFile(
        path: picker,
        oldBlob: pickerAtFirstBlob,
        newBlob: pickerAtSecondBlob,
        changes: secondDiff.files.first.changes,
      ),
      const ReviewFile(
        path: pickerTest,
        status: ReviewFileStatus.added,
        newBlob: testAtSecondBlob,
        changes: [testChange],
      ),
    ],
  );

  /// The texts of [secondDiffWhole]'s files at the second commit, by its
  /// key and their blobs.
  static final secondTexts = {
    (second, pickerAtFirstBlob): pickerAtFirst.join('\n'),
    (second, pickerAtSecondBlob): pickerAtHead.join('\n'),
    (second, testAtSecondBlob): [
      for (final line in testChange.lines) line.text,
    ].join('\n'),
  };

  /// Your note on the picker's two new lines in its pick, written on the
  /// second commit.
  static final note = PageEntry(
    kind: PageEntryKind.note,
    at: DateTime(2026, 11, 6, 13, 50),
    id: 'n1',
    note: 'n1',
    words: 'Return before keeping it?',
    path: '$picker:42-43',
    text: '    if (model == state) return;\n    state = model;',
    address: second,
  );

  /// Your note on the picker's line 20, among the lines folded between its
  /// changes, written on the second commit.
  static final foldedNote = PageEntry(
    kind: PageEntryKind.note,
    at: DateTime(2026, 11, 6, 13, 56),
    id: 'n3',
    note: 'n3',
    words: 'Is this still used?',
    path: '$picker:20',
    text: pickerAtHead[19],
    address: second,
  );

  /// Your note on the line the first commit took out, line 12 at the
  /// review's base.
  static final removedNote = PageEntry(
    kind: PageEntryKind.note,
    at: DateTime(2026, 11, 6, 13, 57),
    id: 'n4',
    note: 'n4',
    words: 'Why not keep the list as it was?',
    path: '$picker:12',
    text: '    return ModelList(models);',
    address: base,
  );

  // Notes written on the first commit, which the second moved past (S284;
  // A196): its lines pushed down, changed, or in a file gone from the
  // review.

  /// Your note on the picker's pick, its line 40 as the first commit left
  /// it, which the second pushed down to 41 by the line it put in above.
  static final movedNote = PageEntry(
    kind: PageEntryKind.note,
    at: DateTime(2026, 11, 6, 13, 50),
    id: 'n1',
    note: 'n1',
    words: 'Should pick keep the model?',
    path: '$picker:40',
    text: '  void pick(Model model) {',
    address: first,
  );

  /// Your note on the picker's line 12 as the first commit wrote it, which
  /// the second changed since.
  static final changedNote = PageEntry(
    kind: PageEntryKind.note,
    at: DateTime(2026, 11, 6, 13, 50),
    id: 'n1',
    note: 'n1',
    words: 'Why chosen and not picked?',
    path: '$picker:12',
    text: '    final chosen = ref.watch(chosenProvider);',
    address: first,
  );

  /// The model list the first commit added, which the second took out
  /// again, so that the review no longer holds it.
  static const modelList = 'ruddr_flutter/lib/src/shell/model_list.dart';

  /// Your note on the model list's lines 5 and 6, as the first commit
  /// wrote them.
  static final goneNote = PageEntry(
    kind: PageEntryKind.note,
    at: DateTime(2026, 11, 6, 13, 50),
    id: 'n1',
    note: 'n1',
    words: 'Does the list need its own file?',
    path: '$modelList:5-6',
    text: '  final List<Model> models;\n  final Model? picked;',
    address: first,
  );

  /// A file of sixty lines the second commit added, which stands before
  /// the picker in the code, so that the picker's lines stand under the
  /// code's foot as the review opens.
  static final helpersFile = sixtyLines(
    'ruddr_flutter/lib/src/shell/helpers.dart',
  );

  /// The file at [path] the second commit added, sixty lines long.
  static ReviewFile sixtyLines(String path) => addedLines(path, 60);

  /// The file at [path] the second commit added, [count] lines long, each
  /// reading `line` and its number, then [end], what its line end leaves on it.
  static ReviewFile addedLines(String path, int count, {String end = ''}) =>
      ReviewFile(
        path: path,
        status: ReviewFileStatus.added,
        changes: [
          ReviewChange(
            id: path,
            newStart: 1,
            newCount: count,
            commits: const [second],
            lines: [
              for (var n = 1; n <= count; n++)
                ReviewLine(
                  kind: ReviewLineKind.added,
                  newLine: n,
                  text: 'line$n$end',
                  commit: second,
                ),
            ],
          ),
        ],
      );

  /// The picker as the third commit leaves it, renamed to the settings'
  /// picker, its changes as they were.
  static const pickerRenamed = ReviewFile(
    path: 'ruddr_flutter/lib/src/shell/settings_picker.dart',
    from: picker,
    status: ReviewFileStatus.renamed,
    changes: [pickChange, keepChange],
  );

  /// The picker's test as a third commit leaves it, a comment added at its
  /// line 33, the picker untouched.
  static ReviewFile get testsCommented {
    final tests = reviewOf().files.last;
    return tests.withChanges([
      ...tests.changes,
      const ReviewChange(
        id: 'tests-comment',
        oldStart: 32,
        oldCount: 0,
        newStart: 33,
        newCount: 1,
        lines: [
          ReviewLine(
            kind: ReviewLineKind.added,
            newLine: 33,
            text: '// Picker test fixtures.',
          ),
        ],
      ),
    ]);
  }

  /// The picker as the third commit leaves it, removed.
  static const pickerRemoved = ReviewFile(
    path: picker,
    status: ReviewFileStatus.removed,
    changes: [pickChange, keepChange],
  );

  /// The model list as the second commit left it, when it took the file
  /// out of the head, rather than out of the review: its lines 5 and 6
  /// removed.
  static const modelListRemoved = ReviewFile(
    path: modelList,
    status: ReviewFileStatus.removed,
    changes: [
      ReviewChange(
        id: 'model-list-removed',
        oldStart: 5,
        oldCount: 2,
        newStart: 0,
        newCount: 0,
        lines: [
          ReviewLine(
            kind: ReviewLineKind.removed,
            oldLine: 5,
            text: '  final List<Model> models;',
          ),
          ReviewLine(
            kind: ReviewLineKind.removed,
            oldLine: 6,
            text: '  final Model? picked;',
          ),
        ],
      ),
    ],
  );

  /// The model list as the second commit left it, when it made the file
  /// binary: no line of it to show.
  static const modelListBinary = ReviewFile(
    path: modelList,
    binary: true,
    changes: [
      ReviewChange(
        id: 'model-list-packed',
        oldStart: 0,
        oldCount: 0,
        newStart: 0,
        newCount: 0,
        lines: [],
      ),
    ],
  );

  /// The review with your note [note] as its thread, the server placing it
  /// at [path] at the head, or nowhere, outdated, for none (S284); with
  /// [files], those in place of the picker and its test, and [folders]
  /// ([reviewOf]).
  static FakeBackend placedBackend(
    PageEntry note, {
    String? path,
    List<ReviewFile>? files,
    List<ReviewFolder> folders = const [],
  }) => backend(
    view: viewOf([note]),
    review: reviewOf(
      files: files,
      folders: folders,
      state: stateOf(places: {'n1': (path: path, side: CodeSide.head)}),
    ),
  );

  /// The agent's reply in your note's thread, on lines 42 to 43.
  static final reply = PageEntry(
    kind: PageEntryKind.reply,
    at: DateTime(2026, 11, 6, 13, 55),
    id: 'n2',
    note: 'n1',
    words: 'Yes: picking the model you have keeps nothing.',
  );

  /// Your words in your note's thread on lines 42 to 43 after its agent's
  /// reply, and its agent's answer to them (design page 62's code).
  static final write = PageEntry(
    kind: PageEntryKind.write,
    at: DateTime(2026, 11, 6, 13, 57),
    id: 'n8',
    note: 'n1',
    words: 'Then should _keep come first?',
  );
  static final answer = PageEntry(
    kind: PageEntryKind.reply,
    at: DateTime(2026, 11, 6, 14, 1),
    id: 'n9',
    note: 'n1',
    words: 'No: _keep stores the pick, so it only runs once the model changes.',
  );

  /// Your note on the picker's line 11, written on the second commit, in
  /// view beside its first change, and your resolve of it from its card's
  /// head (design page 62's code).
  static final line11Note = PageEntry(
    kind: PageEntryKind.note,
    at: DateTime(2026, 11, 6, 13, 56),
    id: 'n5',
    note: 'n5',
    words: 'Does this watch rebuild the picker?',
    path: '$picker:11',
    text: pickerAtHead[10],
    address: second,
  );
  static final line11Resolved = PageEntry(
    kind: PageEntryKind.resolve,
    at: DateTime(2026, 11, 6, 14, 5),
    note: 'n5',
    upTo: 5,
    byYou: true,
  );

  /// Your note on the review itself, for what belongs to no line (S206),
  /// and the agent's reply in its thread.
  static final itselfNote = PageEntry(
    kind: PageEntryKind.note,
    at: DateTime(2026, 11, 6, 13, 58),
    id: 'n6',
    note: 'n6',
    words: 'Should the list split from the picker?',
    path: reviewItselfPath,
  );
  static final itselfReply = PageEntry(
    kind: PageEntryKind.reply,
    at: DateTime(2026, 11, 6, 13, 59),
    id: 'n7',
    note: 'n6',
    words: 'Yes: the list reads the models alone.',
  );

  /// The review's view with [thread] as its thread.
  static AgentPageView viewOf([List<PageEntry> thread = const []]) =>
      AgentPageView(page: id, version: 0, file: '', thread: thread);

  /// Its card in Design pages' chat.
  static final card = PageCard(
    id: 'page:7',
    at: DateTime(2026, 11, 6, 13, 40),
    page: id,
  );

  /// The line of the second commit landing on the review's branch.
  static final commitLine = PageLine(
    id: 'page:7:commit',
    at: DateTime(2026, 11, 6, 16, 30),
    page: id,
    entry: PageEntry(
      kind: PageEntryKind.commit,
      at: DateTime(2026, 11, 6, 16, 30),
      address: second,
      words: 'fix: Keep the picked model once',
    ),
  );

  /// Your note's line, as Send notes gave it to the agent.
  static final noteLine = PageLine(
    id: 'page:7:n1',
    at: DateTime(2026, 11, 6, 13, 52),
    page: id,
    entry: note,
  );

  /// The line of your note on the review itself, [itselfNote], as Send
  /// notes gave it to the agent.
  static final itselfLine = PageLine(
    id: 'page:7:n6',
    at: DateTime(2026, 11, 6, 14),
    page: id,
    entry: itselfNote,
  );

  /// A backend with Design pages' chats, the review's [row] on its chat
  /// with [view] as its thread, [review] as the server reads it, the
  /// picker as its head holds it, with the other [files] and their
  /// [tokens], and the review's card in the chat, which opens it, with
  /// [lines] after it. Its language knows the picker's [definitions], and
  /// says [hovers], [ReviewPage.hovers] unless given, where names are used
  /// or implemented, [uses], and the places of its symbols, [places]; git
  /// blames its files as [blames] say, by their paths; History reads each
  /// commit's own diff as [commitDiffs] say, by their keys (A154), and its
  /// files' texts and code at the commit as [commitTexts] and [commitCodes]
  /// say, by the commit's key and their blobs or paths (S410); Go to finds
  /// [symbols], and Files' find looks in [worktreeFiles] (A155). It tells
  /// the time by [clock], when given.
  static FakeBackend backend({
    AgentPage? row,
    AgentPageView? view,
    Review? review,
    List<ThreadItem> lines = const [],
    Map<ReviewPosition, String>? hovers,
    Map<ReviewPosition, List<ReviewDefinition>>? definitions,
    Map<(PageId, String, CodeSide), List<String>> files = const {},
    Map<(PageId, String, CodeSide), CodeTokens> tokens = const {},
    Map<(CodeUses, ReviewPosition), List<CodeUse>> uses = const {},
    Map<ReviewPosition, List<CodePlace>> places = const {},
    Map<String, CodeBlame> blames = const {},
    List<ReviewCommitDiff> commitDiffs = const [],
    Map<(String, String), String> commitTexts = const {},
    Map<(String, String), ReviewFileCode> commitCodes = const {},
    List<CodeFound> symbols = const [],
    List<FilesFile> worktreeFiles = const [],
    List<Chat>? chats,
    Clock? clock,
  }) =>
      FakeBackend(
          clock: clock,
          chats: chats ?? DecisionsPage.chats,
          projects: Projects.all,
          threads: {
            chat.id: [card, ...lines],
          },
          decisions: DecisionsPage.decisions,
          decisionViews: DecisionsPage.views,
          pages: [row ?? ReviewPage.row],
          pageViews: {id: view ?? viewOf()},
          reviews: {id: review ?? reviewOf()},
          reviewOpens: {chat.id: row ?? ReviewPage.row},
          reviewFiles: {(id, picker, CodeSide.head): pickerAtHead, ...files},
          reviewTokens: {
            (id, picker, CodeSide.head): pickerTokensAtHead,
            ...tokens,
          },
          reviewDefinitions: definitions ?? ReviewPage.definitions,
          reviewHovers: hovers ?? ReviewPage.hovers,
          reviewUses: uses,
          reviewPlaces: places,
          reviewBlames: {
            for (final MapEntry(key: path, value: blame) in blames.entries)
              (id, path): blame,
          },
          reviewCommitDiffs: {
            for (final diff in commitDiffs) (id, diff.key): diff,
          },
          files: worktreeFiles,
        )
        ..reviewFoundSymbols[id] = symbols
        ..reviewCommitTextsGiven.addAll({
          for (final MapEntry(key: (commit, blob), value: text)
              in commitTexts.entries)
            (id, commit, blob): text,
        })
        ..reviewCommitCodesGiven.addAll({
          for (final MapEntry(key: (commit, path), value: code)
              in commitCodes.entries)
            (id, commit, path): code,
        });
}

/// The review with two files made up for the code's speed beside the
/// picker's (A134), every word of them made up: `long_picker.dart`, whose
/// two changes stand 300 lines apart, folded between them, and
/// `long_list.dart`, 2,000 short lines added whole, short enough that their
/// grammar reads them on the window's thread, as a test's must.
abstract final class LongReview {
  static const longPicker = 'lib/long_picker.dart';
  static const longList = 'lib/long_list.dart';

  /// How many lines the long picker's fold holds, and the long list.
  static const folded = 300;
  static const listed = 2000;

  /// Line [n] of the long picker at its head, and of the long list.
  static String pickerLine(int n) => "  // The long picker's line $n.";
  static String listLine(int n) => 'x$n';

  /// The long picker at its head: a line added at its start, then the 300
  /// it had, then one more added.
  static final pickerAtHead = [
    for (var n = 1; n <= folded + 4; n++) pickerLine(n),
  ];
  static final pickerAtBase = [
    for (var n = 1; n <= folded + 4; n++)
      if (n != 2 && n != folded + 4) pickerLine(n),
  ];

  static final pickerFile = ReviewFile(
    path: longPicker,
    changes: [
      ReviewChange(
        id: 'l1',
        oldStart: 1,
        oldCount: 1,
        newStart: 1,
        newCount: 2,
        commits: const [ReviewPage.second],
        lines: [
          ReviewLine(
            kind: ReviewLineKind.context,
            oldLine: 1,
            newLine: 1,
            text: pickerLine(1),
          ),
          ReviewLine(
            kind: ReviewLineKind.added,
            newLine: 2,
            text: pickerLine(2),
            commit: ReviewPage.second,
          ),
        ],
      ),
      ReviewChange(
        id: 'l2',
        oldStart: folded + 2,
        oldCount: 1,
        newStart: folded + 3,
        newCount: 2,
        commits: const [ReviewPage.second],
        lines: [
          ReviewLine(
            kind: ReviewLineKind.context,
            oldLine: folded + 2,
            newLine: folded + 3,
            text: pickerLine(folded + 3),
          ),
          ReviewLine(
            kind: ReviewLineKind.added,
            newLine: folded + 4,
            text: pickerLine(folded + 4),
            commit: ReviewPage.second,
          ),
        ],
      ),
    ],
  );

  static final listFile = ReviewFile(
    path: longList,
    status: ReviewFileStatus.added,
    changes: [
      ReviewChange(
        id: 'l3',
        newStart: 1,
        newCount: listed,
        commits: const [ReviewPage.second],
        lines: [
          for (var n = 1; n <= listed; n++)
            ReviewLine(
              kind: ReviewLineKind.added,
              newLine: n,
              text: listLine(n),
              commit: ReviewPage.second,
            ),
        ],
      ),
    ],
  );

  /// Your note on the long list's line 40 as the first commit wrote it,
  /// which the second changed since (S284; A196).
  static final changedNote = PageEntry(
    kind: PageEntryKind.note,
    at: DateTime(2026, 11, 6, 13, 50),
    id: 'n1',
    note: 'n1',
    words: 'Split the list?',
    path: '$longList:40',
    text: '    final oldModel = model;',
    address: ReviewPage.first,
  );

  /// The review of the picker with them after it.
  static Review review() {
    final old = ReviewPage.reviewOf();
    ReviewRow row(String key, int changes) => ReviewRow(
      key: key,
      group: ReviewGroup.toReview,
      changes: changes,
      marked: 0,
    );
    return Review(
      page: ReviewPage.id,
      branch: old.branch,
      baseBranch: old.baseBranch,
      base: old.base,
      head: old.head,
      files: [...old.files, pickerFile, listFile],
      commits: old.commits,
      // Each of the long list's names as its language's server reads it.
      code: {
        longList: ReviewFileCode(
          head: {
            for (var n = 1; n <= listed; n++)
              n: [CodeToken(0, listLine(n).length, CodeKind.variable)],
          },
        ),
      },
      state: ReviewState(
        head: old.state.head,
        seenHead: old.state.seenHead,
        files: [...old.state.files, row(longPicker, 2), row(longList, 1)],
        commits: old.state.commits,
      ),
    );
  }

  /// A backend with the files of [review], [LongReview.review] unless given,
  /// as they stand at their ends, the review's [definitions], and its page's
  /// [view].
  static FakeBackend backend({
    Review? review,
    Map<ReviewPosition, List<ReviewDefinition>>? definitions,
    AgentPageView? view,
  }) => ReviewPage.backend(
    review: review ?? LongReview.review(),
    view: view,
    definitions: definitions,
    files: {
      (ReviewPage.id, longPicker, CodeSide.head): pickerAtHead,
      (ReviewPage.id, longPicker, CodeSide.base): pickerAtBase,
      (ReviewPage.id, longList, CodeSide.head): [
        for (var n = 1; n <= listed; n++) listLine(n),
      ],
    },
  );
}

/// A review of Design pages' work in its folders (A116; round 3 of design
/// page 4, A chat's, in two folders), made up, nothing of any repository
/// read: the names its tests give its folders, files and commits, and the
/// mechanics that make the review and the backend from what each test's
/// Given says.
abstract final class FoldersReview {
  static const id = PageId(8);

  /// Design pages, whose work it is.
  static final chat = ReviewPage.chat;

  /// kestrel-optimizer's key: its path from kestrel, where the chat started.
  static const worktree = '../kestrel-optimizer';

  static const savings = 'docs/SAVINGS.md';
  static const measure = '$worktree/ruddr_server/tool/measure_tokens.dart';
  static const measureTest =
      '$worktree/ruddr_server/test/tool/measure_tokens_test.dart';
  static const usage = '$worktree/ruddr_server/lib/src/team/usage.dart';

  /// Where both folders' changes start, and kestrel's head.
  static const base = 'b8b8b8b8b8b8b8b8b8b8b8b8b8b8b8b8b8b8b8b8';
  static const kestrelHead = 'b9b9b9b9b9b9b9b9b9b9b9b9b9b9b9b9b9b9b9b9';

  /// kestrel-optimizer's two commits: its measure, then the measure's test.
  static const measured = 'e1e1e1e1e1e1e1e1e1e1e1e1e1e1e1e1e1e1e1e1';
  static const tested = 'e2e2e2e2e2e2e2e2e2e2e2e2e2e2e2e2e2e2e2e2';

  /// What isn't committed yet, in kestrel and in kestrel-optimizer.
  static const kestrelNow = 'f0f0f0f0f0f0f0f0f0f0f0f0f0f0f0f0f0f0f0f0';
  static const worktreeNow = 'f1f1f1f1f1f1f1f1f1f1f1f1f1f1f1f1f1f1f1f1';

  /// The review's row on Design pages' chat.
  static final row = AgentPage(
    id: id,
    project: PagesPage.page.project,
    topic: 'review-projects',
    chat: chat.id,
    file: '',
    latestVersion: 0,
    kind: PageKind.review,
    openedAt: DateTime(2026, 11, 6, 14, 10),
    notes: PageNotes.together,
  );

  /// Its card in Design pages' chat.
  static final card = PageCard(
    id: 'page:8',
    at: DateTime(2026, 11, 6, 14, 10),
    page: id,
  );

  /// A change [id] of [lines] added at the top of a file, which [commit]
  /// wrote.
  static ReviewChange added(String id, List<String> lines, String commit) =>
      ReviewChange(
        id: id,
        oldStart: 0,
        oldCount: 0,
        newStart: 1,
        newCount: lines.length,
        commits: [commit],
        lines: [
          for (final (at, line) in lines.indexed)
            ReviewLine(
              kind: ReviewLineKind.added,
              newLine: at + 1,
              text: line,
              commit: commit,
            ),
        ],
      );

  /// The review of [folders], [files] and [commits], at its first folder's
  /// ends, as the server says a chat's work's, standing with [marked]
  /// reviewed and the commits [since] your review by their keys
  /// ([reviewInFolders]).
  static Review reviewOf({
    required List<ReviewFolder> folders,
    required List<ReviewFile> files,
    required List<ReviewCommit> commits,
    Set<String> marked = const {},
    List<String> since = const [],
    Set<String> notOnGitHub = const {},
  }) => reviewInFolders(
    page: id,
    folders: folders,
    files: files,
    commits: commits,
    marked: marked,
    since: since,
    notOnGitHub: notOnGitHub,
  );

  /// A backend with Design pages' chats and [review] on Design pages'
  /// chat, its card there, which opens it, and [view] as its notes. A
  /// file's lines at an end are as [files] say, and its names defined where
  /// [definitions] say.
  static FakeBackend backend({
    required Review review,
    AgentPageView? view,
    Map<(PageId, String, CodeSide), List<String>> files = const {},
    Map<ReviewPosition, List<ReviewDefinition>> definitions = const {},
  }) => FakeBackend(
    chats: DecisionsPage.chats,
    projects: Projects.all,
    threads: {
      chat.id: [card],
    },
    decisions: DecisionsPage.decisions,
    decisionViews: DecisionsPage.views,
    pages: [row],
    pageViews: {id: view ?? AgentPageView(page: id, version: 0, file: '')},
    reviews: {id: review},
    reviewOpens: {chat.id: row},
    reviewFiles: files,
    reviewDefinitions: definitions,
  );
}

/// Review [page] of [folders], [files] and [commits], at its first folder's
/// ends, as the server says a chat's work's, or, with its [units], a
/// team's of [source] and [title]: standing with [marked] reviewed, the
/// commits [since] your review and those [notOnGitHub] by their keys, and
/// the files [waiting] on you; each file and commit waiting on you while it's one of those, to
/// review while a change of it is left, else reviewed, generated code apart
/// as the server counts it ([reviewRowOf]).
Review reviewInFolders({
  required PageId page,
  required List<ReviewFolder> folders,
  required List<ReviewFile> files,
  required List<ReviewCommit> commits,
  ReviewSource source = ReviewSource.branch,
  String? title,
  List<ReviewUnit> units = const [],
  Set<String> marked = const {},
  List<String> since = const [],
  Set<String> notOnGitHub = const {},
  Set<String> waiting = const {},
  String? path,
  String? wslDistro,
}) {
  // As the server counts them, generated code apart (S160).
  final generated = generatedChangesOf(files);
  ReviewRow rowOf(
    String key,
    List<String> changes, {
    bool generatedFile = false,
  }) => reviewRowOf(
    key,
    changes,
    marked: marked,
    generated: generated,
    waits: waiting.contains(key),
    generatedFile: generatedFile,
  );
  final first = folders.first;
  return Review(
    page: page,
    source: source,
    title: title,
    branch: first.branch,
    baseBranch: 'main',
    base: first.base,
    head: first.at,
    folders: folders,
    units: units,
    files: files,
    commits: commits,
    path: path,
    wslDistro: wslDistro,
    state: ReviewState(
      head: first.at,
      seenHead: first.at,
      marked: marked,
      since: since,
      notOnGitHub: notOnGitHub,
      files: [
        for (final file in files)
          rowOf(file.path, generatedFile: file.generated, [
            for (final change in file.changes) change.id,
          ]),
      ],
      commits: [
        for (final commit in commits) rowOf(commit.key, commit.changes ?? []),
      ],
    ),
  );
}

/// A review of Sync v2's team's work (A117; round 3 of design page 4, A
/// team's, by unit), on its coordinator's chat, made up, nothing of any
/// repository read: the names its tests give its units' shas, and the
/// mechanics that make the review and the backend from what each test's
/// Given says.
abstract final class TeamReview {
  static const id = PageId(9);

  /// Sync v2, whose team's work it is, with its reviewer and implementer.
  static final chat = StatePage.syncV2;

  /// Where what landed on sync-v2 starts, main's commit; and the commit
  /// that landed.
  static const base = 'a0a0a0a0a0a0a0a0a0a0a0a0a0a0a0a0a0a0a0a0';
  static const landed = 'a9a9a9a9a9a9a9a9a9a9a9a9a9a9a9a9a9a9a9a9';

  /// Each unit's patch's commit, over what landed.
  static const a110 = 'c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1';
  static const s125 = 'c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2';
  static const l167 = 'c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3';
  static const s128 = 'c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4';
  static const s124 = 'c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5';

  /// The review's row on Sync v2's chat.
  static final row = AgentPage(
    id: id,
    project: Projects.pebbleSync.id,
    topic: 'team-sync-v2',
    chat: chat.id,
    file: '',
    latestVersion: 0,
    kind: PageKind.review,
    openedAt: StatePage.at(16, 0),
    notes: PageNotes.together,
  );

  /// Its card in Sync v2's chat.
  static final card = PageCard(id: 'page:9', at: StatePage.at(16, 0), page: id);

  /// The team's review of [folders], [units], [files] and [commits], The
  /// team's work, standing with [marked] reviewed, the commits [since]
  /// your review, by their keys, and the files [waiting] on you, read in
  /// its coordinator's folder at [path], through WSL's [wslDistro]
  /// ([reviewInFolders]).
  static Review reviewOf({
    required List<ReviewFolder> folders,
    required List<ReviewUnit> units,
    required List<ReviewFile> files,
    required List<ReviewCommit> commits,
    Set<String> marked = const {},
    List<String> since = const [],
    Set<String> waiting = const {},
    String? path,
    String? wslDistro,
  }) => reviewInFolders(
    page: id,
    source: ReviewSource.team,
    title: "The team's work",
    folders: folders,
    units: units,
    files: files,
    commits: commits,
    marked: marked,
    since: since,
    waiting: waiting,
    path: path,
    wslDistro: wslDistro,
  );

  /// A backend with Sync v2's team and [review] on Sync v2's chat, its
  /// card there, [view] as its threads and [state] as Sync v2's state; the
  /// card, and Review on a unit's, open it.
  static FakeBackend backend({
    required Review review,
    AgentPageView? view,
    StateView? state,
  }) => FakeBackend(
    chats: [chat, StatePage.reviewer, StatePage.implementer],
    projects: Projects.all,
    threads: {
      chat.id: [card],
    },
    pages: [row],
    pageViews: {id: view ?? AgentPageView(page: id, version: 0, file: '')},
    reviews: {id: review},
    reviewOpens: {chat.id: row},
    states: {chat.id: ?state},
  );
}

/// Sync v2's team's work of two units (A297), made up: what landed on
/// sync-v2, adding a line to lib/sync/retry.dart; A110, A card opens around
/// your pointer, in review in its second round, adding two lines to
/// lib/src/shell/card.dart; and S128, The server's timing tests hold,
/// fixing its first round's findings, adding a line to each of
/// test/timing_test.dart and test/clock_test.dart; each unit's patch one
/// commit of its own, those keyed [since] since your review.
abstract final class TwoUnits {
  /// A110's patch's commit's key, as the commits since your review name it.
  static const a110Patch = 'A110@${TeamReview.a110}';

  /// S128's patch's commit's key.
  static const s128Patch = 'S128@${TeamReview.s128}';

  /// The review with the commits [since] your last, the changes [marked]
  /// reviewed, and the files at [generated] generated code.
  static Review review({
    List<String> since = const [],
    Set<String> marked = const {},
    Set<String> generated = const {},
  }) {
    ReviewFolder unitFolder(String unit, String head) => ReviewFolder(
      key: unit,
      name: unit,
      branch: 'sync-v2',
      base: TeamReview.landed,
      head: head,
    );
    ReviewCommit patch(
      String unit,
      String sha,
      List<String> paths,
      List<String> changes,
    ) => ReviewCommit(
      sha: sha,
      key: '$unit@$sha',
      folderKey: unit,
      subject: '$unit, its patch',
      author: 'implementer',
      at: StatePage.at(17, 0),
      files: paths,
      changes: changes,
    );
    return TeamReview.reviewOf(
      folders: [
        ReviewFolder(
          key: '',
          name: Projects.pebbleSync.name,
          branch: 'sync-v2',
          base: TeamReview.base,
          head: TeamReview.landed,
          started: true,
        ),
        unitFolder('A110', TeamReview.a110),
        unitFolder('S128', TeamReview.s128),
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
        ReviewUnit(
          key: 'S128',
          name: 'S128',
          title: "The server's timing tests hold",
          member: 'implementer',
          reviewer: 'reviewer',
          status: UnitStatus.fixing,
          round: 1,
        ),
      ],
      files: [
        ReviewFile(
          path: 'lib/sync/retry.dart',
          folderPath: 'lib/sync/retry.dart',
          changes: [
            FoldersReview.added('r1', [
              'retryOnce(upload);',
            ], TeamReview.landed),
          ],
        ),
        ReviewFile(
          path: 'A110/lib/src/shell/card.dart',
          folderKey: 'A110',
          folderPath: 'lib/src/shell/card.dart',
          changes: [
            FoldersReview.added('a1', [
              'final card = Card.around(pointer);',
              'card.show();',
            ], TeamReview.a110),
          ],
        ),
        ReviewFile(
          path: 'S128/test/timing_test.dart',
          folderKey: 'S128',
          folderPath: 'test/timing_test.dart',
          generated: generated.contains('S128/test/timing_test.dart'),
          changes: [
            FoldersReview.added('t1', [
              'clock.elapse(minute);',
            ], TeamReview.s128),
          ],
        ),
        ReviewFile(
          path: 'S128/test/clock_test.dart',
          folderKey: 'S128',
          folderPath: 'test/clock_test.dart',
          generated: generated.contains('S128/test/clock_test.dart'),
          changes: [
            FoldersReview.added('t2', ['clock.stop();'], TeamReview.s128),
          ],
        ),
      ],
      commits: [
        ReviewCommit(
          sha: TeamReview.landed,
          subject: 'feat: Retry each upload once',
          author: 'coordinator',
          at: StatePage.at(15, 0),
          files: const ['lib/sync/retry.dart'],
          changes: const ['r1'],
        ),
        patch(
          'A110',
          TeamReview.a110,
          ['A110/lib/src/shell/card.dart'],
          ['a1'],
        ),
        patch(
          'S128',
          TeamReview.s128,
          ['S128/test/timing_test.dart', 'S128/test/clock_test.dart'],
          ['t1', 't2'],
        ),
      ],
      since: since,
      marked: marked,
    );
  }

  /// The reviewer's open findings on [review]'s units' first lines: on
  /// A110's card.dart line 1, in its second round, and on S128's
  /// clock_test.dart line 1, in its first.
  /// Sync v2's team's work of Conflict resolution, A1, in review in its
  /// third round, adding a line to lib/sync/merge.dart, and S128, The
  /// server's timing tests hold, fixing its first round's findings, adding
  /// a line to test/clock_test.dart: the review the state strip's A1 opens
  /// (A297).
  static Review conflictsAndS128() => TeamReview.reviewOf(
    folders: [
      ReviewFolder(
        key: '',
        name: Projects.pebbleSync.name,
        branch: 'sync-v2',
        base: TeamReview.base,
        head: TeamReview.landed,
        started: true,
      ),
      const ReviewFolder(
        key: 'A1',
        name: 'A1',
        branch: 'sync-v2',
        base: TeamReview.landed,
        head: TeamReview.a110,
      ),
      const ReviewFolder(
        key: 'S128',
        name: 'S128',
        branch: 'sync-v2',
        base: TeamReview.landed,
        head: TeamReview.s128,
      ),
    ],
    units: const [
      ReviewUnit(
        key: 'A1',
        name: 'A1',
        title: 'Conflict resolution',
        member: 'implementer',
        reviewer: 'reviewer',
        status: UnitStatus.review,
        round: 3,
      ),
      ReviewUnit(
        key: 'S128',
        name: 'S128',
        title: "The server's timing tests hold",
        member: 'implementer',
        reviewer: 'reviewer',
        status: UnitStatus.fixing,
        round: 1,
      ),
    ],
    files: [
      ReviewFile(
        path: 'A1/lib/sync/merge.dart',
        folderKey: 'A1',
        folderPath: 'lib/sync/merge.dart',
        changes: [
          FoldersReview.added('m1', [
            'mergeFields(local, remote);',
          ], TeamReview.a110),
        ],
      ),
      ReviewFile(
        path: 'S128/test/clock_test.dart',
        folderKey: 'S128',
        folderPath: 'test/clock_test.dart',
        changes: [
          FoldersReview.added('t2', ['clock.stop();'], TeamReview.s128),
        ],
      ),
    ],
    commits: const [],
  );

  static AgentPageView findings() => AgentPageView(
    page: TeamReview.id,
    version: 0,
    file: '',
    thread: [
      PageEntry(
        kind: PageEntryKind.finding,
        at: StatePage.at(17, 20),
        id: 'n1',
        words: "The card opens past the window's edge.",
        path: 'A110/lib/src/shell/card.dart:1',
        text: 'final card = Card.around(pointer);',
        address: TeamReview.a110,
        by: 'reviewer',
        round: 2,
      ),
      PageEntry(
        kind: PageEntryKind.finding,
        at: StatePage.at(17, 30),
        id: 'n2',
        words: 'The clock stops before the test ends.',
        path: 'S128/test/clock_test.dart:1',
        text: 'clock.stop();',
        address: TeamReview.s128,
        by: 'reviewer',
        round: 1,
      ),
    ],
  );
}

/// Design pages, holding the decisions page, on a server whose list of the
/// pages' rows drops once [drop] comes, after its first list, and lists
/// them again, as the app's watch reconnects, only once [recovered] comes
/// (A138's round 3).
class RecoveringPages extends FakeBackend {
  RecoveringPages({required this.drop, required this.recovered})
    : super(
        chats: DecisionsPage.chats,
        projects: Projects.all,
        pages: [PagesPage.page],
        pageViews: {
          PagesPage.id: PagesPage.v1Bare,
          ReviewPage.id: ReviewPage.viewOf(),
        },
        reviewOpens: {ReviewPage.chat.id: ReviewPage.row},
        reviews: {ReviewPage.id: ReviewPage.reviewOf()},
      );

  final Future<void> drop;
  final Future<void> recovered;

  /// How many times the pages' rows were watched: twice once it dropped.
  int rowWatches = 0;

  @override
  Stream<List<AgentPage>> watchAgentPages() => reconnecting(() {
    if (++rowWatches == 1) {
      return Stream.multi((rows) {
        rows.add(agentPages);
        unawaited(drop.then((_) => rows.closeSync()));
      });
    }
    return Stream.fromFuture(
      recovered,
    ).asyncExpand((_) => super.watchAgentPages());
  });
}

/// The picker's review on a long branch, as a long list's tests hold it
/// (L236), every word made up.
abstract final class LongBranch {
  /// Commit [n]'s sha: its number, then e's.
  static String shaOf(int n) => n.toString().padLeft(7, '0').padRight(40, 'e');

  /// The picker's review on a branch of [count] commits over its base, each
  /// a minute after the one before it, every one reviewed.
  static Review of(int count) {
    final commits = [
      for (var n = 1; n <= count; n++)
        ReviewCommit(
          sha: shaOf(n),
          subject: 'feat: Commit $n of the long branch',
          author: 'app-implementer',
          at: DateTime.utc(2026, 11, 1).add(Duration(minutes: n)),
          files: const [ReviewPage.picker],
          parents: [n == 1 ? ReviewPage.base : shaOf(n - 1)],
        ),
    ];
    final short = ReviewPage.reviewOf();
    return Review(
      page: short.page,
      branch: short.branch,
      baseBranch: short.baseBranch,
      base: short.base,
      head: shaOf(count),
      files: short.files,
      commits: commits,
      state: ReviewState(
        head: shaOf(count),
        commits: [
          for (final commit in commits)
            ReviewRow(key: commit.sha, group: ReviewGroup.reviewed),
        ],
      ),
    );
  }
}

/// A file at [path] whose one change, [id], adds [lines] from line 1,
/// written by commit [by].
ReviewFile addedFile(
  String path,
  String id,
  List<String> lines, {
  required String by,
}) => ReviewFile(
  path: path,
  status: ReviewFileStatus.added,
  changes: [
    ReviewChange(
      id: id,
      newStart: 1,
      newCount: lines.length,
      commits: [by],
      lines: [
        for (final (at, text) in lines.indexed)
          ReviewLine(
            kind: ReviewLineKind.added,
            newLine: at + 1,
            text: text,
            commit: by,
          ),
      ],
    ),
  ],
);

/// A file at [path] whose one change, [id], adds the line [text] at its
/// line [at], written by commit [by], under the lines over it it leaves,
/// folded.
ReviewFile changedFile(
  String path,
  String id,
  String text, {
  required int at,
  required String by,
}) => ReviewFile(
  path: path,
  changes: [
    ReviewChange(
      id: id,
      oldStart: at,
      newStart: at,
      newCount: 1,
      commits: [by],
      lines: [
        ReviewLine(
          kind: ReviewLineKind.added,
          newLine: at,
          text: text,
          commit: by,
        ),
      ],
    ),
  ],
);

/// The review of the branch "stages" of [files], written by [commits], the
/// commits [since] your review by their keys, on a server that sends it
/// in stages (S224), History reading each commit's own diff as
/// [commitDiffs] say, by their keys, its page's notes [view]'s, and
/// [lines] in Design pages' chat after its card.
FakeBackend stagedReview(
  List<ReviewFile> files, {
  required List<ReviewCommit> commits,
  List<String> since = const [],
  List<ReviewCommitDiff> commitDiffs = const [],
  AgentPageView? view,
  List<ThreadItem> lines = const [],
}) => ReviewPage.backend(
  commitDiffs: commitDiffs,
  view: view,
  lines: lines,
  review: reviewInFolders(
    page: ReviewPage.id,
    folders: const [
      ReviewFolder(
        key: '',
        name: 'stages',
        branch: 'stages',
        base: ReviewPage.base,
        head: ReviewPage.second,
      ),
    ],
    files: files,
    commits: commits,
    since: since,
  ),
)..sendsStaged = true;

/// A commit [sha] of the branch "stages", [subject], writing [changes].
ReviewCommit stagesCommit(String sha, String subject, List<String> changes) =>
    ReviewCommit(
      sha: sha,
      subject: subject,
      author: 'app-implementer',
      at: DateTime.utc(2026, 11, 28, 9),
      changes: changes,
    );

/// A review of one file made up for moving between its changes (A360),
/// every word of it made up: `lib/stops.dart`, a class of 1,000 lines
/// whose 33 changes each add a line, from line 12 on, every 30 lines, a
/// line kept over and under each, long enough that its changes alone
/// scroll; its changes marked reviewed as each test's Given says.
abstract final class StopsReview {
  static const path = 'lib/stops.dart';
  static const length = 1000;

  /// The lines its changes add, by their numbers at the head.
  static final added = [for (var line = 12; line < length; line += 30) line];

  /// Line [n] of the file at its head: its class's, then lines saying
  /// their numbers, then its class's end.
  static String line(int n) => switch (n) {
    1 => 'class Stops {',
    length => '}',
    _ => "  // The stops' line $n.",
  };

  /// Its change adding line [line], its [at]th, from 1, named `s<at>`.
  static ReviewChange stop(int at) {
    final head = added[at - 1];
    // The lines added before it shift its base's numbers.
    final base = head - (at - 1);
    return ReviewChange(
      id: 's$at',
      oldStart: base - 1,
      oldCount: 2,
      newStart: head - 1,
      newCount: 3,
      commits: const [ReviewPage.second],
      lines: [
        ReviewLine(
          kind: ReviewLineKind.context,
          oldLine: base - 1,
          newLine: head - 1,
          text: line(head - 1),
        ),
        ReviewLine(
          kind: ReviewLineKind.added,
          newLine: head,
          text: line(head),
          commit: ReviewPage.second,
        ),
        ReviewLine(
          kind: ReviewLineKind.context,
          oldLine: base,
          newLine: head + 1,
          text: line(head + 1),
        ),
      ],
    );
  }

  static final file = ReviewFile(
    path: path,
    changes: [for (var at = 1; at <= added.length; at++) stop(at)],
  );

  /// Its class, as Dart's server reads it: from its first line to its
  /// last, kept over the code once it scrolls.
  static const symbols = [
    CodeSymbol(
      name: 'Stops',
      kind: 5,
      line: 1,
      endLine: length,
      end: 1,
      nameLine: 1,
      nameStart: 6,
      nameLength: 5,
    ),
  ];

  /// Its class's parts, as a server could read them (A367): `part1` to
  /// `part10`, each of a hundred lines from line 2, the last to the
  /// class's end, so that every line but its first and last stands in one,
  /// the one [partOf] names.
  static final parts = [
    for (var at = 1; at <= 10; at++)
      CodeSymbol(
        name: 'part$at',
        kind: 6,
        line: 100 * (at - 1) + 2,
        endLine: at == 10 ? length - 1 : 100 * at + 1,
        end: 1,
        nameLine: 100 * (at - 1) + 2,
        nameStart: 2,
        nameLength: 2,
      ),
  ];

  /// The part line [n] stands in ([parts]).
  static String partOf(int n) => 'part${(n - 2) ~/ 100 + 1}';

  /// The review of it, the changes [marked] reviewed; with [changes], those
  /// in place of its own; [parted], its class's [parts] read too.
  static Review review({
    Set<String> marked = const {},
    List<ReviewChange>? changes,
    bool parted = false,
  }) {
    final file = switch (changes) {
      final changes? => ReviewFile(path: path, changes: changes),
      null => StopsReview.file,
    };
    final ids = [for (final change in file.changes) change.id];
    ReviewRow row(String key) => ReviewRow(
      key: key,
      group: ReviewGroup.toReview,
      changes: ids.length,
      marked: marked.length,
    );
    return ReviewPage.reviewOf(
      files: [file],
      state: ReviewState(
        head: ReviewPage.second,
        seenHead: ReviewPage.second,
        marked: marked,
        files: [row(path)],
        commits: [row(ReviewPage.second)],
      ),
    ).withCode(
      path,
      ReviewFileCode(headSymbols: [...symbols, if (parted) ...parts]),
    );
  }

  /// A backend with [review], the file's lines at both ends given by
  /// their blobs; [parted], its class's [parts] read too.
  static FakeBackend backend({
    Set<String> marked = const {},
    bool parted = false,
  }) => ReviewPage.backend(
    review: review(marked: marked, parted: parted),
    files: {
      (ReviewPage.id, path, CodeSide.head): [
        for (var n = 1; n <= length; n++) line(n),
      ],
      (ReviewPage.id, path, CodeSide.base): [
        for (var n = 1; n <= length; n++)
          if (!added.contains(n)) line(n),
      ],
    },
  )..sendsTexts = true;
}
