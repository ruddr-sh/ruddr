import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/live_terminal.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_api.dart';
import '../support/fixtures.dart';
import '../support/wire_fixtures.dart';

/// Search's row as the server lists it.
wire.ChatListRow searchRow({String? agentId = 't8'}) => wire.ChatListRow(
  chatId: 2,
  name: 'Search',
  avatarSeed: 'aae2',
  cwd: '/home/you/code/Larch',
  agentKind: wire.AgentKind.claude,
  agentId: agentId,
  pendingApprovals: [],
  latestMessage: ChatState.search.latest,
  latestMessageAt: ChatState.search.latestAt,
  createdAt: createdAt,
);

/// A snapshot of [rows].
wire.ChatListEvent snapshotOf(List<wire.ChatListRow> rows) =>
    wire.ChatListEvent(kind: wire.ChatListEventKind.snapshot, rows: rows);

/// A backend over [api] that opens a dropped stream again at once.
ServerBackend backendOver(FakeApi api) =>
    ServerBackend(api, wait: (_) => Duration.zero);

/// Listens to [stream] for the test, keeping what it says.
List<T> heard<T>(Stream<T> stream) {
  final events = <T>[];
  final listening = stream.listen(events.add);
  addTearDown(listening.cancel);
  return events;
}

void main() {
  group('Given the rail\'s rows from the server,', () {
    late FakeApi api;
    late List<List<Chat>> lists;

    setUp(() async {
      api = FakeApi();
      lists = heard(backendOver(api).watchChats());
      await pumpEventQueue();
    });

    test('when its snapshot comes, '
        'then the app lists its chats.', () async {
      await api.list(snapshotOf([retryFixRow(), searchRow()]));

      expect(lists.last.map((chat) => chat.name), ['Retry fix', 'Search']);
    });

    test('when a chat is added, '
        'then the app lists it too.', () async {
      await api.list(snapshotOf([retryFixRow()]));

      await api.list(
        wire.ChatListEvent(
          kind: wire.ChatListEventKind.added,
          row: searchRow(),
        ),
      );

      expect(lists.last.map((chat) => chat.name), ['Retry fix', 'Search']);
    });

    test('when a chat changes, '
        'then the app lists it as it is now.', () async {
      await api.list(snapshotOf([retryFixRow(name: null), searchRow()]));

      await api.list(
        wire.ChatListEvent(
          kind: wire.ChatListEventKind.changed,
          row: retryFixRow(),
        ),
      );

      expect(lists.last.map((chat) => chat.name), ['Retry fix', 'Search']);
    });

    test('when a chat is removed, '
        'then the app lists it no more.', () async {
      await api.list(snapshotOf([retryFixRow(), searchRow()]));

      await api.list(
        wire.ChatListEvent(kind: wire.ChatListEventKind.removed, chatId: 1),
      );

      expect(lists.last.map((chat) => chat.name), ['Search']);
    });

    test('when an event of a kind the app doesn\'t know comes, '
        'then the list stays as it was.', () async {
      await api.list(snapshotOf([retryFixRow()]));

      await api.list(
        wire.ChatListEvent(kind: wire.ChatListEventKind.unknown, chatId: 1),
      );

      expect(lists, hasLength(1));
    });

    test('when the connection drops and the server lists anew, '
        'then the app lists the new snapshot.', () async {
      await api.list(snapshotOf([retryFixRow()]));

      await api.drop();
      await api.list(snapshotOf([searchRow()]));

      expect(api.lists, hasLength(2));
      expect(lists.last.map((chat) => chat.name), ['Search']);
    });
  });

  group('Given Retry fix at Claude\'s own dialog,', () {
    late FakeApi api;
    late ServerBackend backend;
    late List<List<Chat>> lists;

    setUp(() async {
      api = FakeApi();
      backend = backendOver(api);
      lists = heard(backend.watchChats());
      await pumpEventQueue();
      await api.list(
        snapshotOf([
          retryFixRow(
            status: statusOf(wire.AgentState.blocked, blockKind: 'permission'),
            approvals: [pushRequest(kind: wire.ApprovalKind.dialog)],
          ),
        ]),
      );
    });

    test('when its chat\'s stream starts with the screen, '
        'then the dialog\'s Allow? shows it.', () async {
      heard(backend.watchThread(const ChatId(1)));
      await pumpEventQueue();

      await api.tell(
        1,
        wire.ChatEvent(
          kind: wire.ChatEventKind.resync,
          approvals: [pushRequest(kind: wire.ApprovalKind.dialog)],
          screenText: FailedState.screen,
        ),
      );

      expect(lists.last.single.approvals.single.screen, FailedState.screen);
    });

    test('when its agent\'s screen changes as it needs you, '
        'then the chat shows the new screen.', () async {
      heard(backend.watchThread(const ChatId(1)));
      await pumpEventQueue();
      await api.tell(
        1,
        wire.ChatEvent(
          kind: wire.ChatEventKind.resync,
          screenText: FailedState.screen,
        ),
      );

      await api.tell(
        1,
        wire.ChatEvent(
          kind: wire.ChatEventKind.needsAttention,
          screenText: 'Which branch?',
        ),
      );

      expect(lists.last.single.attention, 'Which branch?');
    });
  });

  group('Given Search listed, its agent in t8,', () {
    late FakeApi api;
    late ServerBackend backend;

    setUp(() async {
      api = FakeApi();
      backend = backendOver(api);
      heard(backend.watchChats());
      await pumpEventQueue();
      await api.list(snapshotOf([searchRow()]));
    });

    test('when you send a message, '
        "then it goes to Search's chat, which gives it to t8.", () async {
      await backend.send(ChatState.search.id, 'Both widths, please.');

      expect(api.calls, [
        ['sendToChat', 2, 'Both widths, please.'],
      ]);
    });

    test('when you send a note to it, which keeps its draft, '
        "then it goes to Search's chat, saying it keeps the draft.", () async {
      await backend.send(
        ChatState.search.id,
        'Both widths, please.',
        keepsDraft: true,
      );

      expect(api.calls, [
        ['sendToChat', 2, 'Both widths, please.', 'keepsDraft'],
      ]);
    });

    test('when you stage what its box holds, '
        "then its words go to Search's chat as a staged message.", () async {
      await backend.stage(ChatState.search.id, 'Both widths, please.');

      expect(api.calls, [
        ['stage', 2, 'Both widths, please.'],
      ]);
    });

    test(
      'when you stage what its box holds, '
      'then the draft the server stored comes with its staged messages, the newest first.',
      () async {
        api.stagedAnswer = wire.ChatDraft(
          text: '',
          at: DateTime.utc(2026, 11, 16, 16, 9),
          version: 4,
          staged: [
            wire.StagedMessage(
              id: 4,
              text: 'Both widths, please.',
              at: DateTime.utc(2026, 11, 16, 16, 9),
            ),
            wire.StagedMessage(
              id: 2,
              text: 'Keep the hint.',
              at: DateTime.utc(2026, 11, 16, 15, 58),
            ),
          ],
        );

        final draft = await backend.stage(
          ChatState.search.id,
          'Both widths, please.',
        );

        expect(draft.staged, [
          StagedMessage(
            id: 4,
            text: 'Both widths, please.',
            at: DateTime.utc(2026, 11, 16, 16, 9),
          ),
          StagedMessage(
            id: 2,
            text: 'Keep the hint.',
            at: DateTime.utc(2026, 11, 16, 15, 58),
          ),
        ]);
      },
    );

    test('when you bring back its staged message 4, '
        "then Search's chat brings back 4.", () async {
      await backend.bringBack(ChatState.search.id, 4);

      expect(api.calls, [
        ['bringBack', 2, 4],
      ]);
    });

    test('when you discard its staged message 4, '
        "then Search's chat discards 4.", () async {
      await backend.discardStaged(ChatState.search.id, 4);

      expect(api.calls, [
        ['discardStaged', 2, 4],
      ]);
    });

    test('when you interrupt it, '
        'then t8\'s stop key is pressed.', () async {
      await backend.interrupt(ChatState.search.id);

      expect(api.calls, [
        ['interrupt', 't8'],
      ]);
    });

    test(
      'when its terminal is watched and the server sends its size and its output, '
      "then Search's chat's terminal comes, its size and its output each as the app's own.",
      () async {
        final heard = <TerminalEvent>[];
        final watch = backend
            .terminal(ChatState.search.id, const Stream.empty())
            .listen(heard.add);
        addTearDown(watch.cancel);
        await pumpEventQueue();
        api.terminalWatches.single.events
          ..add(
            wire.TerminalEvent(
              kind: wire.TerminalEventKind.size,
              cols: 120,
              rows: 40,
            ),
          )
          ..add(
            wire.TerminalEvent(
              kind: wire.TerminalEventKind.output,
              bytes: ByteData.sublistView(utf8.encode('⏺ Pushed.')),
            ),
          );
        await pumpEventQueue();

        expect(api.calls, [
          ['terminal', 2],
        ]);
        expect(heard, [
          const TerminalSized(cols: 120, rows: 40),
          TerminalOutput(utf8.encode('⏺ Pushed.')),
        ]);
      },
    );

    test(
      "when its terminal is watched and hc's connection goes, its program running on, "
      'then it is watched again, the drop told and no error.',
      () async {
        final heard = <TerminalEvent>[];
        final errors = <Object>[];
        final watch = backend
            .terminal(ChatState.search.id, const Stream.empty())
            .listen(heard.add, onError: errors.add);
        addTearDown(watch.cancel);
        await pumpEventQueue();
        api.terminalWatches.single.events.addError(
          wire.AgentException(
            kind: wire.AgentErrorKind.unavailable,
            message: 'hc connection lost',
          ),
        );
        await api.terminalWatches.single.events.close();
        await pumpEventQueue();

        expect(api.terminalWatches, hasLength(2));
        expect(heard, [const TerminalDropped()]);
        expect(errors, isEmpty);
      },
    );

    test(
      'when its terminal is watched and the server sends a kind the app doesn\'t know and a size missing its rows, '
      'then the app leaves both out.',
      () async {
        final heard = <TerminalEvent>[];
        final watch = backend
            .terminal(ChatState.search.id, const Stream.empty())
            .listen(heard.add);
        addTearDown(watch.cancel);
        await pumpEventQueue();
        api.terminalWatches.single.events
          ..add(wire.TerminalEvent(kind: wire.TerminalEventKind.unknown))
          ..add(
            wire.TerminalEvent(kind: wire.TerminalEventKind.size, cols: 120),
          )
          ..add(
            wire.TerminalEvent(
              kind: wire.TerminalEventKind.output,
              bytes: ByteData.sublistView(utf8.encode('⏺ Pushed.')),
            ),
          );
        await pumpEventQueue();

        expect(heard, [TerminalOutput(utf8.encode('⏺ Pushed.'))]);
      },
    );

    group(
      'when its terminal is watched and its program ends, the server sending its end and closing its watch,',
      () {
        late List<TerminalEvent> heard;
        late bool closed;

        setUp(() async {
          heard = [];
          closed = false;
          final watch = backend
              .terminal(ChatState.search.id, const Stream.empty())
              .listen(heard.add, onDone: () => closed = true);
          addTearDown(watch.cancel);
          await pumpEventQueue();
          api.terminalWatches.single.events.add(
            wire.TerminalEvent(
              kind: wire.TerminalEventKind.ended,
              reason: 'exited',
              exitCode: 0,
            ),
          );
          await api.terminalWatches.single.events.close();
          await pumpEventQueue();
        });

        test('then the watch gets its end, and closes.', () {
          expect(heard, [const TerminalEnded()]);
          expect(closed, isTrue);
        });

        test('then the terminal is watched no more.', () {
          expect(api.terminalWatches, hasLength(1));
        });
      },
    );

    test(
      'when its terminal is watched and the server sends its end by the restart of its PC at 14:05, '
      'then the watch says that the restart ended it, and when.',
      () async {
        final heard = <TerminalEvent>[];
        final watch = backend
            .terminal(ChatState.search.id, const Stream.empty())
            .listen(heard.add);
        addTearDown(watch.cancel);
        await pumpEventQueue();

        api.terminalWatches.single.events.add(
          wire.TerminalEvent(
            kind: wire.TerminalEventKind.ended,
            reason: 'stopped_by_restart',
            endedAt: DateTime.utc(2026, 11, 6, 14, 5),
          ),
        );
        await pumpEventQueue();

        expect(heard, [
          TerminalEnded(at: DateTime.utc(2026, 11, 6, 14, 5), restarted: true),
        ]);
      },
    );

    group(
      "when its terminal is watched from a view 131 by 60 and the server's connection drops,",
      () {
        late List<TerminalEvent> heard;
        late StreamController<TerminalViewEvent> view;

        setUp(() async {
          heard = [];
          view = StreamController<TerminalViewEvent>();
          final watch = backend
              .terminal(ChatState.search.id, view.stream)
              .listen(heard.add);
          addTearDown(watch.cancel);
          view.add(const TerminalViewSized(cols: 131, rows: 60));
          await pumpEventQueue();
          api.terminalWatches.single.events.add(
            wire.TerminalEvent(
              kind: wire.TerminalEventKind.size,
              cols: 120,
              rows: 40,
            ),
          );
          view.add(const TerminalDrawn(512));
          await pumpEventQueue();
          api.terminalWatches.single.events.addError(
            const wire.WebSocketClosedException(),
          );
          await api.terminalWatches.single.events.close();
          await pumpEventQueue();
          api.terminalWatches.last.events.add(
            wire.TerminalEvent(
              kind: wire.TerminalEventKind.size,
              cols: 100,
              rows: 30,
            ),
          );
          view.add(const TerminalDrawn(64));
          await pumpEventQueue();
        });

        test(
          "then it is watched again, the drop told between the two watches' events.",
          () {
            expect(api.terminalWatches, hasLength(2));
            expect(heard, [
              const TerminalSized(cols: 120, rows: 40),
              const TerminalDropped(),
              const TerminalSized(cols: 100, rows: 30),
            ]);
          },
        );

        test(
          "then each watch hears the view's size first, then each count of what was drawn while it was open.",
          () {
            expect(api.terminalWatches.first.told.map(toldOf), [
              ['size', 131, 60],
              ['drawn', 512],
            ]);
            expect(api.terminalWatches.last.told.map(toldOf), [
              ['size', 131, 60],
              ['drawn', 64],
            ]);
          },
        );
      },
    );

    test('when the server refuses its terminal, '
        'then the watch fails with the server\'s words.', () async {
      api.terminalRefusal = wire.AgentException(
        kind: wire.AgentErrorKind.stopped,
        message: 'chat 2 has no live agent',
      );

      final watch = backend
          .terminal(ChatState.search.id, const Stream.empty())
          .toList();

      await expectLater(
        watch,
        throwsA(
          isA<Refused>().having(
            (refusal) => refusal.reason,
            'reason',
            'Chat 2 has no live agent.',
          ),
        ),
      );
    });

    test(
      "when the app's view tells its size, how much of its terminal it drew and what you typed, "
      'then the server hears each, in order.',
      () async {
        final watch = backend
            .terminal(
              ChatState.search.id,
              Stream.fromIterable([
                const TerminalViewSized(cols: 131, rows: 60),
                const TerminalDrawn(512),
                TerminalTyped(utf8.encode('?')),
                const TerminalDrawn(2048),
              ]),
            )
            .listen((_) {});
        addTearDown(watch.cancel);
        await pumpEventQueue();

        expect(api.terminalWatches.single.told.map(toldOf), [
          ['size', 131, 60],
          ['drawn', 512],
          ['input', '?'],
          ['drawn', 2048],
        ]);
      },
    );

    test(
      'when its terminal is watched and the server sends a size narrower than the readers need, '
      "then Search's chat's terminal comes at that size, narrow.",
      () async {
        final heard = <TerminalEvent>[];
        final watch = backend
            .terminal(ChatState.search.id, const Stream.empty())
            .listen(heard.add);
        addTearDown(watch.cancel);
        await pumpEventQueue();
        api.terminalWatches.single.events.add(
          wire.TerminalEvent(
            kind: wire.TerminalEventKind.size,
            cols: 56,
            rows: 40,
            narrow: true,
          ),
        );
        await pumpEventQueue();

        expect(heard, [const TerminalSized(cols: 56, rows: 40, narrow: true)]);
      },
    );

    test('when you allow its Allow?, '
        'then the server gets the answer for it.', () async {
      await backend.answer(
        ChatState.search.id,
        Approval(
          id: 'push',
          summary: 'git push origin fix/sync-retry',
          requestedAt: DateTime.utc(2026, 11, 6, 14, 30),
        ),
        allow: true,
      );

      expect(api.calls, [
        ['answer', 'push', true],
      ]);
    });
  });

  test(
    'Given Search listed with no agent, as while it is paused or starts, '
    'when you send a message, '
    "then it goes to Search's chat, whose server keeps it or refuses it.",
    () async {
      final api = FakeApi();
      final backend = backendOver(api);
      heard(backend.watchChats());
      await pumpEventQueue();
      await api.list(snapshotOf([searchRow(agentId: null)]));

      await backend.send(ChatState.search.id, 'Both widths, please.');

      expect(api.calls, [
        ['sendToChat', 2, 'Both widths, please.'],
      ]);
    },
  );

  test(
    'Given a new chat, '
    'when its agent starts, '
    'then the server starts Codex in its folder with its task and its avatar\'s seed, and the chat is the server\'s.',
    () async {
      final api = FakeApi();

      final chat = await backendOver(api).launch(
        kind: AgentKind.codex,
        folder: '~/code/kestrel',
        task: 'Next: the empty state for Search.',
        seed: 'as56',
      );

      expect(chat, const ChatId(9));
      expect(api.calls, [
        [
          'launch',
          wire.AgentKind.codex,
          '~/code/kestrel',
          'Next: the empty state for Search.',
          'as56',
          null,
        ],
      ]);
    },
  );

  test('Given a new chat, '
      'when its agent starts under the id w1-7, '
      'then the server is asked to start it under w1-7.', () async {
    final api = FakeApi();

    await backendOver(api).launch(
      kind: AgentKind.codex,
      folder: '~/code/kestrel',
      task: 'Next: the empty state for Search.',
      seed: 'as56',
      sendId: 'w1-7',
    );

    expect(api.sendIds, ['w1-7']);
  });

  test(
    'Given Search\'s newest page on the server, '
    'when the app reads it, '
    'then it has the page\'s items and where the page before ends.',
    () async {
      final api = FakeApi()
        ..pages[(2, null)] = wire.ChatPage(
          items: [
            itemOfKind(wire.ChatItemKind.assistantText, text: 'Pushed.'),
            itemOfKind(wire.ChatItemKind.toolResult),
          ],
          before: 'c-1',
        );

      final page = await backendOver(api).page(ChatState.search.id);

      expect(page.items.map((item) => (item as AgentMessage).text), [
        'Pushed.',
      ]);
      expect(page.before, 'c-1');
    },
  );

  test(
    "Given Search's newest page on the server, saying it begins in a turn you didn't start, right after the agent's words, and that the call its notice names was made in a turn of yours, "
    'when the app reads it, '
    'then the page says the same.',
    () async {
      final api = FakeApi()
        ..pages[(2, null)] = wire.ChatPage(
          items: [
            itemOfKind(
              wire.ChatItemKind.notice,
              text: 'Background command "flutter test" completed',
            ),
          ],
          before: 'c-1',
          lead: wire.ChatPageLead(
            yours: false,
            turnEnded: true,
            yourCalls: ['call-1'],
          ),
        );

      final page = await backendOver(api).page(ChatState.search.id);

      expect(
        [page.lead?.yours, page.lead?.turnEnded, page.lead?.yourCalls],
        [
          false,
          true,
          {'call-1'},
        ],
      );
    },
  );

  test(
    "Given Search's newest page on the server, holding the line of the push's Allow? that you allowed, "
    'when the app reads it, '
    "then it has the page's items in its order, the Allow?'s line among them.",
    () async {
      final api = FakeApi()
        ..pages[(2, null)] = wire.ChatPage(
          items: [
            pushLine(end: wire.ApprovalEnd.allowed),
            itemOfKind(wire.ChatItemKind.assistantText, text: 'Pushed.'),
          ],
          before: 'c-1',
        );

      final page = await backendOver(api).page(ChatState.search.id);

      expect(
        [
          for (final item in page.items)
            switch (item) {
              ApprovalLine(:final id, :final end) => (id, end.label),
              AgentMessage(:final id, :final text) => (id, text),
              _ => (item.id, null),
            },
        ],
        [('approval:push', 'Allowed'), ('i-1', 'Pushed.')],
      );
    },
  );

  group('Given Search\'s thread followed,', () {
    late FakeApi api;
    late List<ThreadChange> changes;

    setUp(() async {
      api = FakeApi();
      changes = heard(backendOver(api).watchThread(ChatState.search.id));
      await pumpEventQueue();
    });

    test('when its stream starts with your queued message, '
        'then the thread takes it, as its start.', () async {
      await api.tell(
        2,
        wire.ChatEvent(
          kind: wire.ChatEventKind.resync,
          items: [
            itemOfKind(
              wire.ChatItemKind.userText,
              text: 'And the same in dark theme.',
              queued: true,
            ),
          ],
        ),
      );

      expect(
        changes.map(
          (change) => (change.items.length, change.resync, change.reread),
        ),
        [(1, false, false)],
      );
    });

    test("when the push's Allow? goes and the stream brings its line, "
        'then the thread takes that line.', () async {
      await api.tell(
        2,
        wire.ChatEvent(
          kind: wire.ChatEventKind.approvalResolved,
          items: [pushLine(end: wire.ApprovalEnd.denied)],
        ),
      );

      expect(
        [
          for (final change in changes)
            for (final item in change.items)
              if (item case ApprovalLine(:final id, :final end)) (id, end),
        ],
        [('approval:push', ApprovalEnd.denied)],
      );
    });

    test(
      "when its stream starts with the lines of its Allow?s that went, the push's among them, "
      'then the thread takes them to place among what it holds.',
      () async {
        await api.tell(
          2,
          wire.ChatEvent(
            kind: wire.ChatEventKind.resync,
            approvalLines: [pushLine(end: wire.ApprovalEnd.noAnswer)],
          ),
        );

        expect(
          [
            for (final change in changes)
              for (final line in change.lines) (line.id, line.end),
          ],
          [('approval:push', ApprovalEnd.noAnswer)],
        );
      },
    );

    test('when the agent takes your queued message, '
        'then the thread loses it.', () async {
      await api.tell(
        2,
        wire.ChatEvent(
          kind: wire.ChatEventKind.resync,
          items: [
            itemOfKind(
              wire.ChatItemKind.userText,
              text: 'And the same in dark theme.',
              queued: true,
            ),
          ],
        ),
      );

      await api.tell(
        2,
        wire.ChatEvent(kind: wire.ChatEventKind.items, removedIds: ['i-1']),
      );

      expect(changes.last.gone, ['i-1']);
    });

    test(
      'when the connection drops and the stream starts again, '
      'then the thread takes the queued messages as all there are, and reads its newest page again.',
      () async {
        await api.tell(2, wire.ChatEvent(kind: wire.ChatEventKind.resync));

        await api.drop();
        await api.tell(
          2,
          wire.ChatEvent(
            kind: wire.ChatEventKind.resync,
            items: [
              itemOfKind(
                wire.ChatItemKind.userText,
                text: 'And the same in dark theme.',
                queued: true,
              ),
            ],
          ),
        );

        expect(api.chats[2], hasLength(2));
        expect(
          (changes.last.items.length, changes.last.resync, changes.last.reread),
          (1, true, true),
        );
      },
    );

    test('when the agent\'s transcript switches, '
        'then the thread reads its newest page again.', () async {
      await api.tell(2, wire.ChatEvent(kind: wire.ChatEventKind.resync));

      await api.tell(
        2,
        wire.ChatEvent(kind: wire.ChatEventKind.transcriptSwitched),
      );

      expect((changes.last.resync, changes.last.reread), (false, true));
    });

    test('when its stream starts with when Claude deletes its history, '
        'then the thread hears that day.', () async {
      await api.tell(
        2,
        wire.ChatEvent(
          kind: wire.ChatEventKind.resync,
          historyExpiresAt: DateTime.utc(2026, 11, 18, 9, 40),
        ),
      );

      expect(changes.single.expiry?.at, DateTime.utc(2026, 11, 18, 9, 40));
    });

    test('when the day Claude deletes its history moves, '
        'then the thread hears the new day.', () async {
      await api.tell(
        2,
        wire.ChatEvent(
          kind: wire.ChatEventKind.resync,
          historyExpiresAt: DateTime.utc(2026, 11, 18, 9, 40),
        ),
      );

      await api.tell(
        2,
        wire.ChatEvent(
          kind: wire.ChatEventKind.historyExpiry,
          historyExpiresAt: DateTime.utc(2026, 12, 18, 9, 40),
        ),
      );

      expect(changes.last.expiry?.at, DateTime.utc(2026, 12, 18, 9, 40));
    });

    test('when its stream starts with no day, '
        'then the thread hears Claude deletes none of its history.', () async {
      await api.tell(2, wire.ChatEvent(kind: wire.ChatEventKind.resync));

      expect(
        changes.single.expiry,
        isA<HistoryExpiry>().having((expiry) => expiry.at, 'its day', isNull),
      );
    });

    test('when Claude no longer deletes any of its history, '
        'then the thread hears there is no day.', () async {
      await api.tell(
        2,
        wire.ChatEvent(
          kind: wire.ChatEventKind.resync,
          historyExpiresAt: DateTime.utc(2026, 11, 18, 9, 40),
        ),
      );

      await api.tell(2, wire.ChatEvent(kind: wire.ChatEventKind.historyExpiry));

      expect(
        changes.last.expiry,
        isA<HistoryExpiry>().having((expiry) => expiry.at, 'its day', isNull),
      );
    });

    test('when its status, an answer and the end of a turn come, '
        'then the thread changes for none of them.', () async {
      await api.tell(2, wire.ChatEvent(kind: wire.ChatEventKind.resync));

      await api.tell(
        2,
        wire.ChatEvent(
          kind: wire.ChatEventKind.status,
          status: statusOf(wire.AgentState.done),
        ),
      );
      await api.tell(
        2,
        wire.ChatEvent(
          kind: wire.ChatEventKind.approvalResolved,
          approvalId: 'push',
        ),
      );
      await api.tell(
        2,
        wire.ChatEvent(
          kind: wire.ChatEventKind.turnFinished,
          duration: const Duration(seconds: 3),
        ),
      );

      expect(changes, hasLength(1));
    });
  });
}

/// What a terminal's view told its watch: its kind's name, then its size,
/// its count drawn, or what was typed, as text.
List<Object?> toldOf(wire.TerminalView view) => [
  view.kind.name,
  ?view.cols,
  ?view.rows,
  ?view.drawn,
  if (view.bytes case final bytes?) utf8.decode(Uint8List.sublistView(bytes)),
];
