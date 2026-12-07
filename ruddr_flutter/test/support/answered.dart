import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/answered_bar.dart';

/// The chip named [name] on the bar over the chat's box, where its agent
/// answered you (A236).
Finder chipNamed(String name) =>
    find.descendant(of: find.byType(AnsweredChip), matching: find.text(name));

/// The chips on the bar over the chat's box, by what they name, left to
/// right.
List<String> chipsOf(WidgetTester tester) {
  final names = [
    for (final name
        in find
            .descendant(
              of: find.byType(AnsweredChip),
              matching: find.byType(Text),
            )
            .evaluate())
      (
        left: tester.getTopLeft(find.byWidget(name.widget)).dx,
        name: (name.widget as Text).data!,
      ),
  ]..sort((a, b) => a.left.compareTo(b.left));
  return [for (final name in names) name.name];
}
