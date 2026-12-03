import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';

import '../shell/history_face_test.dart'
    show historyFaceAvatar, historyFaceSays, openBackoff;
import '../shell/opens_as_it_stands_test.dart' show holdModelRead;
import '../support/agents_page_fixtures.dart';
import '../support/chat_menu.dart';

// A chat with nothing yet shows its agent's face in its middle on the
// phone too, while its history comes (A182; loading.md).

void main() {
  testWidgets(
    "Given design page 17's chats on the phone, Retry backoff archived 10 minutes ago, and the server holding its model's read, "
    'when Retry backoff opens over Home and 600 ms pass, '
    'then its agent\'s face stands in its thread\'s middle over "Reading the history…".',
    (tester) async {
      final backend = AgentsPage.backend();
      holdModelRead(backend, AgentsPage.retryBackoff.id);
      await showAgentsPageOnPhone(tester, backend);

      await openBackoff(tester, const Duration(milliseconds: 600));

      final thread = tester.getRect(find.byType(ThreadView));
      final face = tester.getCenter(historyFaceAvatar);
      expect(
        (
          says: historyFaceSays('Reading the history…').evaluate().length,
          across: (face.dx - thread.center.dx).abs() < 1,
          middleHalf:
              face.dy > thread.top + thread.height / 4 &&
              face.dy < thread.bottom - thread.height / 4,
        ),
        (says: 1, across: true, middleHalf: true),
      );
    },
  );
}
