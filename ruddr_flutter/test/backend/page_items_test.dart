import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

import '../support/fake_api.dart';
import '../support/fixtures.dart';
import '../support/wire_fixtures.dart';

/// A page's card and lines (S52) come in a chat's pages before the app
/// draws them (A43): the page loads, with nothing for them yet.
void main() {
  test(
    "Given Search's newest page on the server, holding a page's card and a page's line, "
    'when the app reads it, '
    "then it has the page's other items, and nothing yet for the page's card and line.",
    () async {
      final api = FakeApi()
        ..pages[(2, null)] = wire.ChatPage(
          items: [
            itemOfKind(wire.ChatItemKind.assistantText, text: 'Opened.'),
            itemOfKind(wire.ChatItemKind.pageCard),
            itemOfKind(wire.ChatItemKind.pageLine),
          ],
          before: 'c-1',
        );

      final page = await ServerBackend(
        api,
        wait: (_) => Duration.zero,
      ).page(ChatState.search.id);

      expect(page.items.map((item) => (item as AgentMessage).text), [
        'Opened.',
      ]);
    },
  );
}
