import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/chat_threads.dart';

import '../support/app.dart';
import '../support/chat_menu.dart' show chooseInChatMenu;
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/semantics.dart';
import '../support/thread_fixtures.dart';
import '../support/threads.dart';

// What you do in a chat's threads on the phone is an act of yours, as on
// the desktop (A425): a thread you start stands on the Threads screen with
// your words in it from the frame you send them, the server held a while.

/// Starts the phone 360 wide on [backend], telling design page 11's time,
/// with Design pages open.
Future<void> startNarrow(WidgetTester tester, ThreadedBackend backend) async {
  setWindowSize(tester, narrowPhone);
  await pumpApp(tester, backend: backend, clock: drawingClock(threadsTime));
  await readDecisions(tester);
  await showChat(tester, Threaded.chat.id);
  await settle(tester);
}

void main() {
  readsSemantics();

  testWidgets(
    'Given Design pages with its threads on the phone 360 wide, the server holding what you do in them, '
    "when New thread is chosen in its ⋮, and a title and a message sent from the screen's box, "
    'then in the frame you send them the Threads screen holds its card, your message in it.',
    (tester) async {
      final backend = Threaded.backend();
      holdThreadActs(backend);
      await startNarrow(tester, backend);
      await chooseInChatMenu(tester, 'New thread');
      await writeNewThread(tester);

      await ctrlEnter(tester);
      await tester.pump();

      expect(
        find.descendant(
          of: find.byType(ThreadCard),
          matching: find.text(
            "What goes in round 4's notes, and what waits for round 5?",
          ),
        ),
        findsOneWidget,
      );
    },
  );
}
