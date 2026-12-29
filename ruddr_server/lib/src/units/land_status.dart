/// What GitHub shows of a pull request whose head this PC checked (S885;
/// lands.md): the words of its status, for anyone who reads its page.
library;

/// The most of a status's words GitHub takes.
const _most = 140;

/// Those of a check that passed, its reports counting [tests]: `12,410 tests
/// on the owner's machine`; with none counted, that it passed there.
String passedStatus(int? tests) => switch (tests) {
  null || 0 => 'Passed on the owner\'s machine',
  1 => '1 test on the owner\'s machine',
  _ => '${_grouped(tests)} tests on the owner\'s machine',
};

/// Those of one that failed: `2 failed`, by how many [tests] did, or, for
/// something else than tests, [words], what the land says of it.
String failedStatus(int tests, String words) {
  if (tests > 0) return '${_grouped(tests)} failed';
  final said = '${words[0].toUpperCase()}${words.substring(1)}';
  return said.length <= _most ? said : '${said.substring(0, _most - 1)}…';
}

/// [count] with its thousands apart: `12,410`.
String _grouped(int count) => '$count'.replaceAllMapped(
  RegExp(r'\d(?=(\d{3})+$)'),
  (digit) => '${digit[0]},',
);
