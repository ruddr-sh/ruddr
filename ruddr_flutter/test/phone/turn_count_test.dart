import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';

import '../shell/live_line_test.dart' show chatsWith, lineReads;
import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/phone.dart';

// A turn's one count on the phone (S404; chat.md, *Its next step*, 4): its
// chat's live line counts its open turn from when its agent went to work on
// it, as its machine tells it, never from hc's idle report before a paused
// turn's end. The page's rows were drawn at 14:31.

void main() {
  group(
    'Given Design pages on the phone, its agent drawing the Projects view since 14:30:54,',
    () {
      final drawing = ChatState.designPages.copyWith(
        status: 'Drawing the Projects view',
        since: DateTime(2026, 11, 6, 14, 30, 54),
      );
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(chats: chatsWith(drawing));
      });

      testWidgets(
        'when its chat opens and its row says pausing, its turn open since 14:30:54 as its machine tells it, at rest though, hc reporting it idle since 14:30:59, '
        "then its line counts that turn, 6 s, not from hc's idle report (S404).",
        (tester) async {
          setPhoneDrawingSize(tester);
          await pumpApp(tester, backend: backend);
          await showChat(tester, ChatState.designPages.id);

          backend.chats = chatsWith(
            drawing.copyWith(
              state: AgentState.idle,
              since: DateTime(2026, 11, 6, 14, 30, 59),
              pausing: true,
              machineAtWork: false,
              machineTurnOpen: true,
              turnSince: DateTime(2026, 11, 6, 14, 30, 54),
            ),
          );
          await deliver(tester);

          expect(lineReads(tester), ['Ending its turn, then pausing…', '6 s']);
        },
      );
    },
  );
}
