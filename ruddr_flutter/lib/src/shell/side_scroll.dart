import 'package:flutter/widgets.dart';

import '../widgets/quiet_scrollbar.dart' show AppScrollBehavior;
import '../widgets/scrolled_selection.dart';
import '../widgets/selection_lines.dart';
import '../widgets/wheel_glide.dart';

/// What scrolls sideways when it is wider than the room it has, as the
/// package scrolls a message's table and its code blocks' lines, which this
/// stands for, so that a selection across a table's cells is copied apart: its
/// [GlideScrollView] puts [SelectionLines] inside it, where the package's scroll
/// would join them.
/// A drag over its words takes them where they're drawn, however far it's
/// scrolled, as in every [GlideScrollView] ([ScrolledSelection]), and its
/// bar, over its last row, a press on its thumb alone (A226).
class SideScroll extends StatefulWidget {
  const SideScroll({super.key, required this.child, this.lines = true});

  final Widget child;

  /// Whether it's copied a line break between its lines, as a table's
  /// rows are; a code block's lines are copied as their one text is
  /// ([GlideScrollView.lines]).
  final bool lines;

  @override
  State<SideScroll> createState() => _SideScrollState();
}

class _SideScrollState extends State<SideScroll> {
  final _scroll = WheelGlideController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ScrollConfiguration(
    behavior: const AppScrollBehavior(thumbAlone: true),
    child: GlideScrollView(
      scrollbar: true,
      controller: _scroll,
      scrollDirection: Axis.horizontal,
      lines: widget.lines,
      child: widget.child,
    ),
  );
}
