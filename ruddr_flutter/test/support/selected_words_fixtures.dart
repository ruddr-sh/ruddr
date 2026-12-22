import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

import 'fixtures.dart';
import 'thread_fixtures.dart';

/// Design pages as design page 108 draws it, for words you select in a chat
/// (`design/small/round3.html`, `#words`): your ask, then two messages of
/// its agent's.
abstract final class SelectedWords {
  static final ask = YourMessage(
    id: 'ask-scroll',
    at: Threaded.at(14, 2),
    text: 'Why does a page scroll slower behind the sheet?',
  );

  static final holds = AgentMessage(
    id: 'holds',
    at: Threaded.at(14, 5),
    text:
        "Three things hold a page's scroll back on the phone. The page is "
        "drawn as a picture in the app's own frames, so each frame it moves "
        'draws the whole screen again. $shadow $line',
  );

  static final measure = AgentMessage(
    id: 'measure',
    at: Threaded.at(14, 5),
    text:
        '$three The first is how Android draws a page, so what can change is '
        'what stands over it.',
  );

  /// What the page selects, in one message.
  static const shadow =
      "The sheet's shadow is wide, and it's painted anew each time.";

  /// And across two: [holds]' last sentence, and [measure]'s first.
  static const line =
      'And the line from the sheet to its element follows the page.';
  static const three = "I'd measure the three before touching any of them.";

  /// A backend with Design pages alone, holding [items], or what the page
  /// draws, and one thread in its Threads.
  static FakeBackend backend([List<ThreadItem>? items]) => FakeBackend(
    chats: [
      Threaded.chat.copyWith(
        latest: 'The first is how Android draws a page.',
        latestAt: measure.at,
      ),
    ],
    projects: Projects.all,
    threads: {
      Threaded.chat.id: items ?? [ask, holds, measure],
    },
    chatThreads: {
      Threaded.chat.id: [Threaded.done],
    },
    threadItems: {Threaded.done.id: Threaded.threadItems[Threaded.done.id]!},
  );
}
