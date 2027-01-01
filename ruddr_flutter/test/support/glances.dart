import 'package:flutter/gestures.dart'
    show PointerDeviceKind, kMiddleMouseButton;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/chat_area.dart' show ChatArea;
import 'package:ruddr_flutter/src/shell/issue_glance.dart' show IssueGlanceView;
import 'package:ruddr_flutter/src/shell/side_panel.dart' show SidePanelView;
import 'package:ruddr_flutter/src/shell/web_page_pane.dart' show LiveSiteView;

import '../shell/site_clicks_test.dart' show glanceBox;
import 'pages.dart' show letPageOpen;
import 'pull_requests.dart' show issueGlance;

// What Shift+click opens at a glance, over whichever pane it was asked in
// (live.md, *A Glance*; A808), as the tests press for it and read it.

/// Clicks what [finder] finds with Shift held, and waits out what that moves.
Future<void> shiftClick(WidgetTester tester, Finder finder) =>
    _shifted(tester, () => tester.tap(finder));

/// Clicks the mouse's middle button on what [finder] finds with Shift held, and
/// waits out what that moves.
Future<void> shiftMiddleClick(WidgetTester tester, Finder finder) => _shifted(
  tester,
  () => tester.tap(
    finder,
    buttons: kMiddleMouseButton,
    kind: PointerDeviceKind.mouse,
  ),
);

/// Clicks the link [words] with Shift held, of what [within] finds where it's
/// given, and waits out what that moves.
Future<void> shiftClickLink(
  WidgetTester tester,
  String words, {
  FinderBase<Element>? within,
}) => _shifted(
  tester,
  () =>
      tester.tapOnText(find.textRange.ofSubstring(words, descendentOf: within)),
);

Future<void> _shifted(
  WidgetTester tester,
  Future<void> Function() clicks,
) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
  await clicks();
  await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
  await letPageOpen(tester);
}

/// What stands at a glance, and over what, as `#12 over the side panel` or
/// `https://pub.dev/packages/drift over the chat area`; empty for nothing.
String glanced(WidgetTester tester) => [
  for (final issue in issueGlance.hitTestable().evaluate())
    '#${_in<IssueGlanceView>(tester, issue).number} over ${_paneOf(issue)}',
  for (final site in glanceBox.hitTestable().evaluate())
    '${_in<LiveSiteView>(tester, site).url} over ${_paneOf(site)}',
].join(', ');

T _in<T extends Widget>(WidgetTester tester, Element glance) =>
    tester.widget<T>(
      find.descendant(
        of: find.byElementPredicate((element) => element == glance),
        matching: find.byType(T),
      ),
    );

/// The pane [glance] stands in.
String _paneOf(Element glance) {
  if (glance.findAncestorWidgetOfExactType<SidePanelView>() case final side?) {
    return side.lane ? "Threads' lane" : 'the side panel';
  }
  return glance.findAncestorWidgetOfExactType<ChatArea>() == null
      ? 'nothing'
      : 'the chat area';
}
