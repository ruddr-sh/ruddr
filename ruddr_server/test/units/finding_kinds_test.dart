import 'package:ruddr_server/src/units/finding_kinds.dart';
import 'package:test/test.dart';

/// How the server reads a review's findings by kind (S310; team/p15 A,
/// design page 46, item 1): an item from each line that starts with its
/// kind, after a list's mark or bold, to the next; and whether a blocker
/// says how it holds, `meets:` or `regression:`, a word of its own.
void main() {
  test(
    "Given a report's first line, a blocker over two lines, a fix in a list in bold, and a nit, "
    'when its findings are read, '
    'then they are the blocker, the fix and the nit, in order, each with its words to the next.',
    () {
      final items = findingsIn(
        'done: changes requested · S79 round 2\n'
        'blocker: notes.txt:2 drops the line.\n'
        'repeats: round 1\'s.\n'
        '- **fix:** a.txt:1 says less.\n'
        'nit: a comment\'s typo.',
      );

      expect(items, [
        (
          kind: FindingKind.blocker,
          text: 'blocker: notes.txt:2 drops the line.\nrepeats: round 1\'s.',
        ),
        (kind: FindingKind.fix, text: '- **fix:** a.txt:1 says less.'),
        (kind: FindingKind.nit, text: 'nit: a comment\'s typo.'),
      ]);
    },
  );

  test(
    'Given a blocker whose line ends in meets: and how the owner meets it, '
    'when it is read, '
    'then it says how it holds.',
    () {
      expect(
        saysHowItHolds(
          'blocker: notes.txt:2 drops the line. meets: the owner sends two.',
        ),
        isTrue,
      );
    },
  );

  test(
    'Given a blocker with regression: in bold on a line of its own after it, '
    'when it is read, '
    'then it says how it holds.',
    () {
      expect(
        saysHowItHolds(
          'blocker: notes.txt:2 drops the line.\n'
          '**regression:** round 1\'s fix of the hold.',
        ),
        isTrue,
      );
    },
  );

  test(
    'Given a blocker whose line ends in a bare meets:, '
    'when it is read, '
    'then it doesn\'t say how it holds.',
    () {
      expect(
        saysHowItHolds(
          'blocker: a restart between two writes drops a note. meets:   ',
        ),
        isFalse,
      );
    },
  );

  test(
    'Given a blocker with a bold regression: and nothing after it on its line, and the owner\'s words on the next, '
    'when it is read, '
    'then it doesn\'t say how it holds.',
    () {
      expect(
        saysHowItHolds(
          'blocker: notes.txt:2 drops the line. **regression:**\n'
          'the owner sends two notes at once.',
        ),
        isFalse,
      );
    },
  );

  test(
    'Given a blocker whose words name a regression with no label, '
    'when it is read, '
    'then it doesn\'t say how it holds.',
    () {
      expect(
        saysHowItHolds(
          'blocker: notes.txt:2 is a regression of the hold, which meets '
          'the owner.',
        ),
        isFalse,
      );
    },
  );
}
