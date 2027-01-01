import 'dart:async';

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/chat_map.dart';
import 'package:ruddr_flutter/src/model/chat_model.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/on_its_way.dart' show onItsWayAfter;
import 'package:ruddr_flutter/src/shell/thread_state.dart' show threadProvider;
import 'package:ruddr_flutter/src/widgets/room_above.dart';

import '../support/threads.dart' show historyFaceAtTop;
import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/kept_chats.dart';
import '../support/motion.dart';
import '../support/phone.dart' show setWindowSize;
import 'opens_from_memory_test.dart' show openFromRow, startOnSearch;
import 'thread_resync_test.dart' show idsIn, openThread;
import 'warm_chat_test.dart' show rowOf;

// A170: a chat opens with its newest page whole, its turn and the history
// above it that fills the view, with nothing read as it opens; a member's
// reads its own as it opens.

/// A desktop window 1600 px tall.
const tallWindow = Size(1400, 1600);

/// [chat]'s thread in sight's scroll: its top is its far end.
ScrollPosition threadScroll(WidgetTester tester, ChatId chat) => tester
    .state<ScrollableState>(
      find
          .descendant(of: keptThreadOf(chat), matching: find.byType(Scrollable))
          .first,
    )
    .position;

/// Whether [chat]'s thread in sight draws its view full: none of the room
/// it keeps above its lines while it has older history ([RoomAbove]) shows
/// in it, as it does above a thread its lines don't fill.
bool drawsItsViewFull(WidgetTester tester, ChatId chat) =>
    tester
        .renderObject<RenderSliver>(
          find.descendant(
            of: keptThreadOf(chat),
            matching: find.byType(RoomAbove, skipOffstage: false),
            skipOffstage: false,
          ),
        )
        .geometry!
        .paintExtent ==
    0;

/// Holds the server's next read of [chat]'s thread on [backend] until the
/// completer it gives completes, or the test ends: made in the test's own
/// zone, so that its completing runs as the tester pumps.
Completer<void> holdRead(FakeBackend backend, ChatId chat) {
  final held = Completer<void>();
  addTearDown(() {
    if (!held.isCompleted) held.complete();
  });
  backend.threadReadsWait[chat] = held.future;
  return held;
}

/// [thread]'s fill from item 20 to its last two, the fill [fillOf] reads
/// of it, but for its last reply, one of its own whose words are [reply]:
/// the fill the server reads for another key.
ThreadPage fillEnding(List<ThreadItem> thread, String reply) => ThreadPage(
  items: [
    ...thread.sublist(20, 59),
    AgentMessage(id: 'reply: $reply', at: thread[59].at, text: reply),
  ],
  before: '20',
  lead: const PageLead(yours: true, turnEnded: true),
);

/// Tells [chat]'s turn on [backend] again, as it stands, under [key], its
/// fill for that key [fill]: as when a view of another size connects
/// (A170).
void tellUnderKey(
  FilledChats backend,
  ChatId chat,
  String key,
  ThreadPage fill,
) {
  backend
    ..fillKeys[chat] = key
    ..fills[chat] = fill;
  backend.tellModels(ChatTurnMoved(chat, backend.turnOf(chat), fillKey: key));
}

/// How many lines of [chat]'s thread in sight hold [text].
int linesHolding(ChatId chat, String text) => find
    .descendant(
      of: keptThreadOf(chat),
      matching: find.textContaining(text, findRichText: true),
    )
    .evaluate()
    .length;

/// The top of the line of [chat]'s thread in sight that holds [text].
double lineTop(ChatId chat, WidgetTester tester, String text) => tester
    .getTopLeft(
      find.descendant(
        of: keptThreadOf(chat),
        matching: find.textContaining(text, findRichText: true),
      ),
    )
    .dy;

/// Your "Go on.", ten calls of Bash, "Check part 1." to "Check part 10.",
/// and the agent's "Done.", the eleven places of one run, then your
/// [runTheTests] and its call, the first of the next, stamped as the server
/// stamps them (S238): the thread of a chat whose fill holds the ten calls'
/// run as it shows open.
List<ThreadItem> tenCallsThread() {
  final at = ChatState.drawnAt.subtract(const Duration(minutes: 30));
  return [
    YourMessage(id: 'go', at: at, text: 'Go on.'),
    for (var n = 1; n <= 10; n++)
      ToolCall(
        id: 'call-$n',
        at: at.add(Duration(minutes: n)),
        runId: 'call-1',
        runAt: n - 1,
        name: 'Bash',
        summary: 'Check part $n.',
      ),
    AgentMessage(
      id: 'done',
      at: at.add(const Duration(minutes: 11)),
      runId: 'call-1',
      runAt: 10,
      text: 'Done.',
    ),
    YourMessage(
      id: 'run',
      at: at.add(const Duration(minutes: 12)),
      text: runTheTests,
    ),
    ToolCall(
      id: 'call-11',
      at: at.add(const Duration(minutes: 13)),
      runId: 'call-11',
      runAt: 0,
      name: 'Bash',
      summary: 'make test',
    ),
  ];
}

/// The line of call [n] of [tenCallsThread], wherever its run draws it.
Finder callLine(int n) =>
    find.textContaining('Check part $n.', findRichText: true);

void main() {
  group(
    'Given a quiet coordinator whose turn is your "$runTheTests" and one call, its model holding the twenty turns of yours above it that fill the view, read with cursor 20, in a window 1600 px tall,',
    () {
      late FilledChats backend;

      setUp(() {
        final thread = quietThread('Coordinator', 30);
        backend = FilledChats(
          chats: [ChatState.search, quietCoordinator],
          threads: {quietCoordinator.id: thread},
          turnSize: 2,
          pageSize: 40,
        )..fills[quietCoordinator.id] = fillOf(thread, from: 20, to: 60);
      });

      testWidgets(
        'when its row is clicked, '
        'then its first frame draws its view full, none of the room above its lines showing.',
        (tester) async {
          setWindowSize(tester, tallWindow);
          await startOnSearch(tester, backend);

          await tester.tap(rowOf(quietCoordinator.id));
          await tester.pump();

          expect(drawsItsViewFull(tester, quietCoordinator.id), isTrue);
        },
      );

      testWidgets(
        'when its row is clicked, '
        'then the server is asked for none of its pages, history, model or fill.',
        (tester) async {
          setWindowSize(tester, tallWindow);
          await startOnSearch(tester, backend);

          await openFromRow(tester, quietCoordinator.id);

          expect(
            [
              backend.pagesAsked,
              backend.historyRead,
              backend.modelsRead,
              backend.fillsRead,
            ],
            [isEmpty, isEmpty, isEmpty, isEmpty],
          );
        },
      );

      testWidgets('when it is opened and scrolled up to its top, '
          'then the page above its fill is read once, with cursor 20.', (
        tester,
      ) async {
        setWindowSize(tester, tallWindow);
        await startOnSearch(tester, backend);
        await openFromRow(tester, quietCoordinator.id);

        final scroll = threadScroll(tester, quietCoordinator.id);
        scroll.jumpTo(scroll.maxScrollExtent);
        await settle(tester);

        expect(backend.historyRead, {
          quietCoordinator.id: ['20'],
        });
      });

      testWidgets(
        "when the models' stream drops and comes back whole, its fill's last reply now \"Reply 30, read again.\", "
        'and its row is clicked, '
        'then its first frame draws that reply above its turn.',
        (tester) async {
          setWindowSize(tester, tallWindow);
          await startOnSearch(tester, backend);
          final thread = quietThread('Coordinator', 30);

          backend.fills[quietCoordinator.id] = ThreadPage(
            items: [
              ...thread.sublist(20, 59),
              AgentMessage(
                id: thread[59].id,
                at: thread[59].at,
                text: 'Reply 30, read again.',
              ),
            ],
            before: '20',
            lead: const PageLead(yours: true, turnEnded: true),
          );
          await backend.dropModels();
          await deliver(tester);
          await tester.tap(rowOf(quietCoordinator.id));
          await tester.pump();

          expect(
            lineTop(quietCoordinator.id, tester, 'Reply 30, read again.') <
                lineTop(quietCoordinator.id, tester, runTheTests),
            isTrue,
          );
        },
      );

      testWidgets(
        'when its turn moves on, your "Ship it." and a call below "$runTheTests" and its call, '
        'and its row is clicked, '
        'then its first frame draws "$runTheTests" above "Ship it.".',
        (tester) async {
          setWindowSize(tester, tallWindow);
          await startOnSearch(tester, backend);
          final model = backend.modelOf(quietCoordinator.id);
          final shipAt = ChatState.drawnAt.subtract(const Duration(minutes: 1));

          backend.tellModels(
            ChatTurnMoved(
              quietCoordinator.id,
              ThreadPage(
                items: [
                  ...model.turn.items,
                  YourMessage(id: 'ship', at: shipAt, text: 'Ship it.'),
                  ToolCall(
                    id: 'ship-call',
                    at: shipAt.add(const Duration(seconds: 10)),
                    name: 'Bash',
                    summary: 'make release',
                  ),
                ],
                before: model.turn.before,
                lead: model.turn.lead,
              ),
            ),
          );
          await deliver(tester);
          await tester.tap(rowOf(quietCoordinator.id));
          await tester.pump();

          expect(
            tester.getTopLeft(find.text(runTheTests)).dy <
                tester.getTopLeft(find.text('Ship it.')).dy,
            isTrue,
          );
        },
      );
    },
  );

  group(
    'Given a chat whose fill holds your "Go on.", the run of its ten calls as it shows open, its last four and a rest of six read back with cursor 11, '
    'and "Done.", above your "$runTheTests" and a call,',
    () {
      late FilledChats backend;

      setUp(() {
        final thread = tenCallsThread();
        backend =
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
                  ...thread.sublist(7, 12),
                ],
                lead: const PageLead(yours: true, turnEnded: true),
              );
      });

      /// Opens the chat, then its run, then all of it, from its "6 more".
      Future<void> openWholeRun(WidgetTester tester) async {
        setWindowSize(tester, tallWindow);
        await startOnSearch(tester, backend);
        await openFromRow(tester, quietCoordinator.id);
        await tester.tap(callLine(10));
        await settle(tester);
        await tester.tap(find.text('6 more'));
        await settle(tester);
      }

      testWidgets('when it is opened, its run opened and all of it shown, '
          'then each of its ten lines shows.', (tester) async {
        await openWholeRun(tester);

        expect([
          for (var n = 1; n <= 10; n++) callLine(n).evaluate().length,
        ], List.filled(10, 1));
      });

      testWidgets('when it is opened, its run opened and all of it shown, '
          'then the server read its history once, with cursor 11.', (
        tester,
      ) async {
        await openWholeRun(tester);

        expect(backend.historyRead, {
          quietCoordinator.id: ['11'],
        });
      });
    },
  );

  group(
    'Given a chat whose fill holds ten of your turns, your "Go on.", the run of its ten calls as it shows open, its last four and a rest of six, '
    'and "Done.", read back with cursor 52, which a scroll up reads again, above your "$runTheTests" and a call, in a window 1600 px tall,',
    () {
      late FilledChats backend;

      setUp(() {
        final thread = [...keptTurnsOf('Coordinator', 20), ...tenCallsThread()];
        backend =
            FilledChats(
                chats: [ChatState.search, quietCoordinator],
                threads: {quietCoordinator.id: thread},
                turnSize: 2,
                pageSize: 40,
              )
              ..fills[quietCoordinator.id] = ThreadPage(
                items: [
                  ...thread.sublist(20, 41),
                  RunRest(
                    id: 'rest:call-1',
                    at: thread[41].at,
                    count: 6,
                    firstId: 'call-1',
                    runId: 'call-1',
                    runAt: 0,
                    wholeAt: '51',
                    lead: const PageLead(yours: true, turnEnded: false),
                  ),
                  ...thread.sublist(47, 52),
                ],
                before: '52',
                lead: const PageLead(yours: true, turnEnded: true),
              );
      });

      testWidgets(
        'when it is opened, scrolled up to its top and back to its foot, '
        'and its run opened, '
        'then the run says "6 more".',
        (tester) async {
          setWindowSize(tester, tallWindow);
          await startOnSearch(tester, backend);
          await openFromRow(tester, quietCoordinator.id);
          final scroll = threadScroll(tester, quietCoordinator.id);
          scroll.jumpTo(scroll.maxScrollExtent);
          await settle(tester);
          scroll.jumpTo(0);
          await settle(tester);

          await tester.tap(callLine(10));
          await settle(tester);

          expect(find.text('6 more'), findsOneWidget);
        },
      );
    },
  );

  group(
    'Given a quiet coordinator whose model holds its turn alone, your "$runTheTests" and one call, its history above still being read as a server keeps its newest page first (S519), '
    'and its chat opened in a window 1600 px tall,',
    () {
      late FilledChats backend;
      late List<ThreadItem> thread;

      setUp(() {
        thread = quietThread('Coordinator', 30);
        backend = FilledChats(
          chats: [ChatState.search, quietCoordinator],
          threads: {quietCoordinator.id: thread},
          turnSize: 2,
          pageSize: 40,
        );
      });

      group(
        'when its turn comes kept whole, the twenty turns of yours above it with it,',
        () {
          testWidgets('then "$runTheTests" stays where it was drawn.', (
            tester,
          ) async {
            setWindowSize(tester, tallWindow);
            await startOnSearch(tester, backend);
            await openFromRow(tester, quietCoordinator.id);
            final drawnAt = lineTop(quietCoordinator.id, tester, runTheTests);

            backend.fills[quietCoordinator.id] = fillOf(
              thread,
              from: 20,
              to: 60,
            );
            backend.tellModels(
              ChatTurnMoved(
                quietCoordinator.id,
                backend.modelOf(quietCoordinator.id).turn,
              ),
            );
            await deliver(tester);

            expect(lineTop(quietCoordinator.id, tester, runTheTests), drawnAt);
          });

          testWidgets(
            'then the thirtieth turn\'s reply is drawn above "$runTheTests".',
            (tester) async {
              setWindowSize(tester, tallWindow);
              await startOnSearch(tester, backend);
              await openFromRow(tester, quietCoordinator.id);

              backend.fills[quietCoordinator.id] = fillOf(
                thread,
                from: 20,
                to: 60,
              );
              backend.tellModels(
                ChatTurnMoved(
                  quietCoordinator.id,
                  backend.modelOf(quietCoordinator.id).turn,
                ),
              );
              await deliver(tester);

              expect(
                lineTop(
                      quietCoordinator.id,
                      tester,
                      'Reply 30 of Coordinator',
                    ) <
                    lineTop(quietCoordinator.id, tester, runTheTests),
                isTrue,
              );
            },
          );
        },
      );
    },
  );

  group(
    'Given a quiet coordinator whose model holds its turn, your "$runTheTests" and one call, and the history above it from its twenty-first turn, a fill read for a view that needs less than one a device that connected needs, being read again behind it (S521), '
    'and its chat opened in a window 1600 px tall, its history\'s reads held,',
    () {
      late FilledChats backend;
      late List<ThreadItem> thread;

      setUp(() {
        thread = quietThread('Coordinator', 30);
        backend = FilledChats(
          chats: [ChatState.search, quietCoordinator],
          threads: {quietCoordinator.id: thread},
          turnSize: 2,
          pageSize: 40,
        )..fills[quietCoordinator.id] = fillOf(thread, from: 40, to: 60);
      });

      group(
        'when its turn comes kept anew, the history above it from its sixth turn with it,',
        () {
          testWidgets('then "$runTheTests" stays where it was drawn.', (
            tester,
          ) async {
            setWindowSize(tester, tallWindow);
            holdRead(backend, quietCoordinator.id);
            await startOnSearch(tester, backend);
            await openFromRow(tester, quietCoordinator.id);
            final drawnAt = lineTop(quietCoordinator.id, tester, runTheTests);

            backend.fills[quietCoordinator.id] = fillOf(
              thread,
              from: 10,
              to: 60,
            );
            backend.tellModels(
              ChatTurnMoved(
                quietCoordinator.id,
                backend.modelOf(quietCoordinator.id).turn,
              ),
            );
            await deliver(tester);

            expect(lineTop(quietCoordinator.id, tester, runTheTests), drawnAt);
          });

          testWidgets(
            'then the twentieth turn\'s reply is drawn above the twenty-first turn\'s question.',
            (tester) async {
              setWindowSize(tester, tallWindow);
              holdRead(backend, quietCoordinator.id);
              await startOnSearch(tester, backend);
              await openFromRow(tester, quietCoordinator.id);

              backend.fills[quietCoordinator.id] = fillOf(
                thread,
                from: 10,
                to: 60,
              );
              backend.tellModels(
                ChatTurnMoved(
                  quietCoordinator.id,
                  backend.modelOf(quietCoordinator.id).turn,
                ),
              );
              await deliver(tester);

              expect(
                lineTop(
                      quietCoordinator.id,
                      tester,
                      'Reply 20 of Coordinator',
                    ) <
                    lineTop(
                      quietCoordinator.id,
                      tester,
                      'Question 21 of Coordinator',
                    ),
                isTrue,
              );
            },
          );
        },
      );
    },
  );

  group(
    'Given a chat whose turn holds your "Go on.", ten calls, "Done.", your "$runTheTests" and a call, opened, in a window 1600 px tall,',
    () {
      late FilledChats backend;

      setUp(() {
        backend = FilledChats(
          chats: [ChatState.search, quietCoordinator],
          threads: {quietCoordinator.id: tenCallsThread()},
          turnSize: 14,
          pageSize: 40,
        );
      });

      testWidgets(
        "when its turn moves on, its ten calls' run held as its last four and a rest of six, "
        'and the run is opened, '
        'then it says "6 more".',
        (tester) async {
          setWindowSize(tester, tallWindow);
          await startOnSearch(tester, backend);
          await openFromRow(tester, quietCoordinator.id);
          final thread = tenCallsThread();

          backend.tellModels(
            ChatTurnMoved(
              quietCoordinator.id,
              ThreadPage(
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
                  ...thread.skip(7),
                ],
                lead: const PageLead(yours: true, turnEnded: true),
              ),
            ),
          );
          await deliver(tester);
          await tester.tap(callLine(10));
          await settle(tester);

          expect(find.text('6 more'), findsOneWidget);
        },
      );
    },
  );

  group('Given a member of the quiet coordinator\'s team whose turn is your "$runTheTests" and one call, the twenty turns of yours above it its fill, which its model leaves out, '
      'and the server holding the first read of its fill,', () {
    late FilledChats backend;

    setUp(() {
      final thread = quietThread('Member', 30);
      backend = FilledChats(
        chats: [ChatState.search, quietCoordinator, teamMember],
        threads: {teamMember.id: thread},
        turnSize: 2,
        pageSize: 40,
      )..fills[teamMember.id] = fillOf(thread, from: 20, to: 60);
    });

    testWidgets(
      'when it is opened, '
      "then its agent's face stands at its top, where its history will, while its fill is on its way.",
      (tester) async {
        holdRead(backend, teamMember.id);
        setWindowSize(tester, tallWindow);
        await startOnSearch(tester, backend);

        await showChat(tester, teamMember.id);
        await tester.pump(onItsWayAfter);
        await tester.pump(motionLimit);

        expect(historyFaceAtTop, findsOneWidget);
      },
    );

    testWidgets(
      'when it is opened and its fill comes, '
      'then it draws its view full, none of the room above its lines showing, its fill read once.',
      (tester) async {
        final fillComes = holdRead(backend, teamMember.id);
        setWindowSize(tester, tallWindow);
        await startOnSearch(tester, backend);

        await showChat(tester, teamMember.id);
        fillComes.complete();
        await settle(tester);

        expect(
          [drawsItsViewFull(tester, teamMember.id), backend.fillsRead],
          [
            true,
            [teamMember.id],
          ],
        );
      },
    );

    testWidgets(
      'when it is opened, its turn moves on to its reply "Ready." while its fill is on its way, the server keying the fill for the new turn, which ends "Read for the new turn.", '
      'and the fill for the turn before then comes, '
      'then it draws "Read for the new turn." above "Ready.", and nothing of the fill for the turn before.',
      (tester) async {
        final fillComes = holdRead(backend, teamMember.id);
        setWindowSize(tester, tallWindow);
        await startOnSearch(tester, backend);
        await showChat(tester, teamMember.id);
        final thread = quietThread('Member', 30);

        backend
          ..fillKeys[teamMember.id] = 'fill above 61'
          ..fills[teamMember.id] = fillEnding(thread, 'Read for the new turn.');
        backend.tellModels(
          ChatTurnMoved(
            teamMember.id,
            ThreadPage(
              items: [
                thread.last,
                AgentMessage(
                  id: 'ready',
                  at: thread.last.at.add(const Duration(seconds: 5)),
                  text: 'Ready.',
                ),
              ],
              before: '61',
              lead: const PageLead(yours: true, turnEnded: false),
            ),
            fillKey: 'fill above 61',
          ),
        );
        await deliver(tester);
        fillComes.complete();
        await settle(tester);

        expect(
          [
            lineTop(teamMember.id, tester, 'Read for the new turn.') <
                lineTop(teamMember.id, tester, 'Ready.'),
            find
                .textContaining('Reply 30 of Member', findRichText: true)
                .evaluate()
                .isEmpty,
          ],
          [true, true],
        );
      },
    );

    testWidgets(
      "when it is opened, the models' stream drops while its fill is on its way and comes back whole, "
      'and the read from before the drop then comes, '
      'then its fill is read again for its key, the read from before the drop landing none.',
      (tester) async {
        final fillComes = holdRead(backend, teamMember.id);
        setWindowSize(tester, tallWindow);
        await startOnSearch(tester, backend);
        await showChat(tester, teamMember.id);

        await backend.dropModels();
        await deliver(tester);
        fillComes.complete();
        await settle(tester);

        expect(backend.fillKeysAsked, ['fill above 60', 'fill above 60']);
      },
    );

    testWidgets('when it is opened, its fill comes, '
        'and its turn moves on to one that holds nothing it held, your "Ship it." and "Shipped.", its fill the turns above them, '
        'then it draws "$runTheTests" above "Ship it.".', (tester) async {
      final fillComes = holdRead(backend, teamMember.id);
      setWindowSize(tester, tallWindow);
      await startOnSearch(tester, backend);
      await showChat(tester, teamMember.id);
      fillComes.complete();
      await settle(tester);
      final thread = quietThread('Member', 30);
      final shipAt = thread.last.at.add(const Duration(minutes: 1));

      backend
        ..fillKeys[teamMember.id] = 'fill above 62'
        ..fills[teamMember.id] = fillOf(thread, from: 40);
      backend.tellModels(
        ChatTurnMoved(
          teamMember.id,
          ThreadPage(
            items: [
              YourMessage(id: 'ship', at: shipAt, text: 'Ship it.'),
              AgentMessage(
                id: 'shipped',
                at: shipAt.add(const Duration(seconds: 5)),
                text: 'Shipped.',
              ),
            ],
            before: '62',
            lead: const PageLead(yours: true, turnEnded: true),
          ),
          fillKey: 'fill above 62',
        ),
      );
      await settle(tester);

      expect(
        lineTop(teamMember.id, tester, runTheTests) <
            lineTop(teamMember.id, tester, 'Ship it.'),
        isTrue,
      );
    });
  });

  group('Given a member of the quiet coordinator\'s team whose turn is your "$runTheTests" and one call, the twenty turns of yours above it its fill, which its model leaves out, '
      'and seven other chats,', () {
    late FilledChats backend;

    setUp(() {
      final thread = quietThread('Member', 30);
      backend = FilledChats(
        chats: [
          ChatState.search,
          quietCoordinator,
          teamMember,
          ChatState.designPages,
          ChatState.observacoes,
          ChatState.home,
          ChatState.triage,
          ChatState.cadernos,
        ],
        threads: {teamMember.id: thread},
        turnSize: 2,
        pageSize: 40,
      )..fills[teamMember.id] = fillOf(thread, from: 20, to: 60);
    });

    testWidgets(
      'when it is opened, the seven others are opened while its fill is on its way, its fill comes, '
      'and it is opened again, '
      'then it draws its thirtieth reply above "$runTheTests", its fill read once.',
      (tester) async {
        final fillComes = holdRead(backend, teamMember.id);
        setWindowSize(tester, tallWindow);
        await startOnSearch(tester, backend);
        await showChat(tester, teamMember.id);
        await settle(tester);

        for (final other in [
          ChatState.search,
          quietCoordinator,
          ChatState.designPages,
          ChatState.observacoes,
          ChatState.home,
          ChatState.triage,
          ChatState.cadernos,
        ]) {
          await showChat(tester, other.id);
          await settle(tester);
        }
        fillComes.complete();
        await deliver(tester);
        await showChat(tester, teamMember.id);
        await settle(tester);

        expect(
          [
            lineTop(teamMember.id, tester, 'Reply 30 of Member') <
                lineTop(teamMember.id, tester, runTheTests),
            backend.fillsRead,
          ],
          [
            true,
            [teamMember.id],
          ],
        );
      },
    );

    testWidgets(
      'when it is opened and its fill comes, the seven others are opened, its turn moves on to one that holds nothing it held, your "Ship it." and "Shipped.", its fill the turns above them, '
      'and it is opened again, '
      'then it draws "$runTheTests" above "Ship it.".',
      (tester) async {
        setWindowSize(tester, tallWindow);
        await startOnSearch(tester, backend);
        await showChat(tester, teamMember.id);
        await settle(tester);
        for (final other in [
          ChatState.search,
          quietCoordinator,
          ChatState.designPages,
          ChatState.observacoes,
          ChatState.home,
          ChatState.triage,
          ChatState.cadernos,
        ]) {
          await showChat(tester, other.id);
          await settle(tester);
        }
        final thread = quietThread('Member', 30);
        final shipAt = thread.last.at.add(const Duration(minutes: 1));

        backend
          ..fillKeys[teamMember.id] = 'fill above 62'
          ..fills[teamMember.id] = fillOf(thread, from: 40);
        backend.tellModels(
          ChatTurnMoved(
            teamMember.id,
            ThreadPage(
              items: [
                YourMessage(id: 'ship', at: shipAt, text: 'Ship it.'),
                AgentMessage(
                  id: 'shipped',
                  at: shipAt.add(const Duration(seconds: 5)),
                  text: 'Shipped.',
                ),
              ],
              before: '62',
              lead: const PageLead(yours: true, turnEnded: true),
            ),
            fillKey: 'fill above 62',
          ),
        );
        await deliver(tester);
        await showChat(tester, teamMember.id);
        await settle(tester);

        expect(
          lineTop(teamMember.id, tester, runTheTests) <
              lineTop(teamMember.id, tester, 'Ship it.'),
          isTrue,
        );
      },
    );

    testWidgets(
      'when it is opened, the seven others are opened while its fill is on its way, its key moves to another and back, its first read then comes, '
      'and it is opened again, '
      'then its fill is read again for the key it began with.',
      (tester) async {
        final fillComes = holdRead(backend, teamMember.id);
        setWindowSize(tester, tallWindow);
        await startOnSearch(tester, backend);
        await showChat(tester, teamMember.id);
        await settle(tester);
        for (final other in [
          ChatState.search,
          quietCoordinator,
          ChatState.designPages,
          ChatState.observacoes,
          ChatState.home,
          ChatState.triage,
          ChatState.cadernos,
        ]) {
          await showChat(tester, other.id);
          await settle(tester);
        }
        final turn = backend.turnOf(teamMember.id);

        backend.tellModels(
          ChatTurnMoved(teamMember.id, turn, fillKey: 'fill above 60, moved'),
        );
        backend.tellModels(
          ChatTurnMoved(teamMember.id, turn, fillKey: 'fill above 60'),
        );
        await deliver(tester);
        fillComes.complete();
        await deliver(tester);
        await showChat(tester, teamMember.id);
        await settle(tester);

        expect(backend.fillKeysAsked, ['fill above 60', 'fill above 60']);
      },
    );

    testWidgets(
      'when its turn is told again holding its fill, none left to read, as it leaves the team, '
      'and it is opened, '
      'then no fill is read as it opens.',
      (tester) async {
        setWindowSize(tester, tallWindow);
        await startOnSearch(tester, backend);
        final thread = quietThread('Member', 30);

        backend.tellModels(
          ChatTurnMoved(
            teamMember.id,
            ThreadPage(
              items: thread.sublist(20),
              before: '20',
              lead: const PageLead(yours: true, turnEnded: true),
            ),
          ),
        );
        await deliver(tester);
        await showChat(tester, teamMember.id);
        await settle(tester);

        expect(backend.fillsRead, isEmpty);
      },
    );
  });

  group('Given a member of the quiet coordinator\'s team whose turn is your "$runTheTests" and one call, the two turns of yours above it its fill, which its model leaves out, '
      'and seven other chats,', () {
    late List<ThreadItem> thread;
    late FilledChats backend;

    setUp(() {
      thread = quietThread('Member', 30);
      backend = FilledChats(
        chats: [
          ChatState.search,
          quietCoordinator,
          teamMember,
          ChatState.designPages,
          ChatState.observacoes,
          ChatState.home,
          ChatState.triage,
          ChatState.cadernos,
        ],
        threads: {teamMember.id: thread},
        turnSize: 2,
        pageSize: 40,
      )..fills[teamMember.id] = fillOf(thread, from: 56, to: 60);
    });

    testWidgets(
      'when it is opened and its fill comes, '
      'and its turn is told again under another key, as a larger view connected, its fill for that key the four turns above it, '
      'then it draws its twenty-eighth reply above its thirtieth, each once.',
      (tester) async {
        setWindowSize(tester, tallWindow);
        await startOnSearch(tester, backend);
        await showChat(tester, teamMember.id);
        await settle(tester);

        tellUnderKey(
          backend,
          teamMember.id,
          'fill above 60, a larger view',
          fillOf(thread, from: 52, to: 60),
        );
        await deliver(tester);
        await settle(tester);

        expect(
          [
            lineTop(teamMember.id, tester, 'Reply 28 of Member') <
                lineTop(teamMember.id, tester, 'Reply 30 of Member'),
            linesHolding(teamMember.id, 'Reply 28 of Member'),
            linesHolding(teamMember.id, 'Reply 30 of Member'),
          ],
          [true, 1, 1],
        );
      },
    );

    testWidgets(
      'when it is opened and its fill comes, the seven others are opened, its turn is told again under another key, as a larger view connected, its fill for that key the four turns above it, '
      'and it is opened again, '
      'then it draws its twenty-eighth reply above "$runTheTests".',
      (tester) async {
        setWindowSize(tester, tallWindow);
        await startOnSearch(tester, backend);
        await showChat(tester, teamMember.id);
        await settle(tester);
        for (final other in [
          ChatState.search,
          quietCoordinator,
          ChatState.designPages,
          ChatState.observacoes,
          ChatState.home,
          ChatState.triage,
          ChatState.cadernos,
        ]) {
          await showChat(tester, other.id);
          await settle(tester);
        }

        tellUnderKey(
          backend,
          teamMember.id,
          'fill above 60, a larger view',
          fillOf(thread, from: 52, to: 60),
        );
        await deliver(tester);
        await showChat(tester, teamMember.id);
        await settle(tester);

        expect(
          lineTop(teamMember.id, tester, 'Reply 28 of Member') <
              lineTop(teamMember.id, tester, runTheTests),
          isTrue,
        );
      },
    );

    testWidgets(
      'when it is opened and its fill comes, its turn is told again under another key, as a larger view connected, its fill for that key the four turns above it, '
      'and it is scrolled up to its top, '
      'then the page above that fill is the first read, with cursor 52 (A430: two screens ahead).',
      (tester) async {
        setWindowSize(tester, tallWindow);
        await startOnSearch(tester, backend);
        await showChat(tester, teamMember.id);
        await settle(tester);
        tellUnderKey(
          backend,
          teamMember.id,
          'fill above 60, a larger view',
          fillOf(thread, from: 52, to: 60),
        );
        await deliver(tester);
        await settle(tester);

        final scroll = threadScroll(tester, teamMember.id);
        scroll.jumpTo(scroll.maxScrollExtent);
        await settle(tester);

        expect(backend.historyRead[teamMember.id]?.first, '52');
      },
    );

    testWidgets(
      'when it is opened and its fill comes, it is scrolled up to its top, which reads the page above its fill, with cursor 56, its turn is told again under another key, its fill for that key the twenty turns above it but for its thirtieth reply, one of its own, "Read for the larger view.", '
      'and it is scrolled up to its top again, '
      'then the page above what it read first is read next, with cursor 16.',
      (tester) async {
        setWindowSize(tester, tallWindow);
        await startOnSearch(tester, backend);
        await showChat(tester, teamMember.id);
        await settle(tester);
        final scroll = threadScroll(tester, teamMember.id);
        scroll.jumpTo(scroll.maxScrollExtent);
        await settle(tester);
        tellUnderKey(
          backend,
          teamMember.id,
          'fill above 60, a larger view',
          fillEnding(thread, 'Read for the larger view.'),
        );
        await deliver(tester);
        await settle(tester);

        scroll.jumpTo(scroll.maxScrollExtent);
        await settle(tester);

        expect(backend.historyRead, {
          teamMember.id: ['56', '16'],
        });
      },
    );
  });

  group('Given a member of the quiet coordinator\'s team whose turn is your "$runTheTests" and one call, its fill the last four of its ten calls and "Done.", read with cursor 7, '
      'and above it your "Go on." and its first six calls,', () {
    late List<ThreadItem> thread;
    late FilledChats backend;

    setUp(() {
      thread = tenCallsThread();
      backend = FilledChats(
        chats: [quietCoordinator, teamMember],
        threads: {teamMember.id: thread},
        turnSize: 2,
        pageSize: 50,
      )..fills[teamMember.id] = fillOf(thread, from: 7, to: 12);
    });

    test(
      'when it is opened, the page above its fill is read, as a scroll up reads it, and its turn is told again under another key, as a larger view connected, its fill for that key "Go on.", a rest of the first six calls, the last four and "Done.", '
      'then it holds each of its items once and in order, its ten calls as the lines it read.',
      () async {
        final container = await openThread(backend, teamMember.id);
        await container
            .read(threadProvider(teamMember.id).notifier)
            .loadOlder();

        tellUnderKey(
          backend,
          teamMember.id,
          'fill above 12, a larger view',
          ThreadPage(
            items: [
              thread.first,
              RunRest(
                id: 'rest:call-1',
                at: thread[1].at,
                count: 6,
                firstId: 'call-1',
                runId: 'call-1',
                runAt: 0,
                wholeAt: '7',
                lead: const PageLead(yours: true, turnEnded: false),
              ),
              ...thread.sublist(7, 12),
            ],
            lead: const PageLead(yours: true, turnEnded: true),
          ),
        );
        await pumpEventQueue();

        expect(idsIn(container, teamMember.id), [
          for (final item in thread) item.id,
        ]);
      },
    );
  });

  group(
    'Given a member of the quiet coordinator\'s team whose turn is your "$runTheTests" and one call, its fill the last four of its ten calls and "Done.", read with cursor 7, '
    'and above it your "Go on." and its first six calls, read in pages of three,',
    () {
      late List<ThreadItem> thread;
      late FilledChats backend;

      setUp(() {
        thread = tenCallsThread();
        backend = FilledChats(
          chats: [quietCoordinator, teamMember],
          threads: {teamMember.id: thread},
          turnSize: 2,
          pageSize: 3,
        )..fills[teamMember.id] = fillOf(thread, from: 7, to: 12);
      });

      test(
        'when it is opened, the page above its fill is read, as a scroll up reads it, the fourth to the sixth calls, and its turn is told again under another key, as a larger view connected, its fill for that key "Go on.", a rest of the first six calls, the last four and "Done.", '
        'then it holds "Go on.", the rest, the fourth to the tenth calls and "Done." once each and in order, the rest standing for the first three calls alone.',
        () async {
          final container = await openThread(backend, teamMember.id);
          await container
              .read(threadProvider(teamMember.id).notifier)
              .loadOlder();

          tellUnderKey(
            backend,
            teamMember.id,
            'fill above 12, a larger view',
            ThreadPage(
              items: [
                thread.first,
                RunRest(
                  id: 'rest:call-1',
                  at: thread[1].at,
                  count: 6,
                  firstId: 'call-1',
                  runId: 'call-1',
                  runAt: 0,
                  wholeAt: '7',
                  lead: const PageLead(yours: true, turnEnded: false),
                ),
                ...thread.sublist(7, 12),
              ],
              lead: const PageLead(yours: true, turnEnded: true),
            ),
          );
          await pumpEventQueue();

          final items = container.read(threadProvider(teamMember.id)).items;
          expect(idsIn(container, teamMember.id), [
            'go',
            'rest:call-1',
            'call-4',
            'call-5',
            'call-6',
            'call-7',
            'call-8',
            'call-9',
            'call-10',
            'done',
            'run',
            'call-11',
          ]);
          expect(items.whereType<RunRest>().single.count, 3);
        },
      );
    },
  );

  group(
    'Given a member of the quiet coordinator\'s team whose turn is your "$runTheTests" and one call, its fill the two turns of yours above it, read with cursor 296, '
    'and above them 148 turns more, its map in stretches of fifty items,',
    () {
      late List<ThreadItem> thread;
      late FilledChats backend;

      setUp(() {
        thread = quietThread('Member', 150);
        backend =
            FilledChats(
                chats: [quietCoordinator, teamMember],
                threads: {teamMember.id: thread},
                turnSize: 2,
                pageSize: 50,
              )
              ..fills[teamMember.id] = fillOf(thread, from: 296, to: 300)
              ..chatMaps[teamMember.id] = ChatMap(
                stretches: [
                  for (var begin = 0; begin < 300; begin += 50)
                    MapStretch(
                      cursor: '${begin + 50}',
                      from: thread[begin].at,
                      to: thread[begin + 49].at,
                    ),
                  MapStretch(from: thread[300].at, to: thread.last.at),
                ],
              );
      });

      test(
        'when it is opened at its thirty-sixth turn, away from its foot, its turn is told again under another key, as a larger view connected, its fill for that key the twenty-seven turns above it, read with cursor 246, '
        'and it goes back to its foot, where the page above it is read, as a scroll up reads it, '
        'then that page is read with cursor 246.',
        () async {
          final container = await openThread(backend, teamMember.id);
          final notifier = container.read(
            threadProvider(teamMember.id).notifier,
          );
          await notifier.openAt(thread[70].at);
          tellUnderKey(
            backend,
            teamMember.id,
            'fill above 300, a larger view',
            fillOf(thread, from: 246, to: 300),
          );
          await pumpEventQueue();

          notifier.toTheFoot();
          await notifier.loadOlder();

          expect(backend.historyRead[teamMember.id]!.last, '246');
        },
      );
    },
  );

  group(
    'Given a quiet coordinator whose turn is your "$runTheTests" and one call, its model holding the five turns of yours above it, read with cursor 50, '
    'and open in a window 1600 px tall,',
    () {
      late List<ThreadItem> thread;
      late FilledChats backend;

      setUp(() {
        thread = quietThread('Coordinator', 30);
        backend = FilledChats(
          chats: [ChatState.search, quietCoordinator],
          threads: {quietCoordinator.id: thread},
          turnSize: 2,
          pageSize: 40,
        )..fills[quietCoordinator.id] = fillOf(thread, from: 50, to: 60);
      });

      testWidgets(
        "when the models' stream drops and comes back whole, its model holding the twenty turns above its turn, read with cursor 20, "
        'and it is scrolled up to its top, '
        'then the page above its fill is read once, with cursor 20.',
        (tester) async {
          setWindowSize(tester, tallWindow);
          await startOnSearch(tester, backend);
          await openFromRow(tester, quietCoordinator.id);

          backend.fills[quietCoordinator.id] = fillOf(thread, from: 20, to: 60);
          await backend.dropModels();
          await deliver(tester);
          final scroll = threadScroll(tester, quietCoordinator.id);
          scroll.jumpTo(scroll.maxScrollExtent);
          await settle(tester);

          expect(backend.historyRead, {
            quietCoordinator.id: ['20'],
          });
        },
      );
    },
  );

  group(
    'Given a chat whose fill holds your "Go on.", the run of its ten calls as it shows open, its last four and a rest of six read back with cursor 11, '
    'and "Done.", above your "$runTheTests" and a call, its history in pages of four, the server holding the next read of it,',
    () {
      late FilledChats backend;

      setUp(() {
        final thread = tenCallsThread();
        backend =
            FilledChats(
                chats: [ChatState.search, quietCoordinator],
                threads: {quietCoordinator.id: thread},
                turnSize: 2,
                pageSize: 4,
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
                  ...thread.sublist(7, 12),
                ],
                lead: const PageLead(yours: true, turnEnded: true),
              );
      });

      testWidgets(
        'when it is opened, its run opened and all of it shown, the run folded again while its rest is on its way, '
        'and the read comes, '
        'then the server read its history once, with cursor 11.',
        (tester) async {
          final readComes = holdRead(backend, quietCoordinator.id);
          setWindowSize(tester, tallWindow);
          await startOnSearch(tester, backend);
          await openFromRow(tester, quietCoordinator.id);
          await tester.tap(callLine(10));
          await settle(tester);
          await tester.tap(find.text('6 more'));
          await settle(tester);

          await tester.tap(callLine(10));
          await settle(tester);
          readComes.complete();
          await settle(tester);

          expect(backend.historyRead, {
            quietCoordinator.id: ['11'],
          });
        },
      );
    },
  );
}
