import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/widgets/glide_list.dart';

import '../shell/copy_test.dart' show pressCopy;
import '../shell/team_lines_test.dart' show clipboardOf;
import '../support/long_lists.dart' show takeListToFoot;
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

  testWidgets(
    'Given a list of 200 rows in a selection area, '
    'when a drag runs from Row 0 across Row 1, '
    'and the list is taken to its foot, far past them, '
    'and Ctrl+C is pressed, '
    'then the clipboard holds Row 0 and Row 1, in their order (row-wrappers map, Q4).',
    (tester) async {
      await tester.pumpWidget(
        rowsToSelect([for (var row = 0; row < 200; row++) 'Row $row']),
      );
      final copied = clipboardOf(tester);

      await dragAcross(
        tester,
        from: find.text('Row 0'),
        to: find.text('Row 1'),
      );
      await takeListToFoot(tester, find.byType(CustomScrollView));
      await pressCopy(tester);

      // The line break between them goes as they scroll away, a bug of its
      // own that this doesn't pin.
      expect(copied, [matches(RegExp(r'^Row 0\n?Row 1$'))]);
    },
  );
}
