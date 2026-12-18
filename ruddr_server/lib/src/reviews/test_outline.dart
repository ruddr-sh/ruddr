import 'dart_test_reader.dart';

/// What a test call is in its file's outline (S518; review.md, *Tests as
/// sentences*, The contract): a test, a group, which holds calls and
/// whose title is part of each sentence under it, or a label, which holds
/// calls but whose title isn't a clause, as a framework's wrapper is, and
/// heads its tests without being part of their sentences.
enum TestCallKind { test, group, label }

/// A call of a test file's outline (S518), as its language's [TestReader]
/// gives it, with what the review's comparison needs and nothing of the
/// language: its title, where it stands, its expects, whether it sets
/// anything up itself, and the calls it holds. Lines are numbered from 1.
final class TestCall {
  const TestCall({
    required this.kind,
    required this.title,
    required this.line,
    required this.titleEnd,
    required this.end,
    this.expects = 0,
    this.setsUp = false,
    this.calls = const [],
  });

  final TestCallKind kind;

  /// Its title, as the test's sentence reads it.
  final String title;

  /// The line it starts on, its title's first.
  final int line;

  /// Its title's last line.
  final int titleEnd;

  /// Its range's last line: its range is [line] to [end].
  final int end;

  /// A test's expects: its calls that assert, as its language names them.
  final int expects;

  /// Whether it sets anything up itself, for the calls it holds.
  final bool setsUp;

  /// The calls it holds, in order: none for a test.
  final List<TestCall> calls;

  /// Whether [at] is in its range.
  bool holds(int at) => at >= line && at <= end;

  /// Whether [at] is one of its own lines: in its range, but neither its
  /// title's nor one of the calls' it holds; a group's are its setup.
  bool owns(int at) =>
      holds(at) && at > titleEnd && !calls.any((call) => call.holds(at));
}

/// A language's reader of its test files (S518; review.md, *Tests as
/// sentences*, The contract): which files it reads, and each one's
/// outline. Every language plugs in its own, and nothing past it knows
/// one: the review's comparison, counts, marks and wire are the same for
/// all.
abstract interface class TestReader {
  /// Whether it reads the file at [path].
  bool reads(String path);

  /// The calls of [text], a file it reads, nested as they nest; none for
  /// a file that holds none, as one that doesn't parse.
  List<TestCall> outlineOf(String text);
}

/// The readers the review has, one per language (S518): Dart's first
/// (review-tests/p1 A).
final class TestReaders {
  const TestReaders(this.readers);

  /// Every language's reader the review reads tests with.
  static const all = TestReaders([DartTestReader()]);

  final List<TestReader> readers;

  /// The reader of the file at [path]; null for a file no reader reads.
  TestReader? of(String path) {
    for (final reader in readers) {
      if (reader.reads(path)) return reader;
    }
    return null;
  }
}
