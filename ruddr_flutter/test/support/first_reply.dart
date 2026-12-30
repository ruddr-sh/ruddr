import 'dart:convert';

import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/box_draft.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/chat_threads.dart'
    show newThreadDraft, replyInThreadDraft;

import 'app.dart' show drawingClock;
import 'fixtures.dart';
import 'thread_fixtures.dart';
import 'threads.dart' show threadsTime;

// A chat's first thread, begun on one of your devices and not sent (A632;
// navigation.md, *One door per kind*).

/// Design pages, named [name] when given, with its messages and no thread
/// yet, beside Search.
FakeBackend withNoThread({String? name}) => FakeBackend(
  chats: [
    Threaded.chat.copyWith(name: name),
    ChatState.search,
  ],
  projects: Projects.all,
  threads: {
    Threaded.chat.id: [
      Threaded.askContext,
      Threaded.answerContext,
      Threaded.askThreads,
      Threaded.onIt,
    ],
  },
  clock: drawingClock(threadsTime),
);

/// Another of your devices writes [words] in the box of a reply in thread on
/// [chat]'s message [on], or empties it with none.
void replyBegunElsewhere(
  FakeBackend backend,
  ChatId chat,
  ThreadItem on,
  String words,
) => backend.boxDrafts.write(
  replyInThreadDraft(chat, on.id, null).place!,
  words.isEmpty
      ? BoxDraft.none
      : BoxDraft(
          text: words,
          extra: jsonEncode({
            'from': {'item': on.id},
          }),
        ),
);

/// Another of your devices writes [words] in the box at the foot of [chat]'s
/// Threads.
void threadBegunElsewhere(FakeBackend backend, ChatId chat, String words) =>
    backend.boxDrafts.write(newThreadDraft(chat).place!, BoxDraft(text: words));
