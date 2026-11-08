import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

import '../support/fixtures.dart';

/// [chat]'s row in [backend]'s list now.
Future<Chat> rowOf(FakeBackend backend, ChatId chat) async =>
    (await backend.watchChats().first).singleWhere((each) => each.id == chat);

/// What [backend] keeps for [chat]'s agent until it is up, as the live tail
/// a window opening its thread now would start with: nothing at all when
/// nothing is queued.
Future<List<YourMessage>> keptIn(FakeBackend backend, ChatId chat) async {
  final changes = <ThreadChange>[];
  final tail = backend.watchThread(chat).listen(changes.add);
  await pumpEventQueue();
  await tail.cancel();
  return [
    for (final change in changes)
      for (final item in change.items)
        if (item case final YourMessage message when message.held) message,
  ];
}

/// The lines of the pauses and resumes in [chat]'s thread, oldest first.
Future<List<Pause>> pausesIn(FakeBackend backend, ChatId chat) async => [
  for (final item in (await backend.page(chat)).items)
    if (item case final Pause pause) pause,
];

void main() {
  test("Given Search's team at rest, "
      'when Search is paused, '
      'then its members and Search are paused, with no terminals.', () async {
    final backend = FakeBackend(chats: PauseOneState.atRest);
    final team = [
      TeamState.search.id,
      TeamState.prototyper.id,
      TeamState.implementer.id,
      TeamState.reviewer.id,
    ];

    await backend.pause(TeamState.search.id);

    final rows = [for (final chat in team) await rowOf(backend, chat)];
    expect([for (final row in rows) row.paused], [true, true, true, true]);
    expect([for (final row in rows) row.agentId], [null, null, null, null]);
  });

  test(
    "Given Search's team at rest, its reviewer paused, "
    'when Search is paused, '
    "then Search's thread has its members' pauses and then its own.",
    () async {
      final backend = FakeBackend(chats: PauseOneState.atRest);

      await backend.pause(TeamState.search.id);

      final lines = await pausesIn(backend, TeamState.search.id);
      expect(
        [for (final line in lines) line.member],
        ['prototyper', 'implementer', null],
      );
    },
  );

  test("Given Search's team at rest, "
      'when Search is paused, '
      "then the prototyper's thread has its own pause.", () async {
    final backend = FakeBackend(chats: PauseOneState.atRest);

    await backend.pause(TeamState.search.id);

    final lines = await pausesIn(backend, TeamState.prototyper.id);
    expect(
      [for (final line in lines) (line.member, line.resumed)],
      [(null, false)],
    );
  });

  test("Given Search's reviewer paused, "
      'when a message naming @reviewer is sent to Search, '
      'then Search keeps it for the reviewer, which it wakes.', () async {
    final backend = FakeBackend(chats: PauseOneState.atRest);

    await backend.send(TeamState.search.id, 'Ask @reviewer for a second pass.');

    final kept = await keptIn(backend, TeamState.search.id);
    expect(
      [for (final message in kept) message.heldFor],
      [PauseOneState.reviewer.id],
    );
    expect(backend.woken, [PauseOneState.reviewer.id]);
  });

  test('Given Search paused, '
      'when a message is sent to it, '
      'then it keeps it for its own agent, which it wakes.', () async {
    final backend = FakeBackend(chats: PauseOneState.atRest);
    await backend.pause(TeamState.search.id);

    await backend.send(TeamState.search.id, 'Back to the empty state.');

    final kept = await keptIn(backend, TeamState.search.id);
    expect(
      [for (final message in kept) message.text],
      ['Back to the empty state.'],
    );
    expect(backend.woken, [TeamState.search.id]);
  });

  test("Given a message kept for Search's paused reviewer, "
      'when another message is sent to Search, '
      'then it is kept too, behind the first.', () async {
    final backend = FakeBackend(chats: PauseOneState.atRest);
    await backend.send(TeamState.search.id, 'Ask @reviewer for a second pass.');

    await backend.send(TeamState.search.id, 'And the dark theme.');

    final kept = await keptIn(backend, TeamState.search.id);
    expect(
      [for (final message in kept) message.text],
      ['Ask @reviewer for a second pass.', 'And the dark theme.'],
    );
  });

  test(
    "Given a message kept for Search's paused reviewer, and another kept behind it, "
    'when the reviewer resumes, '
    "then both go into Search's thread as sent, in order, kept no more.",
    () async {
      final backend = FakeBackend(chats: PauseOneState.atRest);
      await backend.send(
        TeamState.search.id,
        'Ask @reviewer for a second pass.',
      );
      await backend.send(TeamState.search.id, 'And the dark theme.');

      await backend.resume(PauseOneState.reviewer.id);

      final page = await backend.page(TeamState.search.id);
      final kept = await keptIn(backend, TeamState.search.id);
      expect(
        [
          for (final item in page.items)
            if (item case YourMessage(:final text)) text,
        ],
        ['Ask @reviewer for a second pass.', 'And the dark theme.'],
      );
      expect(kept, isEmpty);
    },
  );

  test(
    "Given a message kept for Search's paused reviewer, "
    'when the reviewer resumes, '
    "then the message goes into Search's thread as sent, kept no more.",
    () async {
      final backend = FakeBackend(chats: PauseOneState.atRest);
      await backend.send(
        TeamState.search.id,
        'Ask @reviewer for a second pass.',
      );

      await backend.resume(PauseOneState.reviewer.id);

      final page = await backend.page(TeamState.search.id);
      final kept = await keptIn(backend, TeamState.search.id);
      expect(
        [
          for (final item in page.items)
            if (item case YourMessage(:final text)) text,
        ],
        ['Ask @reviewer for a second pass.'],
      );
      expect(kept, isEmpty);
    },
  );

  test("Given Search's reviewer paused, "
      'when it resumes, '
      'then it is at a terminal again, not paused.', () async {
    final backend = FakeBackend(chats: PauseOneState.atRest);

    await backend.resume(PauseOneState.reviewer.id);

    final row = await rowOf(backend, PauseOneState.reviewer.id);
    expect(row.paused, isFalse);
    expect(row.agentId, isNotNull);
  });

  test("Given a message kept for Search's paused reviewer, "
      'when it is cancelled, '
      'then Search keeps it no more.', () async {
    final backend = FakeBackend(chats: PauseOneState.atRest);
    await backend.send(TeamState.search.id, 'Ask @reviewer for a second pass.');
    final kept = await keptIn(backend, TeamState.search.id);

    await backend.cancel(TeamState.search.id, kept.single.id);

    expect(await keptIn(backend, TeamState.search.id), isEmpty);
  });

  test(
    "Given a message kept for Search's paused reviewer, and one in Claude's own queue, "
    "when Search's stop key is pressed, "
    'then only the queued one goes in.',
    () async {
      final backend = FakeBackend(
        chats: PauseOneState.atRest,
        threads: {
          TeamState.search.id: [
            YourMessage(
              id: 'live:q:1',
              at: DateTime(2026, 11, 6, 15, 11),
              text: 'And the same in dark theme.',
              queued: true,
            ),
          ],
        },
      );
      await backend.send(
        TeamState.search.id,
        'Ask @reviewer for a second pass.',
      );

      await backend.interrupt(TeamState.search.id);

      final page = await backend.page(TeamState.search.id);
      final kept = await keptIn(backend, TeamState.search.id);
      expect(
        [
          for (final item in page.items)
            if (item case YourMessage(:final text)) text,
        ],
        ['And the same in dark theme.'],
      );
      expect(
        [for (final message in kept) message.text],
        ['Ask @reviewer for a second pass.'],
      );
    },
  );

  test(
    'Given the chats at rest, '
    'when a new chat is launched with its first message, '
    'then the server keeps that message for its agent until it is ready.',
    () async {
      final backend = FakeBackend(chats: ChatState.atRest);

      final chat = await backend.launch(
        kind: AgentKind.claude,
        folder: ChatState.search.folder!,
        task: 'Next: the empty state for Search.',
        seed: 'as56',
      );

      final kept = await keptIn(backend, chat);
      expect(
        [for (final message in kept) message.text],
        ['Next: the empty state for Search.'],
      );
    },
  );

  test('Given a new chat whose first message waits for its agent, '
      'when its agent is ready, '
      'then the message goes into its thread as sent, kept no more.', () async {
    final backend = FakeBackend(chats: ChatState.atRest);
    final chat = await backend.launch(
      kind: AgentKind.claude,
      folder: ChatState.search.folder!,
      task: 'Next: the empty state for Search.',
      seed: 'as56',
    );

    backend.ready(chat);

    final page = await backend.page(chat);
    final kept = await keptIn(backend, chat);
    expect(
      [
        for (final item in page.items)
          if (item case YourMessage(:final text)) text,
      ],
      ['Next: the empty state for Search.'],
    );
    expect(kept, isEmpty);
  });

  test('Given a new chat whose first message waits for its agent, '
      'when another message is sent to it, '
      'then it is kept too, behind the first.', () async {
    final backend = FakeBackend(chats: ChatState.atRest);
    final chat = await backend.launch(
      kind: AgentKind.claude,
      folder: ChatState.search.folder!,
      task: 'Next: the empty state for Search.',
      seed: 'as56',
    );

    await backend.send(chat, 'Both widths, please.');

    final kept = await keptIn(backend, chat);
    expect(
      [for (final message in kept) message.text],
      ['Next: the empty state for Search.', 'Both widths, please.'],
    );
  });

  test(
    'Given a new chat whose first message was cancelled before its agent was ready, '
    'when another message is sent to it, '
    'then that one is kept for the agent instead.',
    () async {
      final backend = FakeBackend(chats: ChatState.atRest);
      final chat = await backend.launch(
        kind: AgentKind.claude,
        folder: ChatState.search.folder!,
        task: 'Next: the empty state for Search.',
        seed: 'as56',
      );
      await backend.cancel(chat, (await keptIn(backend, chat)).single.id);

      await backend.send(chat, 'The dark theme first.');

      final kept = await keptIn(backend, chat);
      expect(
        [for (final message in kept) message.text],
        ['The dark theme first.'],
      );
    },
  );

  test(
    'Given a new chat whose first message was cancelled before its agent was ready, and another sent since, '
    'when its agent is ready, '
    'then the other goes into its thread once, as sent, kept no more.',
    () async {
      final backend = FakeBackend(chats: ChatState.atRest);
      final chat = await backend.launch(
        kind: AgentKind.claude,
        folder: ChatState.search.folder!,
        task: 'Next: the empty state for Search.',
        seed: 'as56',
      );
      await backend.cancel(chat, (await keptIn(backend, chat)).single.id);
      await backend.send(chat, 'The dark theme first.');

      backend.ready(chat);

      final page = await backend.page(chat);
      final kept = await keptIn(backend, chat);
      expect(
        [
          for (final item in page.items)
            if (item case YourMessage(:final text)) text,
        ],
        ['The dark theme first.'],
      );
      expect(kept, isEmpty);
    },
  );
}
