import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show chatsProvider;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat_model.dart'
    show ChatThreadsChanged;
import 'package:ruddr_flutter/src/model/chat_thread.dart';
import 'package:ruddr_flutter/src/shell/chat_doors.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;

import '../support/app.dart';
import '../support/calls.dart' show containerOf;
import '../support/fixtures.dart';
import '../support/pages.dart' show doorTo;
import '../support/phone.dart';
import '../support/phone_head_fixtures.dart';
import 'chat_head_test.dart' show doorsOf;

// A chat's doors stand whole from its first frame on a fresh connection,
// before its model comes (S377; navigation.md, One door per kind): its
// Threads door stands on its row's word, as Pages stands on the row's
// artifacts, until its model brings its threads.

void main() {
  group(
    'Given Conflict resolution v2 on the phone, with its threads "Back off on an empty queue", its agent\'s reply to you unread, and "Keep the batch size", a fresh connection, and the server holding back its model, as after a restart until its tail follows,',
    () {
      final backOff = ChatThread(
        id: const ChatThreadId(41),
        chat: PhoneHead.alone.id,
        number: 1,
        topic: 'Back off on an empty queue',
        openedAt: PhoneHead.at(21, 20),
        replies: 2,
        lastAt: PhoneHead.at(21, 30),
        lastByAgent: true,
        yoursIn: true,
        agentAt: PhoneHead.at(21, 30),
        waitsOnYou: true,
        unread: true,
      );
      final keepBatch = ChatThread(
        id: const ChatThreadId(42),
        chat: PhoneHead.alone.id,
        number: 2,
        topic: 'Keep the batch size',
        openedAt: PhoneHead.at(21, 21),
        replies: 2,
        lastAt: PhoneHead.at(21, 31),
        yoursIn: true,
      );
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          chats: [PhoneHead.alone],
          projects: Projects.all,
          threads: {PhoneHead.alone.id: PhoneHead.thread},
          chatThreads: {
            PhoneHead.alone.id: [backOff, keepBatch],
          },
          clock: drawingClock(PhoneHead.drawnAt),
        )..modelsHeldBack.add(PhoneHead.alone.id);
      });

      testWidgets(
        'when it opens, '
        'then its doors row holds Threads from its first frame, counting the one waiting on you.',
        (tester) async {
          setPhoneDrawingSize(tester);
          await pumpApp(
            tester,
            backend: backend,
            clock: drawingClock(PhoneHead.drawnAt),
          );

          await tester.tap(find.text(PhoneHead.row));
          await tester.pump();

          // The screen still slides in, so nothing in it takes a tap yet:
          // the door is read as it's drawn, its count the one it's given.
          expect(
            (
              doors: doorsOf(tester),
              counted: tester
                  .widget<ChatDoor>(doorTo(PanelKind.threads))
                  .waiting,
            ),
            (doors: 'Threads', counted: 1),
          );
        },
      );

      testWidgets(
        'when it opens, its tail then follows, bringing its model, and its model then tells its agent replied in "Keep the batch size" too, which its row in the list doesn\'t yet, '
        'then its Threads door counts the two waiting on you, as its model holds them, its row still counting one.',
        (tester) async {
          setPhoneDrawingSize(tester);
          await pumpApp(
            tester,
            backend: backend,
            clock: drawingClock(PhoneHead.drawnAt),
          );

          await tester.tap(find.text(PhoneHead.row));
          await tester.pump();
          backend.tailFollows(PhoneHead.alone.id);
          await tester.pump();
          backend.tellModels(
            ChatThreadsChanged(PhoneHead.alone.id, [
              backOff,
              ChatThread(
                id: const ChatThreadId(42),
                chat: PhoneHead.alone.id,
                number: 2,
                topic: 'Keep the batch size',
                openedAt: PhoneHead.at(21, 21),
                replies: 3,
                lastAt: PhoneHead.at(21, 40),
                lastByAgent: true,
                yoursIn: true,
                agentAt: PhoneHead.at(21, 40),
                waitsOnYou: true,
                unread: true,
              ),
            ]),
          );
          await tester.pump();

          expect(
            (
              counted: tester
                  .widget<ChatDoor>(doorTo(PanelKind.threads))
                  .waiting,
              row: containerOf(tester)
                  .read(chatsProvider)
                  .value
                  ?.singleWhere((chat) => chat.id == PhoneHead.alone.id)
                  .threadsWaiting,
            ),
            (counted: 2, row: 1),
          );
        },
      );
    },
  );
}
