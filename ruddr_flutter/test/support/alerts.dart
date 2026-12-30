import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/alert_head.dart';

/// GitHub's five alerts, one under another (A714).
const fiveAlerts = '''
> [!NOTE]
> The tide turns at four.

> [!TIP]
> Go at slack water.

> [!IMPORTANT]
> Tie up twice.

> [!WARNING]
> The pier is wet.

> [!CAUTION]
> Never moor at berth 5.
''';

/// The name over each alert's words [within] draws, in their order.
List<String> alertNames(WidgetTester tester, Finder within) => [
  for (final name in tester.widgetList<RichText>(
    find.descendant(
      of: find.descendant(of: within, matching: find.byType(AlertHead)),
      matching: find.byType(RichText),
    ),
  ))
    name.text.toPlainText(),
];

/// The colour of the bar down the side of the quote [words] stand in.
Color barBeside(WidgetTester tester, Finder words) {
  final quote = tester.widget<DecoratedBox>(
    find.ancestor(of: words, matching: find.byType(DecoratedBox)).first,
  );
  return ((quote.decoration as BoxDecoration).border! as Border).left.color;
}
