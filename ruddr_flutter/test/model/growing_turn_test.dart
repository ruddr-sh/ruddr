import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/growing_turn.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

// A chat's turn takes what its agent writes as it comes, and has each line in
// its place as it's read (A653).

final _from = DateTime.utc(2026, 12, 28, 9);

/// The agent's reply [id], written in minute [at], saying [text].
AgentMessage reply(String id, int at, [String text = '']) => AgentMessage(
  id: id,
  at: _from.add(Duration(minutes: at)),
  text: text,
);

/// Your message [id], queued while the agent works.
YourMessage queued(String id, int at) => YourMessage(
  id: id,
  at: _from.add(Duration(minutes: at)),
  text: id,
  queued: true,
);

List<String> idsOf(ThreadPage turn) => [for (final item in turn.items) item.id];

void main() {
  test('Given a turn of replies a and b, and c come after them, '
      'when a comes again saying "Done." and b goes, '
      'then it reads a, "Done.", and c.', () {
    final turn = GrowingTurn.after(
      ThreadPage(items: [reply('a', 1, 'Working.'), reply('b', 2)]),
      ThreadChange(items: [reply('c', 3)]),
    );

    final now = GrowingTurn.after(
      turn,
      ThreadChange(items: [reply('a', 1, 'Done.')], gone: const ['b']),
    );

    expect(idsOf(now), ['a', 'c']);
    expect((now.items.first as AgentMessage).text, 'Done.');
  });

  test('Given a turn of reply a with a message of yours queued under it, '
      'when replies b and c come one after the other, '
      'then your message stands under them.', () {
    final turn = ThreadPage(items: [reply('a', 1), queued('yours', 2)]);

    final now = GrowingTurn.after(
      GrowingTurn.after(turn, ThreadChange(items: [reply('b', 3)])),
      ThreadChange(items: [reply('c', 4)]),
    );

    expect(idsOf(now), ['a', 'b', 'c', 'yours']);
  });

  test(
    'Given a turn of reply a, read once b had come, '
    'when c comes, '
    'then the turn read stays as it was, and the one it grew into holds c.',
    () {
      final read = GrowingTurn.after(
        ThreadPage(items: [reply('a', 1)]),
        ThreadChange(items: [reply('b', 2)]),
      );
      final before = idsOf(read);

      final now = GrowingTurn.after(read, ThreadChange(items: [reply('c', 3)]));

      expect(before, ['a', 'b']);
      expect(idsOf(read), before);
      expect(idsOf(now), ['a', 'b', 'c']);
    },
  );

  test('Given a turn of one command that runs, '
      'when it comes five hundred times, a line further each time, '
      'then the turn holds it once, as it came last.', () {
    ThreadPage turn = ThreadPage(items: [reply('command', 1, 'Line 0')]);

    for (var line = 1; line <= 500; line++) {
      turn = GrowingTurn.after(
        turn,
        ThreadChange(items: [reply('command', 1, 'Line $line')]),
      );
    }

    expect((turn.items.single as AgentMessage).text, 'Line 500');
  });

  test('Given a turn whose call c was refused, '
      'when the answer to its call d comes, '
      'then it holds both answers, and where the page above it ends.', () {
    const turn = ThreadPage(
      items: [],
      before: 'above',
      answers: {'c': (refusal: 'refused', path: null, ran: null)},
    );

    final now = GrowingTurn.after(
      turn,
      const ThreadChange(
        answers: {'d': (refusal: null, path: 'notes.md', ran: null)},
      ),
    );

    expect(now.before, 'above');
    expect(now.answers, {
      'c': (refusal: 'refused', path: null, ran: null),
      'd': (refusal: null, path: 'notes.md', ran: null),
    });
  });
}
