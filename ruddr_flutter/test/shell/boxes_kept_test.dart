import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Every box you write a message in is kept, wherever a new one is made
// (A533; chat.md, *Your draft follows you*): a [MessageBox] takes no other
// thing to be known by than a [KeptBox], whose place its draft stands by, and
// the two kinds of words that no draft keeps are named here, each with why.

/// The app's own code, each file by its path under lib/src.
final _code = {
  for (final file in Directory('lib/src').listSync(recursive: true))
    if (file is File && file.path.endsWith('.dart'))
      file.path.substring('lib/src/'.length): file.readAsStringSync(),
};

/// The files whose code reads [pattern], each once for every time.
List<String> _reading(Pattern pattern) => [
  for (final MapEntry(key: path, value: code) in _code.entries)
    for (final _ in pattern.allMatches(code)) path,
]..sort();

void main() {
  group("Given the app's own code,", () {
    test(
      "when the boxes whose words no draft keeps are looked for, "
      "then they're a note's text, which Notes saves as you write it, and the answer that Send feedback quotes.",
      () {
        final own = _reading(RegExp(r'draft:\s*(const\s+)?OwnWordsBox\('));

        expect(own, ['shell/feedback.dart', 'shell/project_view.dart']);
      },
    );

    test(
      'when the kinds of box a place can be known by are looked for, '
      "then they're a place's own, a chat's composer, an issue's and the words no draft keeps.",
      () {
        final kinds = [
          for (final code in _code.values)
            for (final kind in RegExp(
              r'class (\w+) extends KeptBox\b',
            ).allMatches(code))
              kind[1],
        ];

        expect(
          kinds,
          unorderedEquals([
            'PlaceBox',
            'ChatBox',
            'IssueReplyBox',
            'OwnWordsBox',
          ]),
        );
      },
    );
  });
}
