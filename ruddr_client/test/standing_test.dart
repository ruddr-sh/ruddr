import 'package:ruddr_client/standing.dart';
import 'package:test/test.dart';

/// Where a page, a thread on it and a decision stand, and so what waits on
/// you (navigation.md, *Every list in three groups*; S621): the one rule the
/// app's lists and the server's numbers of a project count by.
void main() {
  group('Given a thread your note n3 starts,', () {
    late ThreadStanding thread;

    setUp(() {
      thread = ThreadStanding(3);
    });

    test('when nothing follows it, then it waits on its agent.', () {
      expect(thread.standing, Standing.answered);
    });

    test(
      'when its agent replies, '
      'then it waits on you.',
      () {
        thread.replied();

        expect(thread.standing, Standing.waiting);
      },
    );

    test(
      'when its agent replies and you write n5 after it, '
      'then it waits on its agent.',
      () {
        thread
          ..replied()
          ..wrote(5);

        expect(thread.standing, Standing.answered);
      },
    );

    test(
      'when its agent replies and closes it up to n3, '
      'then it\'s settled.',
      () {
        thread
          ..replied()
          ..closed(3);

        expect(thread.standing, Standing.settled);
      },
    );

    test(
      'when you write n5 and its agent, given n3 alone, closes it up to n3, '
      'then it stays open, waiting on its agent.',
      () {
        thread
          ..wrote(5)
          ..closed(3);

        expect(
          (thread.open, thread.standing),
          (true, Standing.answered),
        );
      },
    );

    test(
      'when its agent replies and closes it up to n3, and words of yours in it are on their way, '
      'then it\'s open again, by its last word that\'s there: it waits on you.',
      () {
        thread
          ..replied()
          ..closed(3)
          ..openedAgain();

        expect((thread.open, thread.standing), (true, Standing.waiting));
      },
    );

    test(
      'when its agent closes it up to n3 and you write n5 after, '
      'then it\'s open again, waiting on its agent.',
      () {
        thread
          ..closed(3)
          ..wrote(5);

        expect(
          (thread.open, thread.standing),
          (true, Standing.answered),
        );
      },
    );
  });

  test(
    'Given a thread its agent\'s own note starts, '
    'when nothing follows it, '
    'then it waits on you.',
    () {
      expect(ThreadStanding(4, agents: true).standing, Standing.waiting);
    },
  );

  group('Given an open decision,', () {
    test(
      'when it waits on you, '
      'then it\'s your turn.',
      () {
        expect(
          decisionTurnOf(open: true, waitsOn: WaitsOn.you, answered: false),
          DecisionTurn.you,
        );
      },
    );

    test(
      'when its server says neither whom it waits on nor an answer, '
      'then it\'s your turn.',
      () {
        expect(
          decisionTurnOf(open: true, waitsOn: null, answered: false),
          DecisionTurn.you,
        );
      },
    );

    test(
      'when it waits on its agent with your answer, '
      'then it\'s its agent\'s turn.',
      () {
        expect(
          decisionTurnOf(open: true, waitsOn: WaitsOn.agent, answered: true),
          DecisionTurn.agent,
        );
      },
    );

    test(
      'when it waits on no one with your answer, '
      'then it waits for Send notes (S136).',
      () {
        expect(
          decisionTurnOf(open: true, waitsOn: null, answered: true),
          DecisionTurn.send,
        );
      },
    );
  });

  test(
    'Given a settled decision, '
    'when its turn is asked, '
    'then it\'s no one\'s.',
    () {
      expect(
        decisionTurnOf(open: false, waitsOn: null, answered: false),
        isNull,
      );
    },
  );

  group('Given a page with a thread waiting on its agent,', () {
    PageStanding page({
      List<DecisionTurn?> questions = const [],
      int toSend = 0,
    }) => PageStanding.of(
      threads: [Standing.answered, Standing.settled],
      questions: questions,
      toSend: toSend,
    );

    test(
      'when nothing else waits, '
      'then it waits on its agent.',
      () {
        expect(page().standing, Standing.answered);
      },
    );

    test(
      'when a note of yours on it waits to be sent, '
      'then it waits on you (S81).',
      () {
        expect(page(toSend: 1).standing, Standing.waiting);
      },
    );

    test(
      'when one of its questions is your turn, '
      'then it waits on you.',
      () {
        expect(
          page(questions: [DecisionTurn.agent, DecisionTurn.you]).standing,
          Standing.waiting,
        );
      },
    );
  });

  test(
    'Given a page whose threads and questions are all settled, '
    'when where it stands is asked, '
    'then it\'s settled.',
    () {
      expect(
        PageStanding.of(
          threads: [Standing.settled],
          questions: [null],
          toSend: 0,
        ).standing,
        Standing.settled,
      );
    },
  );

  group('Given notes sent up to n4, its agent given n2,', () {
    test(
      'when n5 waits on a page whose notes go together, '
      'then it waits to be sent, and n4 doesn\'t.',
      () {
        bool waits(int number) => waitsToBeSent(
          number,
          together: true,
          sentUpTo: 4,
          watchedUpTo: 2,
        );

        expect([waits(5), waits(4)], [true, false]);
      },
    );

    test(
      'when n5 is on a page whose notes go at once, '
      'then it doesn\'t wait.',
      () {
        expect(
          waitsToBeSent(5, together: false, sentUpTo: 4, watchedUpTo: 2),
          isFalse,
        );
      },
    );
  });
}
