import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/review_left.dart' show linesMovedBy;

// Where a line you read stands once a commit changed its file, as the diffs
// before and after tell it with neither text here (A575).

ReviewLine _around(String text, int old, int now) => ReviewLine(
  kind: ReviewLineKind.context,
  text: text,
  oldLine: old,
  newLine: now,
);
ReviewLine _added(String text, int now) =>
    ReviewLine(kind: ReviewLineKind.added, text: text, newLine: now);
ReviewLine _removed(String text, int old) =>
    ReviewLine(kind: ReviewLineKind.removed, text: text, oldLine: old);

/// Line [number] of lamps.dart at its head.
({String file, int first, int last, CodeSide side}) _line(int number) =>
    (file: 'lamps.dart', first: number, last: number, side: CodeSide.head);

/// lamps.dart as the review holds it with [changes], from the base [blob].
ReviewFile _lamps(
  List<ReviewChange> changes, {
  String blob = 'base',
  bool linesIn = true,
}) => ReviewFile(
  path: 'lamps.dart',
  oldBlob: blob,
  linesIn: linesIn,
  changes: changes,
);

/// The change that hangs [lamps] after line 2, with no lines around it.
ReviewChange _hung(List<String> lamps) => ReviewChange(
  id: 'c1',
  oldStart: 2,
  newStart: 3,
  newCount: lamps.length,
  lines: [for (final (at, lamp) in lamps.indexed) _added(lamp, 3 + at)],
);

/// The change that takes the stern lamp, line 20 at the base, out, its lines
/// at the head from [head] on.
ReviewChange _sternOut({required int head}) => ReviewChange(
  id: 'c2',
  oldStart: 19,
  oldCount: 3,
  newStart: head,
  newCount: 2,
  lines: [
    _around('hold', 19, head),
    _removed('stern', 20),
    _around('mast', 21, head + 1),
  ],
);

void main() {
  group(
    'Given lamps.dart with one lamp hung after its line 2 and its stern lamp, line 20, taken out,',
    () {
      final was = _lamps([
        _hung(['bow']),
        _sternOut(head: 20),
      ]);

      test('when a commit hangs two more lamps before that one, '
          'then the lamp stands on line 5.', () {
        final now = _lamps([
          _hung(['port', 'starboard', 'bow']),
          _sternOut(head: 22),
        ]);

        final moved = linesMovedBy(_line(3), was: was, now: now);

        expect(moved, _line(5));
      });

      test(
        'when a commit hangs two more lamps before that one, '
        'then line 10, between the changes and in neither, stands on line 12.',
        () {
          final now = _lamps([
            _hung(['port', 'starboard', 'bow']),
            _sternOut(head: 22),
          ]);

          final moved = linesMovedBy(_line(10), was: was, now: now);

          expect(moved, _line(12));
        },
      );

      test('when a commit puts the stern lamp back, '
          'then line 40, past every change, stands on line 41.', () {
        final now = _lamps([
          _hung(['bow']),
        ]);

        final moved = linesMovedBy(_line(40), was: was, now: now);

        expect(moved, _line(41));
      });

      test("when a commit's diff is still on its way, "
          'then nothing tells where a line stands.', () {
        final now = _lamps([_sternOut(head: 19)], linesIn: false);

        final moved = linesMovedBy(_line(10), was: was, now: now);

        expect(moved, isNull);
      });

      test('when a commit moves its base as well, '
          'then nothing tells where a line stands.', () {
        final now = _lamps([_sternOut(head: 19)], blob: 'base merged');

        final moved = linesMovedBy(_line(10), was: was, now: now);

        expect(moved, isNull);
      });
    },
  );
}
