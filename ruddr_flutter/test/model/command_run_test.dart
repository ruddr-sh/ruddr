import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/background_opened.dart';
import 'package:ruddr_flutter/src/model/background_run.dart';

// The one text of what a command printed that its view holds, as the server gives
// the end of it alone, by the byte it begins at (A766).

/// What the server gives of a command that began with `Started` and then waits,
/// saying [waits] lines the same, from the byte [from] of it.
CommandRun _given(int from, {required int waits, RunEnd? end}) => CommandRun(
  const BackgroundCommand(id: 'machines'),
  printed: [if (from == 0) 'Started\n', 'waiting\n' * waits].join(),
  from: from,
  end: end,
);

void main() {
  test('Given a view above the foot of what a command printed, '
      'when more of it comes that begins at the same byte, '
      'then the view shows it with its newest lines.', () {
    final held = _given(0, waits: 40);

    final shown = _given(0, waits: 42).shownOver(held, atFoot: false);

    expect(shown.printed, 'Started\n${'waiting\n' * 42}');
    expect(shown.cut, isFalse);
  });

  test(
    'Given a view at the foot of a command that prints one line over and over, '
    'when what comes begins two lines further on, '
    'then the view shows that alone, more having been printed before.',
    () {
      final held = _given(8, waits: 40);

      final shown = _given(24, waits: 40).shownOver(held, atFoot: true);

      expect(shown.printed, 'waiting\n' * 40);
      expect(shown.from, 24);
      expect(shown.cut, isTrue);
    },
  );

  test(
    'Given a view above the foot of a command that prints one line over and over, '
    'when it ends, what comes beginning two lines further on, '
    'then the view keeps the text you read and says that it ended.',
    () {
      final held = _given(8, waits: 40);

      final shown = _given(
        24,
        waits: 39,
        end: const RunEnd(RunEnding.done),
      ).shownOver(held, atFoot: false);

      expect(shown.printed, 'waiting\n' * 40);
      expect(shown.from, 8);
      expect(shown.end?.how, RunEnding.done);
    },
  );
}
