import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/chat_model.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/chat_models.dart';
import 'package:ruddr_flutter/src/shell/thread_state.dart' show threadProvider;

import '../support/fixtures.dart' show ChatState;
import '../support/kept_chats.dart';
import 'chat_fill_test.dart' show tellUnderKey, tenCallsThread;
import 'thread_resync_test.dart' show idsIn, openThread;

// A174: a run's rest stands for places of its run, by the run's id and each
// line's place in it, as the agent's transcript stamps them (S238), and
// covers exactly the drawn lines in its range. What the thread draws stays
// as it is: a rest that comes stands for the places it doesn't draw. What
// Ruddr adds to a chat has no place, and no rest stands for it.

/// Where the turns stand within a run, its agent still at it.
const midRun = PageLead(yours: true, turnEnded: false);

/// The rest of [tenCallsThread]'s run for [count] of its places from
/// [from], read back with cursor [cursor].
RunRest tenCallsRest({
  required int from,
  required int count,
  required String cursor,
}) => RunRest(
  id: 'rest:call-${from + 1}',
  at: tenCallsThread()[from + 1].at,
  count: count,
  firstId: 'call-${from + 1}',
  runId: 'call-1',
  runAt: from,
  wholeAt: cursor,
  lead: midRun,
);

/// Your "Go on.", then a run of eight calls of Bash, "Check part 1." to
/// "Check part 8.", with the agent's words "Next, the server." after the
/// second call and its change of S24 after the fourth, and the agent's
/// "Done.": each line the agent's transcript draws after your message a
/// place of the run, from 0, ten of them before "Done.", as the server
/// stamps them (S238).
List<ThreadItem> wordsAndStateRun() {
  final at = ChatState.drawnAt.subtract(const Duration(minutes: 30));
  ToolCall call(int n, int place) => ToolCall(
    id: 'call-$n',
    at: at.add(Duration(minutes: place + 1)),
    runId: 'call-1',
    runAt: place,
    name: 'Bash',
    summary: 'Check part $n.',
  );
  return [
    YourMessage(id: 'go', at: at, text: 'Go on.'),
    call(1, 0),
    call(2, 1),
    AgentMessage(
      id: 'words',
      at: at.add(const Duration(minutes: 3)),
      runId: 'call-1',
      runAt: 2,
      text: 'Next, the server.',
      progress: true,
    ),
    call(3, 3),
    call(4, 4),
    StateChange(
      id: 'state',
      at: at.add(const Duration(minutes: 6)),
      runId: 'call-1',
      runAt: 5,
      block: 's24',
      line: 'Review round 3 · server-reviewer',
    ),
    call(5, 6),
    call(6, 7),
    call(7, 8),
    call(8, 9),
    AgentMessage(
      id: 'done',
      at: at.add(const Duration(minutes: 11)),
      runId: 'call-1',
      runAt: 10,
      text: 'Done.',
    ),
  ];
}

/// The rest of [wordsAndStateRun]'s run for its first six places, the
/// agent's words and its change of S24 among them, read back with cursor
/// [cursor].
RunRest wordsAndStateRest(String cursor) => RunRest(
  id: 'rest:call-1',
  at: wordsAndStateRun()[1].at,
  count: 6,
  firstId: 'call-1',
  runId: 'call-1',
  runAt: 0,
  wholeAt: cursor,
  lead: midRun,
);

/// What [container] reads of [rest] once its first page, asked for as
/// the run shows it all, comes: the newest page alone (S598).
Future<RestLines> readFirstPage(
  ProviderContainer container,
  RestRead rest,
) async {
  final held = container.listen(runRestProvider(rest), (_, _) {});
  addTearDown(held.close);
  container.read(runRestProvider(rest).notifier).readOn();
  await pumpEventQueue();
  return container.read(runRestProvider(rest));
}

/// The lines [container] reads of [rest], a page at a time, each asked for
/// once the one after it came, until they're whole (S598).
Future<List<ThreadItem>> readWhole(
  ProviderContainer container,
  RestRead rest,
) async {
  final held = container.listen(runRestProvider(rest), (_, _) {});
  addTearDown(held.close);
  for (var page = 0; page < 20; page++) {
    container.read(runRestProvider(rest).notifier).readOn();
    await pumpEventQueue();
    if (container.read(runRestProvider(rest)).whole) break;
  }
  return container.read(runRestProvider(rest)).lines;
}

/// How many lines each run of [chat]'s thread counts, its rests' lines
/// among them, in order.
List<int> runsIn(ProviderContainer container, ChatId chat) {
  final thread = container.read(threadProvider(chat));
  return [
    for (final run in entriesOf(
      thread.items,
      fromStart: thread.atStart,
      lead: thread.lead,
    ).whereType<Run>())
      run.count,
  ];
}

/// A member's chat whose turn starts mid-run, as a page of its history
/// does, with [history] in pages of three.
class ChatsWithSplitRun extends FilledChats {
  ChatsWithSplitRun(List<ThreadItem> history)
    : super(
        chats: [quietCoordinator, teamMember],
        threads: {teamMember.id: history},
        turnSize: 5,
        pageSize: 3,
      );

  @override
  ThreadPage turnOf(ChatId chat) {
    final page = super.turnOf(chat);
    if (chat != teamMember.id) return page;
    return ThreadPage(items: page.items, before: page.before, lead: midRun);
  }
}

void main() {
  group(
    'Given a member of the quiet coordinator\'s team whose turn is your "$runTheTests" and one call, its fill the last four of a hundred-call run and "Done.", read with cursor 102, '
    'and above it your "Go on." and the run\'s first ninety-six calls, read in pages of fifty,',
    () {
      late List<ThreadItem> thread;
      late FilledChats backend;

      setUp(() {
        final ten = tenCallsThread();
        final at = ten.first.at;
        thread = [
          ten.first,
          for (var n = 1; n <= 100; n++)
            ToolCall(
              id: 'call-$n',
              at: at.add(Duration(seconds: n)),
              runId: 'call-1',
              runAt: n - 1,
              name: 'Bash',
              summary: 'Check part $n.',
            ),
          AgentMessage(
            id: 'done',
            at: at.add(const Duration(seconds: 101)),
            runId: 'call-1',
            runAt: 100,
            text: 'Done.',
          ),
          ...ten.skip(12),
        ];
        backend =
            FilledChats(
                chats: [quietCoordinator, teamMember],
                threads: {teamMember.id: thread},
                turnSize: 2,
                pageSize: 50,
              )
              ..fills[teamMember.id] = ThreadPage(
                items: thread.sublist(97, 102),
                before: '102',
                lead: midRun,
              );
      });

      test(
        'when it is opened, the page above its fill is read, as a scroll up reads it, and its turn is told again under another key, as a larger view connected, its fill for that key "Go on.", a rest of the run\'s first ninety-six calls, its last four and "Done.", '
        'then its run counts each of its hundred calls once.',
        () async {
          final container = await openThread(backend, teamMember.id);
          await container
              .read(threadProvider(teamMember.id).notifier)
              .loadOlder();

          tellUnderKey(
            backend,
            teamMember.id,
            'fill above 102, a larger view',
            ThreadPage(
              items: [
                thread.first,
                RunRest(
                  id: 'rest:call-1',
                  at: thread[1].at,
                  count: 96,
                  firstId: 'call-1',
                  runId: 'call-1',
                  runAt: 0,
                  wholeAt: '102',
                  lead: midRun,
                ),
                ...thread.sublist(97, 102),
              ],
              lead: midRun,
            ),
          );
          await pumpEventQueue();

          expect(runsIn(container, teamMember.id), [100, 1]);
        },
      );
    },
  );

  group(
    'Given a member whose newest page starts at the seventh of the ten calls of a run, mid-run, its history in pages of three, '
    'and the fourth to the sixth calls read above it, as a scroll up reads them,',
    () {
      late List<ThreadItem> history;
      late ChatsWithSplitRun backend;
      late ProviderContainer container;

      setUp(() async {
        history = tenCallsThread().sublist(0, 12);
        backend = ChatsWithSplitRun(history)
          ..fills[teamMember.id] = const ThreadPage(
            items: [],
            before: '7',
            lead: midRun,
          );
        container = await openThread(backend, teamMember.id);
        await container
            .read(threadProvider(teamMember.id).notifier)
            .loadOlder();
      });

      test(
        'when a larger view connects, its fill above the page "Go on." and a rest of the first six calls, '
        'then it holds "Go on.", a rest of the first three calls and the other seven calls once each and in order, its run counting ten.',
        () async {
          tellUnderKey(
            backend,
            teamMember.id,
            'before 7, for the larger view',
            ThreadPage(
              items: [
                history.first,
                tenCallsRest(from: 0, count: 6, cursor: '7'),
              ],
              lead: midRun,
            ),
          );
          await pumpEventQueue();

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
          ]);
          expect(runsIn(container, teamMember.id), [10]);
        },
      );
    },
  );

  group(
    'Given a member of the quiet coordinator\'s team whose turn holds your "Go on.", the ten calls of a run, "Done.", your "$runTheTests" and a call, opened,',
    () {
      late List<ThreadItem> thread;
      late FilledChats backend;
      late ProviderContainer container;

      setUp(() async {
        thread = tenCallsThread();
        backend = FilledChats(
          chats: [quietCoordinator, teamMember],
          threads: {teamMember.id: thread},
          turnSize: 14,
          pageSize: 40,
        );
        container = await openThread(backend, teamMember.id);
      });

      test(
        'when its turn moves on, the run holding its first three calls, a rest of the next three and its last four, '
        'then it holds the first three calls, the rest and the last four in order, and none of the three the rest stands for.',
        () async {
          backend.tellModels(
            ChatTurnMoved(
              teamMember.id,
              ThreadPage(
                items: [
                  ...thread.take(4),
                  tenCallsRest(from: 3, count: 3, cursor: '7'),
                  ...thread.skip(7),
                ],
                lead: const PageLead(yours: true, turnEnded: true),
              ),
            ),
          );
          await pumpEventQueue();

          expect(idsIn(container, teamMember.id), [
            'go',
            'call-1',
            'call-2',
            'call-3',
            'rest:call-4',
            'call-7',
            'call-8',
            'call-9',
            'call-10',
            'done',
            'run',
            'call-11',
          ]);
        },
      );
    },
  );

  group(
    'Given a member of the quiet coordinator\'s team whose turn holds your "Go on.", the ten calls of a run with a page\'s card between its second and third, "Done.", your "$runTheTests" and a call, opened,',
    () {
      late List<ThreadItem> thread;
      late FilledChats backend;
      late ProviderContainer container;

      setUp(() async {
        final ten = tenCallsThread();
        thread = [
          ...ten.take(3),
          PageCard(
            id: 'card',
            at: ten[2].at.add(const Duration(seconds: 30)),
            page: const PageId(1),
          ),
          ...ten.skip(3),
        ];
        backend = FilledChats(
          chats: [quietCoordinator, teamMember],
          threads: {teamMember.id: thread},
          turnSize: 15,
          pageSize: 40,
        );
        container = await openThread(backend, teamMember.id);
      });

      test(
        'when its turn moves on, the run holding a rest of its first six calls and its last four, '
        'then the card stays, and none of the six calls the rest stands for.',
        () async {
          backend.tellModels(
            ChatTurnMoved(
              teamMember.id,
              ThreadPage(
                items: [
                  thread.first,
                  tenCallsRest(from: 0, count: 6, cursor: '11'),
                  ...thread.skip(8),
                ],
                lead: const PageLead(yours: true, turnEnded: true),
              ),
            ),
          );
          await pumpEventQueue();

          expect(idsIn(container, teamMember.id), [
            'go',
            'rest:call-1',
            'card',
            'call-7',
            'call-8',
            'call-9',
            'call-10',
            'done',
            'run',
            'call-11',
          ]);
        },
      );
    },
  );

  group(
    'Given a member of the quiet coordinator\'s team whose turn holds your "Go on.", a run of eight calls with the agent\'s words after its second and its change of S24 after its fourth, and "Done.", opened,',
    () {
      late List<ThreadItem> thread;
      late FilledChats backend;
      late ProviderContainer container;

      setUp(() async {
        thread = wordsAndStateRun();
        backend = FilledChats(
          chats: [quietCoordinator, teamMember],
          threads: {teamMember.id: thread},
          turnSize: 12,
          pageSize: 40,
        );
        container = await openThread(backend, teamMember.id);
      });

      test(
        'when its turn moves on, the run holding a rest of its first six places and its last four calls, '
        'then it holds the rest and the last four calls, and none of the lines the rest stands for, the agent\'s words and its change of S24 among them.',
        () async {
          backend.tellModels(
            ChatTurnMoved(
              teamMember.id,
              ThreadPage(
                items: [
                  thread.first,
                  wordsAndStateRest('7'),
                  ...thread.skip(7),
                ],
                lead: const PageLead(yours: true, turnEnded: true),
              ),
            ),
          );
          await pumpEventQueue();

          expect(idsIn(container, teamMember.id), [
            'go',
            'rest:call-1',
            'call-5',
            'call-6',
            'call-7',
            'call-8',
            'done',
          ]);
        },
      );
    },
  );

  group(
    'Given a member of the quiet coordinator\'s team whose history holds your "Go on.", a run of eight calls with the agent\'s words after its second and its change of S24 after its fourth, and "Done.", in pages of three,',
    () {
      late FilledChats backend;

      setUp(() {
        backend = FilledChats(
          chats: [quietCoordinator, teamMember],
          threads: {teamMember.id: wordsAndStateRun()},
          turnSize: 2,
          pageSize: 3,
        );
      });

      test(
        'when a rest of the run\'s first six places is read whole from cursor 7, '
        'then it reads the first four calls, the agent\'s words and its change of S24, in order.',
        () async {
          final container = ProviderContainer.test(
            overrides: [backendProvider.overrideWithValue(backend)],
          );
          final RestRead rest = (
            chat: teamMember.id,
            run: 'call-1',
            from: 0,
            count: 6,
            firstId: 'call-1',
            cursor: '7',
            end: null,
          );

          final lines = await readWhole(container, rest);

          expect(
            [for (final line in lines) line.id],
            ['call-1', 'call-2', 'words', 'call-3', 'call-4', 'state'],
          );
        },
      );

      test(
        'when a rest of the run\'s first six places is opened from cursor 7, '
        'then it holds the lines of the newest page alone, the third and fourth calls and its change of S24, and more to read (S598).',
        () async {
          final container = ProviderContainer.test(
            overrides: [backendProvider.overrideWithValue(backend)],
          );
          final RestRead rest = (
            chat: teamMember.id,
            run: 'call-1',
            from: 0,
            count: 6,
            firstId: 'call-1',
            cursor: '7',
            end: null,
          );

          final read = await readFirstPage(container, rest);

          expect(
            (
              lines: [for (final line in read.lines) line.id].join(', '),
              whole: read.whole,
            ),
            (lines: 'call-3, call-4, state', whole: false),
          );
        },
      );
    },
  );

  group(
    'Given a member of the quiet coordinator\'s team whose history holds your "Go on.", the ten calls of a run and "Done.", in pages of three,',
    () {
      late FilledChats backend;

      setUp(() {
        backend = FilledChats(
          chats: [quietCoordinator, teamMember],
          threads: {teamMember.id: tenCallsThread()},
          turnSize: 2,
          pageSize: 3,
        );
      });

      test(
        'when a rest of the run\'s fourth to sixth places is read whole from cursor 10, '
        'then it reads the fourth to the sixth calls alone.',
        () async {
          final container = ProviderContainer.test(
            overrides: [backendProvider.overrideWithValue(backend)],
          );
          final RestRead rest = (
            chat: teamMember.id,
            run: 'call-1',
            from: 3,
            count: 3,
            firstId: '',
            cursor: '10',
            end: null,
          );

          final lines = await readWhole(container, rest);

          expect(
            [for (final line in lines) line.id],
            ['call-4', 'call-5', 'call-6'],
          );
        },
      );
    },
  );
}
