import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/project.dart';

/// A decision of Design pages' agent, on [topic], coded [code], opened at
/// [openedAt] when given.
Decision decisionOn(String topic, {String code = 'p8', DateTime? openedAt}) =>
    Decision(
      id: const DecisionId(8),
      project: const ProjectId(3),
      topic: topic,
      code: code,
      chat: const ChatId(3),
      state: DecisionState.waiting,
      kind: DecisionKind.one,
      latestVersion: 1,
      openedAt: openedAt,
    );

/// When P8 opened, as the tests of where it stands have it: Nov 5, 15:02.
final p8Opened = DateTime(2026, 11, 5, 15, 2);

void main() {
  test('Given a decision on design-pages, '
      'when its header names its topic, '
      'then it reads Design pages.', () {
    expect(decisionOn('design-pages').topicLabel, 'Design pages');
  });

  test('Given a decision coded p17, '
      'when its header gives its code, '
      'then it reads P17.', () {
    expect(decisionOn('shell', code: 'p17').codeLabel, 'P17');
  });

  test('Given a decision on shell coded p8, '
      'when its id is copied, '
      'then it reads shell/p8.', () {
    expect(decisionOn('shell').path, 'shell/p8');
  });

  test(
    'Given P8 built, settled at 16:12 and its commits last linked at 09:15 the next day, '
    'when the Decisions view orders it, '
    'then it stands since 09:15.',
    () {
      final built = decisionOn('shell', openedAt: p8Opened).copyWith(
        state: DecisionState.built,
        settledAt: DateTime(2026, 11, 5, 16, 12),
        linkedAt: DateTime(2026, 11, 6, 9, 15),
      );

      expect(built.standsSince, DateTime(2026, 11, 6, 9, 15));
    },
  );

  test(
    'Given P8 built, settled at 16:12, from a server that gives no time for its commits, '
    'when the Decisions view orders it, '
    'then it stands since 16:12.',
    () {
      final built = decisionOn('shell', openedAt: p8Opened).copyWith(
        state: DecisionState.built,
        settledAt: DateTime(2026, 11, 5, 16, 12),
      );

      expect(built.standsSince, DateTime(2026, 11, 5, 16, 12));
    },
  );

  test(
    'Given P8 settled at 16:12, a commit linked at 09:15 the next day and not on main yet, '
    'when the Decisions view orders it, '
    'then it stands since 16:12.',
    () {
      final settled = decisionOn('shell', openedAt: p8Opened).copyWith(
        state: DecisionState.settled,
        settledAt: DateTime(2026, 11, 5, 16, 12),
        linkedAt: DateTime(2026, 11, 6, 9, 15),
      );

      expect(settled.standsSince, DateTime(2026, 11, 5, 16, 12));
    },
  );

  test(
    'Given P8 settled, opened at 15:02, from a server that gives no time for its settle, '
    'when the Decisions view orders it, '
    'then it stands since 15:02.',
    () {
      final settled = decisionOn(
        'shell',
        openedAt: p8Opened,
      ).copyWith(state: DecisionState.settled);

      expect(settled.standsSince, p8Opened);
    },
  );

  test('Given P8 not blocking since it opened at 15:02, '
      'when the Decisions view orders it, '
      'then it stands since 15:02.', () {
    final open = decisionOn(
      'shell',
      openedAt: p8Opened,
    ).copyWith(state: DecisionState.notBlocking, goesOnWith: 'A');

    expect(open.standsSince, p8Opened);
  });

  test('Given P8 opened at 15:02 and put back on you at 16:10, '
      'when what waits on you is ordered, '
      'then it has waited since 16:10.', () {
    final back = decisionOn(
      'shell',
      openedAt: p8Opened,
    ).copyWith(waitsSince: () => DateTime(2026, 11, 5, 16, 10));

    expect(
      (back.onYouSince, back.standsSince),
      (DateTime(2026, 11, 5, 16, 10), DateTime(2026, 11, 5, 16, 10)),
    );
  });

  test('Given P8 opened at 15:02, waiting on its agent with your answer, '
      'when the Decisions view orders it, '
      'then it stands since 15:02.', () {
    final answered = decisionOn('shell', openedAt: p8Opened).copyWith(
      waitsOn: () => WaitsOn.agent,
      waitsSince: () => null,
      answered: () => const [TitledOption('A', 'Docked')],
    );

    expect(answered.standsSince, p8Opened);
  });

  test('Given a decision on no topic, '
      'when its header names its topic, '
      'then it reads nothing.', () {
    expect(decisionOn('').topicLabel, '');
  });

  test('Given the capture name A.desktop.2560.light.png, '
      'when it is read, '
      'then it is option a on the desktop, 2560 wide, in the light theme.', () {
    final capture = Capture.of('A.desktop.2560.light.png')!;

    expect(
      (capture.option, capture.state, capture.width, capture.theme),
      ('a', 'desktop', 2560, 'light'),
    );
  });

  test('Given the capture name 12.results.420.dark.png, '
      'when it is read, '
      'then it is option 12.', () {
    expect(Capture.of('12.results.420.dark.png')?.option, '12');
  });

  test('Given a file named notes.png beside the captures, '
      'when it is read as a capture, '
      'then it is none.', () {
    expect(Capture.of('notes.png'), isNull);
  });

  test('Given a capture name whose width starts with 0, '
      'when it is read, '
      'then it is none.', () {
    expect(Capture.of('a.desktop.0420.light.png'), isNull);
  });

  test('Given a commit sha of 40 hex digits, '
      'when its row shortens it, '
      'then it keeps its first 7.', () {
    expect(
      const DecisionCommit('9c41e2a5d0b6f3e1a7c2d9b4e8f1a3c5d7e9b2f4').short,
      '9c41e2a',
    );
  });

  test('Given a commit sha of 7 hex digits, '
      'when its row shortens it, '
      'then it is kept whole.', () {
    expect(const DecisionCommit('9c41e2a').short, '9c41e2a');
  });

  test("Given P8 waiting for Design pages' agent, "
      "when Design pages' dot asks whether a decision waits on its agent, "
      'then one does.', () {
    expect(waitsIn({const ChatId(3)}, [decisionOn('shell')]), isTrue);
  });

  test("Given P8, Design pages' agent going on with A meanwhile, "
      "when Design pages' dot asks whether a decision waits on its agent, "
      'then none does.', () {
    final goesOn = decisionOn(
      'shell',
    ).copyWith(state: DecisionState.notBlocking, goesOnWith: 'A');

    expect(waitsIn({const ChatId(3)}, [goesOn]), isFalse);
  });

  test("Given P8 waiting for Design pages' agent, "
      "when another chat's dot asks whether a decision waits on its agent, "
      'then none does.', () {
    expect(waitsIn({const ChatId(4)}, [decisionOn('shell')]), isFalse);
  });

  test(
    "Given P8's thread with your note on A, its patch, the agent's reply, your answer of A, its settle and a commit linked, "
    'when its heading counts the talk, '
    'then it counts the note, the reply and the answer.',
    () {
      final at = DateTime(2026, 11, 6, 14, 36);
      final view = viewWith([
        DecisionEntry(kind: DecisionEntryKind.note, at: at, pin: 'A'),
        DecisionEntry(kind: DecisionEntryKind.patch, at: at, block: 'A'),
        DecisionEntry(kind: DecisionEntryKind.reply, at: at),
        DecisionEntry(
          kind: DecisionEntryKind.answer,
          at: at,
          options: const ['A'],
        ),
        DecisionEntry(
          kind: DecisionEntryKind.settle,
          at: at,
          options: const ['A'],
        ),
        DecisionEntry(kind: DecisionEntryKind.link, at: at),
      ]);

      final talk = view.talk;

      expect(talk, 3);
    },
  );

  test(
    "Given P8's notes on A, on A's capture a.desktop.2560.light.png, on B and on the question, and your answer of A, "
    "when A's notes are counted, "
    'then they are the one on A and the one on its capture.',
    () {
      final at = DateTime(2026, 11, 6, 14, 36);
      final view = viewWith([
        DecisionEntry(kind: DecisionEntryKind.note, at: at, pin: 'A'),
        DecisionEntry(
          kind: DecisionEntryKind.note,
          at: at,
          pin: 'a.desktop.2560.light.png',
        ),
        DecisionEntry(kind: DecisionEntryKind.note, at: at, pin: 'B'),
        DecisionEntry(kind: DecisionEntryKind.note, at: at, pin: 'q'),
        DecisionEntry(
          kind: DecisionEntryKind.answer,
          at: at,
          options: const ['A'],
        ),
      ]);

      final notes = view.notesOn(view.options.first);

      expect(notes, 2);
    },
  );
}

/// P8's v1, its options A and B, with [thread].
DecisionView viewWith(List<DecisionEntry> thread) => DecisionView(
  version: 1,
  blocks: const [
    DecisionBlock(id: 'q', text: "Where does the live app's window go?"),
    DecisionBlock(id: 'A', title: 'Docked, with Pop out'),
    DecisionBlock(id: 'B', title: 'Always its own window'),
  ],
  thread: thread,
);
