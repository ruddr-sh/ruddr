import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/find_words.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/theme/theme.dart';
import 'package:ruddr_flutter/src/widgets/found_words.dart';

import '../support/captures.dart' show paintWindow;

// The words a Find lights ([FoundWords]; A550): the match you're on is written again
// over its ground, where the line has it and as large.

void main() {
  testWidgets('Given a line drawn at four fifths of its size, '
      "when a Find is on its word pier, "
      'then nothing of that word is written past it.', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Align(
          alignment: Alignment.topLeft,
          child: FoundScope(
            words: FindWords.of('pier'),
            onId: 'line',
            child: FoundWords(
              item: 'line',
              child: Transform.scale(
                scale: .8,
                alignment: Alignment.topLeft,
                child: const Text(
                  'pier      ',
                  style: TextStyle(fontSize: 40, color: Color(0xff000000)),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final word = RenderFoundWords.strongIn(
      tester.renderObject(find.byType(MaterialApp)),
    )!;
    final painted = await paintWindow(tester);

    // Past the mark's ground, in the room after the word.
    final after = painted.at(word.centerRight + const Offset(6, 0));
    expect(after, painted.at(word.centerRight + const Offset(60, 0)));
  });
}
