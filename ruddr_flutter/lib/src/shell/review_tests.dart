import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart'
    show HardwareKeyboard, KeyDownEvent, KeyEvent;
import 'package:flutter/widgets.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/count_label.dart';
import '../model/file_names.dart';
import '../model/page.dart' show PageId;
import '../model/review.dart';
import '../model/review_tests.dart';
import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import '../widgets/among_words.dart';
import '../widgets/buttons.dart';
import '../widgets/chips.dart' show Tabs;
import '../widgets/glyph.dart';
import '../widgets/key_stops.dart' show KeysTaken;
import '../widgets/middle_cut.dart' show lineWidthIn;
import '../widgets/side_roll.dart';
import '../widgets/state_fade.dart';
import '../widgets/touch_target.dart';
import '../widgets/whole_line.dart';
import 'code_layout.dart';
import 'code_peek.dart' show CodePopups;
import 'code_texts.dart' show CodeText;
import 'code_wrap.dart' show codeWrapsProvider;
import 'review_code.dart';
import 'review_state.dart';
import 'review_steps.dart' show reviewPreparedProvider;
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

/// What a click opens under a test call's row (review.md, *Tests as
/// sentences*): a line of its code, or the tests it holds, where they stood
/// in it.
sealed class TestCodeRow {
  const TestCodeRow();
}

/// A [line] of the call's own code.
final class TestCodeLine extends TestCodeRow {
  const TestCodeLine(this.line);

  final ReviewLine line;
}

/// Where [tests] of a group's tests stood in its code, those of the groups it
/// holds among them (L769).
final class TestCodeStood extends TestCodeRow {
  const TestCodeStood(this.tests);

  final int tests;
}

/// The rows a click opens under a test call's row (review.md, *Tests as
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
    .family<List<TestCodeRow>?, TestCallKey>((ref, key) async {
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
      // Shown again as its packages are prepared, while it's open.
      ref.listen(reviewPreparedProvider(page), (_, prepared) {
        if (!prepared || file == null) return;
        backend.showReviewFile(page, path, opened: file.folded);
      });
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
      return testCallRowsOf(testFile, index, held.changes, text: around);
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

/// The numbers of the lines that calls within the call from [line] to [end]
/// hold, those it doesn't [own]; none for a call not at that end.
Set<int> _heldNumbers(int? line, int? end, Set<int> own) => {
  if (line != null && end != null)
    for (var number = line; number <= end; number++)
      if (!own.contains(number)) number,
};

/// What stands at a place of a call's range in its file's diff: a [line] of
/// its own; or, with none, one of a call it holds, by its number [at] the
/// end its tests are counted at, none for one at the other.
typedef _TestPlace = ({ReviewLine? line, int? at});

/// The code of [file]'s call at [index] as a click opens it, in its diff's
/// order: the lines its file's [changes] hold in its range at the head, and
/// those they removed in its range at the base, each where the diff has it,
/// and the lines between its changes from [text], the head's lines by their
/// numbers, each standing around them. Where the calls it holds stood is one
/// row that says how many tests, in place of the empty lines around them
/// ([_withTestsStood]).
List<TestCodeRow> testCallRowsOf(
  ReviewTestFile file,
  int index,
  List<ReviewChange> changes, {
  Map<int, String> text = const {},
}) {
  final call = file.calls[index];
  final heads = _headNumbersOf(file, index).toSet();
  final bases = _baseNumbersOf(file, index);
  // A removed group's tests are counted at the base, the one end it has.
  final gone = call.line == null;
  final heldAtBase = _heldNumbers(call.oldLine, call.oldEnd, bases);
  // Each line by where it stands in the diff: at the head line it is, or
  // before the head line after it, a removed one; its change's order
  // among those there.
  final placed = <(int, int, int), _TestPlace>{
    for (final number in _heldNumbers(call.line, call.end, heads))
      (number, 1, -1): (line: null, at: number),
  };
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
          placed[(number, 1, at * 10000 + row)] = (line: line, at: null);
        }
      } else if (line.oldLine case final number?) {
        final place = (after[row]!, 0, at * 10000 + row);
        if (bases.contains(number)) {
          placed[place] = (line: line, at: null);
        } else if (heldAtBase.contains(number)) {
          placed[place] = (line: null, at: gone ? number : null);
        }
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
    placed[(number, 1, -1)] = (
      line: ReviewLine(
        kind: ReviewLineKind.context,
        oldLine: number - moved,
        newLine: number,
        text: words,
      ),
      at: null,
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
  return _withTestsStood(
    [for (final key in keys) placed[key]!],
    // Where each test starts, at the end they're counted at.
    tests: {
      for (final call in file.calls)
        if (call.isTest) ?(gone ? call.oldLine : call.line),
    },
  );
}

/// [places] as they're shown, those of the calls a group holds aside
/// (L769): where they stood, one row that says how many of its [tests], each
/// by the number of its first line, with none of the empty lines beside
/// them. Where none stands any more, no empty line removed with them stands
/// alone. An empty line among the group's own code stays.
List<TestCodeRow> _withTestsStood(
  List<_TestPlace> places, {
  required Set<int> tests,
}) {
  final rows = <TestCodeRow>[];
  // The places in a row with nothing of its own to read.
  final empty = <_TestPlace>[];
  void close() {
    final stood = empty.where((place) => place.at != null);
    if (stood.isNotEmpty) {
      final count = stood.where((place) => tests.contains(place.at)).length;
      if (count > 0) rows.add(TestCodeStood(count));
    } else {
      final held = empty.any((place) => place.line == null);
      for (final (:line, at: _) in empty) {
        if (line == null || held && line.kind == ReviewLineKind.removed) {
          continue;
        }
        rows.add(TestCodeLine(line));
      }
    }
    empty.clear();
  }

  for (final place in places) {
    if (place.line case final line? when line.text.trim().isNotEmpty) {
      close();
      rows.add(TestCodeLine(line));
    } else {
      empty.add(place);
    }
  }
  close();
  return rows;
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
            Flexible(
              child: WholeLine(
                child: Text.rich(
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
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: FontSizes.s, color: palette.ink3),
                ),
              ),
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
    countLabel(shown.length, 'file'),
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

  /// What it says under the pointer, or, on the phone, while it's open.
  _Says get says =>
      (expects: call.expects, added: call.added, removed: call.removed);

  /// A group's own lines, as they changed, where it was there before (page
  /// 94 draws none on a new one, all of whose lines are new).
  ({int added, int removed})? get setup =>
      !call.isTest &&
          call.status != ReviewTestStatus.added &&
          (call.ownAdded > 0 || call.ownRemoved > 0)
      ? (added: call.ownAdded, removed: call.ownRemoved)
      : null;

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
/// rail for each depth; Sentences, each test whole. A row reads whole, on
/// as many lines as its words take, its sign, its mark and what it says on
/// its first (A416). A row's sign says what the review did to it, a
/// rewording marking its new words and striking its old ones; a Given or a
/// when that sets nothing up has a red dot, and a group whose own lines
/// changed says them as its setup.
///
/// Under the pointer, a row says its expects and its lines, and ↗ opens its
/// file at its call ([onOpenAt]); a click opens its lines under it, in the
/// code's one view ([ReviewCode]), and folds them back, the row staying
/// where it is. A row's mark reviews its test, a group's everything under
/// it ([onMark]); tests reviewed in a row fold into one line, which a click
/// opens. The pill, j and k go through the tests left, Space marking the
/// one in front of you and going to the next; it stands on the pointer's
/// ground while they took you to it, or while its lines are open. On the
/// phone a row is a finger tall, a tap opens its lines, and what the
/// pointer would show stands on a line under its words, which opens with
/// them. [reading] tells the code's head which file it reads.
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
  final _layout = CodeLayout();

  /// Its scroll keeps the room a row's folding leaves its view in, as the
  /// code's keeps what it shows ([CodeScrollController]; A416).
  late final _scroll = CodeScrollController(_layout);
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
  final _open = <Object, RowsGrowth>{};
  final _reads =
      <Object, ProviderSubscription<AsyncValue<List<TestCodeRow>?>>>{};

  /// On the phone, how far the lines of those of [_open] stand open whose
  /// lines were read once what the row says had started opening, which they
  /// open under.
  final _late = <Object, RowsGrowth>{};

  /// What opens or folds the rows under a row of its own, a fold's or a
  /// file's head's, by its key, as they open or fold back.
  final _growing = <Object, RowsGrowth>{};

  /// The rows held by a fold or a file's head as they fold back into it,
  /// by its key, until they're folded: its own as the view lists them, those
  /// an open fold among them holds under that fold.
  final _leaving = <Object, List<_TestsRow>>{};

  /// The test in front of you (`.ck.front`), by its row's key, which the
  /// pill counts from; the first left for none.
  Object? _front;

  /// Whether the pill, j, k or Space took you to it, so that it stands on
  /// the pointer's ground with its lines folded too ([_lit]).
  var _reached = false;

  /// The row a click opens or folds, held where it stands as it does
  /// ([_hold]); none at rest.
  CodeRowHold? _held;

  /// What each row says in words that wrap, by its key ([_wordsOf]), and
  /// the type they were last drawn in.
  final _words = <Object, _RowWords>{};
  _RowType? _type;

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
    // What a file's rows said goes with it as it's read again, with all it
    // held.
    if (!identical(widget.tests, old.tests)) {
      final files = Set<ReviewTestFile>.identity()..addAll(widget.tests.files);
      _words.removeWhere((_, words) => !files.contains(words.file));
    }
    final was = _rows;
    final now = _rowsNow();
    // Tests reviewed in a row fold into their line, as their marks come:
    // the rows that weren't folded fold away into it (motion.md: what
    // leaves folds away in place).
    final before = {
      for (final row in was)
        if (row is _FoldRow) row.key: row,
    };
    final folding = <Future<void>>[];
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
      folding.add(_grow(row.key, opens: false, leaving: leaving, whole: true));
    }
    if (folding.isNotEmpty) _holdTop(now, until: Future.wait(folding));
  }

  @override
  void dispose() {
    widget.reading.onStep = null;
    for (final growth in [
      ..._open.values,
      ..._late.values,
      ..._growing.values,
    ]) {
      growth.dispose();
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

  /// Starts the rows under the row keyed [key] opening from it, or folding
  /// back into it, [leaving] those that fold back, on the app's clock: from
  /// where they stand, as a second click turns them on their way, or whole,
  /// where [whole] says those that fold have just come under it. What was
  /// opening among those that fold waits as it stands ([_halt]), so that
  /// what stands under them only ever comes up as they fold, and goes on
  /// from there as they open again.
  Future<void> _grow(
    Object key, {
    required bool opens,
    List<_TestsRow>? leaving,
    bool whole = false,
  }) {
    final left = _leaving.remove(key) ?? const [];
    if (leaving != null) {
      _halt(leaving);
      _leaving[key] = leaving;
    }
    if (whole) {
      _finish(left);
    } else {
      _resume(left);
    }
    final growth = _growing[key] ??= RowsGrowth(
      this,
      Motion.of(context).medium,
      at: opens ? 0 : 1,
    );
    if (whole) growth.clock.value = 1;
    return (opens ? growth.clock.forward() : growth.clock.reverse()).then((_) {
      if (!mounted) return;
      setState(() {
        _finish(_leaving.remove(key) ?? const []);
        _growing.remove(key)?.dispose();
      });
    });
  }

  /// What opens under each of [rows], those an open fold among them holds
  /// too, by its row's key.
  Iterable<(Object, RowsGrowth)> _openingOf(List<_TestsRow> rows) => [
    for (final _TestsRow(:key) in _shownOf(rows))
      for (final growth in [_growing[key], _open[key], _late[key]])
        if (growth != null && growth.opens) (key, growth),
  ];

  /// What opens under [rows] waits as it stands, as they fold back.
  void _halt(List<_TestsRow> rows) {
    for (final (_, growth) in _openingOf(rows)) {
      growth.clock.stop();
    }
  }

  /// What waits under [rows] ([_halt]) goes on opening, as they open again.
  void _resume(List<_TestsRow> rows) {
    for (final (key, growth) in _openingOf(rows)) {
      if (identical(growth, _growing[key])) {
        unawaited(_grow(key, opens: true));
      } else {
        unawaited(growth.clock.forward());
      }
    }
  }

  /// What waits under [rows] ([_halt]) stands open, as they've folded.
  void _finish(List<_TestsRow> rows) {
    for (final (key, growth) in _openingOf(rows)) {
      if (identical(growth, _growing[key])) {
        _growing.remove(key)?.dispose();
      } else {
        growth.clock.value = 1;
      }
    }
  }

  /// Starts [growth] opening under the row keyed [key], held where it
  /// stands ([_hold]); while the rows it stands among fold back, it waits
  /// for them ([_halt]).
  void _openUnder(Object key, RowsGrowth growth) {
    final opened = growth.clock.forward();
    final folds = _leaving.values.any(
      (rows) => _shownOf(rows).any((row) => row.key == key),
    );
    if (folds) {
      growth.clock.stop();
    } else {
      _hold(key, until: opened);
    }
  }

  /// Shows the view another filter or way of reading makes, as [change]
  /// sets it, from its top, fading it in.
  void _showAnother(VoidCallback change) {
    _stepped = null;
    setState(() {
      change();
      _unfolded.clear();
    });
    _held?.release();
    if (_scroll.hasClients) _scroll.jumpTo(0);
    _shown.value = 0;
    unawaited(_shown.forward());
  }

  /// Holds the row keyed [key] where it stands in the view until [until]
  /// ends, as a click on it opens what's under it or folds it back
  /// ([holdCodeRow]; A416): what stands under it comes up to it, and the
  /// room that leaves under the last row stays until a scroll of yours
  /// takes it back.
  void _hold(Object key, {required Future<void> until}) {
    _held?.release();
    _held = null;
    final row = CodeRowOf(('aside', key));
    final index = row.indexIn(_layout);
    if (index == null || !_scroll.hasClients) return;
    _held = holdCodeRow(
      _layout,
      _scroll,
      row,
      at: _layout.inView(index, _scroll.offset),
      until: until,
      past: true,
    );
  }

  /// Holds the first row from the view's top down that [rows] still hold
  /// where it stands until [until] ends, as tests reviewed fold into their
  /// line under it ([_hold]); not while a scroll of yours moves the view.
  void _holdTop(List<_TestsRow> rows, {required Future<void> until}) {
    if (!_scroll.hasClients || _scroll.position.isScrollingNotifier.value) {
      return;
    }
    final stand = {for (final row in _shownOf(rows)) row.key};
    final top = _layout.rowInView(0, _scroll.offset) ?? 0;
    for (final row in _layout.rows.skip(top)) {
      if (row case CodeAside(:final key) when stand.contains(key)) {
        return _hold(key, until: until);
      }
    }
  }

  /// Whether the row keyed [key] stands on the pointer's ground: the one in
  /// front of you, while its lines are open, or while the pill, j, k or
  /// Space took you to it. A click that folds it lets the ground go as it
  /// folds.
  bool _lit(Object key) =>
      key == _front &&
      (_reached ||
          switch (_open[key]) {
            final open? => !open.folds,
            null => false,
          });

  /// Opens the lines of the row keyed [key] under it, or folds them back.
  void _toggleOpen(Object key) {
    final open = _open[key];
    if (open == null) {
      if (key case ('call', final String path, final String call)) {
        final time = Motion.of(context).medium;
        final open = RowsGrowth(this, time);
        setState(() => _open[key] = open);
        // On the phone, what it says opens at once, whether its lines can
        // be read or not.
        final says = _type?.phone ?? false;
        if (says) _openUnder(key, open);
        // Its file's lines that couldn't be read are read again, as the
        // code's Again reads them (S224; [Review.linesFailed]).
        if (_review.linesFailed.containsKey(path)) {
          ref
              .read(backendProvider)
              .showReviewFile(_review.page, path, again: true);
        }
        // Its lines grow open from under it once they're read, never
        // before, so that what stands under them moves as they open
        // (motion.md, *The review*): with what it says where they were read
        // as it opened, else from under that.
        var heard = false;
        var opening = true;
        _reads[key] = ref.listenManual(
          reviewTestLinesProvider((_review.page, path, call)),
          (_, read) {
            if (heard || read.value == null) return;
            heard = true;
            if (!says) {
              _openUnder(key, open);
            } else if (!opening) {
              final late = _late[key] = RowsGrowth(this, time);
              if (!open.folds) _openUnder(key, late);
            }
          },
          fireImmediately: true,
        );
        opening = false;
      }
      return;
    }
    if (open.folds) {
      _hold(
        key,
        until: Future.wait([
          open.clock.forward(),
          if (_late[key] case final late?) late.clock.forward(),
        ]),
      );
      return;
    }
    final folded = open.clock.reverse();
    _late[key]?.clock.stop();
    _hold(key, until: folded);
    unawaited(
      folded.then((_) {
        if (!mounted || open.clock.value > 0) return;
        _reads.remove(key)?.close();
        setState(() {
          _open.remove(key)?.dispose();
          _late.remove(key)?.dispose();
        });
      }),
    );
  }

  /// Opens the fold keyed [key], its tests reviewed, or folds it back.
  void _toggleFold(Object key) {
    final fold = _rows
        .whereType<_FoldRow>()
        .where((each) => each.key == key)
        .firstOrNull;
    final folds = _unfolded.remove(key);
    if (!folds) _unfolded.add(key);
    setState(() {});
    _hold(
      key,
      until: _grow(
        key,
        opens: !folds,
        leaving: folds ? fold?.rows ?? const [] : null,
      ),
    );
  }

  /// Folds the rows of the file at [path] into its head, or opens them.
  void _toggleFile(String path) {
    final key = ('file', path);
    final folds = _folded.add(path);
    if (!folds) _folded.remove(path);
    final its = [
      for (final row in _rows)
        if (row is! _FileRow && row.file.path == path) row,
    ];
    setState(() {});
    _hold(
      key,
      until: _grow(key, opens: !folds, leaving: folds ? its : null),
    );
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
    setState(() {
      _front = left[at].key;
      _reached = true;
    });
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
    setState(() {
      _front = next?.key;
      _reached = next != null;
    });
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

  /// Lays out [rows] as the code's rows: each its own row, what's open under
  /// a row after it ([_linesUnder]), on the phone what the row says on a
  /// line of its own over that, whether its lines were read or not, and the
  /// rows a fold or a file's head opens or folds back under it, each as deep
  /// as it stands under them, so that what opens or folds under one moves
  /// whatever opens or folds over it.
  void _layOut(List<_TestsRow> rows, Map<Object, List<TestCodeRow>> lines) {
    final type = _type!;
    List<CodeRow> rowsOf({required bool moving}) {
      final out = <CodeRow>[];
      Animation<double>? growthOf(RowsGrowth? growth) =>
          moving && growth != null && !growth.clock.isCompleted
          ? growth.growth
          : null;
      // [row] and what stands under it, [depth] deep under a file's head or
      // a fold.
      void add(_TestsRow row, int depth) {
        final file = _review.fileAt(row.file.path);
        if (file == null) return;
        final opened = lines[row.key] ?? const <TestCodeRow>[];
        final says = type.phone && _open.containsKey(row.key);
        out.add(
          CodeAside(
            file,
            row.key,
            height: switch (row) {
              _FileRow() => type.head,
              _ => type.row,
            },
            growth: growthOf(
              _growing[row.key] ??
                  (says || opened.isNotEmpty ? _open[row.key] : null),
            ),
            depth: depth,
            words: _wordsOf(row),
          ),
        );
        if (says) {
          out.add(
            CodeAside(
              file,
              ('says', row.key),
              height: _saysLine,
              growth: growthOf(_late[row.key]),
              depth: depth + 1,
            ),
          );
        }
        if (opened.isNotEmpty) {
          out.addAll(_linesUnder(row, opened, depth: depth + 2));
        }
        if (_leaving[row.key] case final leaving? when moving) {
          for (final each in leaving) {
            add(each, depth + 1);
          }
        }
        if (row case _FoldRow(open: true, rows: final held)) {
          for (final each in held) {
            add(each, depth + 1);
          }
        }
      }

      for (final row in rows) {
        add(row, row is _FileRow ? 0 : 1);
      }
      return out;
    }

    final moves = [
      ..._growing.values,
      ..._open.values,
      ..._late.values,
    ].any((growth) => growth.clock.isAnimating);
    final settled = rowsOf(moving: false);
    if (moves) {
      _layout.lay(rowsOf(moving: true), settled: settled);
    } else {
      _layout.lay(settled);
    }
  }

  /// The code's rows of [opened], open under [row]: in their box at the
  /// row's depth (page 94's `.tcode`), from a little before its words to
  /// near the view's right, its corners round, with the box's room over and
  /// under them, [depth] deep under the row's.
  List<CodeRow> _linesUnder(
    _TestsRow row,
    List<TestCodeRow> opened, {
    required int depth,
  }) {
    final file = _review.fileAt(row.file.path)!;
    final change = ReviewChange(
      id: 'test ${row.key}',
      lines: [
        for (final each in opened)
          if (each case TestCodeLine(:final line)) line,
      ],
    );
    final nested = row is _CallRow ? row.depth : 0;
    final inset = EdgeInsets.only(
      left: _textAt + nested * _step - ReviewTestsView.boxBefore,
      right: ReviewTestsView.boxIn,
    );
    return [
      CodeAside(file, ('top', row.key), height: _codeTop, depth: depth),
      for (final (at, each) in opened.indexed)
        switch (each) {
          TestCodeLine(:final line) => CodeLine(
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
          TestCodeStood(:final tests) => CodeAside(
            file,
            ('stood', (of: row.key, at: at, tests: tests, inset: inset)),
            height: _type!.stood,
            depth: depth,
          ),
        },
      CodeAside(file, ('foot', row.key), height: _codeFoot, depth: depth),
    ];
  }

  /// What [row] says in words that wrap (A416): as last built while it says
  /// the same in the same type, as the layout keeps how tall it measured
  /// them by them ([CodeAside.words]); none for a fold's line.
  _RowWords? _wordsOf(_TestsRow row) {
    final type = _type!;
    final kept = _words[row.key];
    if (kept != null && kept.says(row, type)) return kept;
    final words = switch (row) {
      final _CallRow row => _CallWords(row, type),
      _FileRow(:final file) => _HeadWords(file, type),
      _FoldRow() => null,
    };
    if (words != null) _words[row.key] = words;
    return words;
  }

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final phone = FormFactor.of(context) == FormFactor.phone;
    final type = _RowType.of(context, phone: phone);
    // The one it was while it's the same, which each row's words name.
    if (type != _type) _type = type;
    final marked = _review.state.marked;
    final parts = _review.state.parts;
    final rows = _rowsNow();
    final shown = _shownOf(rows);
    final left = _leftIn(shown, marked: marked, parts: parts);
    final front = _frontIn(left);
    // The lines open under their rows, once read, and those read around
    // their changes, whose tokens the code's language holds as a fold's
    // (S224).
    final folding = [
      for (final leaving in _leaving.values) ..._shownOf(leaving),
    ];
    final lines = <Object, List<TestCodeRow>>{};
    for (final row in [...shown, ...folding]) {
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
    final rowOf = {
      for (final row in folding) row.key: row,
      for (final row in shown) row.key: row,
    };
    final keyed = HardwareKeyboard.instance;
    Widget asideOf(CodeAside aside) => switch (aside.key) {
      ('top', _) || ('foot', _) => const SizedBox.shrink(),
      ('stood', final _Stood stood) => Padding(
        padding: stood.inset,
        child: ReviewStoodRow(countLabel(stood.tests, 'test'), phone: phone),
      ),
      ('says', final Object of) => switch (rowOf[of]) {
        final _CallRow row => _saysUnder(row),
        _ => const SizedBox.shrink(),
      },
      final key => switch (rowOf[key]) {
        final row? => _rowWidget(row),
        null => const SizedBox.shrink(),
      },
    };
    final wraps = ref.watch(codeWrapsProvider);
    // On the code's ground, in the code's place, as page 94's `.tv` stands
    // (`--cg`), a test's lines in their box on it.
    final ground = palette.codeInks.ground;
    final view = KeysTaken(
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
              // Room at its foot for the pill, as the desktop's keeps.
              foot: ReviewPill.roomOf(context),
              marked: const {},
              notes: const [],
              asideOf: asideOf,
              onMark: (_, _) {},
              onNote: null,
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
                      bottom: ReviewPill.fromFootOf(context),
                      child: Center(
                        child: LayoutBuilder(
                          builder: (context, room) => ReviewPill(
                            compact:
                                room.maxWidth < ReviewPill.wordsFromIn(context),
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
  /// it and goes to the next; none on the phone (A660). Whether [event] was
  /// theirs.
  bool _keyed(KeyEvent event, List<_CallRow> left, HardwareKeyboard keyboard) {
    if (event is! KeyDownEvent) return false;
    bool pressed(SingleActivator key) =>
        key.accepts(event, keyboard) && keyWorks(ref, key);
    if (pressed(Keys.markAndGo)) {
      _markAndGo(left);
      return true;
    }
    if (pressed(Keys.nextChange)) {
      _stepBy(1, left);
      return true;
    }
    if (pressed(Keys.previousChange)) {
      _stepBy(-1, left);
      return true;
    }
    return false;
  }

  /// [row] as the view draws it.
  Widget _rowWidget(_TestsRow row) {
    final marked = _review.state.marked;
    final parts = _review.state.parts;
    switch (row) {
      case _FileRow(:final file, :final folded):
        final reviewed =
            _review.state.files.rowOf(file.path)?.group == ReviewGroup.reviewed;
        return _FileHead(
          key: ValueKey(row.key),
          words: _wordsOf(row)! as _HeadWords,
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
      case _CallRow(:final file, :final index, :final call):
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
          front: _lit(row.key),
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
          words: _wordsOf(row)! as _CallWords,
          mark: (reviewed: reviewed, partly: partly),
          onMark: (marked) => widget.onMark(file.path, [call.key], marked),
          onTap: () {
            _focus.requestFocus();
            setState(() {
              _front = row.key;
              _reached = false;
            });
            _toggleOpen(row.key);
          },
          onOpenAt: _openAtOf(row),
        );
    }
  }

  /// What [row] says, on its line under its words on the phone, from where
  /// they start (A416).
  Widget _saysUnder(_CallRow row) => Padding(
    padding: EdgeInsets.only(left: _textAt + row.depth * _step),
    child: Align(
      alignment: Alignment.centerLeft,
      child: _SaysUnder(says: row.says, onOpenAt: _openAtOf(row)),
    ),
  );

  /// What opens [row]'s file at its call: a removed one's at the base.
  VoidCallback? _openAtOf(_CallRow row) {
    final path = row.file.path;
    return switch ((row.call.line, row.call.oldLine)) {
      (final line?, _) => () => widget.onOpenAt(path, line, CodeSide.head),
      (null, final line?) => () => widget.onOpenAt(path, line, CodeSide.base),
      _ => null,
    };
  }
}

/// Where [tests] of a group's tests stood in its code (L769), at [at] among
/// the rows open under [of], as far in as its lines.
typedef _Stood = ({Object of, int at, int tests, EdgeInsets inset});

/// The room a row's lines take over and under their box (page 94's
/// `.tcode`), and its corners: a code block's, as every box in the page
/// takes its kind's (look.md, *Corners*; p2 A).
const _codeTop = 2.0;
const _codeFoot = 6.0;
const _boxCorner = Radius.circular(Radii.card);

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

/// How far apart what a row says stands, and from the words at its left.
const _saysApart = 12.0;

/// How tall the line what a row says takes on the phone, under its words.
const _saysLine = 32.0;

/// Where a file's name starts in its head, past its chevron, and how far
/// its folder stands from it.
const _nameAt = 34.0;
const _folderAfter = 8.0;

/// A Given's or a when's red dot, and how far it stands from its words.
const _dotSide = 5.0;
const _dotAfter = 6.0;

/// The type the view's rows are drawn in and measured by (A416): the type
/// [around] them, at the text's [scaler], as tall as they stand on the
/// desktop or the [phone].
@immutable
class _RowType {
  _RowType._({required this.around, required this.scaler, required this.phone});

  factory _RowType.of(BuildContext context, {required bool phone}) =>
      _RowType._(
        around: DefaultTextStyle.of(context).style,
        scaler: MediaQuery.textScalerOf(context),
        phone: phone,
      );

  final TextStyle around;
  final TextScaler scaler;
  final bool phone;

  /// Whether the phone's text is larger than it is drawn at 100 %, as
  /// [TextSize.larger].
  bool get larger => phone && scaler.scale(FontSizes.m) > FontSizes.m * 1.01;

  /// How tall a row stands with one line of words, and a file's head: a
  /// finger's height on the phone.
  double get row => phone ? 44 : 30;
  double get head => phone ? 48 : 34;

  /// How tall the line saying how many tests stood there stands (L769).
  late final double stood = ReviewStoodRow.heightIn(scaler, phone: phone);

  /// A row's words, an unchanged group's, in the code's type, and a file's
  /// name.
  late final words = around.merge(const TextStyle(fontSize: 12.7));
  late final group = around.merge(
    const TextStyle(fontFamily: Fonts.code, fontSize: 11.4),
  );
  late final name = around.merge(
    const TextStyle(fontSize: FontSizes.s, fontWeight: FontWeight.w600),
  );

  /// How tall a line of [style] stands.
  final _lines = <TextStyle, double>{};
  double lineOf(TextStyle style) => _lines[style] ??= () {
    final painter = TextPainter(
      text: TextSpan(text: '0', style: style),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout();
    final tall = painter.height;
    painter.dispose();
    return tall;
  }();

  /// How wide each text said at a row's right stands, few of them different.
  final _widths = <(String, double), double>{};

  /// How wide [text], said at a row's right, stands in [size].
  double widthOf(String text, double size) =>
      _widths[(text, size)] ??= lineWidthIn(
        text,
        around.merge(TextStyle(fontSize: size)),
        scaler: scaler,
      );

  @override
  bool operator ==(Object other) =>
      other is _RowType &&
      other.around == around &&
      other.scaler == scaler &&
      other.phone == phone;

  @override
  int get hashCode => Object.hash(around, scaler, phone);
}

/// Something of a view of code's rows opening from under its row, or folding
/// back into it, as a test's lines in Tests and a step's in a check's log
/// (A750): its [clock], and how far it stands open on the app's one curve.
class RowsGrowth {
  RowsGrowth(TickerProvider vsync, Duration time, {double at = 0})
    : clock = AnimationController(vsync: vsync, duration: time, value: at) {
    growth = Motion.curved(clock);
  }

  final AnimationController clock;
  late final CurvedAnimation growth;

  /// Whether it's on its way open, or waits there; and whether it folds
  /// back.
  bool get opens => clock.status == AnimationStatus.forward;
  bool get folds => clock.status == AnimationStatus.reverse;

  void dispose() {
    growth.dispose();
    clock.dispose();
  }
}

/// What a row of the Tests view says in words that wrap at the view's width,
/// as it's drawn and as the layout measures it (A416): from [start] to
/// [end] short of the row's right, their first line in the middle of [row]'s
/// height, where its sign, its mark and what it says stand, the row as much
/// taller as their next lines take.
sealed class _RowWords extends CodeAsideWords {
  _RowWords(this.type, {required this.style, required this.row});

  final _RowType type;
  final TextStyle style;

  /// How tall the row stands with one line of them.
  final double row;

  /// The file whose row they're on, as it was read.
  ReviewTestFile get file;

  double get start;
  double get end;

  /// How many characters they take.
  int get length;

  /// Whether a red dot ends them.
  bool get dot => false;

  /// The words as they're drawn, in [palette]'s colours.
  InlineSpan spanIn(Palette palette);

  /// Whether they're what [row] says in [type].
  bool says(_TestsRow row, _RowType type);

  /// How tall one line of them stands, and the room over the first.
  late final double _line = type.lineOf(style);
  late final double above = math.max(0, (row - _line) / 2);

  /// How tall what stands at their right takes under them instead, which
  /// leaves them too little beside it with the phone's text larger (A496);
  /// 0 while it stands at their right.
  double get under => 0;

  double _roomIn(double across) => math.max(1, across - start - end);

  @override
  double heightIn(double across) {
    final painter = TextPainter(
      text: TextSpan(
        style: style,
        children: [
          spanIn(Palette.light),
          if (dot) const WidgetSpan(child: SizedBox.shrink()),
        ],
      ),
      textDirection: TextDirection.ltr,
      textScaler: type.scaler,
    );
    if (dot) {
      // As large as the text's scale draws it.
      final size = style.fontSize!;
      painter.setPlaceholderDimensions([
        PlaceholderDimensions(
          size:
              const Size(_dotAfter + _dotSide, _dotSide) *
              (type.scaler.scale(size) / size),
          alignment: PlaceholderAlignment.middle,
        ),
      ]);
    }
    painter.layout(maxWidth: _roomIn(across));
    final tall = painter.height;
    painter.dispose();
    return math.max(row, 2 * above + tall) + under;
  }

  /// A character half as wide as its type is tall.
  @override
  double estimateIn(double across) {
    final wide = length * type.scaler.scale(style.fontSize!) / 2;
    final lines = math.max(1, (wide / _roomIn(across)).ceil());
    return math.max(row, 2 * above + lines * _line) + under;
  }
}

/// What a test's or a group's row says: its own title, or, whole, its
/// sentence, its groups' part muted; a rewording's new words marked and its
/// old ones struck; a red dot on a Given or a when that sets nothing up.
final class _CallWords extends _RowWords {
  _CallWords(this.of, super.type)
    : super(
        style: of.call.status == ReviewTestStatus.unchanged
            ? type.group
            : type.words,
        row: type.row,
      );

  final _CallRow of;

  @override
  ReviewTestFile get file => of.file;

  @override
  bool says(_TestsRow row, _RowType type) =>
      identical(type, this.type) &&
      row is _CallRow &&
      identical(row.call, of.call) &&
      row.depth == of.depth &&
      row.whole == of.whole;

  @override
  double get start => _textAt + of.depth * _step;

  @override
  late final double under = type.larger && of.setup != null
      ? _Setup.apart + _Setup.tallIn(type)
      : 0;

  /// The room kept at its right for its setup, and on the desktop for what
  /// it says under the pointer in its place, so that its words never move.
  @override
  late final double end = switch (math.max(
    of.setup == null || under > 0 ? 0.0 : _Setup.widthIn(type, of.setup!),
    type.phone ? 0.0 : _SaysUnder.widthIn(type, of.says),
  )) {
    0 => _saysIn,
    final said => _saysIn + _saysApart + said,
  };

  @override
  int get length => (of.whole ? of.call.sentence : of.call.title).length;

  @override
  bool get dot => of.call.setsNothingUp;

  @override
  InlineSpan spanIn(Palette palette) {
    final call = of.call;
    final words = call.words;
    if (words != null && words.isNotEmpty) {
      final shown = of.whole || !call.isTest ? words : _ownWordsOf(call, words);
      final group = of.whole
          ? _groupPartOf(call.sentence, call.title, shownWords: shown)
          : null;
      return _wordsSpan(palette, shown, muted: group);
    }
    return _sentenceSpan(
      palette,
      of.whole ? call.sentence : call.title,
      struck: call.status == ReviewTestStatus.removed,
      muted: of.whole ? call.sentence.length - call.title.length : 0,
    );
  }
}

/// What a file's head says that's never cut: its name.
final class _HeadWords extends _RowWords {
  _HeadWords(this.file, super.type) : super(style: type.name, row: type.head);

  @override
  final ReviewTestFile file;

  @override
  bool says(_TestsRow row, _RowType type) =>
      identical(type, this.type) && identical(row.file, file);

  /// What its tests add and change, at its right.
  late final String counts = _countsOf(
    added: file.added,
    reworded: file.reworded,
    regrouped: file.regrouped,
    removed: file.removed,
  ).join(' · ');

  @override
  late final double under = type.larger
      ? type.lineOf(type.around.merge(const TextStyle(fontSize: FontSizes.xs)))
      : 0;

  @override
  double get start => _nameAt;

  @override
  late final double end = under > 0
      ? _saysIn
      : _saysIn + _saysApart + type.widthOf(counts, FontSizes.xs);

  @override
  int get length => fileNameOf(file.path).length;

  @override
  InlineSpan spanIn(Palette palette) => TextSpan(text: fileNameOf(file.path));
}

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
  Palette palette,
  String text, {
  bool struck = false,
  int muted = 0,
}) {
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
  Palette palette,
  List<ReviewTestWord> words, {
  int? muted,
}) {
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
          ? SideRoll(
              opensAtEnd: false,
              child: Row(spacing: 12, children: [kinds, ways]),
            )
          : Row(children: [kinds, const Spacer(), ways]),
    );
  }
}

/// A test file's head (page 94's `.tfh`): its chevron, its name, whole on as
/// many lines as it takes, its folder muted in the code's type, cut where
/// the row ends, what it adds and changes, under its name with the phone's
/// text larger, and its mark, which reviews it whole; a click folds its rows
/// into it, or opens them.
class _FileHead extends StatelessWidget {
  const _FileHead({
    super.key,
    required this.words,
    required this.folded,
    required this.reviewed,
    required this.onTap,
    required this.onMark,
  });

  final _HeadWords words;
  final bool folded;
  final bool reviewed;
  final VoidCallback onTap;
  final ValueChanged<bool> onMark;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final path = words.file.path;
    final counts = Text(
      words.counts,
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(fontSize: FontSizes.xs, color: palette.ink3),
    );
    return TouchTarget.heard(
      child: Semantics(
        label: path,
        headingLevel: 2,
        button: true,
        expanded: !folded,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            child: Stack(
              children: [
                _firstLine(
                  words,
                  left: _markIn,
                  child: AnimatedRotation(
                    turns: folded ? -.25 : 0,
                    duration: Motion.of(context).short,
                    curve: Motion.curve,
                    child: Glyph(
                      Glyphs.chevronDown,
                      size: 10,
                      color: palette.ink4,
                    ),
                  ),
                ),
                Positioned(
                  left: words.start,
                  right: words.end,
                  top: 0,
                  child: LayoutBuilder(
                    builder: (context, room) => Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: room.maxWidth),
                          child: _Words(words, color: palette.ink),
                        ),
                        Expanded(
                          child: Container(
                            height: words.row,
                            padding: const EdgeInsets.only(left: _folderAfter),
                            alignment: Alignment.centerLeft,
                            child: Text(
                              folderOf(path),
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
                        ),
                      ],
                    ),
                  ),
                ),
                if (words.under > 0)
                  Positioned(
                    left: words.start,
                    right: words.end,
                    bottom: words.above,
                    child: WholeLine(child: counts),
                  )
                else
                  _firstLine(words, right: _saysIn, child: counts),
                _firstLine(
                  words,
                  right: _markIn,
                  child: ReviewMarkBox(marked: reviewed, onMark: onMark),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// [child] on the first line of a row that says [words], in the middle of
/// its height, wherever their next lines take the row's foot.
Widget _firstLine(
  _RowWords words, {
  double? left,
  double? right,
  double? width,
  required Widget child,
}) => Positioned(
  left: left,
  right: right,
  width: width,
  top: 0,
  height: words.row,
  child: Center(widthFactor: width == null ? 1 : null, child: child),
);

/// A row's [words], whole, on as many lines as they take, as the layout
/// measured them ([_RowWords.heightIn]), in [color].
class _Words extends StatelessWidget {
  const _Words(this.words, {required this.color});

  final _RowWords words;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Padding(
      padding: EdgeInsets.only(top: words.above),
      child: RichText(
        textScaler: words.type.scaler,
        text: TextSpan(
          style: words.style.copyWith(color: color),
          children: [
            words.spanIn(palette),
            if (words.dot)
              AmongWords(
                alignment: PlaceholderAlignment.middle,
                child: Padding(
                  padding: const EdgeInsets.only(left: _dotAfter),
                  child: Semantics(
                    label: 'No setup',
                    child: Container(
                      width: _dotSide,
                      height: _dotSide,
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
    final words = '${countLabel(tests, 'test')} reviewed';
    return TouchTarget.heard(
      child: Semantics(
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

/// A row of the Tests view (page 94's `.tt`): its rails down all of it, and
/// its [words], whole, on as many lines as they take, under a first line
/// with its sign, its setup while its own lines changed, and its [mark];
/// on the desktop, what it says under the pointer and ↗ ([onOpenAt]) in the
/// setup's place, its room kept, and on the phone on a line under it while
/// it's open ([_ReviewTestsViewState._saysUnder]). A click opens its lines
/// under it ([onTap]). An unchanged group's is dim, in the code's type; the
/// one in [front] of you stands on the pointer's ground.
class _TestRow extends StatefulWidget {
  const _TestRow({
    super.key,
    required this.label,
    required this.words,
    required this.open,
    required this.mark,
    required this.onMark,
    required this.onTap,
    this.sign,
    this.signColor,
    this.front = false,
    this.onOpenAt,
  });

  /// Its words, as a reader says it, and whether its lines stand open
  /// under it.
  final String label;
  final _CallWords words;
  final bool open;
  final String? sign;
  final Color? signColor;
  final bool front;
  final ({bool reviewed, bool partly}) mark;
  final ValueChanged<bool> onMark;
  final VoidCallback onTap;
  final VoidCallback? onOpenAt;

  @override
  State<_TestRow> createState() => _TestRowState();
}

class _TestRowState extends State<_TestRow> {
  var _hovered = false;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final words = widget.words;
    final _CallRow(:depth, :setup, :says, :call) = words.of;
    final phone = words.type.phone;
    final said = StateFade(
      on: _hovered && !phone,
      builder: (context, t, _) => Stack(
        alignment: Alignment.centerRight,
        children: [
          if (setup case (:final added, :final removed) when t < 1)
            Opacity(
              opacity: 1 - t,
              child: _Setup(
                added: added,
                removed: removed,
                tall: _Setup.tallIn(words.type),
              ),
            ),
          if (t > 0)
            Opacity(
              opacity: t,
              child: _SaysUnder(says: says, onOpenAt: widget.onOpenAt),
            ),
        ],
      ),
    );
    return TouchTarget.heard(
      child: Semantics(
        label: widget.label,
        button: true,
        expanded: widget.open,
        selected: widget.front,
        child: MouseRegion(
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() => _hovered = false),
          cursor: SystemMouseCursors.click,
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
                  ..._rails(context, depth),
                  if (widget.sign case final sign?)
                    _firstLine(
                      words,
                      left: words.start - _signBefore,
                      width: 12,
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
                  Positioned(
                    left: words.start,
                    right: words.end,
                    top: 0,
                    child: Align(
                      alignment: Alignment.topLeft,
                      heightFactor: 1,
                      child: _Words(
                        words,
                        color: call.status == ReviewTestStatus.unchanged
                            ? palette.ink3
                            : palette.ink,
                      ),
                    ),
                  ),
                  // Its setup, and in its place what it says under the
                  // pointer (page 94's `.pil`, `.hov`), in room kept for
                  // them, so that its words never move; its setup under them
                  // with the phone's text larger.
                  if (words.under > 0)
                    Positioned(
                      left: words.start,
                      bottom: words.above,
                      child: said,
                    )
                  else
                    _firstLine(words, right: _saysIn, child: said),
                  _firstLine(
                    words,
                    right: _markIn,
                    child: ReviewMarkBox(
                      marked: widget.mark.reviewed,
                      partly: widget.mark.partly,
                      onMark: widget.onMark,
                    ),
                  ),
                ],
              ),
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
  const _Setup({
    required this.added,
    required this.removed,
    required this.tall,
  });

  final int added;
  final int removed;

  /// How tall it stands ([tallIn]).
  final double tall;

  /// The room at its ends, and its type's size.
  static const _in = 8.0;
  static const _size = 10.5;

  /// The room over it where it stands under its row's words, and over and
  /// under its own there.
  static const apart = 4.0;
  static const _over = 2.0;

  /// How tall it stands in [type]: as tall as its words need with the
  /// phone's text larger.
  static double tallIn(_RowType type) => type.larger
      ? type.lineOf(type.around.merge(const TextStyle(fontSize: _size))) +
            2 * _over
      : 18;

  /// How wide the one saying [setup] stands in [type].
  static double widthIn(_RowType type, ({int added, int removed}) setup) =>
      2 * _in +
      type.widthOf(
        [
          'setup',
          if (setup.added > 0) ' +${setup.added}',
          if (setup.removed > 0) ' −${setup.removed}',
        ].join(),
        _size,
      );

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Container(
      height: tall,
      padding: const EdgeInsets.symmetric(horizontal: _in),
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
            style: TextStyle(fontSize: _size, color: palette.ink3),
          ),
        ],
      ),
    );
  }
}

/// What a row says under the pointer, or, on the phone, under its words
/// while it's open (page 94's `.hov`): a test's expects, the lines its
/// range adds and removes, and ↗, which opens its file at its call.
class _SaysUnder extends StatelessWidget {
  const _SaysUnder({required this.says, this.onOpenAt});

  final _Says says;
  final VoidCallback? onOpenAt;

  /// How wide the one saying [says] stands in [type], with its ↗.
  static double widthIn(_RowType type, _Says says) =>
      (says.expects == null
          ? 0
          : type.widthOf(_expectsOf(says.expects!), FontSizes.xs) +
                _saysApart) +
      type.widthOf('+${says.added} −${says.removed}', FontSizes.xs) +
      _saysApart +
      IconButtonGhost.sideOf(small: true);

  static String _expectsOf(int expects) => countLabel(expects, 'check');

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: _saysApart,
      children: [
        if (says.expects case final expects?)
          Text(
            _expectsOf(expects),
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
