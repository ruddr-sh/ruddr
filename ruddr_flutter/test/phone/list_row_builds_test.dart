import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';

import '../support/app.dart';
import '../support/builds.dart';
import '../support/fixtures.dart';
import '../support/phone.dart';

// A323, on the phone's list of chats, the rail's own: a chat whose seen time
// alone moves builds no row.

void main() {
  testWidgets(
    "Given Map tiles, Docs pass and Ship 2.1 at rest on the phone's list, Map tiles seen at 14:26, after its Allow?, "
    'when the server tells you saw Map tiles at 14:32, its seen time alone moving, '
    'then no row builds.',
    (tester) async {
      setPhoneDrawingSize(tester);
      final backend = FakeBackend(
        chats: [
          for (final chat in MadeUp.chats)
            chat.id == MadeUp.mapTiles.id
                ? chat.withSeen(DateTime(2026, 11, 6, 14, 26))
                : chat,
        ],
      );
      await pumpApp(tester, backend: backend);
      await deliver(tester);

      final rows = await builtOf<ChatRow>(
        () => changeChat(
          tester,
          backend,
          MadeUp.mapTiles.id,
          (chat) => chat.withSeen(DateTime(2026, 11, 6, 14, 32)),
        ),
      );

      expect([for (final row in rows) row.chat.name], isEmpty);
    },
  );
}
