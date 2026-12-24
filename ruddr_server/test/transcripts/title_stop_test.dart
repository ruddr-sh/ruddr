import 'package:ruddr_server/src/transcripts/adapter.dart';
import 'package:test/test.dart';

/// A chat named after a message keeps no closing full stop of it (L605).
void main() {
  test(
    'Given a title that is one sentence, "List the ferries by size.", '
    'when it names a chat, '
    'then its full stop goes.',
    () {
      expect(
        withoutStop('List the ferries by size.'),
        'List the ferries by size',
      );
    },
  );

  test(
    'Given a title of two sentences, "List the ferries. Sort them by size.", '
    'when it names a chat, '
    'then the last full stop alone goes.',
    () {
      expect(
        withoutStop('List the ferries. Sort them by size.'),
        'List the ferries. Sort them by size',
      );
    },
  );

  test(
    'Given a title that ends in a file, "Open main.dart.", '
    'when it names a chat, '
    "then the full stop goes, the file's own point staying.",
    () {
      expect(withoutStop('Open main.dart.'), 'Open main.dart');
    },
  );

  test(
    'Given a title that asks, "Which ferry is the largest?", '
    'when it names a chat, '
    'then it stays whole.',
    () {
      expect(
        withoutStop('Which ferry is the largest?'),
        'Which ferry is the largest?',
      );
    },
  );

  test(
    'Given a title that exclaims, "Ship it!", '
    'when it names a chat, '
    'then it stays whole.',
    () {
      expect(withoutStop('Ship it!'), 'Ship it!');
    },
  );

  test(
    'Given a title that trails off in three points, "List the ferries...", '
    'when it names a chat, '
    'then it stays whole.',
    () {
      expect(withoutStop('List the ferries...'), 'List the ferries...');
    },
  );

  test(
    'Given a title cut short, "List the ferries by…", '
    'when it names a chat, '
    'then it stays whole.',
    () {
      expect(withoutStop('List the ferries by…'), 'List the ferries by…');
    },
  );

  test(
    'Given a title that ends in "e.g.", '
    'when it names a chat, '
    'then it stays whole.',
    () {
      expect(withoutStop('Name some ferries, e.g.'), 'Name some ferries, e.g.');
    },
  );
}
