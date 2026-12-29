import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/composer.dart' show MessageBox;

// Reading a message box once what you sent from it came back (A499).

/// What a message box says under itself of why what came back to it didn't
/// go, wherever it stands.
final _whyIn = RegExp(r'^Not (sent|saved) · ');

/// The message box [field] is in.
Finder boxAround(Finder field) =>
    find.ancestor(of: field, matching: find.byType(MessageBox)).first;

/// What the message box [field] is in holds, then what it says under itself
/// of why what came back to it didn't go: its words alone while it says
/// nothing.
List<String?> boxSays(WidgetTester tester, Finder field) => [
  tester.widget<EditableText>(field).controller.text,
  for (final said in tester.widgetList<Text>(
    find.descendant(
      of: boxAround(field),
      matching: find.byWidgetPredicate(
        (widget) => widget is Text && _whyIn.hasMatch(widget.data ?? ''),
      ),
    ),
  ))
    said.data,
];
