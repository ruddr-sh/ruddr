import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/thread_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../shell/queue_test.dart' as queue;
import '../shell/thread_races_test.dart' as races;
import '../support/app.dart';
import '../support/fake_api.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/wire_fixtures.dart';
import 'server_backend_test.dart'
    show backendOver, heard, searchRow, snapshotOf;

/// A line of the agents' CLI in Search's transcript, by [callId], as the
/// server pages it: a start, a message or a worktree, with what Codex's CLI
/// printed as its [result].
wire.ChatItem teamItem(
  wire.ChatItemKind kind, {
  required String id,
  required String callId,
  required String text,
  String? toName,
  int? toChatId,
  String? result,
}) => wire.ChatItem(
  id: id,
  kind: kind,
  text: text,
  truncated: false,
  toolName: 'Bash',
  toolCallId: callId,
  running: false,
  queued: false,
  toName: toName,
  toChatId: toChatId,
  result: result,
  at: DateTime.utc(2026, 11, 6, 14, 13),
);

/// What Claude's CLI call printed, as a result of its own after its line.
wire.ChatItem resultOf(
  String callId, {
  required String id,
  required String text,
}) => wire.ChatItem(
  id: id,
  kind: wire.ChatItemKind.toolResult,
  text: text,
  truncated: false,
  toolCallId: callId,
  running: false,
  queued: false,
  at: DateTime.utc(2026, 11, 6, 14, 13),
);

/// Search's start of a designer, which the CLI refuses for want of its role.
final startDesigner = teamItem(
  wire.ChatItemKind.startedAgent,
  id: 'i-start',
  callId: 'call-start',
  text: 'Draw the empty state.',
  toName: 'designer',
);

/// Search's worktree for the empty state.
final makeWorktree = teamItem(
  wire.ChatItemKind.madeWorktree,
  id: 'i-worktree',
  callId: 'call-worktree',
  text: 'search-empty-state',
);

/// Where the CLI says it made the worktree.
const worktreePath = '/home/you/code/Larch-search-empty-state';

/// The CLI's refusal of Search's start of a designer, for want of its role.
final refusedDesigner = resultOf(
  'call-start',
  id: 'i-refused',
  text: 'refused: no role designer',
);

/// Search's start of a designer as the stream brings it again, with more
/// of its task.
final fullerDesigner = teamItem(
  wire.ChatItemKind.startedAgent,
  id: 'i-start',
  callId: 'call-start',
  text: 'Draw the empty state, with the keyboard up too.',
  toName: 'designer',
);

/// Claude's message to Search's reviewer, while it is blocked.
final sendReviewer = teamItem(
  wire.ChatItemKind.toAgent,
  id: 'i-send',
  callId: 'call-send',
  text: 'Compare A and B for one-handed use.',
  toName: 'reviewer',
  toChatId: 23,
);

/// The team lines of Search's thread over [container], in their order.
List<TeamCall> teamLinesIn(ProviderContainer container) => [
  for (final item in container.read(threadProvider(races.search)).items)
    if (item is TeamCall) item,
];

/// What Claude says after its start of a designer, as the CLI answers it.
final waitingForDesigner = wire.ChatItem(
  id: 'i-waiting',
  kind: wire.ChatItemKind.assistantText,
  text: 'Starting a designer for the empty state.',
  truncated: false,
  running: false,
  queued: false,
  at: DateTime.utc(2026, 11, 6, 14, 14),
);

void main() {
  test(
    "Given Search's newest page with Claude's start of a designer and the CLI's refusal after it, "
    'when the app reads it, '
    'then the start reads as refused, with what the CLI printed.',
    () async {
      final api = FakeApi()
        ..pages[(2, null)] = wire.ChatPage(
          items: [
            startDesigner,
            resultOf(
              'call-start',
              id: 'i-refused',
              text: 'refused: no role designer\n',
            ),
          ],
        );

      final page = await backendOver(api).page(ChatState.search.id);

      expect(page.items.map((item) => (item as TeamCall).refusal), [
        'refused: no role designer',
      ]);
    },
  );

  test(
    "Given Search's thread open on its newest page, with the CLI's refusal on it, "
    "when the page before brings Claude's start of a designer, "
    'then the start reads as refused.',
    () async {
      final api = races.HeldPages()
        ..pages[(2, null)] = wire.ChatPage(
          items: [refusedDesigner, races.reply(20)],
          before: 'c-1',
        )
        ..pages[(2, 'c-1')] = wire.ChatPage(items: [startDesigner]);
      final container = await races.openSearch(api);

      await races.threadOf(container).loadOlder();

      expect(teamLinesIn(container).map((line) => line.refusal), [
        'refused: no role designer',
      ]);
    },
  );

  test(
    "Given Search's thread with Claude's start of a designer from its stream, older than its newest page, "
    'when the page before brings the start and the refusal after it, '
    'then the start reads as refused, once.',
    () async {
      final api = races.HeldPages()..hold = true;
      final container = await races.openSearch(api);
      await races.bring(api, [startDesigner]);
      await api.letIn(
        0,
        wire.ChatPage(items: [races.reply(20)], before: 'c-1'),
      );

      final older = races.threadOf(container).loadOlder();
      await api.letIn(
        1,
        wire.ChatPage(items: [startDesigner, refusedDesigner]),
      );
      await older;

      expect(teamLinesIn(container).map((line) => line.refusal), [
        'refused: no role designer',
      ]);
    },
  );

  test(
    "Given Search's thread showing Claude's start of a designer, and its newest page asked for again twice, "
    'when both answers come in the order asked, each with the refusal on it and the start on the page before, '
    'then the start reads as refused.',
    () async {
      final api = races.HeldPages()
        ..pages[(2, null)] = wire.ChatPage(
          items: [startDesigner, races.reply(20)],
        );
      final container = await races.openSearch(api);
      api.hold = true;
      await races.startOver(api);
      await races.startOver(api);
      final newest = wire.ChatPage(
        items: [races.reply(20), refusedDesigner],
        before: 'c-1',
      );

      await api.letIn(0, newest);
      await api.letIn(1, newest);

      expect(teamLinesIn(container).map((line) => line.refusal), [
        'refused: no role designer',
      ]);
    },
  );

  test(
    "Given Search's newest page asked for again, and a fuller take of Claude's start of a designer from its stream meanwhile, "
    'when the page comes with the start as it was, and then the stream brings the refusal, '
    'then the start reads as refused, in its fuller take.',
    () async {
      final api = races.HeldPages()
        ..pages[(2, null)] = wire.ChatPage(
          items: [startDesigner, races.reply(20)],
        );
      final container = await races.openSearch(api);
      api.hold = true;
      await races.startOver(api);
      await races.bring(api, [fullerDesigner]);

      await api.letIn(
        0,
        wire.ChatPage(items: [startDesigner, races.reply(20)]),
      );
      await races.bring(api, [refusedDesigner]);

      expect(teamLinesIn(container).map((line) => (line.text, line.refusal)), [
        (fullerDesigner.text, 'refused: no role designer'),
      ]);
    },
  );

  testWidgets("Given Search open with Claude's start of a designer shown, "
      'when its newest page is read again with the refusal on it and the start on the page before, '
      'then the start reads as refused.', (tester) async {
    final api = FakeApi()
      ..pages[(2, null)] = wire.ChatPage(
        items: [startDesigner, waitingForDesigner],
      );
    await pumpApp(tester, backend: backendOver(api));
    api.lists.last.add(snapshotOf([searchRow()]));
    await deliver(tester);
    openChat(tester, ChatState.search.id);
    await deliver(tester);
    api.chats[2]!.last.add(wire.ChatEvent(kind: wire.ChatEventKind.resync));
    await deliver(tester);

    api.pages[(2, null)] = wire.ChatPage(
      items: [
        waitingForDesigner,
        resultOf(
          'call-start',
          id: 'i-refused',
          text: 'refused: no role designer',
        ),
      ],
      before: 'c-1',
    );
    api.chats[2]!.last.add(
      wire.ChatEvent(kind: wire.ChatEventKind.transcriptSwitched),
    );
    await deliver(tester);
    await settle(tester);

    expect(queue.inThread('Not started: designer'), findsOneWidget);
    expect(queue.inThread('Started designer'), findsNothing);
  });

  test(
    "Given Search's newest page with Claude's worktree and the path the CLI printed after it, "
    'when the app reads it, '
    'then the worktree has that path.',
    () async {
      final api = FakeApi()
        ..pages[(2, null)] = wire.ChatPage(
          items: [
            makeWorktree,
            resultOf('call-worktree', id: 'i-path', text: '$worktreePath\n'),
          ],
        );

      final page = await backendOver(api).page(ChatState.search.id);

      expect(page.items.map((item) => (item as TeamCall).path), [worktreePath]);
    },
  );

  test(
    "Given Search's newest page with Codex's worktree, the path in its result, "
    'when the app reads it, '
    'then the worktree has that path.',
    () async {
      final api = FakeApi()
        ..pages[(2, null)] = wire.ChatPage(
          items: [
            teamItem(
              wire.ChatItemKind.madeWorktree,
              id: 'i-worktree',
              callId: 'call-worktree',
              text: 'search-empty-state',
              result: worktreePath,
            ),
          ],
        );

      final page = await backendOver(api).page(ChatState.search.id);

      expect(page.items.map((item) => (item as TeamCall).path), [worktreePath]);
    },
  );

  test(
    "Given Search's newest page with Codex's message to a blocked reviewer, the CLI's refusal in its result, "
    'when the app reads it, '
    'then the message reads as not sent, with what the CLI printed.',
    () async {
      final api = FakeApi()
        ..pages[(2, null)] = wire.ChatPage(
          items: [
            teamItem(
              wire.ChatItemKind.toAgent,
              id: 'i-send',
              callId: 'call-send',
              text: 'Compare A and B for one-handed use.',
              toName: 'reviewer',
              toChatId: 23,
              result: 'not sent: reviewer is blocked',
            ),
          ],
        );

      final page = await backendOver(api).page(ChatState.search.id);

      expect(page.items.map((item) => (item as TeamCall).refusal), [
        'not sent: reviewer is blocked',
      ]);
    },
  );

  test(
    "Given Search's stream with Claude's message to the reviewer and the CLI's refusal after it, "
    'when the stream brings the message again, '
    'then it reads as not sent, with what the CLI printed.',
    () async {
      final api = FakeApi();
      final changes = heard(backendOver(api).watchThread(ChatState.search.id));
      await pumpEventQueue();
      await api.tell(2, wire.ChatEvent(kind: wire.ChatEventKind.resync));
      await api.tell(
        2,
        wire.ChatEvent(
          kind: wire.ChatEventKind.items,
          items: [
            sendReviewer,
            resultOf(
              'call-send',
              id: 'i-not-sent',
              text: 'not sent: reviewer is blocked',
            ),
          ],
        ),
      );

      await api.tell(
        2,
        wire.ChatEvent(kind: wire.ChatEventKind.items, items: [sendReviewer]),
      );

      expect(changes.last.items.map((item) => (item as TeamCall).refusal), [
        'not sent: reviewer is blocked',
      ]);
    },
  );

  test("Given Search's thread with Claude's worktree line from its stream, "
      'when the path the CLI printed comes on the stream, '
      'then the line has that path.', () async {
    final api = races.HeldPages()
      ..pages[(2, null)] = wire.ChatPage(items: [races.reply(20)]);
    final container = await races.openSearch(api);
    await races.bring(api, [makeWorktree]);

    await races.bring(api, [
      resultOf('call-worktree', id: 'i-path', text: worktreePath),
    ]);

    expect(teamLinesIn(container).map((line) => line.path), [worktreePath]);
  });

  test(
    'Given the server listing Search with its reviewer, and the reviewer, '
    'when its snapshot comes, '
    'then Search has its member and the reviewer its coordinator and its name in the team.',
    () async {
      final api = FakeApi();
      final lists = heard(backendOver(api).watchChats());
      await pumpEventQueue();

      await api.list(
        snapshotOf([
          searchRow().copyWith(
            members: [wire.TeamMember(chatId: 23, name: 'reviewer')],
          ),
          wire.ChatListRow(
            chatId: 23,
            name: 'Second opinion on both layouts',
            avatarSeed: 'aakn',
            cwd: '/home/you/code/Larch',
            agentKind: wire.AgentKind.codex,
            agentId: 't12',
            pendingApprovals: [],
            createdAt: createdAt,
            coordinatorChatId: 2,
            memberName: 'reviewer',
          ),
        ]),
      );

      expect(lists.last.map((chat) => chat.members), [
        [const Member(chat: ChatId(23), name: 'reviewer')],
        isEmpty,
      ]);
      expect(lists.last.map((chat) => (chat.coordinator, chat.memberName)), [
        (null, null),
        (ChatState.search.id, 'reviewer'),
      ]);
    },
  );
}
