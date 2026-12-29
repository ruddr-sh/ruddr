import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/model/shortcuts.dart';

import '../support/fixtures.dart';

// What a note is saved as where the server never takes one of its images
// (A585): its words, with the images that go. And how it stands on the device
// that holds such an image, once its words changed on another.

const _belt = NoteImage.kept('belt.png');
const _gauge = NoteImage.kept('gauge.png');
const _dial = NoteImage.kept('dial.png');

/// kestrel's note of [text] with [images], and [chips] picked in it.
Note _note(
  String text,
  List<NoteImage> images, {
  List<MessageChip> chips = const [],
}) => Note(
  id: '7a1c9e3b-2d4f-4e6a-b8c0-1f2e3d4c5b77',
  project: Projects.kestrel.id,
  title: 'The belt',
  text: text,
  images: images,
  chips: chips,
);

void main() {
  test(
    'Given a note of the belt, the gauge and the dial, each named in its words, '
    'when it goes without the gauge, '
    'then the belt and the dial are named 1 and 2, and no space stands twice where the gauge was.',
    () {
      final note = _note('From [image 1] past [image 2] to [image 3].', const [
        _belt,
        _gauge,
        _dial,
      ]);

      final goes = noteWithOnly(note, (image) => image != _gauge);

      expect(goes.text, 'From [image 1] past to [image 2].');
      expect(goes.images, [_belt, _dial]);
    },
  );

  test('Given a note whose second line starts with the gauge, '
      'when it goes without it, '
      'then that line starts with its words.', () {
    final note = _note('Two readings:\n[image 1] at noon.', const [_gauge]);

    final goes = noteWithOnly(note, (_) => false);

    expect(goes.text, 'Two readings:\nat noon.');
  });

  test('Given a note of the gauge and words that say [image 7], '
      'when it goes without the gauge, '
      'then those words stay as written.', () {
    final note = _note('See [image 1] and [image 7].', const [_gauge]);

    final goes = noteWithOnly(note, (_) => false);

    expect(goes.text, 'See and [image 7].');
  });

  test(
    'Given a note with notes.md picked before the gauge, and log.md after it, '
    'when it goes without the gauge, '
    'then each file stands where its words do.',
    () {
      const before = MessageChip(
        kind: ChipKind.file,
        start: 0,
        end: 8,
        value: 'design/notes.md',
      );
      const after = MessageChip(
        kind: ChipKind.file,
        start: 19,
        end: 25,
        value: 'design/log.md',
      );
      final note = _note(
        'notes.md [image 1] log.md',
        const [_gauge],
        chips: const [before, after],
      );

      final goes = noteWithOnly(note, (_) => false);

      expect(
        [
          for (final chip in goes.chips)
            goes.text.substring(chip.start, chip.end),
        ],
        ['notes.md', 'log.md'],
      );
    },
  );

  test('Given a note of the belt, named in its words, '
      'when it holds the gauge and the dial beside them, '
      'then its words end with the two, named 2 and 3.', () {
    final note = _note('The [image 1] slips.', const [_belt]);

    final holding = noteHolding(note, const [_gauge, _dial]);

    expect(holding.text, 'The [image 1] slips. [image 2] [image 3]');
    expect(holding.images, [_belt, _gauge, _dial]);
  });

  test('Given a note of a title alone, '
      'when it holds the gauge, '
      'then its words are the gauge.', () {
    final note = _note('', const []);

    final holding = noteHolding(note, const [_gauge]);

    expect(holding.text, '[image 1]');
  });
}
