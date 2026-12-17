import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/shortcuts.dart';

// A note's words lose the spaces at their ends, but for the one a chip
// keeps beside it, a picture's token's too (A343's answer on its round 2):
// the server's `MessageChips.trimmed` keeps the same, in the same cases
// (`ruddr_server/test/agents/note_trim_test.dart`), so a note reads the
// same once the server answers.

/// Where [chip] stands in its words, and what it names, as one line.
String placeOf(MessageChip chip) =>
    '${chip.start}-${chip.end} ${chip.kind.name} ${chip.value}';

void main() {
  test('Given a note of Like this, a picture and three spaces, '
      'when it is trimmed, '
      "then it keeps the one space after the picture's token.", () {
    final kept = trimmedWithChips('Like this [image 1]   ', const []);

    expect(kept.text, 'Like this [image 1] ');
  });

  test(
    'Given a note of two spaces, a picture, Like this. and two spaces, '
    'when it is trimmed, '
    "then it keeps the one space before the picture's token, and none after its words.",
    () {
      final kept = trimmedWithChips('  [image 1] Like this.  ', const []);

      expect(kept.text, ' [image 1] Like this.');
    },
  );

  test(
    'Given a note of See notes.md and two spaces, notes.md a file picked, '
    'when it is trimmed, '
    'then it keeps the one space after the file, which stands where it stood.',
    () {
      final kept = trimmedWithChips('See notes.md  ', const [
        MessageChip(
          kind: ChipKind.file,
          start: 4,
          end: 12,
          value: 'design/notes.md',
        ),
      ]);

      expect(
        (kept.text, kept.chips.map(placeOf).join(', ')),
        ('See notes.md ', '4-12 file design/notes.md'),
      );
    },
  );

  test(
    'Given a note of two spaces and notes.md first, notes.md a file picked, '
    'when it is trimmed, '
    'then it keeps the one space before the file, which moves back by the other.',
    () {
      final kept = trimmedWithChips('  notes.md first', const [
        MessageChip(
          kind: ChipKind.file,
          start: 2,
          end: 10,
          value: 'design/notes.md',
        ),
      ]);

      expect(
        (kept.text, kept.chips.map(placeOf).join(', ')),
        (' notes.md first', '1-9 file design/notes.md'),
      );
    },
  );

  test('Given a note of Too hard? with two spaces on each side, '
      'when it is trimmed, '
      'then none of its spaces is kept.', () {
    final kept = trimmedWithChips('  Too hard?  ', const []);

    expect(kept.text, 'Too hard?');
  });
}
