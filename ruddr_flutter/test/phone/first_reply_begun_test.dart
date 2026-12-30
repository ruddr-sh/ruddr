import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/chat_doors.dart' show ChatDoor;
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;
import 'package:ruddr_flutter/src/shell/draft_sync.dart' show draftPause;

import '../support/begun.dart' show heldIn;
import '../support/chat_menu.dart' show chooseInChatMenu;
import '../support/first_reply.dart';
import '../support/motion.dart' show settle;
import '../support/pages.dart' show doorTo, goThrough;
import '../support/semantics.dart' show readsSemantics;
import '../support/thread_fixtures.dart';
import '../support/threads.dart';
import '../shell/not_sent_in_every_box_test.dart'
    show newThreadFields, replyFields;
import 'chat_head_test.dart' show doorsOf;

// A chat's first reply in thread, begun on your PC, is behind the chat's
// Threads on your phone, though the chat has no thread yet (A632;
// navigation.md, *One door per kind*; chat.md, *Your draft follows you*).

/// Replies in thread on your PC, on [backend], to Design pages' message that
/// asks for the threads page: types [words] in the reply's box, sends nothing,
/// and closes the window.
Future<void> beginOnPc(
  WidgetTester tester,
  FakeBackend backend,
  String words,
) async {
  await startThreaded(tester, backend);
  final message = Threaded.askThreads.text;
  await restOn(tester, find.text(message, findRichText: true));
  await tapThenSettle(tester, replyInThreadOn(message));
  await tester.enterText(replyFields.last, words);
  await tester.pump(draftPause);
  await tester.pumpWidget(const SizedBox());
  await tester.pump();
}

void main() {
  readsSemantics();

  group(
    'Given a reply "Which level first?" begun on your PC on a message of Design pages, which has no thread yet,',
    () {
      late FakeBackend backend;

      setUp(() => backend = withNoThread());

      testWidgets('when Design pages opens on your phone, '
          'then its doors are Threads alone, counting nothing.', (
        tester,
      ) async {
        await beginOnPc(tester, backend, 'Which level first?');

        await startThreadedPhone(tester, backend);

        expect(
          (
            doors: doorsOf(tester),
            counted: tester.widget<ChatDoor>(doorTo(PanelKind.threads)).waiting,
          ),
          (doors: 'Threads', counted: 0),
        );
      });

      testWidgets('when its Threads is tapped on your phone, '
          'then your words stand in a card under that message.', (
        tester,
      ) async {
        await beginOnPc(tester, backend, 'Which level first?');
        await startThreadedPhone(tester, backend);

        await goThrough(tester, PanelKind.threads);
        await settle(tester);

        expect(
          (
            message: find
                .descendant(
                  of: replyCard,
                  matching: find.text(
                    Threaded.askThreads.text,
                    findRichText: true,
                  ),
                )
                .evaluate()
                .length,
            words: heldIn(tester, replyFields.last),
          ),
          (message: 1, words: 'Which level first?'),
        );
      });

      testWidgets('when you empty it on your phone and go back to the chat, '
          'then the chat has no door.', (tester) async {
        await beginOnPc(tester, backend, 'Which level first?');
        await startThreadedPhone(tester, backend);
        await goThrough(tester, PanelKind.threads);
        await settle(tester);

        await tester.enterText(replyFields.last, '');
        await tester.pump(draftPause);
        await tester.binding.handlePopRoute();
        await settle(tester);

        expect(doorsOf(tester), '');
      });
    },
  );

  testWidgets('Given Design pages open on your phone, which has no thread yet, '
      'when you begin one from its menu\'s New thread and go back to the chat, '
      'then its doors are Threads alone.', (tester) async {
    await startThreadedPhone(tester, withNoThread());

    await chooseInChatMenu(tester, 'New thread');
    await tester.enterText(newThreadFields.last, 'What waits for round 5?');
    await tester.pump(draftPause);
    await tester.binding.handlePopRoute();
    await settle(tester);

    expect(doorsOf(tester), 'Threads');
  });
}
