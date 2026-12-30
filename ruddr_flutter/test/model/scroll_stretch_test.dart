import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/scroll_stretch.dart';

// Which of a page's frames came late (A746): by how long each stood, and by
// how often its own screen draws.

void main() {
  test("Given a page's scroll of one frame alone, which stood for 44 ms, "
      'when its screen draws 60 times a second, '
      'then it is late, and the scroll took as long.', () {
    final stretch = ScrollStretch.ofPage(
      const {44: 1},
      refreshRate: 60,
      took: const Duration(milliseconds: 44),
    );

    expect(
      (frames: stretch.frames, late: stretch.late, took: stretch.took),
      (frames: 1, late: 1, took: const Duration(milliseconds: 44)),
    );
  });

  test("Given a page's scroll whose ten frames stood for 12, 13 and 30 ms, "
      'when its screen draws 60 times a second, '
      'then the one that stood for 30 ms is late.', () {
    final stretch = ScrollStretch.ofPage(
      const {12: 5, 13: 4, 30: 1},
      refreshRate: 60,
      took: const Duration(milliseconds: 142),
    );

    expect(
      (
        frames: stretch.frames,
        late: stretch.late,
        longest: stretch.longestFrame,
      ),
      (frames: 10, late: 1, longest: const Duration(milliseconds: 30)),
    );
  });

  test("Given a page's scroll whose ten frames stood for 12, 13 and 30 ms, "
      'when its screen draws 120 times a second, '
      'then those that stood for 13 ms are late too.', () {
    final stretch = ScrollStretch.ofPage(
      const {12: 5, 13: 4, 30: 1},
      refreshRate: 120,
      took: const Duration(milliseconds: 142),
    );

    expect((frames: stretch.frames, late: stretch.late), (frames: 10, late: 5));
  });
}
