import 'package:flutter_test/flutter_test.dart';

import '../shell/markdown_page_changes_test.dart' show markdownPage;
import '../support/app.dart' show showChat;
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/read_page.dart';

// How large a page's words are on the phone (docs.md, *You type into the page*;
// A756): two fingers that part make them larger, and one scrolls them.

const _ferry = 'It is in.';

/// Opens a page of the ferry's line over 60 berths on the phone.
Future<void> _openFerry(WidgetTester tester) async {
  await startPhoneWithPage(
    tester,
    markdownPage(v1: '$_ferry\n\n${berthsTo(60)}\n'),
    FakePageWeb(),
  );
  await showChat(tester, PagesPage.chat.id);
  await openPageIn(tester);
}

void main() {
  group('Given a page on the phone,', () {
    testWidgets('when two fingers on it part, '
        'then its words are larger.', (tester) async {
      await _openFerry(tester);
      final stood = tallOfRead(tester, _ferry);

      await pinchRead(
        tester,
        from: const Offset(80, 0),
        to: const Offset(160, 0),
      );

      expect(tallOfRead(tester, _ferry), greaterThan(stood));
    });

    testWidgets('when two fingers on it part up and down, '
        'then its words are larger.', (tester) async {
      await _openFerry(tester);
      final stood = tallOfRead(tester, _ferry);

      await pinchRead(
        tester,
        from: const Offset(0, 80),
        to: const Offset(0, 160),
      );

      expect(tallOfRead(tester, _ferry), greaterThan(stood));
    });

    testWidgets('when two fingers on it meet, '
        'then its words are smaller.', (tester) async {
      await _openFerry(tester);
      final stood = tallOfRead(tester, _ferry);

      await pinchRead(
        tester,
        from: const Offset(160, 0),
        to: const Offset(80, 0),
      );

      expect(tallOfRead(tester, _ferry), lessThan(stood));
    });

    testWidgets('when one finger drags it up, '
        'then it scrolls, its words as large as they were.', (tester) async {
      await _openFerry(tester);
      final stood = tallOfRead(tester, berth(12));

      await tester.drag(drawnPage, const Offset(0, -120));
      await letPageSettle(tester);

      expect(depthOfRead(tester), greaterThan(0));
      expect(tallOfRead(tester, berth(12)), moreOrLessEquals(stood));
    });
  });
}
