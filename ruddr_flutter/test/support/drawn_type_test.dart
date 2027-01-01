import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';

import 'phone.dart';

// What reads the type of every word of the app that the tests draw
// (DrawnType; A447): it fails a test on words the app gave no style, as Keys'
// sheet drew its own.

/// What the test was told is wrong with the words drawn, or null.
String? toldOf(WidgetTester tester) => switch (tester.takeException()) {
  FlutterError(:final message) => message,
  _ => null,
};

void main() {
  testWidgets("Given a word in the app with none of the app's styles over it, "
      'when a frame draws it, '
      'then the test fails, told that it is underlined twice.', (tester) async {
    // MaterialApp sets its own style for text with none, as over the app.
    await pumpFrame(tester, const MaterialApp(home: Text('Harbor')));

    expect(
      toldOf(tester),
      'Words drawn out of the app\'s type: "Harbor" underlined twice',
    );
  });

  testWidgets(
    'Given a field in the app, its words in a family the app has none of, '
    'when a frame draws it, '
    'then the test fails, told those words and their family.',
    (tester) async {
      await pumpFrame(
        tester,
        Material(
          child: TextFormField(
            initialValue: 'Harbor',
            style: const TextStyle(fontFamily: 'Courier'),
          ),
        ),
      );

      expect(
        toldOf(tester),
        'Words drawn out of the app\'s type: "Harbor" in Courier',
      );
    },
  );

  testWidgets(
    'Given a sentence in the app, one word of it in a family the app has none of, '
    'when a frame draws it, '
    'then the test fails, told that word alone and its family.',
    (tester) async {
      await pumpFrame(
        tester,
        const Text.rich(
          TextSpan(
            text: 'Berth seven is ',
            children: [
              TextSpan(
                text: 'free',
                style: TextStyle(fontFamily: 'Courier'),
              ),
            ],
          ),
        ),
      );

      expect(
        toldOf(tester),
        'Words drawn out of the app\'s type: "free" in Courier',
      );
    },
  );

  testWidgets(
    'Given a sentence in the app, one word of it a link with a line of its own, '
    'when a frame draws it, '
    'then the test is told of nothing.',
    (tester) async {
      await pumpFrame(
        tester,
        const Text.rich(
          TextSpan(
            text: 'Berth seven is ',
            children: [
              TextSpan(
                text: 'free',
                style: TextStyle(decoration: TextDecoration.underline),
              ),
            ],
          ),
        ),
      );

      expect(toldOf(tester), isNull);
    },
  );

  testWidgets(
    "Given a word a test shows alone, out of the app's root, with no style over it, "
    'when a frame draws it, '
    'then the test is told of nothing.',
    (tester) async {
      await tester.pumpWidget(const MaterialApp(home: Text('Harbor')));

      expect(toldOf(tester), isNull);
    },
  );
}
