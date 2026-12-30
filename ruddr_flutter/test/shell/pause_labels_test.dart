import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/pause.dart';
import 'package:ruddr_flutter/src/shell/team.dart';
import 'package:ruddr_flutter/src/shell/time.dart' show Hours;

import '../support/fixtures.dart';

void main() {
  test("Given its agent's pause at 15:10, and the clock at 15:12 that day, "
      'when its chat\'s line says it, '
      'then it says Paused at 15:10.', () {
    final pause = Pause(id: 'paused-1', at: DateTime(2026, 11, 6, 15, 10));

    expect(
      pauseLabel(pause, DateTime(2026, 11, 6, 15, 12), Hours.twentyFour),
      'Paused at 15:10',
    );
  });

  test("Given its agent's resume at 15:40, and the clock at 15:42 that day, "
      "when its chat's line says it, "
      'then it says Resumed at 15:40.', () {
    final resume = Pause(
      id: 'resumed-1',
      at: DateTime(2026, 11, 6, 15, 40),
      resumed: true,
    );

    expect(
      pauseLabel(resume, DateTime(2026, 11, 6, 15, 42), Hours.twentyFour),
      'Resumed at 15:40',
    );
  });

  test("Given its agent's pause yesterday at 15:10, "
      "when its chat's line says it, "
      'then it says Paused yesterday.', () {
    final pause = Pause(id: 'paused-1', at: DateTime(2026, 11, 5, 15, 10));

    expect(
      pauseLabel(pause, DateTime(2026, 11, 6, 9), Hours.twentyFour),
      'Paused yesterday',
    );
  });

  test("Given its agent's pause on Nov 3, "
      "when its chat's line says it, "
      'then it says Paused on Nov 3.', () {
    final pause = Pause(id: 'paused-1', at: DateTime(2026, 11, 3, 15, 10));

    expect(
      pauseLabel(pause, DateTime(2026, 11, 6, 9), Hours.twentyFour),
      'Paused on Nov 3',
    );
  });

  test("Given its agent's pause, in its own chat's thread, "
      'when the line gives what comes after what happened, '
      'then it gives nothing.', () {
    final pause = Pause(id: 'paused-1', at: DateTime(2026, 11, 6, 15, 10));

    expect(pauseDetail(pause), isNull);
  });

  test(
    "Given its agent's pause at 14:33 that WSL's restart made, in its own chat's thread, "
    'when the line gives what comes after what happened, '
    'then it gives what stopped it: · WSL restarted.',
    () {
      final pause = Pause(
        id: 'paused-1',
        at: DateTime(2026, 11, 28, 14, 33),
        why: 'WSL restarted',
      );

      expect(
        (
          pauseLabel(pause, DateTime(2026, 11, 28, 14, 35), Hours.twentyFour),
          pauseDetail(pause),
        ),
        ('Paused at 14:33', '· WSL restarted'),
      );
    },
  );

  test('Given a member paused at 15:10, and the clock at 15:12 that day, '
      'when its step says since when, '
      'then it says Since 15:10.', () {
    expect(
      sinceLabel(
        DateTime(2026, 11, 6, 15, 10),
        DateTime(2026, 11, 6, 15, 12),
        Hours.twentyFour,
      ),
      'Since 15:10',
    );
  });

  test('Given a member paused yesterday, '
      'when its step says since when, '
      'then it says Since yesterday.', () {
    expect(
      sinceLabel(
        DateTime(2026, 11, 5, 15, 10),
        DateTime(2026, 11, 6, 9),
        Hours.twentyFour,
      ),
      'Since yesterday',
    );
  });

  test('Given a member paused on Nov 3, '
      'when its step says since when, '
      'then it says Since Nov 3.', () {
    expect(
      sinceLabel(
        DateTime(2026, 11, 3, 15, 10),
        DateTime(2026, 11, 6, 9),
        Hours.twentyFour,
      ),
      'Since Nov 3',
    );
  });

  test('Given a message waiting for Search, paused, '
      'when its line says what it waits for, '
      "then it says Search resumes, and it's sent once that one is ready.", () {
    final search = TeamState.search.copyWith(
      agentId: null,
      pausedAt: DateTime(2026, 11, 6, 15, 10),
    );

    expect(heldLabel(search), "Resuming Search. This is sent once it's ready.");
  });

  test('Given a message waiting for Search, pausing, '
      'when its line says what it waits for, '
      "then it says Search resumes, and it's sent once that one is ready.", () {
    final search = TeamState.search.copyWith(pausing: true);

    expect(heldLabel(search), "Resuming Search. This is sent once it's ready.");
  });

  test('Given a message waiting for Search, paused by Pause all, '
      'when its line says what it waits for, '
      'then it says it is sent once Search resumes.', () {
    final search = TeamState.search.copyWith(
      agentId: null,
      pausedAt: DateTime(2026, 11, 6, 15, 10),
      inPauseAll: true,
    );

    expect(heldLabel(search), 'Sent once Search resumes');
  });

  test('Given a message waiting for Search, still stopping for Pause all, '
      'when its line says what it waits for, '
      'then it says it is sent once Search resumes.', () {
    final search = TeamState.search.copyWith(pausing: true, inPauseAll: true);

    expect(heldLabel(search), 'Sent once Search resumes');
  });

  test('Given a message waiting for Search, paused by Pause all and resuming, '
      'when its line says what it waits for, '
      "then it says Search resumes, and it's sent once that one is ready.", () {
    final search = TeamState.search.copyWith(
      agentId: null,
      pausedAt: DateTime(2026, 11, 6, 15, 10),
      inPauseAll: true,
      resuming: true,
    );

    expect(heldLabel(search), "Resuming Search. This is sent once it's ready.");
  });

  test("Given a message waiting for Search's reviewer, paused, "
      'when its line says what it waits for, '
      'then it names the reviewer by its name in its team.', () {
    expect(
      heldLabel(PauseOneState.reviewer),
      "Resuming reviewer. This is sent once it's ready.",
    );
  });

  test('Given a message waiting for Search, paused and resuming, '
      'when its line says what it waits for, '
      "then it says Search resumes, and it's sent once that one is ready.", () {
    final search = TeamState.search.copyWith(
      agentId: null,
      pausedAt: DateTime(2026, 11, 6, 15, 10),
      resuming: true,
    );

    expect(heldLabel(search), "Resuming Search. This is sent once it's ready.");
  });

  test(
    "Given a new chat's first message, its agent starting with no terminal yet, "
    'when its line says what it waits for, '
    'then it says Queued.',
    () {
      final starting = TeamState.search.copyWith(agentId: null);

      expect(heldLabel(starting), 'Queued');
    },
  );

  test(
    "Given a new chat's first message, its agent at its terminal with no word from hc yet, "
    'when its line says what it waits for, '
    'then it says Queued.',
    () {
      final starting = TeamState.member(
        id: 9,
        name: 'reviewer',
        of: ChatState.search,
        kind: AgentKind.claude,
        seed: 'as56',
        agentId: 't9',
      );

      expect(heldLabel(starting), 'Queued');
    },
  );

  test("Given a message waiting for a chat the list doesn't hold yet, "
      'when its line says what it waits for, '
      'then it says Queued.', () {
    expect(heldLabel(null), 'Queued');
  });

  test('Given a message waiting behind others for Search, up again, '
      'when its line says what it waits for, '
      'then it says it waits to go in.', () {
    expect(heldLabel(TeamState.search), 'Waiting to be sent');
  });

  test(
    'Given a message waiting for a chat whose agent asks you to allow a push, '
    'when its line says what it waits for, '
    'then it says it waits for your Allow?.',
    () {
      expect(heldLabel(ChatState.retryFix), 'Waits for your Allow?');
    },
  );

  test(
    "Given a message waiting for a chat whose agent stands at a question of its own, "
    'when its line says what it waits for, '
    'then it says it waits for your answer.',
    () {
      final asking = TeamState.search.copyWith(
        state: AgentState.stopped,
        stop: AgentStop.ownDialog,
      );

      expect(heldLabel(asking), 'Waits for your answer');
    },
  );

  test(
    'Given a message waiting for a chat whose agent asks you to allow a push, its pause waiting for your answer, '
    'when its line says what it waits for, '
    'then it says it waits for your Allow?.',
    () {
      final pausing = ChatState.retryFix.copyWith(pausing: true);

      expect(heldLabel(pausing), 'Waits for your Allow?');
    },
  );

  test(
    'Given a message waiting for a chat whose agent asks you to allow a push, which Pause all waits for too, '
    'when its line says what it waits for, '
    'then it says it waits for your Allow?.',
    () {
      final asking = ChatState.retryFix.copyWith(
        pausing: true,
        inPauseAll: true,
      );

      expect(heldLabel(asking), 'Waits for your Allow?');
    },
  );

  test(
    'Given a message waiting for Search, which moves to another agent as its first one stops, '
    'when its line says what it waits for, '
    'then it says it waits to go in.',
    () {
      final moving = TeamState.search.copyWith(pausing: true, handsOver: true);

      expect(heldLabel(moving), 'Waiting to be sent');
    },
  );

  test(
    'Given a message waiting for Search, which Pause all holds as it moves to another agent, '
    'when its line says what it waits for, '
    'then it says it is sent once Search resumes.',
    () {
      final held = TeamState.search.copyWith(
        agentId: null,
        pausedAt: DateTime(2026, 11, 6, 15, 10),
        inPauseAll: true,
        handsOver: true,
      );

      expect(heldLabel(held), 'Sent once Search resumes');
    },
  );

  test(
    'Given a message waiting for a chat that moves to another agent, whose first one asks you to allow a push, '
    'when its line says what it waits for, '
    'then it says it waits for your Allow?.',
    () {
      final moving = ChatState.retryFix.copyWith(handsOver: true);

      expect(heldLabel(moving), 'Waits for your Allow?');
    },
  );

  test('Given a paused member, '
      'when hc\'s word for it is read, '
      'then it is paused, in the look of one at rest.', () {
    expect(StatusWord.of(PauseOneState.reviewer, ended: false), (
      'paused',
      WordLook.resting,
    ));
  });

  test(
    'Given a member pausing, its last word done, its turn closed as its machine tells it, '
    "when hc's word for it is read, "
    'then it is pausing, in the look of one at rest.',
    () {
      final pausing = TeamState.reviewer.copyWith(
        pausing: true,
        machineTurnOpen: false,
      );

      expect(StatusWord.of(pausing, ended: false), (
        'pausing',
        WordLook.resting,
      ));
    },
  );

  test('Given a member pausing while it works its turn out, '
      "when hc's word for it is read, "
      'then it is pausing, in the look of one at work.', () {
    final pausing = TeamState.prototyper.copyWith(pausing: true);

    expect(StatusWord.of(pausing, ended: false), ('pausing', WordLook.working));
  });

  test(
    'Given a member pausing, its turn open as its machine tells it, at rest though, and hc reporting it idle before its transcript ends that turn, '
    "when hc's word for it is read, "
    'then it is pausing, in the look of one at work (S379).',
    () {
      final pausing = TeamState.prototyper.copyWith(
        state: AgentState.idle,
        pausing: true,
        machineAtWork: false,
        machineTurnOpen: true,
      );

      expect(StatusWord.of(pausing, ended: false), (
        'pausing',
        WordLook.working,
      ));
    },
  );

  test(
    'Given a member pausing, its turn open as its machine tells it, at rest though, and hc reporting it idle before its transcript ends that turn, '
    'when whether its avatar moves is read, '
    'then it does, as its word looks at work (S379).',
    () {
      final pausing = TeamState.prototyper.copyWith(
        state: AgentState.idle,
        pausing: true,
        machineAtWork: false,
        machineTurnOpen: true,
      );

      expect(pausing.works, isTrue);
    },
  );

  test(
    'Given a member pausing, its last word done, from a server before the open turn, which tells none, '
    "when hc's word for it is read, "
    'then it is pausing, in the look of one at work, its turn read as open (S379).',
    () {
      final pausing = TeamState.reviewer.copyWith(pausing: true);

      expect(StatusWord.of(pausing, ended: false), (
        'pausing',
        WordLook.working,
      ));
    },
  );

  test('Given a paused member resuming, '
      "when hc's word for it is read, "
      'then it is resuming, in the look of one at rest.', () {
    final resuming = PauseOneState.reviewer.copyWith(resuming: true);

    expect(StatusWord.of(resuming, ended: false), (
      'resuming',
      WordLook.resting,
    ));
  });

  test(
    'Given a member paused after its transcript had its messages, its row saying it had a terminal, '
    'when whether its chat ended is read, '
    'then it has not.',
    () {
      final paused = PauseOneState.reviewer.copyWith(hadTerminal: true);

      expect(hasEnded(paused), isFalse);
    },
  );

  test(
    'Given a member pausing, its terminal gone, as its row says it had one, and its pause not yet marked, '
    'when whether its chat ended is read, '
    'then it has not.',
    () {
      final pausing = TeamState.reviewer.copyWith(
        agentId: null,
        hadTerminal: true,
        pausing: true,
      );

      expect(hasEnded(pausing), isFalse);
    },
  );

  test(
    'Given a member paused, its row not saying it had a terminal, with nothing in its transcript, '
    'when whether it just started is read, '
    'then it did not.',
    () {
      final paused = TeamState.member(
        id: 23,
        name: 'reviewer',
        of: ChatState.search,
        kind: AgentKind.codex,
        seed: 'aakn',
      ).copyWith(pausedAt: DateTime(2026, 11, 6, 15, 10));

      expect(isStarting(paused), isFalse);
    },
  );

  test(
    "Given its agent's fresh start at 14:21, and the clock at 14:31 that day, "
    "when its chat's line says it, "
    'then it says Started fresh at 14:21 · a new session.',
    () {
      final fresh = Pause(
        id: 'fresh-1',
        at: DateTime(2026, 11, 6, 14, 21),
        resumed: true,
        fresh: true,
      );

      expect(
        freshLabel(fresh, DateTime(2026, 11, 6, 14, 31), Hours.twentyFour),
        'Started fresh at 14:21 · a new session',
      );
    },
  );

  test("Given its agent's fresh start yesterday at 14:21, "
      "when its chat's line says it, "
      'then it says Started fresh yesterday · a new session.', () {
    final fresh = Pause(
      id: 'fresh-1',
      at: DateTime(2026, 11, 5, 14, 21),
      resumed: true,
      fresh: true,
    );

    expect(
      freshLabel(fresh, DateTime(2026, 11, 6, 9), Hours.twentyFour),
      'Started fresh yesterday · a new session',
    );
  });
}
