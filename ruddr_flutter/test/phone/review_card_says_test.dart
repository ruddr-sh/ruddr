import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/review_pane.dart' show ReviewPane;

import '../support/app.dart' show showChat;
import '../support/pages.dart' show letPageSettle;
import '../support/pull_says.dart';
import '../support/pull_says_fixtures.dart';
import '../support/work_fixtures.dart';

// A PR's card on the phone says what the desktop's does (A796;
// test/shell/review_card_says_test.dart).

void main() {
  group(
    "Given a chat's reviews of three PRs on the phone: #470 merged; #476 open and approved by tvaldez, its 48 checks passed; and #479 with changes requested of you, 3 of its 48 checks failed,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = SaidPull.backend([
          FourPulls.merged,
          FourPulls.approved,
          FourPulls.yours,
        ]),
      );

      testWidgets('when the chat shows, '
          'then each card says what it says on the desktop.', (tester) async {
        await startOnKestrelPhone(tester, backend);
        await showChat(tester, CodeWork.designPages.id);
        await letPageSettle(tester);

        expect(
          [
            for (final number in [470, 476, 479]) cardSays(tester, number),
          ],
          [
            'harbor#470 · dd5deef · 3 commits / Nov 16 / fix: Read a tide table with an hour missing / Merged',
            'harbor#476 · a41c9e2 · 5 commits / Yesterday / feat: Depths beside each chart / Open / ✓ 48 checks passed · 9 files +412 −96 / Approved · tvaldez / Open review',
            'harbor#479 · 74271bd · 1 commit / 09:12 / docs: wasm in Safari / Open / ✕ 3 of 48 checks failed · 1 file +12 −3 / Changes requested / Open review',
          ],
        );
      });

      testWidgets("when the merged one's card is tapped at its foot, "
          'then its review opens over the chat.', (tester) async {
        await startOnKestrelPhone(tester, backend);
        await showChat(tester, CodeWork.designPages.id);
        await letPageSettle(tester);

        await tester.tapAt(
          tester.getBottomLeft(pullCard(470)) + const Offset(4, -4),
        );
        await letPageSettle(tester);

        expect(
          [
            for (final pane in tester.widgetList<ReviewPane>(
              find.byType(ReviewPane),
            ))
              pane.page,
          ],
          [FourPulls.merged.page],
        );
      });
    },
  );
}
