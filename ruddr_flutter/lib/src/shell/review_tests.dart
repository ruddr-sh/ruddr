import 'dart:async';

import 'package:flutter/services.dart'
    show HardwareKeyboard, KeyDownEvent, KeyEvent;
import 'package:flutter/widgets.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/page.dart' show PageId;
import '../model/review.dart';
import '../model/review_tests.dart';
import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/chips.dart' show Tabs;
import '../widgets/glyph.dart';
import '../widgets/state_fade.dart';
import '../widgets/wheel_glide.dart';
import 'code_layout.dart';
import 'code_peek.dart' show CodePopups;
import 'code_texts.dart' show CodeText;
import 'code_wrap.dart' show codeWrapsProvider;
import 'review_code.dart';
import 'review_state.dart';
import 'window_keys.dart';

/// Review [page]'s tests as sentences (S518; review.md, *Tests as
/// sentences*), read at its head, and again as it moves as a whole
/// ([Review.version]): its head, or a team's unit's patch made again while
/// the team's head stays; none while its review isn't read.
final reviewTestsProvider = FutureProvider.autoDispose
    .family<ReviewTests?, PageId>((ref, page) async {
      final version = ref.watch(
        reviewProvider(page).select((review) => review.value?.version),
      );
      if (version == null) return null;
      return ref.watch(backendProvider).reviewTests(page);
    });

/// Review [page]'s tests where you stand (review.md, *A unit scopes the
/// review*): those of the files the review holds as you see it
/// ([reviewScopedProvider]), a unit's alone while you've picked one.
final reviewScopedTestsProvider = Provider.autoDispose
    .family<ReviewTests?, PageId>((ref, page) {
      final tests = ref.watch(reviewTestsProvider(page)).value;
      final review = ref.watch(reviewScopedProvider(page)).value;
      if (tests == null || review == null) return null;
      return tests.within((path) => review.fileAt(path) != null);
    });

/// A test call of review [key].$1's test file at [key].$2, by its key.
typedef TestCallKey = (PageId page, String path, String call);

/// The lines a click opens under a test call's row (review.md, *Tests as
/// sentences*: "a test its body, a group its own lines, the lines it
/// removed beside the ones it has"), as the review holds its file's
/// lines, read as the code reads a file it shows (A388): it tells the
/// review its file shows ([Backend.showReviewFile]), as the code does, and
/// its lines, texts and code come in the review's stream, read by their
/// grammar there ([reviewProvider]); a folded file's are its fold's read
/// ([reviewFoldedProvider]), the code's alike, the file then shown with
/// them. Those around its changes come as the code's between changes do:
/// from the file's text at the head once the review holds it, else read
/// there by their numbers as a fold's are, their tokens in the code's
/// language with a fold's ([reviewLinesHeldProvider]). None while
/// its lines are on their way, and for a call its tests or its file no
/// longer hold.
final reviewTestLinesProvider = FutureProvider.autoDispose
    .family<List<ReviewLine>?, TestCallKey>((ref, key) async {
      final (page, path, call) = key;
      final file = ref.watch(
        reviewScopedProvider(page).select((read) => read.value?.fileAt(path)),
      );
      // Its text at the head, once the review holds it (S172).
      final text = ref.watch(
        reviewScopedProvider(page).select((read) {
          final review = read.value;
          return switch (review?.fileAt(path)) {
            final file? => review!.linesAt(file, CodeSide.head),
            null => null,
          };
        }),
      );
      final foldRead = file != null && file.folded
          ? ref.watch(
              reviewFoldedProvider(
                page,
              ).select((read) => read[file.changes.firstOrNull?.id]),
            )
          : null;
      // Taken before what it waits for: what it reads again as its file
      // changes passes this read by.
      final backend = ref.read(backendProvider);
      final folded = ref.read(reviewFoldedProvider(page).notifier);
      final heldLines = ref.read(reviewLinesHeldProvider(page).notifier);
      final tests = await ref.watch(reviewTestsProvider(page).future);
      final testFile = tests?.files
          .where((each) => each.path == path)
          .firstOrNull;
      final index =
          testFile?.calls.indexWhere((each) => each.key == call) ?? -1;
      if (file == null || testFile == null || index < 0) return null;
      final ReviewFile held;
      if (file.folded) {
        final read = foldRead ?? await folded.read(file);
        if (read == null) return null;
        held = read;
        // Shown with the lines its fold read, for its code (S161, S202).
        backend.showReviewFile(page, path, opened: true);
      } else {
        backend.showReviewFile(page, path);
        if (!file.linesIn) return null;
        held = file;
      }
      final heads = testCallHeadLines(testFile, index, held.changes);
      final around = <int, String>{};
      switch ((heads, text)) {
        case ((:final from, :final to), final text?):
          for (var number = from; number <= to; number++) {
            if (number <= text.length) around[number] = text[number - 1];
          }
        // Read as a fold of the code reads them, once, whichever asks
        // first ([reviewLinesHeldProvider]).
        case ((:final from, :final to), null):
          final head = ref
              .read(reviewScopedProvider(page))
              .value
              ?.endsOf(path)
              .head;
          final read = await heldLines.read(
            path,
            CodeSide.head,
            from,
            to,
            atHead: head,
          );
          if (read == null) return null;
          for (var number = from; number <= to; number++) {
            if (read.lines[number] case final line?) around[number] = line;
          }
        case (null, _):
      }
      return testCallLinesOf(testFile, index, held.changes, text: around);
    });

/// The first and last of the lines of [file]'s call at [index] at the head
/// that its file's [changes] don't hold, which its lines read from its
/// text; none when they hold all of them.
({int from, int to})? testCallHeadLines(
  ReviewTestFile file,
  int index,
  List<ReviewChange> changes,
) {
  final held = {
    for (final change in changes)
      for (final line in change.lines) ?line.newLine,
  };
  final missing = [
    for (final number in _headNumbersOf(file, index))
      if (!held.contains(number)) number,
  ];
  if (missing.isEmpty) return null;
  return (from: missing.first, to: missing.last);
}

/// The numbers at the head of the lines a click opens under [file]'s call
/// at [index]: a test's range, a group's own lines, those of the calls it
/// holds there aside; none for a removed call.
List<int> _headNumbersOf(ReviewTestFile file, int index) => _ownNumbers(index, [
  for (final call in file.calls) (call.line, call.end),
]).toList();

/// The numbers at the base of the lines [file]'s call at [index] removed
/// that a click opens under its row: its old range, those of the calls it
/// held there aside, as for [_headNumbersOf]: each call whose old range
/// stands within its own, a test it held that's removed or that moved to
/// another group alike.
Set<int> _baseNumbersOf(ReviewTestFile file, int index) => _ownNumbers(index, [
  for (final call in file.calls) (call.oldLine, call.oldEnd),
]).toSet();

/// The numbers of the call at [index] of [ranges], each call's at an end:
/// its range, less those of the calls whose ranges stand within it, as
/// calls nest at that end; none for a call not at it.
Iterable<int> _ownNumbers(int index, List<(int?, int?)> ranges) sync* {
  final (line, end) = ranges[index];
  if (line == null || end == null) return;
  final within = [
    for (final (at, (from, to)) in ranges.indexed)
      if (at != index &&
          from != null &&
          to != null &&
          from >= line &&
          to <= end &&
          (from, to) != (line, end))
        (from, to),
  ];
  for (var number = line; number <= end; number++) {
    if (!within.any((kid) => number >= kid.$1 && number <= kid.$2)) {
      yield number;
    }
  }
}

/// The lines of [file]'s call at [index] as a click opens them, in its
/// diff's order: those its file's [changes] hold in its range at the head,
/// and those they removed in its range at the base, each where the diff
/// has it, and the lines between its changes from [text], the head's lines
/// by their numbers, each standing around them.
List<ReviewLine> testCallLinesOf(
  ReviewTestFile file,
  int index,
  List<ReviewChange> changes, {
  Map<int, String> text = const {},
}) {
  final heads = _headNumbersOf(file, index).toSet();
  final bases = _baseNumbersOf(file, index);
  // Each line by where it stands in the diff: at the head line it is, or
  // before the head line after it, a removed one; its change's order
  // among those there.
  final placed = <(int, int, int), ReviewLine>{};
  final held = <int>{};
  final ordered = [...changes]
    ..sort((a, b) => a.newStart.compareTo(b.newStart));
  for (final (at, change) in ordered.indexed) {
    var next = change.newStart + change.newCount;
    // The head line after each removed one in its change.
    final after = List<int?>.filled(change.lines.length, null);
    for (var line = change.lines.length - 1; line >= 0; line--) {
      if (change.lines[line].newLine case final number?) next = number;
      after[line] = next;
    }
    for (final (row, line) in change.lines.indexed) {
      if (line.newLine case final number?) {
        held.add(number);
        if (heads.contains(number)) {
          placed[(number, 1, at * 10000 + row)] = line;
        }
      } else if (line.oldLine case final number? when bases.contains(number)) {
        placed[(after[row]!, 0, at * 10000 + row)] = line;
      }
    }
  }
  // The head's lines between the changes, numbered at the base as the
  // changes before them move them.
  for (final number in heads) {
    if (held.contains(number)) continue;
    final words = text[number];
    if (words == null) continue;
    var moved = 0;
    for (final change in ordered) {
      if (change.newStart + change.newCount <= number) {
        moved += change.newCount - change.oldCount;
      }
    }
    placed[(number, 1, -1)] = ReviewLine(
      kind: ReviewLineKind.context,
      oldLine: number - moved,
      newLine: number,
      text: words,
    );
  }
  final keys = placed.keys.toList()
    ..sort(
      (a, b) => a.$1 != b.$1
          ? a.$1.compareTo(b.$1)
          : a.$2 != b.$2
          ? a.$2.compareTo(b.$2)
          : a.$3.compareTo(b.$3),
    );
  return [for (final key in keys) placed[key]!];
}

/// Which test file the Tests view reads, at its top, and its place among
/// those it shows (page 94's `.rd`), for the code's head to say; and the
/// view's steps to the file before or after it, ↑ and ↓ beside it.
class TestsReading extends ChangeNotifier {
  ({String path, int at, int of})? _now;
  ({String path, int at, int of})? get now => _now;

  set now(({String path, int at, int of})? now) {
    if (now == _now) return;
    _now = now;
    notifyListeners();
  }

  /// What steps the view to the file [by] after the one it reads, or
  /// before it.
  ValueChanged<int>? onStep;

  void step(int by) => onStep?.call(by);
}

/// Reading, at the code's head while the Tests view shows (page 94's
/// `.rd`, `.mv2`): the test file the view reads at its top and its place
/// among them, then ↑ and ↓ to the file before and after it.
class TestsReadingHead extends StatelessWidget {
  const TestsReadingHead({super.key, required this.reading});

  final TestsReading reading;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return ListenableBuilder(
      listenable: reading,
      builder: (context, _) {
        final now = reading.now;
        if (now == null) return const SizedBox.shrink();
        return Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 4,
          children: [
            Text.rich(
              TextSpan(
                children: [
                  const TextSpan(text: 'Reading '),
                  TextSpan(
                    text: fileNameOf(now.path),
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: palette.ink2,
                    ),
                  ),
                  TextSpan(text: ' · ${now.at + 1} of ${now.of}'),
                ],
              ),
              maxLines: 1,
              softWrap: false,
              style: TextStyle(fontSize: FontSizes.s, color: palette.ink3),
            ),
            const SizedBox(width: 4),
            IconButtonGhost(
              glyph: Glyphs.arrowUp,
              label: 'Previous file',
              small: true,
              onPressed: now.at > 0 ? () => reading.step(-1) : null,
            ),
            IconButtonGhost(
              glyph: Glyphs.arrowDown,
              label: 'Next file',
              small: true,
              onPressed: now.at < now.of - 1 ? () => reading.step(1) : null,
            ),
          ],
        );
      },
    );
  }
}

/// What the head of the code says of the review's [tests] (page 94's
/// `.tvh`): what they add and change, then how many files.
String testsHeadOf(ReviewTests tests) {
  final shown = [
    for (final file in tests.files)
      if (file.all > 0) file,
  ];
  int sum(int Function(ReviewTestFile file) of) =>
      shown.fold(0, (all, file) => all + of(file));
  return [
    ..._countsOf(
      added: sum((file) => file.added),
      reworded: sum((file) => file.reworded),
      regrouped: sum((file) => file.regrouped),
      removed: sum((file) => file.removed),
    ),
    '${shown.length} ${shown.length == 1 ? 'file' : 'files'}',
  ].join(' · ');
}

/// What a file's tests add and change, as `5 new`, `1 reworded`, those it
/// did none of left out.
List<String> _countsOf({
  required int added,
  required int reworded,
  required int regrouped,
  required int removed,
}) => [
  if (added > 0) '$added new',
  if (reworded > 0) '$reworded reworded',
  if (regrouped > 0) '$regrouped regrouped',
  if (removed > 0) '$removed removed',
];

/// The name of the file at [path], its folders left out.
String fileNameOf(String path) => path.substring(path.lastIndexOf('/') + 1);

/// The folder of the file at [path], with its last slash; none at the top.
String folderOf(String path) => path.substring(0, path.lastIndexOf('/') + 1);

/// A row of the Tests view (page 94's `.tfh`, `.tt`, `.tfold`), by its key
/// among them.
sealed class _TestsRow {
  const _TestsRow(this.file);

  final ReviewTestFile file;

  Object get key;
}

/// A test file's head (`.tfh`).
final class _FileRow extends _TestsRow {
  const _FileRow(super.file, {required this.folded});

  /// Whether its rows are folded into it.
  final bool folded;

  @override
  Object get key => ('file', file.path);
}

/// A test or a group, at the head or removed, at its [depth], its [whole]
/// sentence in Sentences; a group shown for its own lines alone, no test
/// under it changed, is a stop as a test is ([setupAlone]).
final class _CallRow extends _TestsRow {
  const _CallRow(
    super.file,
    this.index, {
    this.depth = 0,
    this.whole = false,
    this.setupAlone = false,
  });

  final int index;
  final int depth;
  final bool whole;
  final bool setupAlone;

  ReviewTestCall get call => file.calls[index];

  @override
  Object get key => ('call', file.path, call.key);
}

/// Reviewed tests folded into one line, as "✓ 2 tests reviewed" (page 94's
/// `.tfold`), at the [depth] of the first, holding their [rows], [open]
/// once a click opened it.
final class _FoldRow extends _TestsRow {
  const _FoldRow(
    super.file,
    this.first, {
    required this.depth,
    required this.tests,
    required this.rows,
    this.open = false,
  });

  final Object first;
  final int depth;
  final int tests;
  final List<_TestsRow> rows;
  final bool open;

  @override
  Object get key => ('fold', first);
}

/// A run of rows of the Tests view under one call: the rows, how many tests
/// they hold, and whether all of them are reviewed.
typedef _Run = ({List<_TestsRow> rows, int tests, bool reviewed, Object key});

/// The Tests view's rows of [tests] (review.md, *Tests as sentences*): each
/// file that holds a test [filter] keeps, its head, then its calls, Nested
/// as they nest, groups and labels' own rows aside, or each test's whole
/// sentence in [sentences]; a group with no test kept left out. Reviewed
/// tests in a row fold into one line, as [marked] and [parts] have them,
/// but those [unfolded] names; a file [folded] shows its head alone.
List<_TestsRow> _rowsOf(
  ReviewTests tests, {
  required ReviewTestFilter filter,
  required bool sentences,
  required Set<String> marked,
  required Set<String> parts,
  required Set<Object> unfolded,
  required Set<String> folded,
}) {
  final rows = <_TestsRow>[];
  for (final file in tests.files) {
    bool reviewed(int index) =>
        file.reviewedAt(index, marked: marked, parts: parts);
    // [runs] with those reviewed in a row folded into one line each.
    List<_TestsRow> foldedOf(List<_Run> runs, int depth) {
      final out = <_TestsRow>[];
      var at = 0;
      while (at < runs.length) {
        if (!runs[at].reviewed) {
          out.addAll(runs[at].rows);
          at++;
          continue;
        }
        final from = at;
        while (at < runs.length && runs[at].reviewed) {
          at++;
        }
        final held = runs.sublist(from, at);
        final key = ('fold', held.first.key);
        out.add(
          _FoldRow(
            file,
            held.first.key,
            depth: depth,
            tests: held.fold(0, (all, run) => all + run.tests),
            rows: [for (final run in held) ...run.rows],
            open: unfolded.contains(key),
          ),
        );
      }
      return out;
    }

    // The runs under [parent], at [depth], as they nest, the head's and
    // those removed alike, each removed test under the group or label
    // that held it (S518). Within a group reviewed whole, which folds as
    // one, none folds apart from it, so that opening its fold shows its
    // tests.
    List<_Run> nested(int? parent, int depth, {bool folds = true}) {
      final runs = <_Run>[];
      for (final index in file.kidsOf(parent)) {
        final call = file.calls[index];
        final row = _CallRow(file, index, depth: depth);
        switch (call.kind) {
          // A label's title isn't a clause: its calls stand where it does.
          case ReviewTestKind.label:
            runs.addAll(nested(index, depth, folds: folds));
          case ReviewTestKind.test:
            if (filter.keeps(call.status)) {
              runs.add((
                rows: [row],
                tests: 1,
                reviewed: reviewed(index),
                key: row.key,
              ));
            }
          case ReviewTestKind.group:
            final whole = reviewed(index);
            final under = nested(index, depth + 1, folds: folds && !whole);
            final count = under.fold(0, (all, run) => all + run.tests);
            // A group whose own lines changed shows them, as its setup,
            // on All though no test under it changed (page 94's rule 7):
            // a stop of its own, which no fold of tests takes.
            final setupAlone =
                count == 0 &&
                filter == ReviewTestFilter.all &&
                (call.ownAdded > 0 || call.ownRemoved > 0);
            if (count == 0 && !setupAlone) continue;
            runs.add((
              rows: [
                _CallRow(file, index, depth: depth, setupAlone: setupAlone),
                if (folds && !whole)
                  ...foldedOf(under, depth + 1)
                else
                  for (final run in under) ...run.rows,
              ],
              tests: count,
              reviewed: whole && !setupAlone,
              key: row.key,
            ));
        }
      }
      return runs;
    }

    // Each test kept, its whole sentence, in its file's order, those
    // removed among them.
    List<_Run> whole() => [
      for (final (index, call) in file.calls.indexed)
        if (call.isTest && filter.keeps(call.status))
          (
            rows: [_CallRow(file, index, whole: true)],
            tests: 1,
            reviewed: reviewed(index),
            key: _CallRow(file, index).key,
          ),
    ];

    final runs = sentences ? whole() : nested(null, 0);
    if (runs.isEmpty) continue;
    final shut = folded.contains(file.path);
    rows.add(_FileRow(file, folded: shut));
    if (!shut) rows.addAll(foldedOf(runs, 0));
  }
  return rows;
}

/// The rows a reader goes through in [rows], at rest: each test, and each
/// group shown for its own lines alone, not reviewed, those folded aside.
List<_CallRow> _leftIn(
  List<_TestsRow> rows, {
  required Set<String> marked,
  required Set<String> parts,
}) => [
  for (final row in rows)
    if (row case _CallRow(:final file, :final index, :final call)
        when (call.isTest || row.setupAlone) &&
            !file.reviewedAt(index, marked: marked, parts: parts))
      row,
];

/// The rows open in [rows]: those of each fold a click opened, as they
/// stand, each where it is.
List<_TestsRow> _shownOf(List<_TestsRow> rows) => [
  for (final row in rows) ...[
    row,
    if (row case _FoldRow(open: true, rows: final held)) ..._shownOf(held),
  ],
];

/// The Tests view in the code's place (A364; review.md, *Tests as
/// sentences*; page 94's #tests-b to #tests-f): its filters, All, New,
/// Reworded, Regrouped and Removed, each with its count, one with none
/// off, and Nested or Sentences; then each test file under its head, its
/// name, its folder, what it adds and changes, and its mark, which reviews
/// it whole ([onMarkFile]). Nested, a row for each group and each test, a
/// rail for each depth; Sentences, each test whole. A row's sign says what
/// the review did to it, a rewording marking its new words and striking
/// its old ones; a Given or a when that sets nothing up has a red dot, and
/// a group whose own lines changed says them as its setup.
///
/// Under the pointer, a row says its expects and its lines, and ↗ opens its
/// file at its call ([onOpenAt]); a click opens its lines under it, in the
/// code's one view ([ReviewCode]), and folds them back. A row's mark
/// reviews its test, a group's everything under it ([onMark]); tests
/// reviewed in a row fold into one line, which a click opens. The pill, j
/// and k go through the tests left, Space marking the one in front of you
/// and going to the next. On the phone a row is a finger tall, a tap opens
/// its lines, and what the pointer would show stands on it while they're
/// open. [reading] tells the code's head which file it reads.
class ReviewTestsView extends ConsumerStatefulWidget {
  const ReviewTestsView({
    super.key,
    required this.review,
    required this.tests,
    required this.reading,
    required this.onMark,
    required this.onMarkFile,
    required this.onOpenAt,
    this.language = CodeLanguage.none,
    this.textOf,
    this.takesKeys = false,
  });

  final Review review;
  final ReviewTests tests;
  final TestsReading reading;
  final CodeLanguage language;

  /// A file's whole text at an end, once read, as the code's
  /// ([ReviewCode.textOf]): its brackets, each line's in its depth's
  /// colour, as a test's lines take them in their file (A388).
  final CodeText? Function(ReviewFile file, CodeSide side)? textOf;

  /// Whether it takes the keys as it opens, as the review's code does
  /// given the window (A155): j and k work at once, with no click first.
  final bool takesKeys;

  /// Marks the calls of the test file at the path it's given, by their
  /// keys, or takes their marks back.
  final void Function(String path, List<String> calls, bool marked) onMark;

  /// Marks the test file at the path it's given whole, or takes its marks
  /// back.
  final void Function(String path, bool marked) onMarkFile;

  /// Opens the review's code at the file at the path it's given, at its
  /// line at the end it's given: a removed call's at the base.
  final void Function(String path, int line, CodeSide side) onOpenAt;

  /// How far before a row's words the box of the lines a click opens under
  /// it starts, at the row's depth, and how far in from the view's right it
  /// ends (A365; page 94's `.tcode`).
  static const boxBefore = 12.0;
  static const boxIn = 42.0;

  @override
  ConsumerState<ReviewTestsView> createState() => _ReviewTestsViewState();
}

class _ReviewTestsViewState extends ConsumerState<ReviewTestsView>
    with TickerProviderStateMixin {
  final _scroll = WheelGlideController();
  final _layout = CodeLayout();
  late final _popups = CodePopups<Object?>(this);
  final _focus = FocusNode(debugLabel: 'Tests');

  var _filter = ReviewTestFilter.all;
  var _sentences = false;

  /// The folds of reviewed tests a click opened, and the files folded into
  /// their heads, by their keys.
  final _unfolded = <Object>{};
  final _folded = <String>{};

  /// The rows whose lines stand open under them, by their keys, each with
  /// how far they stand open as they open or fold back; and what hears
  /// each one's lines read, which opens them once they're read.
  final _open = <Object, AnimationController>{};
  final _reads =
      <Object, ProviderSubscription<AsyncValue<List<ReviewLine>?>>>{};

  /// What opens or folds the rows under a row of its own, a fold's or a
  /// file's head's, by its key, as they open or fold back.
  final _growing = <Object, AnimationController>{};

  /// The rows held by a fold or a file's head as they fold back into it,
  /// by its key, until they're folded.
  final _leaving = <Object, List<_TestsRow>>{};

  /// The test in front of you (`.ck.front`), by its row's key; the first
  /// left for none.
  Object? _front;

  /// The rows as last laid out, at rest.
  var _rows = const <_TestsRow>[];

  /// How far the view shows, as another fades in.
  late final _shown = AnimationController(
    vsync: this,
    duration: Motion.of(context).medium,
    value: 1,
  );

  @override
  void initState() {
    super.initState();
    widget.reading.onStep = _stepFile;
    _scroll.addListener(_read);
    if (widget.takesKeys) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _focus.requestFocus();
      });
    }
  }

  @override
  void didUpdateWidget(ReviewTestsView old) {
    super.didUpdateWidget(old);
    widget.reading.onStep = _stepFile;
    final was = _rows;
    final now = _rowsNow();
    // Tests reviewed in a row fold into their line, as their marks come:
    // the rows that weren't folded fold away into it (motion.md: what
    // leaves folds away in place).
    final before = {
      for (final row in was)
        if (row is _FoldRow) row.key: row,
    };
    for (final row in now) {
      if (row is! _FoldRow || row.open) continue;
      final held = before[row.key]?.rows ?? const <_TestsRow>[];
      final heldKeys = {for (final each in held) each.key};
      final leaving = [
        for (final each in row.rows)
          if (!heldKeys.contains(each.key) &&
              was.any((shown) => shown.key == each.key))
            each,
      ];
      if (leaving.isEmpty) continue;
      _leaving[row.key] = leaving;
      unawaited(_grow(row.key, from: 1, to: 0));
    }
  }

  @override
  void dispose() {
    widget.reading.onStep = null;
    for (final controller in [..._open.values, ..._growing.values]) {
      controller.dispose();
    }
    for (final read in _reads.values) {
      read.close();
    }
    _shown.dispose();
    _scroll.dispose();
    _layout.dispose();
    _popups.dispose();
    _focus.dispose();
    super.dispose();
  }

  Review get _review => widget.review;

  /// The rows of the view as they stand now, at rest.
  List<_TestsRow> _rowsNow() => _rows = _rowsOf(
    widget.tests,
    filter: _filter,
    sentences: _sentences,
    marked: _review.state.marked,
    parts: _review.state.parts,
    unfolded: _unfolded,
    folded: _folded,
  );

  /// Starts the rows under the row keyed [key] moving from [from] open to
  /// [to], on the app's clock: opening from it, or folding back into it.
  Future<void> _grow(Object key, {required double from, required double to}) {
    final controller = _growing[key] ??= AnimationController(
      vsync: this,
      duration: Motion.of(context).medium,
    );
    controller.value = from;
    return (to > from ? controller.forward() : controller.reverse()).then((_) {
      if (!mounted) return;
      setState(() {
        _leaving.remove(key);
        _growing.remove(key)?.dispose();
      });
    });
  }

  /// Shows the view another filter or way of reading makes, as [change]
  /// sets it, from its top, fading it in.
  void _showAnother(VoidCallback change) {
    _stepped = null;
    setState(() {
      change();
      _unfolded.clear();
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
    _shown.value = 0;
    unawaited(_shown.forward());
  }

  /// Opens the lines of the row keyed [key] under it, or folds them back.
  void _toggleOpen(Object key) {
    final open = _open[key];
    if (open == null) {
      if (key case ('call', final String path, final String call)) {
        final controller = AnimationController(
          vsync: this,
          duration: Motion.of(context).medium,
        );
        setState(() => _open[key] = controller);
        // Its file's lines that couldn't be read are read again, as the
        // code's Again reads them (S224; [Review.linesFailed]).
        if (_review.linesFailed.containsKey(path)) {
          ref
              .read(backendProvider)
              .showReviewFile(_review.page, path, again: true);
        }
        // Its lines grow open from under it once they're read, never
        // before, so that what stands under them moves as they open
        // (motion.md, *The review*).
        _reads[key] = ref.listenManual(
          reviewTestLinesProvider((_review.page, path, call)),
          (_, read) {
            if (read.value != null && controller.isDismissed) {
              unawaited(controller.forward());
            }
          },
          fireImmediately: true,
        );
      }
      return;
    }
    if (open.status == AnimationStatus.reverse) {
      unawaited(open.forward());
      return;
    }
    unawaited(
      open.reverse().then((_) {
        if (!mounted || open.value > 0) return;
        _reads.remove(key)?.close();
        setState(() => _open.remove(key)?.dispose());
      }),
    );
  }

  /// Opens the fold keyed [key], its tests reviewed, or folds it back.
  void _toggleFold(Object key) {
    if (_unfolded.remove(key)) {
      final row = _rows.whereType<_FoldRow>().where((each) => each.key == key);
      if (row.firstOrNull case final fold?) {
        _leaving[key] = _shownOf(fold.rows);
      }
      setState(() {});
      unawaited(_grow(key, from: 1, to: 0));
      return;
    }
    setState(() => _unfolded.add(key));
    unawaited(_grow(key, from: 0, to: 1));
  }

  /// Folds the rows of the file at [path] into its head, or opens them.
  void _toggleFile(String path) {
    final key = ('file', path);
    if (_folded.add(path)) {
      final at = _rows.indexWhere((row) => row.key == key);
      _leaving[key] = _shownOf(
        _rows,
      ).skip(at + 1).takeWhile((row) => row.file.path == path).toList();
      setState(() {});
      unawaited(_grow(key, from: 1, to: 0));
      return;
    }
    setState(() => _folded.remove(path));
    unawaited(_grow(key, from: 0, to: 1));
  }

  /// The test in front of you, among those [left]: the one [_front] names,
  /// else the first.
  _CallRow? _frontIn(List<_CallRow> left) =>
      left.where((row) => row.key == _front).firstOrNull ?? left.firstOrNull;

  /// Goes to the test left [by] after the one in front of you, or before
  /// it, as the pill's › and ‹ and j and k go, and brings it into view.
  void _stepBy(int by, List<_CallRow> left) {
    final front = _frontIn(left);
    if (front == null) return;
    final at = left.indexOf(front) + by;
    if (at < 0 || at >= left.length) return;
    setState(() => _front = left[at].key);
    _bringIn(left[at].key);
  }

  /// Marks the test in front of you reviewed and goes to the next one left.
  void _markAndGo(List<_CallRow> left) {
    final front = _frontIn(left);
    if (front == null) return;
    final at = left.indexOf(front);
    final next = at + 1 < left.length
        ? left[at + 1]
        : at > 0
        ? left[at - 1]
        : null;
    widget.onMark(front.file.path, [front.call.key], true);
    setState(() => _front = next?.key);
    if (next != null) _bringIn(next.key);
  }

  /// Scrolls the row keyed [key] into view, once it's laid out.
  void _bringIn(Object key) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final index = _layout.indexOf(('aside', key));
      if (index == null) return;
      final view = _scroll.position.viewportDimension;
      final top = _layout.inView(index, _scroll.offset);
      final bottom = top + _layout.heightAt(index);
      if (top >= 0 && bottom <= view) return;
      // Through the code's one path to a row ([goToCodeRow]).
      unawaited(
        goToCodeRow(
          _layout,
          _scroll,
          CodeRowOf(('aside', key)),
          alignment: .3,
          glide: Motion.of(context).medium,
        ),
      );
    });
  }

  /// The test file the view reads at its top, told to [TestsReading].
  void _read() {
    final files = [
      for (final row in _rows)
        if (row is _FileRow) row.file.path,
    ];
    if (files.isEmpty) {
      widget.reading.now = null;
      return;
    }
    final rows = _layout.rows;
    final position = _scroll.hasClients ? _scroll.position : null;
    final top = position?.pixels ?? 0;
    final at = _layout.rowInView(0, top);
    var path = at == null || at >= rows.length
        ? files.first
        : rows[at].file.path;
    // At the view's end, the last file whose head shows: a last file too
    // short to scroll its head to the view's top is read once you reach it.
    if (position != null &&
        position.maxScrollExtent > 0 &&
        top >= position.maxScrollExtent - .5) {
      for (final file in files) {
        final index = _layout.indexOf(('aside', ('file', file)));
        if (index != null && _layout.inView(index, top) >= -.5) {
          path = file;
        }
      }
    }
    // The file ↑ or ↓ went to, while the view stands where it took it,
    // as when its head can't scroll to the view's top, all of the files
    // showing.
    if (_stepped case (:final path, :final at)? when files.contains(path)) {
      if (at == null || (top - at).abs() < .5) {
        widget.reading.now = (
          path: path,
          at: files.indexOf(path),
          of: files.length,
        );
        return;
      }
    }
    _stepped = null;
    final place = files.indexOf(path);
    widget.reading.now = (
      path: path,
      at: place < 0 ? 0 : place,
      of: files.length,
    );
  }

  /// The test file ↑ or ↓ last went to, and where the view stood once it
  /// got there, none while it goes ([_stepFile]); none once the view moved
  /// from there.
  ({String path, double? at})? _stepped;

  /// Scrolls to the head of the test file [by] after the one it reads, or
  /// before it (page 94's ↑ and ↓).
  void _stepFile(int by) {
    final now = widget.reading.now;
    final files = [
      for (final row in _rows)
        if (row is _FileRow) row,
    ];
    if (now == null) return;
    final to = now.at + by;
    if (to < 0 || to >= files.length) return;
    final index = _layout.indexOf(('aside', files[to].key));
    if (index == null || !_scroll.hasClients) return;
    // Read as it goes, and once there, wherever its head stands.
    final path = files[to].file.path;
    final stepped = _stepped = (path: path, at: null);
    _read();
    // Through the code's one path to a row ([goToCodeRow]), which lands
    // as far as the view reaches.
    unawaited(
      goToCodeRow(
        _layout,
        _scroll,
        CodeRowOf(('aside', files[to].key)),
        alignment: 0,
        glide: Motion.of(context).medium,
      ).then((_) {
        if (!mounted || !identical(_stepped, stepped)) return;
        _stepped = (path: path, at: _scroll.hasClients ? _scroll.offset : 0);
        _read();
      }),
    );
  }

  /// Lays out [rows] as the code's rows: each its own row, the lines open
  /// under a row after it in their box, and the rows a fold or a file's
  /// head opens or folds back moving under it as they go.
  void _layOut(List<_TestsRow> rows, Map<Object, List<ReviewLine>> lines) {
    final heights = _Heights.of(context);
    List<CodeRow> rowsOf({required bool moving}) {
      final out = <CodeRow>[];
      void add(_TestsRow row, {bool within = false}) {
        final file = _review.fileAt(row.file.path);
        if (file == null) return;
        final growth = moving && !within ? _growing[row.key] : null;
        out.add(
          CodeAside(
            file,
            row.key,
            height: switch (row) {
              _FileRow() => heights.head,
              _ => heights.row,
            },
            growth: growth,
            within: within,
          ),
        );
        if (_leaving[row.key] case final leaving? when moving) {
          for (final each in leaving) {
            add(each, within: true);
          }
        }
        if (row case _FoldRow(open: true, rows: final held)) {
          for (final each in held) {
            add(each, within: moving && _growing.containsKey(row.key));
          }
        }
        if (lines[row.key] case final opened? when opened.isNotEmpty) {
          final change = ReviewChange(id: 'test ${row.key}', lines: opened);
          final open = moving ? _open[row.key] : null;
          if (open != null && open.isAnimating && !within) {
            // The row's own growth opens its lines from under it.
            out[out.length - 1] = CodeAside(
              file,
              row.key,
              height: heights.row,
              growth: open,
            );
          }
          out.add(
            CodeAside(file, ('top', row.key), height: _codeTop, within: true),
          );
          // In their box at the row's depth (page 94's `.tcode`): from a
          // little before its words to near the view's right, its corners
          // round.
          final depth = row is _CallRow ? row.depth : 0;
          final inset = EdgeInsets.only(
            left: _textAt + depth * _step - ReviewTestsView.boxBefore,
            right: ReviewTestsView.boxIn,
          );
          for (final (at, line) in opened.indexed) {
            out.add(
              CodeLine(
                file,
                change,
                line,
                first: false,
                inset: inset,
                corners: BorderRadius.vertical(
                  top: at == 0 ? _boxCorner : Radius.zero,
                  bottom: at == opened.length - 1 ? _boxCorner : Radius.zero,
                ),
              ),
            );
          }
          out.add(
            CodeAside(file, ('foot', row.key), height: _codeFoot, within: true),
          );
        }
      }

      for (final row in rows) {
        add(row);
      }
      return out;
    }

    final moves =
        _growing.values.any((motion) => motion.isAnimating) ||
        _open.values.any((motion) => motion.isAnimating);
    final settled = rowsOf(moving: false);
    if (moves) {
      _layout.lay(rowsOf(moving: true), settled: settled);
    } else {
      _layout.lay(settled);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final phone = FormFactor.of(context) == FormFactor.phone;
    final marked = _review.state.marked;
    final parts = _review.state.parts;
    final rows = _rowsNow();
    final shown = _shownOf(rows);
    final left = _leftIn(shown, marked: marked, parts: parts);
    final front = _frontIn(left);
    // The lines open under their rows, once read, and those read around
    // their changes, whose tokens the code's language holds as a fold's
    // (S224).
    final lines = <Object, List<ReviewLine>>{};
    for (final row in shown) {
      if (!_open.containsKey(row.key)) continue;
      if (row case _CallRow(:final file, :final call)) {
        final read = ref.watch(
          reviewTestLinesProvider((_review.page, file.path, call.key)),
        );
        if (read.value case final opened?) lines[row.key] = opened;
      }
    }
    _layOut(rows, lines);
    final language = widget.language;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _read();
    });
    final rowOf = {for (final row in shown) row.key: row};
    for (final leaving in _leaving.values) {
      for (final row in leaving) {
        rowOf[row.key] ??= row;
      }
    }
    final keyed = HardwareKeyboard.instance;
    Widget asideOf(CodeAside aside) => switch (aside.key) {
      ('top', _) || ('foot', _) => const SizedBox.shrink(),
      final key => switch (rowOf[key]) {
        final row? => _rowWidget(
          row,
          front: row.key == front?.key,
          phone: phone,
        ),
        null => const SizedBox.shrink(),
      },
    };
    final wraps = ref.watch(codeWrapsProvider);
    // On the code's ground, in the code's place, as page 94's `.tv` stands
    // (`--cg`), a test's lines in their box on it.
    final ground = palette.codeInks.ground;
    final view = Focus(
      focusNode: _focus,
      onKeyEvent: (_, event) => _keyed(event, left, keyed)
          ? KeyEventResult.handled
          : KeyEventResult.ignored,
      // The phone's code where it stands, as History's there (A296).
      child: phone
          ? ReviewPhoneCode(
              layout: _layout,
              ground: ground,
              scroll: _scroll,
              language: language,
              textOf: widget.textOf,
              wraps: wraps,
              marked: const {},
              notes: const [],
              asideOf: asideOf,
              onMark: (_, _) {},
              onNote: (_) {},
              onThread: (_) {},
              onOpen: (_) {},
            )
          : ReviewCode(
              layout: _layout,
              popups: _popups,
              scroll: _scroll,
              ground: ground,
              // Room at its foot for the pill, as the code keeps.
              metrics: CodeMetrics.desktop,
              language: language,
              textOf: widget.textOf,
              wraps: wraps,
              marked: const {},
              asideOf: asideOf,
              onMark: (_, _) {},
              // A test's lines take no note here: no + in their gutter.
              onStand: (_) {},
              onOpen: (_) {},
              onLine: (_) => _focus.requestFocus(),
            ),
    );
    return Semantics(
      container: true,
      label: 'Tests',
      child: ColoredBox(
        color: ground,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Filters(
              tests: widget.tests,
              filter: _filter,
              sentences: _sentences,
              onFilter: (filter) => _showAnother(() => _filter = filter),
              onSentences: (sentences) =>
                  _showAnother(() => _sentences = sentences),
            ),
            Expanded(
              child: Stack(
                children: [
                  // Another filter, or Sentences, fades in in its place
                  // (motion.md: another view fades in).
                  Positioned.fill(
                    child: FadeTransition(
                      opacity: CurvedAnimation(
                        parent: _shown,
                        curve: Motion.curve,
                      ),
                      child: view,
                    ),
                  ),
                  if (left.isNotEmpty)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 14,
                      child: Center(
                        child: LayoutBuilder(
                          builder: (context, room) => ReviewPill(
                            compact:
                                phone || room.maxWidth < ReviewPill.wordsFrom,
                            place: front == null ? 1 : left.indexOf(front) + 1,
                            left: left.length,
                            onStep: (by) => _stepBy(by, left),
                            onMarkAndGo: () => _markAndGo(left),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The view's keys: j and k go to the test left after the one in front
  /// of you and the one before, as the pill's › and ‹ do, and Space marks
  /// it and goes to the next. Whether [event] was theirs.
  bool _keyed(KeyEvent event, List<_CallRow> left, HardwareKeyboard keyboard) {
    if (event is! KeyDownEvent) return false;
    if (Keys.markAndGo.accepts(event, keyboard)) {
      _markAndGo(left);
      return true;
    }
    if (Keys.nextChange.accepts(event, keyboard)) {
      _stepBy(1, left);
      return true;
    }
    if (Keys.previousChange.accepts(event, keyboard)) {
      _stepBy(-1, left);
      return true;
    }
    return false;
  }

  /// [row] as the view draws it.
  Widget _rowWidget(_TestsRow row, {required bool front, required bool phone}) {
    final marked = _review.state.marked;
    final parts = _review.state.parts;
    switch (row) {
      case _FileRow(:final file, :final folded):
        final reviewed = _review.state.files
            .where((each) => each.key == file.path)
            .any((each) => each.group == ReviewGroup.reviewed);
        return _FileHead(
          key: ValueKey(row.key),
          file: file,
          folded: folded,
          reviewed: reviewed,
          onTap: () => _toggleFile(file.path),
          onMark: (marked) => widget.onMarkFile(file.path, marked),
        );
      case _FoldRow(:final depth, :final tests, :final open):
        return _FoldLine(
          key: ValueKey(row.key),
          depth: depth,
          tests: tests,
          open: open,
          onTap: () => _toggleFold(row.key),
        );
      case _CallRow(:final file, :final index, :final call, :final depth):
        final reviewed = file.reviewedAt(index, marked: marked, parts: parts);
        final partly =
            !reviewed &&
            !call.isTest &&
            file.partlyReviewedAt(index, marked: marked, parts: parts);
        final open = _open.containsKey(row.key);
        final palette = Palette.of(context);
        return _TestRow(
          key: ValueKey(row.key),
          label: row.whole ? call.sentence : call.title,
          open: open,
          depth: depth,
          front: front,
          dim: call.status == ReviewTestStatus.unchanged,
          sign: switch (call.status) {
            ReviewTestStatus.added => '+',
            ReviewTestStatus.reworded || ReviewTestStatus.renamed => '~',
            ReviewTestStatus.regrouped => '↳',
            ReviewTestStatus.removed => '−',
            ReviewTestStatus.unchanged => null,
          },
          signColor: switch (call.status) {
            ReviewTestStatus.added => palette.positive,
            ReviewTestStatus.removed => palette.negative,
            _ => palette.ink2,
          },
          text: _callSpan(context, row),
          dot: call.setsNothingUp,
          // A group that was there before, whose own lines changed (page
          // 94 draws none on a new one, all of whose lines are new).
          setup:
              !call.isTest &&
                  call.status != ReviewTestStatus.added &&
                  (call.ownAdded > 0 || call.ownRemoved > 0)
              ? (added: call.ownAdded, removed: call.ownRemoved)
              : null,
          says: (
            expects: call.expects,
            added: call.added,
            removed: call.removed,
          ),
          saysShown: phone && open,
          phone: phone,
          mark: (reviewed: reviewed, partly: partly),
          onMark: (marked) => widget.onMark(file.path, [call.key], marked),
          onTap: () {
            _focus.requestFocus();
            setState(() => _front = row.key);
            _toggleOpen(row.key);
          },
          // At its call: a removed one's at the base.
          onOpenAt: switch ((call.line, call.oldLine)) {
            (final line?, _) => () => widget.onOpenAt(
              file.path,
              line,
              CodeSide.head,
            ),
            (null, final line?) => () => widget.onOpenAt(
              file.path,
              line,
              CodeSide.base,
            ),
            _ => null,
          },
        );
    }
  }

  /// What [row]'s call says: its own title, or, whole, its sentence, its
  /// groups' part muted; a rewording's new words marked and its old ones
  /// struck.
  InlineSpan _callSpan(BuildContext context, _CallRow row) {
    final call = row.call;
    final removed = call.status == ReviewTestStatus.removed;
    final words = call.words;
    if (words != null && words.isNotEmpty) {
      final shown = row.whole || !call.isTest
          ? words
          : _ownWordsOf(call, words);
      final group = row.whole
          ? _groupPartOf(call.sentence, call.title, shownWords: shown)
          : null;
      return _wordsSpan(context, shown, muted: group);
    }
    final text = row.whole ? call.sentence : call.title;
    final group = row.whole ? call.sentence.length - call.title.length : 0;
    return _sentenceSpan(context, text, struck: removed, muted: group);
  }
}

/// The room a row's lines take over and under their box (page 94's
/// `.tcode`), and its corners: a code block's, as every box in the page
/// takes its kind's (look.md, *Corners*; p2 A).
const _codeTop = 2.0;
const _codeFoot = 6.0;
const _boxCorner = Radius.circular(Radii.card);

/// How tall the view's rows stand: a finger's height on the phone.
typedef _HeightsOf = ({double row, double head});

abstract final class _Heights {
  static _HeightsOf of(BuildContext context) =>
      FormFactor.of(context) == FormFactor.phone
      ? (row: 44, head: 48)
      : (row: 30, head: 34);
}

/// Where a depth's text starts in a row (page 94's `X0`), how far each
/// depth steps in (`STEP`), its sign this far before it, and its rail this
/// far before that.
const _textAt = 40.0;
const _step = 22.0;
const _signBefore = 18.0;
const _railBefore = 12.0;

/// How far in from a row's right end its mark stands, and what it says.
const _markIn = 16.0;
const _saysIn = 42.0;

/// The room kept on the desktop for what a row says under the pointer.
const _saysRoom = 200.0;

/// [words] with the last of them making [call]'s own title, those a group
/// over it holds left out (page 94's reworded row: its own title, its new
/// words marked).
List<ReviewTestWord> _ownWordsOf(
  ReviewTestCall call,
  List<ReviewTestWord> words,
) {
  var left = call.title.trim().split(RegExp(r'\s+')).length;
  var at = words.length;
  while (at > 0 && left > 0) {
    at--;
    if (words[at].change != ReviewTestWordChange.removed) left--;
  }
  // The removed words just before the title's first stay with it.
  while (at > 0 && words[at - 1].change == ReviewTestWordChange.removed) {
    at--;
  }
  return words.sublist(at);
}

/// How many of [shownWords] stand before [title]'s words in [sentence]: its
/// groups' part, which Sentences mutes.
int _groupPartOf(
  String sentence,
  String title, {
  required List<ReviewTestWord> shownWords,
}) {
  final own = title.trim().split(RegExp(r'\s+')).length;
  var heads = 0;
  for (final word in shownWords) {
    if (word.change != ReviewTestWordChange.removed) heads++;
  }
  var count = 0;
  var seen = 0;
  for (final word in shownWords) {
    if (seen >= heads - own) break;
    count++;
    if (word.change != ReviewTestWordChange.removed) seen++;
  }
  return count;
}

/// Whether [word] opens a clause, Given, when or then, which a test's
/// words mute (page 94's `.kw`).
bool _clause(String word) =>
    switch (word.replaceAll(RegExp(r'[^A-Za-z]'), '').toLowerCase()) {
      'given' || 'when' || 'then' => true,
      _ => false,
    };

/// [text] as a test's row says it: Given, when and then muted, the rest
/// in ink, its first [muted] characters, its groups' part, muted, and all
/// of it [struck] through, a removed one's.
InlineSpan _sentenceSpan(
  BuildContext context,
  String text, {
  bool struck = false,
  int muted = 0,
}) {
  final palette = Palette.of(context);
  final spans = <InlineSpan>[];
  final parts = RegExp(r'\S+|\s+').allMatches(text);
  var at = 0;
  for (final part in parts) {
    final word = part[0]!;
    final inGroup = at < muted;
    at += word.length;
    spans.add(
      TextSpan(
        text: word,
        style: _clause(word)
            ? TextStyle(fontWeight: FontWeight.w600, color: palette.ink3)
            : inGroup
            ? TextStyle(color: palette.ink3)
            : null,
      ),
    );
  }
  return TextSpan(
    children: spans,
    style: struck
        ? TextStyle(
            color: palette.ink3,
            decoration: TextDecoration.lineThrough,
            decorationColor: palette.ink3,
          )
        : null,
  );
}

/// [words] as a rewording says them: its old words struck in the negative,
/// its new ones on the positive's ground, the rest as [_sentenceSpan] says
/// them, its first [muted] words muted.
InlineSpan _wordsSpan(
  BuildContext context,
  List<ReviewTestWord> words, {
  int? muted,
}) {
  final palette = Palette.of(context);
  return TextSpan(
    children: [
      for (final (at, word) in words.indexed) ...[
        if (at > 0) const TextSpan(text: ' '),
        TextSpan(
          text: word.word,
          style: switch (word.change) {
            ReviewTestWordChange.removed => TextStyle(
              color: palette.negative,
              decoration: TextDecoration.lineThrough,
              decorationColor: palette.negative,
            ),
            ReviewTestWordChange.added => TextStyle(
              backgroundColor: palette.positive.withValues(alpha: .2),
            ),
            ReviewTestWordChange.kept when _clause(word.word) => TextStyle(
              fontWeight: FontWeight.w600,
              color: palette.ink3,
            ),
            ReviewTestWordChange.kept when at < (muted ?? 0) => TextStyle(
              color: palette.ink3,
            ),
            ReviewTestWordChange.kept => null,
          },
        ),
      ],
    ],
  );
}

/// The view's filters (page 94's `.tvf`): All, New, Reworded, Regrouped and
/// Removed, each with its count, one with none off; then Nested or
/// Sentences, in the kit's tabs.
class _Filters extends StatelessWidget {
  const _Filters({
    required this.tests,
    required this.filter,
    required this.sentences,
    required this.onFilter,
    required this.onSentences,
  });

  final ReviewTests tests;
  final ReviewTestFilter filter;
  final bool sentences;
  final ValueChanged<ReviewTestFilter> onFilter;
  final ValueChanged<bool> onSentences;

  @override
  Widget build(BuildContext context) {
    final height = Tabs.heightOn(context);
    final kinds = Tabs<ReviewTestFilter>(
      values: ReviewTestFilter.values,
      chosen: filter,
      labelOf: (each) => '${each.label} · ${tests.countOf(each)}',
      takes: (each) => tests.countOf(each) > 0,
      onChosen: onFilter,
      height: height,
    );
    final ways = Tabs<bool>(
      values: const [false, true],
      chosen: sentences,
      labelOf: (whole) => whole ? 'Sentences' : 'Nested',
      onChosen: onSentences,
      height: height,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 10, 14, 6),
      child: FormFactor.of(context) == FormFactor.phone
          ? SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(spacing: 12, children: [kinds, ways]),
            )
          : Row(children: [kinds, const Spacer(), ways]),
    );
  }
}

/// A test file's head (page 94's `.tfh`): its chevron, its name, its folder
/// muted in the code's type, what it adds and changes, and its mark, which
/// reviews it whole; a click folds its rows into it, or opens them.
class _FileHead extends StatelessWidget {
  const _FileHead({
    super.key,
    required this.file,
    required this.folded,
    required this.reviewed,
    required this.onTap,
    required this.onMark,
  });

  final ReviewTestFile file;
  final bool folded;
  final bool reviewed;
  final VoidCallback onTap;
  final ValueChanged<bool> onMark;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Semantics(
      container: true,
      label: file.path,
      header: true,
      button: true,
      expanded: !folded,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: Padding(
            padding: const EdgeInsets.only(left: 16, right: _markIn),
            child: Row(
              spacing: 8,
              children: [
                AnimatedRotation(
                  turns: folded ? -.25 : 0,
                  duration: Motion.of(context).short,
                  curve: Motion.curve,
                  child: Glyph(
                    Glyphs.chevronDown,
                    size: 10,
                    color: palette.ink4,
                  ),
                ),
                Text(
                  fileNameOf(file.path),
                  style: TextStyle(
                    fontSize: FontSizes.s,
                    fontWeight: FontWeight.w600,
                    color: palette.ink,
                  ),
                ),
                Expanded(
                  child: Text(
                    folderOf(file.path),
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: Fonts.code,
                      fontSize: 11,
                      color: palette.ink3,
                    ),
                  ),
                ),
                Text(
                  _countsOf(
                    added: file.added,
                    reworded: file.reworded,
                    regrouped: file.regrouped,
                    removed: file.removed,
                  ).join(' · '),
                  style: TextStyle(fontSize: FontSizes.xs, color: palette.ink3),
                ),
                const SizedBox(width: _saysIn - _markIn - 13 - 8),
                ReviewMarkBox(marked: reviewed, onMark: onMark),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Reviewed tests folded into one line (page 94's `.tfold`), at their
/// [depth]: "✓ 2 tests reviewed", which a click opens.
class _FoldLine extends StatelessWidget {
  const _FoldLine({
    super.key,
    required this.depth,
    required this.tests,
    required this.open,
    required this.onTap,
  });

  final int depth;
  final int tests;

  /// Whether a click opened its tests under it.
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final words = '$tests ${tests == 1 ? 'test' : 'tests'} reviewed';
    return Semantics(
      container: true,
      label: words,
      button: true,
      expanded: open,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: Stack(
            children: [
              ..._rails(context, depth),
              Padding(
                padding: EdgeInsets.only(left: _textAt + depth * _step),
                child: Row(
                  spacing: 7,
                  children: [
                    Glyph(Glyphs.check, size: 12, color: palette.positive),
                    Text(
                      words,
                      style: TextStyle(fontSize: 12, color: palette.ink3),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A rail for each depth over [depth] (page 94's `.trl`), down the whole
/// row, so that they join from row to row.
List<Widget> _rails(BuildContext context, int depth) => [
  for (var at = 0; at < depth; at++)
    Positioned(
      left: _textAt + at * _step - _railBefore,
      top: 0,
      bottom: 0,
      width: 1,
      child: ColoredBox(color: Palette.of(context).line2),
    ),
];

/// What a row says under the pointer: a test's expects, and the lines its
/// range adds and removes.
typedef _Says = ({int? expects, int added, int removed});

/// A row of the Tests view (page 94's `.tt`): its rails, its sign, its
/// [text], a red [dot] on a Given or a when that sets nothing up, and its
/// [setup] while its own lines changed; under the pointer, or [saysShown],
/// what it [says] and ↗ ([onOpenAt]) in the setup's place, its room kept;
/// and its [mark]. A click opens its lines under it ([onTap]). An unchanged
/// group's is [dim], in the code's type; the one in [front] of you stands
/// on the pointer's ground.
class _TestRow extends StatefulWidget {
  const _TestRow({
    super.key,
    required this.label,
    required this.depth,
    required this.text,
    this.open,
    this.sign,
    this.signColor,
    this.dim = false,
    this.front = false,
    this.dot = false,
    this.setup,
    this.says,
    this.saysShown = false,
    this.phone = false,
    this.mark,
    this.onMark,
    this.onTap,
    this.onOpenAt,
  });

  /// Its words, as a reader says it, and whether its lines stand open
  /// under it; none for a row that opens none.
  final String label;
  final bool? open;
  final int depth;
  final InlineSpan text;
  final String? sign;
  final Color? signColor;
  final bool dim;
  final bool front;
  final bool dot;
  final ({int added, int removed})? setup;
  final _Says? says;
  final bool saysShown;
  final bool phone;
  final ({bool reviewed, bool partly})? mark;
  final ValueChanged<bool>? onMark;
  final VoidCallback? onTap;
  final VoidCallback? onOpenAt;

  @override
  State<_TestRow> createState() => _TestRowState();
}

class _TestRowState extends State<_TestRow> {
  var _hovered = false;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final x = _textAt + widget.depth * _step;
    final says = widget.says;
    final shows = _hovered || widget.saysShown;
    final style = widget.dim
        ? TextStyle(fontFamily: Fonts.code, fontSize: 11.4, color: palette.ink3)
        : TextStyle(fontSize: 12.7, color: palette.ink);
    final words = Text.rich(
      TextSpan(
        children: [
          widget.text,
          if (widget.dot)
            WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: Padding(
                padding: const EdgeInsets.only(left: 6),
                child: Semantics(
                  label: 'Sets nothing up',
                  child: Container(
                    width: 5,
                    height: 5,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: palette.negative,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      style: style,
    );
    final said = StateFade(
      on: shows,
      builder: (context, t, _) => Stack(
        alignment: Alignment.centerRight,
        children: [
          if (widget.setup case (:final added, :final removed) when t < 1)
            Opacity(
              opacity: 1 - t,
              child: _Setup(added: added, removed: removed),
            ),
          if (says != null && t > 0)
            Opacity(
              opacity: t,
              child: _SaysUnder(says: says, onOpenAt: widget.onOpenAt),
            ),
        ],
      ),
    );
    return Semantics(
      container: true,
      label: widget.label,
      button: widget.onTap != null,
      expanded: widget.open,
      selected: widget.front,
      child: MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        cursor: widget.onTap == null
            ? MouseCursor.defer
            : SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: StateFade(
            on: widget.front || _hovered,
            builder: (context, t, child) => ColoredBox(
              color: Color.lerp(
                palette.hover.withValues(alpha: 0),
                palette.hover,
                t,
              )!,
              child: child,
            ),
            child: Stack(
              children: [
                ..._rails(context, widget.depth),
                if (widget.sign case final sign?)
                  Positioned(
                    left: x - _signBefore,
                    top: 0,
                    bottom: 0,
                    width: 12,
                    child: Center(
                      child: Text(
                        sign,
                        style: TextStyle(
                          fontFamily: Fonts.code,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: widget.signColor,
                        ),
                      ),
                    ),
                  ),
                // Its words, then its setup, and in its place what it says
                // under the pointer (page 94's `.pil`, `.hov`): on the
                // desktop in room kept for it, so its words never move; on
                // the phone, whose rows say it while open, as wide as it is.
                Positioned(
                  left: x,
                  top: 0,
                  bottom: 0,
                  right: _saysIn,
                  child: Row(
                    children: [
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: words,
                        ),
                      ),
                      if (widget.phone)
                        Padding(
                          padding: const EdgeInsets.only(left: 12),
                          child: said,
                        )
                      else
                        SizedBox(
                          width: _saysRoom,
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: said,
                          ),
                        ),
                    ],
                  ),
                ),
                if (widget.mark case (:final reviewed, :final partly))
                  Positioned(
                    right: _markIn,
                    top: 0,
                    bottom: 0,
                    child: Center(
                      child: ReviewMarkBox(
                        marked: reviewed,
                        partly: partly,
                        onMark: widget.onMark ?? (_) {},
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A group's setup, as its own lines changed (page 94's `.pil`): "setup",
/// then what they add and remove.
class _Setup extends StatelessWidget {
  const _Setup({required this.added, required this.removed});

  final int added;
  final int removed;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Container(
      height: 18,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: palette.well,
        borderRadius: BorderRadius.circular(Radii.round),
      ),
      // As wide as its words, wherever it stands.
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text.rich(
            TextSpan(
              children: [
                const TextSpan(text: 'setup'),
                if (added > 0)
                  TextSpan(
                    text: ' +$added',
                    style: TextStyle(color: palette.positive),
                  ),
                if (removed > 0)
                  TextSpan(
                    text: ' −$removed',
                    style: TextStyle(color: palette.negative),
                  ),
              ],
            ),
            style: TextStyle(fontSize: 10.5, color: palette.ink3),
          ),
        ],
      ),
    );
  }
}

/// What a row says under the pointer (page 94's `.hov`): a test's expects,
/// the lines its range adds and removes, and ↗, which opens its file at
/// its call.
class _SaysUnder extends StatelessWidget {
  const _SaysUnder({required this.says, this.onOpenAt});

  final _Says says;
  final VoidCallback? onOpenAt;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 12,
      children: [
        if (says.expects case final expects?)
          Text(
            '$expects ${expects == 1 ? 'expect' : 'expects'}',
            style: TextStyle(fontSize: FontSizes.xs, color: palette.ink3),
          ),
        Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: '+${says.added}',
                style: TextStyle(color: palette.positive),
              ),
              const TextSpan(text: ' '),
              TextSpan(
                text: '−${says.removed}',
                style: TextStyle(color: palette.negative),
              ),
            ],
          ),
          style: const TextStyle(fontSize: FontSizes.xs),
        ),
        if (onOpenAt case final onOpenAt?)
          IconButtonGhost(
            glyph: Glyphs.outward,
            label: 'Open the file at it',
            small: true,
            onPressed: onOpenAt,
          ),
      ],
    );
  }
}
