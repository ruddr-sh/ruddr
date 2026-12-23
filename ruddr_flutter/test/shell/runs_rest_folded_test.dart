import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/chat_thread.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/team.dart' show TeamButton;

import '../phone/kept_views_test.dart' show openFromHome;
import '../phone/opens_from_memory_test.dart' show backHome, startOnHome;
import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/kept_chats.dart';
import '../support/long_turn.dart' show inThread;
import '../support/motion.dart';
import '../support/phone.dart' show setWindowSize;
import '../support/keys.dart' show findTip;
import 'chat_fill_test.dart'
    show callLine, holdRead, tallWindow, tenCallsThread;
import 'live_line_test.dart' show clickLiveLine, inRun;
import 'opens_from_memory_test.dart' show openFromRow, startOnSearch;
import 'team_test.dart' show rowOf, stripRowOf;
import 'thread_view_test.dart' show bash;

// A396: every run rests folded as you open a chat, whatever was opened of
// it before, its view kept as it stood (A131) or drawn anew; and a run whose
// last line is a rest, as a thread line dated among its lines leaves the
// run before it, rests in the rest's last line.

/// The coordinator's fill of the run of ten calls, [thread], as the server
/// holds it once a thread was started from call 3 after it: your "Go on.",
/// the run's first six calls as a rest read back with cursor 11, the
/// thread's line, then call-7 to call-10 and "Done.".
FilledChats coordinatorWithThreadLine(List<ThreadItem> thread) {
  final backend =
      FilledChats(
          chats: [ChatState.search, quietCoordinator],
          threads: {quietCoordinator.id: thread},
          turnSize: 2,
          pageSize: 40,
        )
        ..fills[quietCoordinator.id] = ThreadPage(
          items: [
            thread.first,
            RunRest(
              id: 'rest:call-1',
              at: thread[1].at,
              count: 6,
              firstId: 'call-1',
              runId: 'call-1',
              runAt: 0,
              wholeAt: '11',
              lead: const PageLead(yours: true, turnEnded: false),
            ),
            ThreadLine(
              id: 'thread:1',
              at: thread[3].at,
              thread: const ChatThreadId(1),
            ),
            ...thread.sublist(7, 12),
          ],
          lead: const PageLead(yours: true, turnEnded: true),
        );
  backend.tellThread(
    ChatThread(
      id: const ChatThreadId(1),
      chat: quietCoordinator.id,
      number: 1,
      topic: 'Is part 3 needed?',
      openedAt: thread[3].at,
      fromAt: thread[3].at,
      replies: 4,
      lastAt: thread[3].at,
      resolvedAt: thread[4].at,
    ),
  );
  return backend;
}

/// The coordinator's fill of the run of ten calls, [thread], with your note
/// "Keep the parser simple." on decision 24 after call 4, as the server
/// holds it once a thread was started from call 6 after it: your "Go on.",
/// calls 1 to 4 as a rest read back with cursor 5, the note, calls 5 and 6
/// as a rest read back with cursor 9, the thread's line, then call-7 to
/// call-10 and "Done.".
FilledChats coordinatorWithNoteBetweenRests(List<ThreadItem> thread) {
  final noteAt = thread[4].at.add(const Duration(seconds: 30));
  final note = DecisionLine(
    id: 'decision:24:n1',
    at: noteAt,
    decision: const DecisionId(24),
    entry: DecisionEntry(
      id: 'n1',
      kind: DecisionEntryKind.note,
      at: noteAt,
      text: 'Keep the parser simple.',
    ),
  );
  final threadAt = thread[6].at.add(const Duration(seconds: 30));
  final line = ThreadLine(
    id: 'thread:1',
    at: threadAt,
    thread: const ChatThreadId(1),
  );
  final backend =
      FilledChats(
          chats: [ChatState.search, quietCoordinator],
          threads: {
            quietCoordinator.id: [
              ...thread.take(5),
              note,
              thread[5],
              thread[6],
              line,
              ...thread.skip(7),
            ],
          },
          turnSize: 2,
          pageSize: 40,
        )
        ..fills[quietCoordinator.id] = ThreadPage(
          items: [
            thread.first,
            RunRest(
              id: 'rest:call-1',
              at: thread[1].at,
              count: 4,
              firstId: 'call-1',
              runId: 'call-1',
              runAt: 0,
              wholeAt: '5',
              lead: const PageLead(yours: true, turnEnded: false),
            ),
            note,
            RunRest(
              id: 'rest:call-5',
              at: thread[5].at,
              count: 2,
              firstId: 'call-5',
              runId: 'call-1',
              runAt: 4,
              wholeAt: '9',
              lead: const PageLead(yours: true, turnEnded: false),
            ),
            line,
            ...thread.sublist(7, 12),
          ],
          lead: const PageLead(yours: true, turnEnded: true),
        );
  backend.tellThread(
    ChatThread(
      id: const ChatThreadId(1),
      chat: quietCoordinator.id,
      number: 1,
      topic: 'Is part 6 needed?',
      openedAt: threadAt,
      fromAt: threadAt,
      replies: 1,
      lastAt: threadAt,
    ),
  );
  return backend;
}

/// Your note on decision 24, wherever its run draws it.
Finder get noteLine => inThread('Keep the parser simple.');

/// Which of the run's ten calls show, by how many of each.
List<int> callsShown() => [
  for (var n = 1; n <= 10; n++) callLine(n).evaluate().length,
];

/// The thread's line, by its topic.
Finder get threadLine => inThread('Is part 3 needed?');

/// How far your "Go on." stands above call 10: the room the run before the
/// thread line takes, with the thread line's.
double goOnAboveCall10(WidgetTester tester) =>
    tester.getRect(callLine(10)).top - tester.getRect(inThread('Go on.')).top;

/// Search idle after a run of five calls, the first "List the team's
/// agents", the last "Ask the reviewer to compare A and B".
FakeBackend searchAfterFiveCalls() => FakeBackend(
  chats: ChatState.chats,
  threads: {ChatState.search.id: ChatState.searchThread},
);

/// How many of Search's five calls show in its run.
List<int> searchCallsShown() => [
  for (final call in [
    "List the team's agents",
    'Start a prototyper in its own worktree',
    'Brief the prototyper on the empty state',
    'Start a reviewer',
    'Ask the reviewer to compare A and B',
  ])
    inThread(call).evaluate().length,
];

/// Design pages at work, its run of four calls ending the thread, under
/// the line of what its agent does now.
FakeBackend designPagesAtWork() => FakeBackend(
  chats: ChatState.chats,
  threads: {
    ChatState.designPages.id: [
      YourMessage(
        id: 'ask',
        at: DateTime(2026, 11, 6, 14, 10),
        text: 'Draw the Projects view.',
      ),
      bash('ls', 'cmdr agent ls'),
      bash('start', 'cmdr agent start prototyper'),
      bash('send', 'cmdr agent send prototyper'),
      bash('status', 'cmdr agent status prototyper'),
    ],
  },
);

/// How many of Design pages' four calls show in its run.
List<int> designCallsShown() => [
  for (final call in [
    'cmdr agent ls',
    'cmdr agent start prototyper',
    'cmdr agent send prototyper',
    'cmdr agent status prototyper',
  ])
    inRun(call).evaluate().length,
];

void main() {
  group(
    'Given the coordinator whose fill holds your "Go on.", the first six of its run of ten calls as a rest, '
    'and after it the line of a thread started from call 3, and call-7 to call-10 after that, given the window,',
    () {
      late FilledChats backend;

      setUp(() => backend = coordinatorWithThreadLine(tenCallsThread()));

      testWidgets(
        'when it is opened, '
        'then the run before the thread line rests on call 6 and the one after it on call 10, no other call showing (A396).',
        (tester) async {
          setWindowSize(tester, tallWindow);
          await startOnSearch(tester, backend);

          await openFromRow(tester, quietCoordinator.id);

          expect(callsShown(), [0, 0, 0, 0, 0, 1, 0, 0, 0, 1]);
        },
      );

      testWidgets('when it is opened, '
          'then the thread line stands between call 6 and call 10 (A396).', (
        tester,
      ) async {
        setWindowSize(tester, tallWindow);
        await startOnSearch(tester, backend);

        await openFromRow(tester, quietCoordinator.id);

        expect(
          [
            tester.getRect(callLine(6)).bottom <=
                tester.getRect(threadLine).top,
            tester.getRect(threadLine).bottom <=
                tester.getRect(callLine(10)).top,
          ],
          [true, true],
        );
      });

      testWidgets(
        'when it is opened, Search is opened and it is opened again, '
        'then the run before the thread line rests on call 6 and the one after it on call 10, no other call showing (A396).',
        (tester) async {
          setWindowSize(tester, tallWindow);
          await startOnSearch(tester, backend);
          await openFromRow(tester, quietCoordinator.id);

          await openFromRow(tester, ChatState.search.id);
          await openFromRow(tester, quietCoordinator.id);

          expect(callsShown(), [0, 0, 0, 0, 0, 1, 0, 0, 0, 1]);
        },
      );

      testWidgets(
        'when the app starts again and it is opened, '
        'then the run before the thread line rests on call 6 and the one after it on call 10, no other call showing (A396).',
        (tester) async {
          setWindowSize(tester, tallWindow);
          await startOnSearch(tester, backend);
          await openFromRow(tester, quietCoordinator.id);

          await tester.pumpWidget(const SizedBox.shrink());
          await startOnSearch(tester, backend);
          await openFromRow(tester, quietCoordinator.id);

          expect(callsShown(), [0, 0, 0, 0, 0, 1, 0, 0, 0, 1]);
        },
      );

      testWidgets(
        'when it is opened while the rest is read, and the rest comes, '
        'then your "Go on." stands as far above call 10 as it stood while the rest was read (A396).',
        (tester) async {
          setWindowSize(tester, tallWindow);
          await startOnSearch(tester, backend);
          final read = holdRead(backend, quietCoordinator.id);
          await openFromRow(tester, quietCoordinator.id);
          final reading = goOnAboveCall10(tester);

          read.complete();
          await settle(tester);
          final came = goOnAboveCall10(tester);

          expect(came, reading);
        },
      );

      testWidgets(
        'when it is opened and the run before the thread line is clicked, '
        'then it opens to calls 3 to 6, its ⋯ above them for the other two (A396).',
        (tester) async {
          setWindowSize(tester, tallWindow);
          await startOnSearch(tester, backend);
          await openFromRow(tester, quietCoordinator.id);

          await tester.tap(callLine(6));
          await settle(tester);

          expect(
            [...callsShown(), find.text('2 more').evaluate().length],
            [0, 0, 1, 1, 1, 1, 0, 0, 0, 1, 1],
          );
        },
      );
    },
  );

  group(
    'Given the coordinator whose fill holds your "Go on.", the first six of its run of ten calls as a rest, '
    'and after it the line of a thread started from call 3, and call-7 to call-10 after that, on the phone,',
    () {
      late FilledChats backend;

      setUp(() => backend = coordinatorWithThreadLine(tenCallsThread()));

      testWidgets(
        'when it is opened from Home, '
        'then the run before the thread line rests on call 6 and the one after it on call 10, no other call showing (A396).',
        (tester) async {
          await startOnHome(tester, backend);

          await openFromHome(tester, quietCoordinator.id);

          expect(callsShown(), [0, 0, 0, 0, 0, 1, 0, 0, 0, 1]);
        },
      );

      testWidgets(
        'when it is opened from Home, Back takes you Home, and Search and then it are opened again, '
        'then the run before the thread line rests on call 6 and the one after it on call 10, no other call showing (A396).',
        (tester) async {
          await startOnHome(tester, backend);
          await openFromHome(tester, quietCoordinator.id);

          await backHome(tester);
          await openFromHome(tester, ChatState.search.id);
          await backHome(tester);
          await openFromHome(tester, quietCoordinator.id);

          expect(callsShown(), [0, 0, 0, 0, 0, 1, 0, 0, 0, 1]);
        },
      );
    },
  );

  group('Given Search idle after a run of five calls, given the window,', () {
    late FakeBackend backend;

    setUp(() => backend = searchAfterFiveCalls());

    testWidgets(
      'when its run is opened by its last line and all of it by its ⋯, Retry fix is opened and Search again, '
      'then its run, which showed its five calls, rests on its last line (A396).',
      (tester) async {
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.search.id);
        await tester.tap(inThread('Ask the reviewer to compare A and B'));
        await settle(tester);
        await tester.tap(findTip('Show the rest'));
        await settle(tester);
        final opened = searchCallsShown();

        await showChat(tester, ChatState.retryFix.id);
        await showChat(tester, ChatState.search.id);
        final back = searchCallsShown();

        expect(
          {'opened': opened, 'back': back},
          {
            'opened': [1, 1, 1, 1, 1],
            'back': [0, 0, 0, 0, 1],
          },
        );
      },
    );

    testWidgets(
      'when its run is opened by its last line, the app starts again and Search is opened, '
      'then its run, which showed its last four calls, rests on its last line (A396).',
      (tester) async {
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.search.id);
        await tester.tap(inThread('Ask the reviewer to compare A and B'));
        await settle(tester);
        final opened = searchCallsShown();

        await tester.pumpWidget(const SizedBox.shrink());
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.search.id);
        final back = searchCallsShown();

        expect(
          {'opened': opened, 'back': back},
          {
            'opened': [0, 1, 1, 1, 1],
            'back': [0, 0, 0, 0, 1],
          },
        );
      },
    );
  });

  group('Given Search idle after a run of five calls, on the phone,', () {
    late FakeBackend backend;

    setUp(() => backend = searchAfterFiveCalls());

    testWidgets(
      'when its run is opened by its last line and all of it by its ⋯, Back takes you Home, and Retry fix and then Search are opened, '
      'then its run, which showed its five calls, rests on its last line (A396).',
      (tester) async {
        await startOnHome(tester, backend);
        await openFromHome(tester, ChatState.search.id);
        await tester.tap(inThread('Ask the reviewer to compare A and B'));
        await settle(tester);
        await tester.tap(findTip('Show the rest'));
        await settle(tester);
        final opened = searchCallsShown();

        await backHome(tester);
        await openFromHome(tester, ChatState.retryFix.id);
        await backHome(tester);
        await openFromHome(tester, ChatState.search.id);
        final back = searchCallsShown();

        expect(
          {'opened': opened, 'back': back},
          {
            'opened': [1, 1, 1, 1, 1],
            'back': [0, 0, 0, 0, 1],
          },
        );
      },
    );

    testWidgets(
      'when its run is opened by its last line, the app starts again and Search is opened from Home, '
      'then its run, which showed its last four calls, rests on its last line (A396).',
      (tester) async {
        await startOnHome(tester, backend);
        await openFromHome(tester, ChatState.search.id);
        await tester.tap(inThread('Ask the reviewer to compare A and B'));
        await settle(tester);
        final opened = searchCallsShown();

        await tester.pumpWidget(const SizedBox.shrink());
        await startOnHome(tester, backend);
        await openFromHome(tester, ChatState.search.id);
        final back = searchCallsShown();

        expect(
          {'opened': opened, 'back': back},
          {
            'opened': [0, 1, 1, 1, 1],
            'back': [0, 0, 0, 0, 1],
          },
        );
      },
    );
  });

  group(
    'Given Design pages at work, its run of four calls ending the thread over the line of what its agent does now, given the window,',
    () {
      late FakeBackend backend;

      setUp(() => backend = designPagesAtWork());

      testWidgets(
        'when its run is opened by the line of what its agent does now, Search is opened and Design pages again, '
        'then its run, which showed its four calls, lies folded into that line (A396).',
        (tester) async {
          await pumpApp(tester, backend: backend);
          await showChat(tester, ChatState.designPages.id);
          await clickLiveLine(tester);
          final opened = designCallsShown();

          await showChat(tester, ChatState.search.id);
          await showChat(tester, ChatState.designPages.id);
          final back = designCallsShown();

          expect(
            {'opened': opened, 'back': back},
            {
              'opened': [1, 1, 1, 1],
              'back': [0, 0, 0, 0],
            },
          );
        },
      );

      testWidgets(
        'when its run is opened by the line of what its agent does now, Search is opened, and Design pages\' row is clicked, '
        'then none of the four calls its run showed shows while the chat fades in (A396).',
        (tester) async {
          await pumpApp(tester, backend: backend);
          await showChat(tester, ChatState.designPages.id);
          await clickLiveLine(tester);
          final opened = designCallsShown();
          await showChat(tester, ChatState.search.id);

          await tester.tap(rowOf(ChatState.designPages.id));
          await tester.pump();
          await tester.pump(midMotion);
          final fadingIn = designCallsShown();
          await settle(tester);

          expect(
            {'opened': opened, 'fadingIn': fadingIn},
            {
              'opened': [1, 1, 1, 1],
              'fadingIn': [0, 0, 0, 0],
            },
          );
        },
      );
    },
  );

  group(
    'Given Design pages at work, its run of four calls ending the thread over the line of what its agent does now, on the phone,',
    () {
      late FakeBackend backend;

      setUp(() => backend = designPagesAtWork());

      testWidgets(
        'when its run is opened by the line of what its agent does now, Back takes you Home, and Search and then Design pages are opened, '
        'then its run, which showed its four calls, lies folded into that line (A396).',
        (tester) async {
          await startOnHome(tester, backend);
          await openFromHome(tester, ChatState.designPages.id);
          await clickLiveLine(tester);
          final opened = designCallsShown();

          await backHome(tester);
          await openFromHome(tester, ChatState.search.id);
          await backHome(tester);
          await openFromHome(tester, ChatState.designPages.id);
          final back = designCallsShown();

          expect(
            {'opened': opened, 'back': back},
            {
              'opened': [1, 1, 1, 1],
              'back': [0, 0, 0, 0],
            },
          );
        },
      );

      testWidgets(
        'when its run is opened by the line of what its agent does now, Back takes you Home, and Design pages\' row is tapped, '
        'then none of the four calls its run showed shows while its chat slides in (A396).',
        (tester) async {
          await startOnHome(tester, backend);
          await openFromHome(tester, ChatState.designPages.id);
          await clickLiveLine(tester);
          final opened = designCallsShown();
          await backHome(tester);

          await tester.tap(rowOf(ChatState.designPages.id));
          await tester.pump();
          await tester.pump(midMotion);
          final slidingIn = designCallsShown();
          await settle(tester);

          expect(
            {'opened': opened, 'slidingIn': slidingIn},
            {
              'opened': [1, 1, 1, 1],
              'slidingIn': [0, 0, 0, 0],
            },
          );
        },
      );

      testWidgets(
        'when its run is opened by the line of what its agent does now and a call arrives, '
        'then it stays open, its last four calls showing (chat.md, *The live run opens too*).',
        (tester) async {
          await startOnHome(tester, backend);
          await openFromHome(tester, ChatState.designPages.id);
          await clickLiveLine(tester);

          backend.write(ChatState.designPages.id, [
            bash('capture', 'cmdr agent capture prototyper'),
          ]);
          await deliver(tester);
          await settle(tester);

          expect(
            [
              ...designCallsShown(),
              inRun('cmdr agent capture prototyper').evaluate().length,
            ],
            [0, 1, 1, 1, 1],
          );
        },
      );
    },
  );

  group(
    'Given the coordinator with its run of ten calls and its team member app-implementer, on the phone,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = FakeBackend(
          chats: [
            quietCoordinator.copyWith(
              members: [Member(chat: teamMember.id, name: teamMember.name)],
            ),
            teamMember,
          ],
          threads: {quietCoordinator.id: tenCallsThread()},
        ),
      );

      testWidgets(
        'when its run is opened by its last line, app-implementer is opened from its team sheet, and Back takes you to the coordinator, '
        'then its run, which showed calls 7 to 10, rests on call 10 (A396).',
        (tester) async {
          await startOnHome(tester, backend);
          await openFromHome(tester, quietCoordinator.id);
          await tester.tap(callLine(10));
          await settle(tester);
          final opened = callsShown();

          await tester.tap(find.byType(TeamButton));
          await settle(tester);
          await tester.tap(stripRowOf(teamMember.name));
          await settle(tester);
          await tester.binding.handlePopRoute();
          await settle(tester);
          final back = callsShown();

          expect(
            {'opened': opened, 'back': back},
            {
              'opened': [0, 0, 0, 0, 0, 0, 1, 1, 1, 1],
              'back': [0, 0, 0, 0, 0, 0, 0, 0, 0, 1],
            },
          );
        },
      );
    },
  );

  group(
    'Given the coordinator whose fill holds your "Go on.", calls 1 to 4 of its run of ten calls as a rest, your note on a decision, and calls 5 and 6 as a rest, '
    'and after them the line of a thread started from call 6, and call-7 to call-10 after that, given the window,',
    () {
      late FilledChats backend;

      setUp(() => backend = coordinatorWithNoteBetweenRests(tenCallsThread()));

      testWidgets(
        'when it is opened and the run before the thread line is clicked, '
        'then it opens to call 4, your note, and calls 5 and 6, its ⋯ above them for the other three (A396).',
        (tester) async {
          setWindowSize(tester, tallWindow);
          await startOnSearch(tester, backend);
          await openFromRow(tester, quietCoordinator.id);

          await tester.tap(callLine(6));
          await settle(tester);

          expect(
            [
              ...callsShown(),
              noteLine.evaluate().length,
              find.text('3 more').evaluate().length,
            ],
            [0, 0, 0, 1, 1, 1, 0, 0, 0, 1, 1, 1],
          );
        },
      );

      testWidgets(
        'when it is opened, the run before the thread line is clicked and its ⋯ is clicked, '
        'then calls 1 to 6 and your note show (A396).',
        (tester) async {
          setWindowSize(tester, tallWindow);
          await startOnSearch(tester, backend);
          await openFromRow(tester, quietCoordinator.id);
          await tester.tap(callLine(6));
          await settle(tester);

          await tester.tap(findTip('Show the rest'));
          await settle(tester);

          expect(
            [...callsShown(), noteLine.evaluate().length],
            [1, 1, 1, 1, 1, 1, 0, 0, 0, 1, 1],
          );
        },
      );
    },
  );
}
