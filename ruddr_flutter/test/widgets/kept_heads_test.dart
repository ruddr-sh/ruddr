import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/theme/theme.dart';
import 'package:ruddr_flutter/src/widgets/glide_list.dart';
import 'package:ruddr_flutter/src/widgets/kept_heads.dart';

import '../support/motion.dart';

// A list's pinned head and its kept heads never hide the row the keyboard
// goes to (L520; review.md, *The list's head stays too*).

/// A list of 60 rows, each 40 tall and taking the keyboard, under a pinned
/// head 60 tall, in the part Rows, whose heading, 30 tall, the list keeps.
class _Rows extends StatefulWidget {
  const _Rows(this.nodes, this.controller);

  final List<FocusNode> nodes;
  final ScrollController controller;

  @override
  State<_Rows> createState() => _RowsState();
}

class _RowsState extends State<_Rows> {
  static const _part = ValueKey('part');
  final _room = HeadRoom();
  final _rows = GlideRows();

  Widget get _heading => const SizedBox(height: 30, child: Text('Rows'));

  @override
  Widget build(BuildContext context) => CustomScrollView(
    controller: widget.controller,
    slivers: [
      PinnedHead(
        room: _room,
        ground: const Color(0xFFFFFFFF),
        first: const SizedBox(height: 30, child: Text('What is left')),
        last: const SizedBox(height: 30, child: Text('Keys')),
      ),
      KeptHeads(
        room: _room,
        ground: const Color(0xFFFFFFFF),
        rows: _rows,
        heads: {
          _part: const [_part, null, null],
          for (var row = 0; row < widget.nodes.length; row++)
            ValueKey(row): const [_part, null, null],
        },
        builder: (context, head, toRow) =>
            KeyedSubtree(key: const ValueKey('kept'), child: _heading),
        list: GlideList(
          rows: _rows,
          children: [
            KeyedSubtree(key: _part, child: _heading),
            for (final (row, node) in widget.nodes.indexed)
              Focus(
                key: ValueKey(row),
                focusNode: node,
                child: SizedBox(height: 40, child: Text('Row $row')),
              ),
          ],
        ),
      ),
    ],
  );
}

void main() {
  testWidgets(
    'Given a list under its head, scrolled so that row 20 stands just under its kept heading, with the keyboard on it, '
    'when Shift+Tab goes up a row, '
    'then row 19 has the keyboard, whole in sight under the heading.',
    (tester) async {
      final nodes = [for (var row = 0; row < 60; row++) FocusNode()];
      final controller = ScrollController();
      addTearDown(() {
        controller.dispose();
        for (final node in nodes) {
          node.dispose();
        }
      });
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 300,
              height: 400,
              child: _Rows(nodes, controller),
            ),
          ),
        ),
      );
      controller.jumpTo(750);
      await settle(tester);
      double foot() =>
          tester.getBottomLeft(find.byKey(const ValueKey('kept'))).dy;
      controller.jumpTo(
        controller.offset + tester.getTopLeft(find.text('Row 20')).dy - foot(),
      );
      await settle(tester);
      nodes[20].requestFocus();
      await settle(tester);
      expect(tester.getTopLeft(find.text('Row 19')).dy, lessThan(foot()));

      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await settle(tester);

      expect(
        (
          keyboard: nodes[19].hasPrimaryFocus,
          inSight: tester.getTopLeft(find.text('Row 19')).dy >= foot() - .5,
        ),
        (keyboard: true, inSight: true),
      );
    },
  );
}
