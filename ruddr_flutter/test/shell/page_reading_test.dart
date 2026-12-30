import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/page_reading.dart';

// How large a page's words are as you read it (docs.md, *You type into the page*;
// A756): a browser's steps, from half their size to three times it.

void main() {
  group('Given a page at 100%,', () {
    late PageReading reading;

    setUp(() => reading = PageReading());

    tearDown(() => reading.dispose());

    test('when it is taken a step larger and one smaller, '
        'then it is at 100% again.', () {
      reading
        ..step(1)
        ..step(-1);

      expect(reading.zoom.value, 1);
    });

    test('when it is taken a hundred steps larger, '
        'then its words are three times their size, and no larger.', () {
      reading.step(100);

      expect(reading.zoom.value, 3);
    });

    test('when it is taken a hundred steps smaller, '
        'then its words are half their size, and no smaller.', () {
      reading.step(-100);

      expect(reading.zoom.value, .5);
    });

    test('when fingers want it 1.6 times as large, '
        'then it goes to the step they reached, past those between.', () {
      reading.reach(1.6);

      expect(reading.zoom.value, 1.5);
    });
  });

  test('Given a page that fingers took to 110%, '
      'when they fall back to just under halfway to 100%, '
      'then it stays at 110%, as fingers never hold still.', () {
    final reading = PageReading();
    addTearDown(reading.dispose);
    reading.reach(1.1);

    reading.reach(1.04);

    expect(reading.zoom.value, 1.1);
  });
}
