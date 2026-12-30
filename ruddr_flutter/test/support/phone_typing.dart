import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/page_field.dart' show PageKeysRow;
import 'package:ruddr_flutter/src/shell/page_pane.dart' show PagePhoneBar;

import '../shell/markdown_page_changes_test.dart' show markdownPage;
import 'app.dart' show showChat;
import 'page_field.dart';
import 'page_fixtures.dart';
import 'pages.dart';
import 'phone.dart' show raiseKeyboard;

// A Markdown page typed in on the phone, for the tests and the captures of it
// (docs.md, *You type into the page*; design page 151; A762).

/// How tall the phone's keyboard stands, as design page 151 draws it.
const phoneKeyboard = 262.0;

/// Design pages' Markdown page that reads [text], open on the phone, in a screen
/// [size] large, the drawing's unless given; and what serves it. The app starts with
/// [overrides].
Future<FakeBackend> readOnPhone(
  WidgetTester tester,
  String text, {
  Size? size,
  List<Override> overrides = const [],
}) async {
  final backend = markdownPage(v1: text);
  await startPhoneWithPage(
    tester,
    backend,
    FakePageWeb(),
    size: size,
    overrides: overrides,
  );
  await showChat(tester, PagesPage.chat.id);
  await openPageIn(tester);
  return backend;
}

/// What the page's head on the phone has that [finder] finds.
Finder inPhoneHead(Finder finder) =>
    find.descendant(of: find.byType(PagePhoneBar), matching: finder);

/// Taps what the head has that says [label], as its pen, and lets it settle.
Future<void> tapInHead(WidgetTester tester, String label) async {
  await tester.tap(inPhoneHead(find.bySemanticsLabel(label)));
  await letPageSettle(tester);
}

/// Taps the pen, and touches the letter [before] of the words that read [text] with a
/// finger, or their first; the phone's keyboard comes up, [keyboard] tall.
Future<void> writeWithPen(
  WidgetTester tester,
  String text, {
  String? before,
  double keyboard = phoneKeyboard,
}) async {
  await tapInHead(tester, 'Edit');
  await touchOn(
    tester,
    beforeLetter(tester, text, before == null ? 0 : text.indexOf(before)),
  );
  await raiseKeyboard(tester, keyboard);
  await letPageSettle(tester);
}

/// The row over the phone's keyboard.
Finder get keysRow => find.byType(PageKeysRow);

/// Taps the row's key that says [label], and lets the page settle.
Future<void> tapKey(WidgetTester tester, String label) async {
  await tester.tap(
    find.descendant(of: keysRow, matching: find.bySemanticsLabel(label)),
  );
  await letPageSettle(tester);
}
