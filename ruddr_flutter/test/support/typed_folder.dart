import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/folder_path.dart' show FolderPathField;
import 'package:ruddr_flutter/src/shell/new_project.dart' show NewProjectSheet;

/// The rows under the path New project's Another folder… holds, on the
/// desktop or on the phone, as each names itself, in order: the folders that
/// complete it, then the new one.
List<String> rowsUnderPath(WidgetTester tester) => [
  for (final row in tester.widgetList<Semantics>(_rows)) row.properties.label!,
];

/// The one of them highlighted; null for none.
String? highlightedUnderPath(WidgetTester tester) => tester
    .widgetList<Semantics>(_rows)
    .where((row) => row.properties.selected ?? false)
    .singleOrNull
    ?.properties
    .label;

/// The rows of the open folder's list, New project's or a new chat's, that
/// say Tab at their end, as each names itself.
List<String> rowsSayingTab(WidgetTester tester) => [
  for (final row
      in find
          .descendant(
            of: find.byType(FolderPathField),
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is Semantics && widget.properties.selected != null,
            ),
          )
          .evaluate())
    if (find
        .descendant(of: find.byWidget(row.widget), matching: find.text('Tab'))
        .evaluate()
        .isNotEmpty)
      (row.widget as Semantics).properties.label!,
];

/// The row under the path that names itself [label].
Finder rowUnderPath(String label) => find.descendant(
  of: find.byType(NewProjectSheet),
  matching: find.byWidgetPredicate(
    (widget) => widget is Semantics && widget.properties.label == label,
  ),
);

Finder get _rows => find.descendant(
  of: find.byType(NewProjectSheet),
  matching: find.byWidgetPredicate(
    (widget) =>
        widget is Semantics &&
        widget.properties.selected != null &&
        (widget.properties.label ?? '').contains('~/Codes/'),
  ),
);
