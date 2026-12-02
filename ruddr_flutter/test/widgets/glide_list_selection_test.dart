import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/widgets/glide_list.dart';

import '../shell/copy_test.dart' show pressCopy;
import '../shell/team_lines_test.dart' show clipboardOf;
import '../support/selection.dart' show dragAcross;

// A list's rows in a selection are copied a line break apart, each row's
// own break written only where the selection runs on past it (SelectionLines;
// A194): a selection that ends on a row's last word ends there.

/// The rows [rows] of a GlideList, one under the other, in a selection area.
Widget rowsToSelect(List<String> rows) => MaterialApp(
  home: SelectionArea(
    child: CustomScrollView(
      slivers: [
        GlideList(
          children: [for (final row in rows) Text(row, key: ValueKey(row))],
        ),
      ],
    ),
  ),
);

void main() {
  group(
    'Given the rows Row 0, Row 1 and Row 2 of a list in a selection area,',
    () {
      testWidgets(
        'when a drag runs across Row 1 and Ctrl+C is pressed, '
        'then the clipboard holds Row 1 alone, with no line break after it.',
        (tester) async {
          await tester.pumpWidget(rowsToSelect(['Row 0', 'Row 1', 'Row 2']));
          final copied = clipboardOf(tester);

          await dragAcross(
            tester,
            from: find.text('Row 1'),
            to: find.text('Row 1'),
          );
          await pressCopy(tester);

          expect(copied, ['Row 1']);
        },
      );

      testWidgets(
        'when a drag runs from Row 1 across Row 2 and Ctrl+C is pressed, '
        'then the clipboard holds both, a line break apart.',
        (tester) async {
          await tester.pumpWidget(rowsToSelect(['Row 0', 'Row 1', 'Row 2']));
          final copied = clipboardOf(tester);

          await dragAcross(
            tester,
            from: find.text('Row 1'),
            to: find.text('Row 2'),
          );
          await pressCopy(tester);

          expect(copied, ['Row 1\nRow 2']);
        },
      );
    },
  );
}
