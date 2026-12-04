import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/on_its_way.dart' show OnItsWayFace;
import 'package:ruddr_flutter/src/shell/thread_view.dart';

import 'fixtures.dart';

// L194: every chat opens from memory, at once. A chat in chat 29's shape:
// its newest page of 127 items, mostly calls, that says nothing of where
// its turn began, which lies two pages and a half back.

/// How many items a page of [SlowPages] or the fake holds in these tests,
/// as chat 29's newest did.
const keptPageSize = 127;

/// When the threads below begin.
final _from = ChatState.drawnAt.subtract(const Duration(minutes: 50));

/// Marketing, at work on your message: chat 29's shape.
final marketing = Chat(
  id: const ChatId(29),
  name: 'Marketing',
  project: 'ruddr',
  state: AgentState.working,
  latestAt: ChatState.drawnAt.subtract(const Duration(minutes: 1)),
  turnEndedAt: ChatState.drawnAt.subtract(const Duration(minutes: 3)),
);

/// Payments, its turn ended four minutes ago.
final payments = Chat(
  id: const ChatId(26),
  name: 'Payments',
  project: 'ruddr',
  latestAt: ChatState.drawnAt.subtract(const Duration(minutes: 4)),
  turnEndedAt: ChatState.drawnAt.subtract(const Duration(minutes: 4)),
);

/// Your message that began Marketing's long turn.
const launchPost = 'Draw the launch post, with its captures.';

/// Its agent's reply once that turn's calls were done.
const postDrawn = 'The post is drawn, a capture under each beat.';

/// Your message since, which its agent is at work on.
const nowTheClip = 'Now the clip, please.';

/// [count] turns of [chat]: your "Question 1 of …" and its agent's "Reply 1
/// of …" the oldest, a minute apart from 50 minutes before the drawing.
List<ThreadItem> keptTurnsOf(String chat, int count) => [
  for (var n = 1; n <= count; n++) ...[
    YourMessage(
      id: '$chat-question-$n',
      at: _from.add(Duration(minutes: n)),
      text: 'Question $n of $chat: what changed?',
    ),
    AgentMessage(
      id: '$chat-reply-$n',
      at: _from.add(Duration(minutes: n, seconds: 30)),
      text: 'Reply $n of $chat: the rail and the review, mostly.',
    ),
  ],
];

/// Marketing's thread: six turns, then [launchPost], 300 calls and
/// thinkings, [postDrawn], [nowTheClip] and 60 calls and thinkings on it,
/// the last call running. Its newest page holds the 65 last of the 300,
/// the reply, your message and what came after it; the turn's start is on
/// the third page back.
List<ThreadItem> marketingThread() {
  final at = _from.add(const Duration(minutes: 20));
  var n = 0;
  ThreadItem step(int i, {bool running = false}) {
    final when = at.add(Duration(seconds: ++n));
    return i % 3 == 0
        ? Thinking(id: 'mk-thinking-$n', at: when)
        : ToolCall(
            id: 'mk-call-$n',
            at: when,
            name: 'Bash',
            summary: 'python3 design/landing/shots.py --frame $n',
            running: running,
          );
  }

  return [
    ...keptTurnsOf('Marketing', 6),
    YourMessage(id: 'mk-start', at: at, text: launchPost),
    for (var i = 0; i < 300; i++) step(i),
    AgentMessage(
      id: 'mk-drawn',
      at: at.add(Duration(seconds: ++n)),
      text: postDrawn,
    ),
    YourMessage(
      id: 'mk-clip',
      at: at.add(Duration(seconds: ++n)),
      text: nowTheClip,
    ),
    for (var i = 1; i < 60; i++) step(i),
    step(1, running: true),
  ];
}

/// The fake server, its pages [keptPageSize] items each, that takes
/// [delay] over each page it reads.
class SlowPages extends FakeBackend {
  SlowPages({super.chats, super.threads, this.delay = Duration.zero})
    : super(pageSize: keptPageSize);

  final Duration delay;

  @override
  Future<ThreadPage> page(ChatId chat, {String? before}) async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    return super.page(chat, before: before);
  }
}

/// [chat]'s thread in sight.
Finder keptThreadOf(ChatId chat) => find.byWidgetPredicate(
  (widget) => widget is ThreadView && widget.chat.id == chat,
);

/// [text] in [chat]'s thread in sight.
Finder inKeptThread(ChatId chat, String text) =>
    find.descendant(of: keptThreadOf(chat), matching: find.text(text));

/// Whether a face stands anywhere for a chat's history on its way, in its
/// thread's middle or at its top (design page 57).
bool historyFaceShows() => find
    .descendant(
      of: find.byType(ThreadView),
      matching: find.byType(OnItsWayFace),
    )
    .evaluate()
    .isNotEmpty;

/// Whether [chat]'s thread in sight draws any text.
bool threadDrawsText(ChatId chat) => find
    .descendant(of: keptThreadOf(chat), matching: find.byType(RichText))
    .evaluate()
    .isNotEmpty;

// A170: a chat opens with its newest page whole, its turn and the history
// above it that fills the view.

/// A coordinator at rest, as quiet as chat 5.
final quietCoordinator = Chat(
  id: const ChatId(5),
  name: 'Coordinator',
  project: 'ruddr',
  latestAt: ChatState.drawnAt.subtract(const Duration(minutes: 2)),
  turnEndedAt: ChatState.drawnAt.subtract(const Duration(minutes: 2)),
);

/// A member of [quietCoordinator]'s team, at rest.
final teamMember = Chat(
  id: const ChatId(12),
  name: 'app-implementer',
  project: 'ruddr',
  coordinator: const ChatId(5),
  latestAt: ChatState.drawnAt.subtract(const Duration(minutes: 3)),
  turnEndedAt: ChatState.drawnAt.subtract(const Duration(minutes: 3)),
);

/// Your message that began a quiet chat's turn.
const runTheTests = 'Run the tests.';

/// [chat]'s [count] turns, as [keptTurnsOf] gives them, then your
/// [runTheTests] and its agent's one call of Bash, `make test`.
List<ThreadItem> quietThread(String chat, int count) => [
  ...keptTurnsOf(chat, count),
  YourMessage(
    id: '$chat-run',
    at: _from.add(Duration(minutes: count + 1)),
    text: runTheTests,
  ),
  ToolCall(
    id: '$chat-call',
    at: _from.add(Duration(minutes: count + 1, seconds: 10)),
    name: 'Bash',
    summary: 'make test',
  ),
];

/// What [thread] holds from item [from] to item [to], as the history above
/// a turn that fills the view (A170): the page above it read with the
/// cursor [from], in a turn of yours that ended.
ThreadPage fillOf(List<ThreadItem> thread, {required int from, int? to}) =>
    ThreadPage(
      items: List.unmodifiable(thread.sublist(from, to)),
      before: from == 0 ? null : '$from',
      lead: const PageLead(yours: true, turnEnded: true),
    );

/// The fake server whose chats' turns are each their thread's last
/// [turnSize] items, each model holding the history above its turn that
/// [fills] holds (A170), its pages [pageSize] items each.
class FilledChats extends FakeBackend {
  FilledChats({
    super.chats,
    super.threads = const {},
    required this.turnSize,
    super.pageSize,
  }) : _items = threads;

  final int turnSize;
  final Map<ChatId, List<ThreadItem>> _items;

  @override
  ThreadPage turnOf(ChatId chat) {
    final items = _items[chat] ?? const <ThreadItem>[];
    final start = items.length < turnSize ? 0 : items.length - turnSize;
    return ThreadPage(
      items: List.unmodifiable(items.sublist(start)),
      before: start == 0 ? null : '$start',
      lead: const PageLead(yours: true, turnEnded: true),
    );
  }
}
