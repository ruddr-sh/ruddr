import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/phone/machine_foot.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart' show ChatRow;
import 'package:ruddr_flutter/src/shell/info_run.dart' show InfoLineRow;
import 'package:ruddr_flutter/src/shell/status_bar.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart' show ThreadView;

import 'fixtures.dart';

// The places that say when an agent that waits resumes (L619), as the tests
// of the desktop and of the phone read them.

/// Every chat at rest, Design pages held by [held], its agent in t3.
List<Chat> designPagesHeldBy(Interruption held) => [
  for (final chat in ChatState.atRest)
    chat.id == ChatState.designPages.id
        ? chat.copyWith(
            agentId: 't3',
            state: AgentState.idle,
            word: 'error',
            interruption: held,
          )
        : chat,
];

/// The words of [within] that hold [words], whole, in order.
List<String> _reading(WidgetTester tester, Finder within, Pattern words) => [
  for (final text in tester.widgetList<RichText>(
    find.descendant(of: within, matching: find.byType(RichText)),
  ))
    if (text.text.toPlainText().contains(words)) text.text.toPlainText(),
];

/// What Design pages' row in Chats says of when it resumes.
String rowResumes(WidgetTester tester) => _reading(
  tester,
  find.ancestor(
    of: find.text('Design pages · kestrel'),
    matching: find.byType(ChatRow),
  ),
  RegExp(r'^(resumes|Resuming)'),
).join(' | ');

/// Each line of the open chat's thread, from its top down: its words, and
/// what follows them.
List<(String, String?)> threadLines(WidgetTester tester) {
  final lines = find.descendant(
    of: find.byType(ThreadView),
    matching: find.byType(InfoLineRow),
  );
  final placed = [
    for (final element in lines.evaluate())
      (
        tester
            .getTopLeft(find.byElementPredicate((each) => each == element))
            .dy,
        element.widget as InfoLineRow,
      ),
  ]..sort((a, b) => a.$1.compareTo(b.$1));
  return [for (final (_, line) in placed) (line.what, line.detail?.text)];
}

/// What each wait's line of the open thread says after its words, from its
/// top down.
String waitLines(WidgetTester tester) => [
  for (final (what, detail) in threadLines(tester))
    if (what.startsWith('Waits for')) detail ?? '',
].join(' | ');

/// What the status bar, or Home's foot on the phone, says of the
/// interrupted.
String barInterrupted(WidgetTester tester) => _reading(
  tester,
  find.byWidgetPredicate(
    (widget) => widget is StatusBar || widget is MachineFoot,
  ),
  'interrupted',
).join(' | ');
