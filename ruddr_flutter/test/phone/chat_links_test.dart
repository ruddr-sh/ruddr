import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/links.dart';
import 'package:ruddr_flutter/src/widgets/swipe_away.dart';

import '../shell/chat_links_test.dart' show linksShown;
import '../support/app.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import 'page_screen_test.dart' show listPagesFromAppBar;

// The chat's links in its Pages on the phone (live.md, *The chat's Pages*;
// L118): the desktop's list, where a swipe on a link's row removes it from
// Pages, as one closes a page in the count's sheet, the row following the
// finger, then folding away.

/// The pull request's address, which the agent linked.
const pullRequest = 'https://github.com/acme/pebble_sync/pull/203';

/// The link row the phone's Pages shows as [address], as a swipe takes it.
Finder swipedRow(String address) => find.ancestor(
  of: find.descendant(of: pagesList, matching: find.text(address)),
  matching: find.byType(SwipeAway),
);

void main() {
  group(
    "Given the demo's address and the pull request among Design pages' links, "
    "Design pages' Pages on the phone,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = PagesPage.backend()
          ..chatLinks[PagesPage.chat.id] = ChatLinks(
            links: [
              ChatLink(
                url: 'http://localhost:5173/',
                at: DateTime(2026, 11, 6, 14, 18),
                title: 'Sync demo',
                local: true,
              ),
              ChatLink(
                url: pullRequest,
                at: DateTime(2026, 11, 6, 14, 2),
                title: 'Retry the chip on the last error',
              ),
            ],
          );
      });

      testWidgets("when the pull request's row is swiped away, "
          'then it leaves Links, which the server is told.', (tester) async {
        await startPhoneWithPage(tester, backend, siteWeb());
        await showChat(tester, PagesPage.chat.id);
        await listPagesFromAppBar(tester);

        await tester.drag(
          swipedRow('github.com/acme/pebble_sync/pull/203'),
          const Offset(-300, 0),
        );
        await letPageSettle(tester);

        expect(linksShown(tester), ['localhost:5173 · local']);
        expect(backend.linksRemoved, [(PagesPage.chat.id, pullRequest)]);
      });
    },
  );
}
