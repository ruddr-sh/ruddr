import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/chat_area.dart';
import 'package:ruddr_flutter/src/shell/chat_doors.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;

import '../support/app.dart';
import '../support/captures.dart' show desktopDrawing;
import '../support/pages.dart' show doorTo;
import '../support/thread_fixtures.dart';
import '../support/threads.dart' show threadsTime;

// A chat's doors stand whole from its first frame on a fresh connection,
// before its model comes, in the desktop's header as on the phone (S377;
// navigation.md, One door per kind): its Threads door stands on its row's
// word until its model brings its threads.

void main() {
  group(
    'Given Design pages on the desktop, whose thread "A context with no window" waits on you, its others answered or resolved, a fresh connection, and the server holding back its model, as after a restart until its tail follows,',
    () {
      late ThreadedBackend backend;

      setUp(() {
        backend = Threaded.backend()..modelsHeldBack.add(Threaded.chat.id);
      });

      testWidgets(
        'when it opens, '
        'then its header holds Threads from its first frame, counting the one waiting on you.',
        (tester) async {
          tester.view
            ..physicalSize = desktopDrawing
            ..devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          await pumpApp(
            tester,
            backend: backend,
            clock: drawingClock(threadsTime),
          );

          openChat(tester, Threaded.chat.id);
          await tester.pump();

          final door = find.descendant(
            of: find.byType(ChatArea),
            matching: doorTo(PanelKind.threads),
          );
          expect(
            tester.widgetList<ChatDoor>(door).map((door) => door.waiting),
            [1],
          );
        },
      );
    },
  );
}
