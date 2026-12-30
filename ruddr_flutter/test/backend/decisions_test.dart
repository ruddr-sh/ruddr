import 'dart:typed_data';
import 'dart:ui' show Size;

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/project.dart';

import '../support/fake_api.dart';
import '../support/heard.dart';
import 'server_backend_test.dart' show backendOver;

/// Shell P8's row as the server lists it: Design pages' decision, opened
/// at 17:31 UTC and waiting, unless [state] says otherwise.
wire.Decision p8Row({
  wire.DecisionState state = wire.DecisionState.waiting,
  int latestVersion = 1,
}) => wire.Decision(
  id: 8,
  projectId: 3,
  topic: 'shell',
  code: 'p8',
  chatId: 3,
  state: state,
  kind: wire.DecisionKind.one,
  latestVersion: latestVersion,
  folder: 'decisions/3/shell/p8',
  openedAt: DateTime.utc(2026, 11, 6, 17, 31),
);

/// Prototypes P3's row: Brief's decision of several choices, waiting.
wire.Decision p3Row({wire.DecisionState state = wire.DecisionState.waiting}) =>
    wire.Decision(
      id: 3,
      projectId: 3,
      topic: 'prototypes',
      code: 'p3',
      chatId: 9,
      state: state,
      kind: wire.DecisionKind.several,
      latestVersion: 1,
      folder: 'decisions/3/prototypes/p3',
      openedAt: DateTime.utc(2026, 11, 6, 13, 24),
    );

/// Shell P17's row: Design pages goes on with A.
wire.Decision p17Row() => wire.Decision(
  id: 17,
  projectId: 3,
  topic: 'shell',
  code: 'p17',
  chatId: 3,
  state: wire.DecisionState.notBlocking,
  kind: wire.DecisionKind.one,
  latestVersion: 1,
  goesOnWith: 'A',
  folder: 'decisions/3/shell/p17',
  openedAt: DateTime.utc(2026, 11, 6, 17, 40),
);

/// Shell P8's row as a server with S46 lists it once built: its question,
/// recommending A, settled on A at 17:44 UTC, and two commits linked, the
/// last at 17:52.
wire.Decision p8BuiltRow() => p8Row(state: wire.DecisionState.built).copyWith(
  question: "Where does the live app's window go?",
  recommended: [wire.TitledOption(id: 'A', title: 'Docked, with Pop out')],
  chosen: [wire.TitledOption(id: 'A', title: 'Docked, with Pop out')],
  commits: 2,
  settledAt: DateTime.utc(2026, 11, 6, 17, 44),
  linkedAt: DateTime.utc(2026, 11, 6, 17, 52),
);

/// Shell P17's row as a server with S46 lists it: going on with A, by its
/// title.
wire.Decision p17TitledRow() => p17Row().copyWith(
  question: 'Where do threads open?',
  goesOnTitle: 'Inline',
);

/// Claude's login's check, under Not blocking in Design pages' chat, which
/// the PC's clock says is for Jan 5: its login ends [endsAt].
wire.Decision loginRow({required DateTime endsAt}) => wire.Decision(
  id: 40,
  projectId: 3,
  topic: 'login',
  code: 'c1',
  chatId: 3,
  state: wire.DecisionState.notBlocking,
  kind: wire.DecisionKind.check,
  latestVersion: 1,
  folder: 'decisions/3/login/c1',
  openedAt: DateTime.utc(2027, 1, 3, 12),
  question: 'Log Claude in before Jan 5',
  day: wire.SaidDay(said: 'Jan 5', at: endsAt),
);

/// The decisions' snapshot of [rows].
wire.DecisionEvent decisionsOf(List<wire.Decision> rows) =>
    wire.DecisionEvent(kind: wire.DecisionEventKind.snapshot, decisions: rows);

/// [row], changed or new.
wire.DecisionEvent changedTo(wire.Decision row) =>
    wire.DecisionEvent(kind: wire.DecisionEventKind.changed, decision: row);

/// P8's v1 as decisions.get gives it: its blocks, its context reading
/// [context], two captures and your note on A, with [code], the lines the
/// server read of its code references, and [commits], those linked to it,
/// from a server that carries them; each option drawn at the state of its
/// page [addresses] gives it, by its letter, as a server since S181 gives
/// them.
wire.DecisionViewEvent p8Snapshot({
  String context = '',
  List<wire.DecisionCode>? code,
  List<wire.DecisionCommit>? commits,
  Map<String, String> addresses = const {},
}) => wire.DecisionViewEvent(
  kind: wire.DecisionViewEventKind.snapshot,
  version: wire.DecisionVersion(
    decisionId: 8,
    version: 1,
    code: code,
    commits: commits,
    blocks: [
      wire.DecisionBlock(
        id: 'q',
        text: "Where does the live app's window go?",
        recommended: false,
      ),
      wire.DecisionBlock(id: 'ctx', text: context, recommended: false),
      wire.DecisionBlock(
        id: 'A',
        title: 'Docked, with Pop out',
        text: 'In the side panel, scaled to fit.',
        recommended: true,
        address: addresses['A'],
      ),
      wire.DecisionBlock(
        id: 'B',
        title: 'Always its own window',
        text: 'Real size every time.',
        recommended: false,
        address: addresses['B'],
      ),
    ],
    captures: ['a.phone.2560.light.png', 'b.phone.2560.light.png'],
    captureSizes: [
      wire.CaptureSize(
        name: 'a.phone.2560.light.png',
        width: 780,
        height: 1976,
      ),
    ],
  ),
  thread: [p8Note()],
);

/// The commit that built P8's A, as the repository has it: written at
/// 17:50 UTC.
wire.DecisionCommit dockCommit() => wire.DecisionCommit(
  sha: '4f2a9c1e7b3d5f8a0c6e2b4d9f1a3c5e7b9d0f2a',
  subject: 'Dock the live app in the side panel',
  at: DateTime.utc(2026, 11, 6, 17, 50),
);

/// The commit that tested it, which the repository doesn't hold.
wire.DecisionCommit testsCommit() =>
    wire.DecisionCommit(sha: '8b1d3f5a7c9e2b4d6f8a0c1e3b5d7f9a2c4e6b8d');

/// Your note on P8's A, at 17:36 UTC.
wire.DecisionEntry p8Note() => wire.DecisionEntry(
  id: 'n1',
  kind: wire.DecisionEntryKind.note,
  at: DateTime.utc(2026, 11, 6, 17, 36),
  pin: 'A',
  version: 1,
  text: 'Pop-out or the expand button that we have already added',
);

void main() {
  group('Given the server listing P3 and P8, in the order they were opened,', () {
    late FakeApi api;
    late Heard<List<Decision>> lists;

    setUp(() {
      api = FakeApi();
      lists = Heard(backendOver(api).watchDecisions());
    });

    test('when their snapshot comes, '
        'then the app lists both, P3 first.', () async {
      api.decisionLists.last.add(decisionsOf([p3Row(), p8Row()]));
      final listed = await lists.next;

      expect([for (final decision in listed) decision.code], ['p3', 'p8']);
    });

    test(
      'when their snapshot comes, '
      'then P8 is as its row has it: in kestrel, from Design pages, waiting, of one option, at v1, opened at 17:31 UTC.',
      () async {
        api.decisionLists.last.add(decisionsOf([p3Row(), p8Row()]));
        final listed = await lists.next;

        expect(
          listed.last,
          Decision(
            id: const DecisionId(8),
            project: const ProjectId(3),
            topic: 'shell',
            code: 'p8',
            chat: const ChatId(3),
            state: DecisionState.waiting,
            kind: DecisionKind.one,
            latestVersion: 1,
            openedAt: DateTime.utc(2026, 11, 6, 17, 31),
          ),
        );
      },
    );

    test('when P3 is settled after their snapshot, '
        'then P3 keeps its place, first, settled.', () async {
      api.decisionLists.last.add(decisionsOf([p3Row(), p8Row()]));
      await lists.next;
      api.decisionLists.last.add(
        changedTo(p3Row(state: wire.DecisionState.settled)),
      );
      final listed = await lists.next;

      expect(
        [for (final decision in listed) (decision.code, decision.state)],
        [('p3', DecisionState.settled), ('p8', DecisionState.waiting)],
      );
    });

    test('when P17 opens after their snapshot, '
        'then it is listed last, going on with A.', () async {
      api.decisionLists.last.add(decisionsOf([p3Row(), p8Row()]));
      await lists.next;
      api.decisionLists.last.add(changedTo(p17Row()));
      final listed = await lists.next;

      expect(
        [for (final decision in listed) (decision.code, decision.goesOnWith)],
        [('p3', null), ('p8', null), ('p17', 'A')],
      );
    });

    test('when P8 changes to a state the app does not know, '
        'then it is no longer listed.', () async {
      api.decisionLists.last.add(decisionsOf([p3Row(), p8Row()]));
      await lists.next;
      api.decisionLists.last.add(
        changedTo(p8Row(state: wire.DecisionState.unknown)),
      );
      final listed = await lists.next;

      expect([for (final decision in listed) decision.code], ['p3']);
    });

    test('when the connection drops and the server lists P8 alone again, '
        'then the app lists P8 alone.', () async {
      api.decisionLists.last.add(decisionsOf([p3Row(), p8Row()]));
      await lists.next;
      final opened = api.decisionsOpened;
      await api.close();
      await opened;
      api.decisionLists.last.add(decisionsOf([p8Row()]));
      final listed = await lists.next;

      expect([for (final decision in listed) decision.code], ['p8']);
    });
  });

  group(
    'Given a PC whose clock says that Claude\'s login ends on Jan 5, and its check open on it,',
    () {
      late FakeApi api;
      late Heard<List<Decision>> lists;
      late Heard<DecisionView> views;

      setUp(() {
        api = FakeApi();
        lists = Heard(backendOver(api).watchDecisions());
        views = Heard(backendOver(api).watchDecision(const DecisionId(40)));
      });

      test(
        'when it reaches a phone two hours east, where the login ends at 00:30 on Jan 6, '
        'then the check reads "Log Claude in before Jan 6" (S846).',
        () async {
          api.decisionLists.last.add(
            decisionsOf([loginRow(endsAt: DateTime(2027, 1, 6, 0, 30))]),
          );
          final listed = await lists.next;

          expect(listed.single.question, 'Log Claude in before Jan 6');
        },
      );

      test('when it reaches an app where the login ends at 22:30 on Jan 5 too, '
          'then the check reads as the PC says it (S846).', () async {
        api.decisionLists.last.add(
          decisionsOf([loginRow(endsAt: DateTime(2027, 1, 5, 22, 30))]),
        );
        final listed = await lists.next;

        expect(listed.single.question, 'Log Claude in before Jan 5');
      });

      test('when you open it on that phone, '
          'then its question and its words name Jan 6 (S846).', () async {
        api.decisionViews[40]!.last.add(
          wire.DecisionViewEvent(
            kind: wire.DecisionViewEventKind.snapshot,
            version: wire.DecisionVersion(
              decisionId: 40,
              version: 1,
              day: wire.SaidDay(said: 'Jan 5', at: DateTime(2027, 1, 6, 0, 30)),
              blocks: [
                wire.DecisionBlock(
                  id: 'q',
                  text: 'Log Claude in before Jan 5',
                  recommended: false,
                ),
                wire.DecisionBlock(
                  id: 'ctx',
                  text: "Claude's login runs out on Jan 5.",
                  recommended: false,
                ),
              ],
              captures: [],
            ),
            thread: [],
          ),
        );
        final view = await views.next;

        expect(
          (view.question, view.context),
          ('Log Claude in before Jan 6', "Claude's login runs out on Jan 6."),
        );
      });
    },
  );

  group("Given P8's stream from the server,", () {
    late FakeApi api;
    late Heard<DecisionView> views;

    setUp(() {
      api = FakeApi();
      views = Heard(backendOver(api).watchDecision(const DecisionId(8)));
    });

    test(
      'when its snapshot comes, '
      'then its view has its question, its options, its captures, with the size it tells, and its thread.',
      () async {
        api.decisionViews[8]!.last.add(p8Snapshot());
        final view = await views.next;

        expect(
          [
            view.question,
            [for (final option in view.options) option.title],
            view.captures,
            view.captureSizes,
            [for (final entry in view.thread) entry.text],
          ],
          [
            "Where does the live app's window go?",
            ['Docked, with Pop out', 'Always its own window'],
            ['a.phone.2560.light.png', 'b.phone.2560.light.png'],
            {'a.phone.2560.light.png': const Size(780, 1976)},
            ['Pop-out or the expand button that we have already added'],
          ],
        );
      },
    );

    test(
      'when its snapshot comes with the lines its code reference had, '
      'then its view has them for its context, from their first line.',
      () async {
        api.decisionViews[8]!.last.add(
          p8Snapshot(
            context: 'As the window notes say:\n\n[[docs/window.md:4-5]]',
            code: [
              wire.DecisionCode(
                block: 'ctx',
                reference: 'docs/window.md:4-5',
                firstLine: 4,
                lines: ['## Where it goes', 'Docked, until you pop it out.'],
              ),
            ],
          ),
        );
        final view = await views.next;

        expect(view.codeIn('ctx'), const [
          DecisionCode(
            block: 'ctx',
            reference: 'docs/window.md:4-5',
            firstLine: 4,
            lines: ['## Where it goes', 'Docked, until you pop it out.'],
          ),
        ]);
      },
    );

    test(
      'when its snapshot comes with two commits linked, '
      'then its view has them in the order they were linked, one with its subject and date, the other, which the repository lacks, with its sha alone.',
      () async {
        api.decisionViews[8]!.last.add(
          p8Snapshot(commits: [dockCommit(), testsCommit()]),
        );
        final view = await views.next;

        expect(view.commits, [
          DecisionCommit(
            '4f2a9c1e7b3d5f8a0c6e2b4d9f1a3c5e7b9d0f2a',
            subject: 'Dock the live app in the side panel',
            at: DateTime.utc(2026, 11, 6, 17, 50),
          ),
          const DecisionCommit('8b1d3f5a7c9e2b4d6f8a0c1e3b5d7f9a2c4e6b8d'),
        ]);
      },
    );

    test('when its snapshot comes with A drawn at #a-opta and B at #a-optb, '
        'then its options have those addresses.', () async {
      api.decisionViews[8]!.last.add(
        p8Snapshot(addresses: {'A': '#a-opta', 'B': '#a-optb'}),
      );
      final view = await views.next;

      expect(
        [for (final option in view.options) option.address],
        ['#a-opta', '#a-optb'],
      );
    });

    test(
      'when its snapshot comes from a server before S181, which gives no addresses, '
      'then its options have none.',
      () async {
        api.decisionViews[8]!.last.add(p8Snapshot());
        final view = await views.next;

        expect(
          [for (final option in view.options) option.address],
          [null, null],
        );
      },
    );

    test(
      'when its snapshot comes from a server that keeps no code lines or commits, '
      'then its view has none.',
      () async {
        api.decisionViews[8]!.last.add(p8Snapshot());
        final view = await views.next;

        expect((view.code.length, view.commits.length), (0, 0));
      },
    );

    test('when its agent links a commit after its snapshot, '
        'then its view has the commits linked now.', () async {
      api.decisionViews[8]!.last.add(p8Snapshot(commits: [dockCommit()]));
      await views.next;
      api.decisionViews[8]!.last.add(
        wire.DecisionViewEvent(
          kind: wire.DecisionViewEventKind.commits,
          commits: [dockCommit(), testsCommit()],
        ),
      );
      final view = await views.next;

      expect(
        [for (final commit in view.commits) commit.short],
        ['4f2a9c1', '8b1d3f5'],
      );
    });

    test('when its agent settles it after its snapshot, '
        'then its view ends its thread with the settle on A.', () async {
      api.decisionViews[8]!.last.add(p8Snapshot());
      await views.next;
      api.decisionViews[8]!.last.add(
        wire.DecisionViewEvent(
          kind: wire.DecisionViewEventKind.entry,
          entry: wire.DecisionEntry(
            kind: wire.DecisionEntryKind.settle,
            at: DateTime.utc(2026, 11, 6, 17, 44),
            options: ['A'],
          ),
        ),
      );
      final view = await views.next;

      expect(
        [view.thread.last.kind, view.thread.last.options],
        [
          DecisionEntryKind.settle,
          ['A'],
        ],
      );
    });

    test(
      'when its captures change after its snapshot, '
      'then its view has their names and sizes now, to be read once more.',
      () async {
        api.decisionViews[8]!.last.add(p8Snapshot());
        final first = await views.next;
        api.decisionViews[8]!.last.add(
          wire.DecisionViewEvent(
            kind: wire.DecisionViewEventKind.captures,
            captures: ['a.phone.2560.light.png'],
            captureSizes: [
              wire.CaptureSize(
                name: 'a.phone.2560.light.png',
                width: 2160,
                height: 1350,
              ),
            ],
          ),
        );
        final view = await views.next;

        expect(
          [view.captures, view.captureSizes, view.capturesRead],
          [
            ['a.phone.2560.light.png'],
            {'a.phone.2560.light.png': const Size(2160, 1350)},
            first.capturesRead + 1,
          ],
        );
      },
    );

    test('when an event of a kind the app does not know comes before a note, '
        "then the next view is the note's.", () async {
      api.decisionViews[8]!.last
        ..add(p8Snapshot())
        ..add(wire.DecisionViewEvent(kind: wire.DecisionViewEventKind.unknown))
        ..add(
          wire.DecisionViewEvent(
            kind: wire.DecisionViewEventKind.entry,
            entry: p8Note().copyWith(id: 'n2', text: 'And the phone?'),
          ),
        );
      await views.next;
      final view = await views.next;

      expect(view.thread.last.text, 'And the phone?');
    });

    test(
      'when the connection drops after its snapshot, '
      "then the server's next snapshot comes with its captures to be read once more.",
      () async {
        api.decisionViews[8]!.last.add(p8Snapshot());
        final first = await views.next;
        final opened = api.viewOpened;
        await api.close();
        await opened;
        api.decisionViews[8]!.last.add(p8Snapshot());
        final view = await views.next;

        expect(view.capturesRead, first.capturesRead + 1);
      },
    );
  });

  group(
    'Given the server listing P8, built, and P17, not blocking, as a server with S46 lists them,',
    () {
      late FakeApi api;
      late Heard<List<Decision>> lists;

      setUp(() {
        api = FakeApi();
        lists = Heard(backendOver(api).watchDecisions());
      });

      test(
        'when their snapshot comes, '
        'then P8 has its question, its recommendation, the option it was settled on, its two commits, and when it settled and last got commits.',
        () async {
          api.decisionLists.last.add(
            decisionsOf([p8BuiltRow(), p17TitledRow()]),
          );
          final listed = await lists.next;

          expect(
            [
              listed.first.question,
              listed.first.recommended,
              listed.first.chosen,
              listed.first.commits,
              listed.first.settledAt,
              listed.first.linkedAt,
            ],
            [
              "Where does the live app's window go?",
              const [TitledOption('A', 'Docked, with Pop out')],
              const [TitledOption('A', 'Docked, with Pop out')],
              2,
              DateTime.utc(2026, 11, 6, 17, 44),
              DateTime.utc(2026, 11, 6, 17, 52),
            ],
          );
        },
      );

      test('when their snapshot comes, '
          'then P17 goes on with A by its title.', () async {
        api.decisionLists.last.add(decisionsOf([p8BuiltRow(), p17TitledRow()]));
        final listed = await lists.next;

        expect(
          (listed.last.goesOnWith, listed.last.goesOnTitle),
          ('A', 'Inline'),
        );
      });
    },
  );

  test('Given P8 at v2 on the server, '
      'when the app watches its v1, '
      "then it asks the server's get for v1.", () {
    final api = FakeApi();

    backendOver(
      api,
    ).watchDecision(const DecisionId(8), version: 1).listen(null);

    expect(api.decisionVersionsAsked, [(8, 1)]);
  });

  group(
    "Given the server finding 'thread' in kestrel: P9 in its question, P5 in a reply, and P2 somewhere the app doesn't know,",
    () {
      late FakeApi api;

      setUp(() {
        api = FakeApi()
          ..searchResults[('thread', 3, null)] = [
            wire.DecisionMatch(
              decisionId: 9,
              where: wire.MatchedIn.question,
              line: 'Do notes get threads?',
            ),
            wire.DecisionMatch(
              decisionId: 5,
              where: wire.MatchedIn.reply,
              line: 'Each note opens its own thread.',
            ),
            wire.DecisionMatch(
              decisionId: 2,
              where: wire.MatchedIn.unknown,
              line: 'A thread per pin.',
            ),
          ];
      });

      test(
        "when the app finds 'thread' in kestrel, "
        "then it asks the server's search for 'thread' in kestrel.",
        () async {
          await backendOver(
            api,
          ).findDecisions('thread', project: const ProjectId(3));

          expect(api.calls.last, ['searchDecisions', 'thread', 3, null]);
        },
      );

      test(
        "when the app finds 'thread' in kestrel, "
        "then it has the three in the server's order, each where it matched and on what line, P2 with no place.",
        () async {
          final found = await backendOver(
            api,
          ).findDecisions('thread', project: const ProjectId(3));

          expect(found, const [
            DecisionMatch(
              decision: DecisionId(9),
              where: MatchedIn.question,
              line: 'Do notes get threads?',
            ),
            DecisionMatch(
              decision: DecisionId(5),
              where: MatchedIn.reply,
              line: 'Each note opens its own thread.',
            ),
            DecisionMatch(
              decision: DecisionId(2),
              where: null,
              line: 'A thread per pin.',
            ),
          ]);
        },
      );

      test("when the app finds 'thread' in every project, "
          "then it asks the server's search with no project.", () async {
        await backendOver(api).findDecisions('thread', project: null);

        expect(api.calls.last, ['searchDecisions', 'thread', null, null]);
      });

      test("when the app finds 'thread' in chat 7's Decisions, "
          "then it asks the server's search for 'thread' in chat 7.", () async {
        await backendOver(
          api,
        ).findDecisions('thread', project: null, chat: const ChatId(7));

        expect(api.calls.last, ['searchDecisions', 'thread', null, 7]);
      });
    },
  );

  test("Given P8's capture a.phone.2560.light.png on the server, "
      'when the app reads it, '
      'then it has its bytes.', () async {
    final api = FakeApi()
      ..captureFiles[(8, 'a.phone.2560.light.png')] = ByteData.sublistView(
        Uint8List.fromList([0x89, 0x50, 0x4E, 0x47]),
      );

    final bytes = await backendOver(
      api,
    ).capture(const DecisionId(8), 'a.phone.2560.light.png');

    expect(bytes, [0x89, 0x50, 0x4E, 0x47]);
  });
}
