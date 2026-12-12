import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/theme/theme.dart';
import 'package:ruddr_flutter/src/widgets/chips.dart';

import '../support/tabs.dart' show tabRectOf;
import 'ink_button_test.dart' show onPage;

// A review's keys share its list's width evenly, each as wide, where every
// key's words hold whole at that width; else each stands as wide as its
// words, none of them ever cut (review.md, *The code*; round 5's n3; the
// coordinator's answer on A271, 2).

/// A team review's four keys, even, Files chosen, in a row [width] wide.
Widget keysIn(double width) => onPage(AppTheme.light, [
  SizedBox(
    width: width,
    child: Tabs<String>(
      values: const ['Units', 'Files', 'Threads', 'Commits'],
      chosen: 'Files',
      even: true,
      labelOf: (key) => key,
      onChosen: (_) {},
    ),
  ),
]);

/// The paragraph of the key whose words are [key].
RenderParagraph wordsOf(WidgetTester tester, String key) =>
    tester.renderObject<RenderParagraph>(
      find.descendant(of: find.text(key), matching: find.byType(RichText)),
    );

void main() {
  testWidgets(
    'Given four keys even in a row 200 wide, too narrow for Commits whole at a quarter of it, '
    'when they are drawn, '
    'then each stands as wide as its words, none of them cut.',
    (tester) async {
      await tester.pumpWidget(keysIn(200));

      expect([
        for (final key in ['Units', 'Files', 'Threads', 'Commits'])
          wordsOf(tester, key).didExceedMaxLines,
      ], everyElement(isFalse));
      expect(
        tabRectOf(tester, find.text('Units')).width,
        lessThan(tabRectOf(tester, find.text('Commits')).width),
      );
    },
  );
}
