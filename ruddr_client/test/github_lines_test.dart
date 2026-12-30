import 'package:ruddr_client/github_lines.dart';
import 'package:test/test.dart';

/// Which of the lines you select GitHub takes a comment on (A723): those its
/// diff shows, in one hunk.
void main() {
  group('Given a file whose diff shows lines 10 to 16 and 30 to 38,', () {
    const hunks = [(start: 10, count: 7), (start: 30, count: 9)];

    test('when lines 12 to 14 are selected, '
        'then GitHub takes them all.', () {
      expect(linesGitHubTakes(12, 14, hunks), (first: 12, last: 14));
    });

    test('when lines 5 to 12 are selected, '
        'then GitHub takes 10 to 12, those it shows.', () {
      expect(linesGitHubTakes(5, 12, hunks), (first: 10, last: 12));
    });

    test('when lines 15 to 33 are selected, across both, '
        'then GitHub takes 30 to 33, the most it shows in one.', () {
      expect(linesGitHubTakes(15, 33, hunks), (first: 30, last: 33));
    });

    test('when lines 15 to 31 are selected, two of each shown, '
        'then GitHub takes 15 to 16, the first of them.', () {
      expect(linesGitHubTakes(15, 31, hunks), (first: 15, last: 16));
    });

    test('when lines 17 to 29 are selected, between them, '
        'then GitHub takes none.', () {
      expect(linesGitHubTakes(17, 29, hunks), isNull);
    });
  });

  test(
    'Given a file whose diff shows nothing at one end, as a new file\'s at the base, '
    'when its line 1 is selected there, '
    'then GitHub takes none.',
    () {
      expect(linesGitHubTakes(1, 1, const [(start: 0, count: 0)]), isNull);
    },
  );
}
