import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/team.dart';

/// The members' names a team's rows show, in the desktop's strip or the
/// phone's sheet, from the top.
List<String> teamRowNames(WidgetTester tester) => [
  for (final row in find.byType(StripRow).evaluate())
    tester
        .widget<Text>(
          find
              .descendant(
                of: find.byElementPredicate((element) => element == row),
                matching: find.byType(Text),
              )
              .first,
        )
        .data!,
];
