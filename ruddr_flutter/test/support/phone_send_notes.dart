import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart' show PagePhoneBar;
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:ruddr_flutter/src/widgets/touch_target.dart';

import '../shell/page_margin_test.dart' show webWith;
import 'app.dart';
import 'page_fixtures.dart';
import 'pages.dart';

/// Finds what [finder] finds in the phone's bar of a page or a review.
Finder inPhoneBar(Finder finder) =>
    find.descendant(of: find.byType(PagePhoneBar), matching: finder);

/// The bar's button whose icon is [glyph].
Finder phoneBarButton(GlyphData glyph) => inPhoneBar(
  find.ancestor(
    of: find.byWidgetPredicate(
      (widget) => widget is Glyph && widget.data == glyph,
    ),
    matching: find.byType(TouchTarget),
  ),
);

/// The bar's Send notes, and its count.
Finder get phoneSendNotes => phoneBarButton(Glyphs.send);
Finder phoneSendCount(String count) =>
    find.descendant(of: phoneSendNotes, matching: find.text(count));

/// The decisions page at v1 with [waiting] of your notes on it written
/// after the last you sent.
AgentPageView pageWithNotes(int waiting) => AgentPageView(
  page: PagesPage.id,
  version: 1,
  file: PagesPage.file,
  thread: [
    PagesPage.note,
    PagesPage.reply,
    PagesPage.addIt,
    for (var at = 4; at < 4 + waiting; at++)
      PageEntry(
        kind: PageEntryKind.note,
        at: PagesPage.n4.at,
        id: 'n$at',
        note: 'n$at',
        words: 'Note $at',
        version: 1,
        path: PagesPage.n4.path,
        text: PagesPage.n4.text,
        address: PagesPage.n4.address,
      ),
  ],
);

/// Starts the app on [backend] on the phone, or in a window of [size], and
/// opens the decisions page from its card.
Future<void> openPageOnPhone(
  WidgetTester tester,
  FakeBackend backend, {
  Size? size,
}) async {
  await startPhoneWithPage(tester, backend, webWith(), size: size);
  await showChat(tester, PagesPage.chat.id);
  await tester.tap(find.text('Open page'));
  await letPageSettle(tester);
}
