import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/theme/theme.dart';
import 'package:ruddr_flutter/src/widgets/glide_list.dart';
import 'package:ruddr_flutter/src/widgets/kept_heads.dart';

import '../support/captures.dart' show paintWindow;
import '../support/motion.dart';

// A list's pinned head and its kept heads never hide the row the keyboard
// goes to, and nothing of a row shows over them (L520; review.md, *The list's
// head stays too*).

/// A list of 60 black rows, each 40 tall and taking the keyboard, under a
/// pinned head 60 tall, in the part Rows, whose heading, 30 tall, the list
/// keeps, both on white. [howFar], the head says how far it is under its keys, and
/// has a Find under that, 120 tall in all.
class _Rows extends StatefulWidget {
  const _Rows(this.nodes, this.controller, {this.howFar = false});

  final List<FocusNode> nodes;
  final ScrollController controller;
  final bool howFar;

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
        under: widget.howFar
            ? const SizedBox(height: 30, child: Text('How far'))
            : null,
        foot: widget.howFar
            ? const SizedBox(height: 30, child: Text('Find'))
            : null,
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
                child: ColoredBox(
                  color: const Color(0xFF000000),
                  child: SizedBox(
                    width: double.infinity,
                    height: 40,
                    child: Text('Row $row'),
                  ),
                ),
              ),
          ],
        ),
      ),
    ],
  );
}

/// The list of [nodes]' rows on [controller], [tall] tall, its top [top] down
/// the window, its head saying [howFar] it is.
Future<void> _showRows(
  WidgetTester tester,
  List<FocusNode> nodes,
  ScrollController controller, {
  required double top,
  double tall = 400,
  bool howFar = false,
}) => tester.pumpWidget(
  MaterialApp(
    theme: AppTheme.light,
    home: Align(
      alignment: Alignment.topLeft,
      child: Padding(
        padding: EdgeInsets.only(top: top),
        // Its words within their rows, at the window's left.
        child: DefaultTextStyle(
          style: const TextStyle(fontSize: 12, color: Color(0xFF808080)),
          child: SizedBox(
            width: 300,
            height: tall,
            child: _Rows(nodes, controller, howFar: howFar),
          ),
        ),
      ),
    ),
  ),
);

/// Nodes for 60 rows, and a controller of their list, gone after the test.
(List<FocusNode>, ScrollController) _sixtyRows() {
  final nodes = [for (var row = 0; row < 60; row++) FocusNode()];
  final controller = ScrollController();
  addTearDown(() {
    controller.dispose();
    for (final node in nodes) {
      node.dispose();
    }
  });
  return (nodes, controller);
}

/// Which parts of the pinned head can be pressed, from the top down.
List<String> _headShown(WidgetTester tester) =>
    [
      for (final part in const ['What is left', 'Keys', 'How far', 'Find'])
        if (find.text(part).hitTestable().evaluate().isNotEmpty) part,
    ]..sort(
      (a, b) => tester
          .getTopLeft(find.text(a))
          .dy
          .compareTo(tester.getTopLeft(find.text(b)).dy),
    );

void main() {
  testWidgets(
    'Given a list in a view tall enough for its head, which says how far it is over its Find, '
    'when it scrolls, '
    'then the whole head stays over it (A814).',
    (tester) async {
      final (nodes, controller) = _sixtyRows();
      await _showRows(
        tester,
        nodes,
        controller,
        top: 0,
        tall: 420,
        howFar: true,
      );

      controller.jumpTo(700);
      await settle(tester);

      expect(_headShown(tester), ['What is left', 'Keys', 'How far', 'Find']);
    },
  );

  testWidgets(
    'Given a list in a view too short for its head with how far it is in it, and tall enough for the rest, '
    'when it scrolls, '
    'then how far it is alone scrolls away, and its Find stands under its keys, the heading kept under that (A814).',
    (tester) async {
      final (nodes, controller) = _sixtyRows();
      await _showRows(
        tester,
        nodes,
        controller,
        top: 0,
        tall: 300,
        howFar: true,
      );
      final before = _headShown(tester);

      controller.jumpTo(700);
      await settle(tester);

      expect(before, ['What is left', 'Keys', 'How far', 'Find']);
      expect(_headShown(tester), ['What is left', 'Keys', 'Find']);
      final looks = tester.getRect(find.text('Find'));
      expect(looks.top, tester.getRect(find.text('Keys')).bottom);
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('kept'))).dy,
        looks.bottom,
      );
    },
  );

  testWidgets(
    'Given a list in a view too short for its head even without how far it is, '
    'when it scrolls, '
    'then its keys and its Find alone stay over it, one under the other (A814).',
    (tester) async {
      final (nodes, controller) = _sixtyRows();
      await _showRows(
        tester,
        nodes,
        controller,
        top: 0,
        tall: 240,
        howFar: true,
      );

      controller.jumpTo(700);
      await settle(tester);

      expect(_headShown(tester), ['Keys', 'Find']);
      final keys = tester.getRect(find.text('Keys'));
      expect(keys.top, 0);
      expect(tester.getRect(find.text('Find')).top, keys.bottom);
    },
  );

  testWidgets(
    'Given a list under its head, scrolled so that row 20 stands just under its kept heading, with the keyboard on it, '
    'when Shift+Tab goes up a row, '
    'then row 19 has the keyboard, whole in sight under the heading.',
    (tester) async {
      final (nodes, controller) = _sixtyRows();
      await _showRows(tester, nodes, controller, top: 0);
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

  testWidgets(
    'Given a list of black rows under its white head, its top 0.4 of a screen pixel into a row of pixels, '
    'when it scrolls to its middle, '
    'then that row of pixels is white, nothing of a list row showing over the head.',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetDevicePixelRatio);
      final (nodes, controller) = _sixtyRows();
      await _showRows(tester, nodes, controller, top: 20.4);

      controller.jumpTo(controller.position.maxScrollExtent / 2);
      await settle(tester);
      final painted = await paintWindow(tester);

      // Past the head's own words.
      expect(painted.at(const Offset(290, 20)), const Color(0xFFFFFFFF));
    },
  );
}
