import 'dart:async';

import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/box_draft.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/chat_thread.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/model/shortcuts.dart';

import 'decision_fixtures.dart';
import 'fixtures.dart';

/// Design pages' own threads as design page 11 draws them (v14, lane B):
/// A context with no window, from your message, waiting on you with a
/// reply you haven't read; Pause beside the name, from the agent's
/// message, its last word yours; Done until Clear all, which the agent
/// started; and four resolved; and Sync v2's row above it, saying which
/// thread has news for you. The words are this repository's own work.
abstract final class Threaded {
  /// Design pages, whose agent writes in its threads.
  static final chat = DecisionsPage.designPages.copyWith(
    latest: "On it: page 11, a chat's threads and a page's levels.",
    latestAt: at(15, 32),
  );

  /// A time on the day the page draws.
  static DateTime at(int hour, int minute) =>
      DateTime(2026, 11, 12, hour, minute);

  /// Your question, which A context with no window started from.
  static final askContext = YourMessage(
    id: 'ask-context',
    at: at(14, 2),
    text:
        'Before L67, can the composer show the context when a model sets '
        'no window?',
  );

  /// The agent's answer, which Pause beside the name started from.
  static final answerContext = AgentMessage(
    id: 'answer-context',
    at: at(14, 5),
    text:
        "Yes: the count alone, with no ring. I'll take it as L70, after "
        'L69.',
  );

  /// Your ask for the page, which Reply in thread starts from.
  static final askThreads = YourMessage(
    id: 'ask-threads',
    at: at(15, 30),
    text: "Now the threads page, please: a chat's own, and a page's levels.",
  );

  static final onIt = AgentMessage(
    id: 'on-it',
    at: at(15, 32),
    text: "On it: page 11, a chat's threads and a page's levels.",
  );

  /// Waiting on you: the agent wrote last, and you haven't read it.
  static final context = ChatThread(
    id: const ChatThreadId(1),
    chat: chat.id,
    number: 1,
    topic: 'A context with no window',
    openedAt: at(14, 3),
    fromItem: askContext.id,
    fromAt: askContext.at,
    replies: 4,
    lastAt: at(15, 21),
    lastByAgent: true,
    yoursIn: true,
    agentAt: at(15, 21),
    readAt: at(15, 14),
    waitsOnYou: true,
    unread: true,
  );

  /// A context with no window once its agent resolved it, at 15:40.
  static final contextResolved = ChatThread(
    id: context.id,
    chat: chat.id,
    number: context.number,
    topic: context.topic,
    openedAt: context.openedAt,
    fromItem: context.fromItem,
    fromAt: context.fromAt,
    replies: context.replies,
    lastAt: context.lastAt,
    lastByAgent: true,
    yoursIn: true,
    agentAt: context.agentAt,
    readAt: context.readAt,
    resolvedAt: at(15, 40),
    resolvedByAgent: true,
    unread: true,
  );

  /// A context with no window once its agent replied again, at 15:55,
  /// which you haven't read.
  static final contextReplied = ChatThread(
    id: context.id,
    chat: chat.id,
    number: context.number,
    topic: context.topic,
    openedAt: context.openedAt,
    fromItem: context.fromItem,
    fromAt: context.fromAt,
    replies: context.replies + 1,
    lastAt: at(15, 55),
    lastByAgent: true,
    yoursIn: true,
    agentAt: at(15, 55),
    readAt: context.agentAt,
    waitsOnYou: true,
    unread: true,
  );

  /// The agent's reply in A context with no window at 15:55.
  static final laterReply = AgentMessage(
    id: 'thread:1:m3',
    at: at(15, 55),
    text: 'On the phone, its sheet says the count too.',
  );

  /// Answered: your word is the last.
  static final pause = ChatThread(
    id: const ChatThreadId(2),
    chat: chat.id,
    number: 2,
    topic: 'Pause beside the name',
    openedAt: at(14, 6),
    fromItem: answerContext.id,
    fromAt: answerContext.at,
    replies: 5,
    lastAt: at(14, 40),
    yoursIn: true,
    agentAt: at(14, 35),
    readAt: at(14, 35),
  );

  /// Answered: the agent started it, and you haven't written in it.
  static final done = ChatThread(
    id: const ChatThreadId(3),
    chat: chat.id,
    number: 3,
    topic: 'Done until Clear all',
    openedAt: at(15, 10),
    byAgent: true,
    replies: 1,
    lastAt: at(15, 10),
    lastByAgent: true,
    agentAt: at(15, 10),
    readAt: at(15, 12),
  );

  /// Settled: four the agent started and resolved in the morning.
  static final resolved = [
    for (final (index, topic) in const [
      'Release notes for round 3',
      'The rail at its narrowest',
      'Avatars at 16 px',
      'A door with no count',
    ].indexed)
      ChatThread(
        id: ChatThreadId(10 + index),
        chat: chat.id,
        number: 10 + index,
        topic: topic,
        openedAt: at(9, 10 * index),
        byAgent: true,
        replies: 1,
        lastAt: at(9, 10 * index + 2),
        lastByAgent: true,
        agentAt: at(9, 10 * index + 2),
        readAt: at(9, 10 * index + 3),
        resolvedAt: at(9, 10 * index + 5),
        resolvedByAgent: true,
      ),
  ];

  /// Every thread, in the order they were started.
  static final threads = [...resolved, context, pause, done];

  /// [thread]'s line in the chat, at its message's time or its own.
  static ThreadLine lineOf(ChatThread thread) => ThreadLine(
    id: 'thread:${thread.id.value}',
    at: thread.fromAt ?? thread.openedAt,
    thread: thread.id,
  );

  /// The chat's thread: its messages and its threads' lines.
  static final items = <ThreadItem>[
    for (final thread in resolved) lineOf(thread),
    askContext,
    lineOf(context),
    answerContext,
    lineOf(pause),
    lineOf(done),
    askThreads,
    onIt,
  ];

  /// Each thread's messages: where it started, then yours and the
  /// agent's.
  static final threadItems = <ChatThreadId, List<ThreadItem>>{
    context.id: [
      askContext,
      YourMessage(
        id: 'thread:1:y1',
        at: at(15, 12),
        text: 'Does the tip still say how full it is?',
      ),
      AgentMessage(
        id: 'thread:1:m1',
        at: at(15, 14),
        text:
            "No: without a window there's nothing to be full of. The tip "
            "says the count, and that Claude's settings set no window for "
            'this model.',
      ),
      YourMessage(
        id: 'thread:1:y2',
        at: at(15, 19),
        text: 'Good. And the phone?',
      ),
      AgentMessage(
        id: 'thread:1:m2',
        at: at(15, 21),
        text: 'The same: 212k beside Send, and its sheet says it.',
      ),
    ],
    pause.id: [
      answerContext,
      YourMessage(
        id: 'thread:2:y1',
        at: at(14, 20),
        text:
            "Pause and Resume crowd the panel's buttons. Can they sit by "
            'the name?',
      ),
      AgentMessage(
        id: 'thread:2:m1',
        at: at(14, 25),
        text: 'Yes: right after the name, away from Pages.',
      ),
      YourMessage(id: 'thread:2:y2', at: at(14, 31), text: 'And on the phone?'),
      AgentMessage(
        id: 'thread:2:m2',
        at: at(14, 35),
        text: 'In its app bar, beside the doors.',
      ),
      YourMessage(
        id: 'thread:2:y3',
        at: at(14, 40),
        text: 'Good, take it as it is.',
      ),
    ],
    done.id: [
      AgentMessage(
        id: 'thread:3:m1',
        at: at(15, 10),
        text: "Today's panel keeps Done until you Clear all, as L63 built it.",
      ),
    ],
    for (final thread in resolved)
      thread.id: [
        AgentMessage(
          id: 'thread:${thread.id.value}:m1',
          at: thread.lastAt!,
          text: '${thread.topic}: settled as the page drew it.',
        ),
      ],
  };

  /// Sync v2's thread with news for you: its agent replied in Conflict
  /// rules, which you wrote in.
  static final conflictRules = ChatThread(
    id: const ChatThreadId(20),
    chat: syncV2Id,
    number: 1,
    topic: 'Conflict rules',
    openedAt: at(15, 2),
    replies: 3,
    lastAt: at(15, 44),
    lastByAgent: true,
    yoursIn: true,
    agentAt: at(15, 44),
    readAt: at(15, 20),
    waitsOnYou: true,
    unread: true,
  );

  static const syncV2Id = ChatId(41);

  /// Sync v2, in pebble_sync, its row saying which thread has news for
  /// you, as page 11's chat state draws it (pin 5).
  static final syncV2 = Chat(
    id: syncV2Id,
    name: 'Sync v2',
    project: Projects.pebbleSync.name,
    projectId: Projects.pebbleSync.id,
    palette: Projects.pebbleSync.palette,
    folder: Projects.pebbleSync.folder,
    latest: 'Conflicts resolve by the newest write, as the rules say.',
    latestAt: at(15, 44),
    seed: 'aqx7',
    newsThread: conflictRules,
  );

  /// A backend holding Design pages, its thread and its threads, and Sync
  /// v2 with news in a thread.
  static ThreadedBackend backend() => ThreadedBackend();
}

/// [Threaded.backend]: Design pages, its thread and its threads, and Sync
/// v2, whose threads' pages can be held on their way.
final class ThreadedBackend extends FakeBackend {
  ThreadedBackend({super.threadPageSize})
    : super(
        chats: [Threaded.chat, Threaded.syncV2],
        projects: Projects.all,
        threads: {Threaded.chat.id: Threaded.items},
        chatThreads: {
          Threaded.chat.id: Threaded.threads,
          Threaded.syncV2Id: [Threaded.conflictRules],
        },
        threadItems: Threaded.threadItems,
      );

  Completer<void>? _held;

  /// Holds each page of a thread's messages on its way, until
  /// [letPagesCome].
  void holdPages() => _held = Completer<void>();

  /// Lets the pages [holdPages] held come.
  void letPagesCome() {
    _held?.complete();
    _held = null;
  }

  var _holdsOlder = false;

  /// What the pages [holdOlderPages] holds wait on, made as the first is
  /// asked for, in the zone that asks, so that a widget test's own clock
  /// lets them come.
  Completer<void>? _heldOlder;

  /// Holds each page of a thread's messages before its newest on its way,
  /// until [letOlderPagesCome].
  void holdOlderPages() => _holdsOlder = true;

  /// Lets the pages [holdOlderPages] held come, and every one after them.
  void letOlderPagesCome() {
    _holdsOlder = false;
    _heldOlder?.complete();
    _heldOlder = null;
  }

  /// How many more times each thread's newest page fails as it is asked
  /// for, as a server that doesn't answer; and how many times each was
  /// asked for.
  final newestFails = <ChatThreadId, int>{};
  final newestAsked = <ChatThreadId, int>{};

  @override
  Future<ThreadPage> threadPage(ChatThreadId thread, {String? before}) async {
    if (_held case final held?) await held.future;
    if (_holdsOlder && before != null) {
      await (_heldOlder ??= Completer<void>()).future;
    }
    if (before == null) {
      newestAsked[thread] = (newestAsked[thread] ?? 0) + 1;
      if (newestFails[thread] case final fails? when fails > 0) {
        newestFails[thread] = fails - 1;
        throw TimeoutException('chat.threadPage');
      }
    }
    return super.threadPage(thread, before: before);
  }

  Completer<void>? _writing;

  /// Holds your words in a thread on their way to the server, for as long
  /// as the test runs.
  void holdWrites() => _writing = Completer<void>();

  @override
  Future<ChatThread> writeInThread(
    ChatThreadId thread,
    String text, {
    List<YourImage> images = const [],
    List<MessageChip> chips = const [],
    String? sendId,
    DraftPlace? box,
  }) async {
    if (_writing case final writing?) await writing.future;
    return super.writeInThread(
      thread,
      text,
      images: images,
      chips: chips,
      sendId: sendId,
      box: box,
    );
  }
}
