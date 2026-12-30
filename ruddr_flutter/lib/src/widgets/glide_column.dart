import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../theme/motion.dart';
import 'fold.dart';
import 'glide_items.dart';
import 'leaving.dart';
import 'out_of_sight.dart';
import 'still_list.dart';

/// A column whose children move from where they were to where they go
/// (motion.md): one that changes place glides there, a new one opens in at its
/// place while the rest glide aside, and one that leaves folds away in place
/// while what's below glides up ([GlideItems], as [GlideList]'s do), standing
/// as it stood ([Leaving]). The
/// first children show at once. It lays every child out: a long list is a
/// [GlideList], which builds only what shows.
///
/// One that is [still] in a [StillList.read] has its children among the
/// blocks you read there, one of which that list leaves where it is as
/// something changes above it (A434, A567).
///
/// Each child needs a key of its own. [selection] is drawn under the child
/// [selected] names and glides from child to child as that changes. One
/// that [fades] fades each child in as it opens and out as it folds, as a
/// [Fold] that fades does.
class GlideColumn extends StatefulWidget {
  const GlideColumn({
    super.key,
    required this.children,
    this.gap = 0,
    this.selected,
    this.selection,
    this.keeps,
    this.fades = false,
    this.still = false,
  });

  final List<Widget> children;

  /// The room between two children, which opens and folds with the child
  /// under it.
  final double gap;

  /// The key of the child [selection] is drawn under.
  final Key? selected;

  /// What marks the selected child, drawn under it at its size.
  final Widget? selection;

  /// Which children that leave it it keeps built once they folded away,
  /// shut where they stood, still and out of sight ([OutOfSight]), so that
  /// one that comes back opens again as it stood, built none of it anew,
  /// as the rail's rows do between Chats and Projects (A181); none when
  /// null. Rows that take no keys, they keep their focus as they shut, so
  /// that the column rests as its folds end.
  final bool Function(Key key)? keeps;

  /// Whether each child fades in as it opens and out as it folds, as what
  /// a popup that opened at once reads comes in over its still bars
  /// (loading.md, *Motion*). The first children show at once either way.
  final bool fades;

  /// Whether each child is a block you read, one of which the
  /// [StillList.read] around it leaves where it is ([StillItem]).
  final bool still;

  @override
  State<GlideColumn> createState() => _GlideColumnState();
}

/// A child of a [GlideColumn] that keeps the room over it itself, in place
/// of the column's gap, so that the room folds with what it holds: as a run
/// does into the live line under it while its lines arrive (chat.md,
/// *Thinking*, 7), as the chat's thread draws it. It stands where the gap
/// would have put it, its own room over it. Or, with [room], one the column
/// keeps as much over as that in place of its gap, as a thread's earlier
/// messages stand close as lines (A722).
class OwnRoom extends StatelessWidget {
  const OwnRoom({required super.key, this.room = 0, required this.child});

  final double room;
  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}

/// A child of a [GlideColumn] that stands in a line beside the tiles before
/// it, as a gallery's pictures do (pages.md; motion.md, *Lists*): [columns]
/// a line, [across] apart, a line as tall as its tallest and lines [down]
/// apart, [inset] in from the column's sides, the first line its top under
/// what's above and the last its bottom over what's below. Tiles one after
/// another fill a line, then the next; any other child ends their lines.
/// One that changes place glides there along its line and down the
/// column, as a row does; one that leaves gives its place up at once and
/// folds away where it stood, the tiles after it gliding up. What one draws
/// past its corner, as a badge, stands over the tile beside it and the one
/// over it.
class GlideTile extends StatelessWidget {
  const GlideTile({
    required super.key,
    required this.columns,
    this.across = 0,
    this.down = 0,
    this.inset = EdgeInsets.zero,
    required this.child,
  });

  final int columns;
  final double across;
  final double down;
  final EdgeInsets inset;
  final Widget child;

  /// The lines it stands in, as its column lays them out.
  _Line get _line =>
      (columns: columns, across: across, down: down, inset: inset);

  @override
  Widget build(BuildContext context) => child;
}

/// How lines of [GlideTile]s stand: how many a line holds, how far apart
/// side by side and line from line, and how far in from the column's
/// sides, top and foot.
typedef _Line = ({int columns, double across, double down, EdgeInsets inset});

class _GlideColumnState extends State<GlideColumn>
    with TickerProviderStateMixin {
  /// Its children as they come and go, their glide and its selection's
  /// ([GlideMotion], as [GlideList]'s).
  late final _motion = GlideMotion(
    vsync: this,
    children: widget.children,
    selected: widget.selected,
    onChanged: () {
      if (mounted) setState(() {});
    },
  );

  @override
  void initState() {
    super.initState();
    assert(
      widget.children.map((child) => child.key).toSet().length ==
          widget.children.length,
      'Each child of a GlideColumn needs a key of its own.',
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _motion.retime(Motion.of(context).medium);
  }

  @override
  void didUpdateWidget(GlideColumn oldWidget) {
    super.didUpdateWidget(oldWidget);
    _motion.retime(Motion.of(context).medium);
    // One that starts folding away stands under the line it was in, which
    // takes the tiles it came between together ([_RenderGlideColumn._place]);
    // one that comes back moves tiles in their lines as a change of order
    // does.
    _motion.items.update(widget.children, keeps: widget.keeps ?? _never);
    if (widget.selected != oldWidget.selected) {
      final column = context.findRenderObject() as _RenderGlideColumn?;
      _motion.select(widget.selected, from: column?.selectionRect);
    }
  }

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  static bool _never(Key key) => false;

  /// Each child's slot as the column last built it, with what it built it
  /// from, so that a build of the column, as when its selection moves or
  /// one of its children changes, builds again only the slots whose child,
  /// fold, room or shut changed: a slot built from the same is the one it
  /// built (A323).
  var _slots = <Key, ({Object from, Widget slot})>{};

  @override
  Widget build(BuildContext context) {
    // The selection shows while its child is in the column.
    final items = _motion.items.items;
    // It keeps its top as it opens or folds, or its foot under a
    // RestsOnFoot.
    final alignment = RestsOnFoot.alignmentOf(context);
    final slots = <Key, ({Object from, Widget slot})>{};
    Widget slotOf(GlideItem item) {
      final from = (
        item.child,
        item.leaving,
        item.size,
        item.shut,
        widget.gap,
        widget.keeps == null,
        alignment,
        widget.fades,
      );
      final slot = switch (_slots[item.key]) {
        (from: final last, :final slot) when last == from => slot,
        _ => _Slot(
          key: item.key,
          id: item.key,
          line: switch (item.child) {
            final GlideTile tile => tile._line,
            _ => null,
          },
          leaving: item.leaving,
          fold: item.size,
          // Each its own layer, which a glide places again as it moves,
          // painting none of it (A210).
          child: RepaintBoundary(
            child: _still(
              item,
              // Open, its child may draw past it, as a line's ground does.
              FoldTransition(
                sizeFactor: item.size,
                alignment: alignment,
                child: Padding(
                  padding: EdgeInsets.only(top: _over(item)),
                  child: _faded(
                    item.size,
                    Leaving(
                      leaves: item.leaving,
                      child: widget.keeps == null
                          ? item.child
                          : OutOfSight(
                              hidden: item.shut,
                              excludesFocus: false,
                              child: item.child,
                            ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      };
      slots[item.key] = (from: from, slot: slot);
      return slot;
    }

    final selected = _motion.selected;
    final selection = switch ((widget.selection, selected)) {
      (final selection?, final key?)
          when items.any((item) => item.key == key) =>
        selection,
      _ => null,
    };
    final column = _Glide(
      gap: widget.gap,
      glide: _motion.gliding,
      changes: _motion.items.changes,
      onMoved: _motion.glideFromHere,
      select: _motion.selecting,
      selected: selected,
      selectedFrom: _motion.selectedFrom,
      children: [
        if (selection != null)
          _Slot(
            key: const ValueKey(_Slot),
            selection: true,
            child: RepaintBoundary(
              child: FadeTransition(opacity: _motion.showing, child: selection),
            ),
          ),
        for (final item in items) slotOf(item),
      ],
    );
    _slots = slots;
    return column;
  }

  /// The room over what [item] holds, which opens and folds with it.
  double _over(GlideItem item) => switch (item.child) {
    OwnRoom(:final room) => room,
    _ => widget.gap,
  };

  /// [item]'s [child], one of the blocks you read where the column is
  /// [GlideColumn.still].
  Widget _still(GlideItem item, Widget child) => widget.still
      ? StillItem(
          id: item.key,
          over: _over(item),
          leaves: item.leaving,
          child: child,
        )
      : child;

  /// [child], fading with [size] as it opens and folds where the column
  /// [GlideColumn.fades].
  Widget _faded(Animation<double> size, Widget child) =>
      widget.fades ? FadeTransition(opacity: size, child: child) : child;
}

class _GlideParentData extends ContainerBoxParentData<RenderBox> {
  /// Which child this is, for the selection.
  Key? id;

  /// Whether this is the selection, drawn under the selected child.
  bool selection = false;

  /// The line it stands in, for a [GlideTile]; null for a child as wide as
  /// the column.
  _Line? line;

  /// Whether it folds away, having left the column.
  bool leaving = false;

  /// How open it stands, folding away as it leaves.
  Animation<double>? fold;

  /// Where layout last put it.
  Offset? laidOutAt;

  /// Where layout last put it from the top of its lines, for a
  /// [GlideTile]: where it folds away once it leaves.
  Offset? inLines;

  /// How far from [laidOutAt] its glide starts.
  Offset from = Offset.zero;
}

class _Slot extends ParentDataWidget<_GlideParentData> {
  const _Slot({
    super.key,
    this.id,
    this.selection = false,
    this.line,
    this.leaving = false,
    this.fold,
    required super.child,
  });

  final Key? id;
  final bool selection;
  final _Line? line;
  final bool leaving;
  final Animation<double>? fold;

  @override
  void applyParentData(RenderObject renderObject) {
    final data = renderObject.parentData! as _GlideParentData;
    // One that comes back from shut opens in at its place, as a new one
    // does, rather than gliding from where it was shut.
    if (data.leaving && !leaving && data.fold?.value == 0) {
      data.laidOutAt = null;
    }
    if (data.id != id ||
        data.selection != selection ||
        data.line != line ||
        data.leaving != leaving ||
        data.fold != fold) {
      data
        ..id = id
        ..selection = selection
        ..line = line
        ..leaving = leaving
        ..fold = fold;
      renderObject.parent?.markNeedsLayout();
    }
  }

  @override
  Type get debugTypicalAncestorWidgetClass => GlideColumn;
}

class _Glide extends MultiChildRenderObjectWidget {
  const _Glide({
    required this.gap,
    required this.glide,
    required this.changes,
    required this.onMoved,
    required this.select,
    required this.selected,
    required this.selectedFrom,
    super.children,
  });

  final double gap;
  final Animation<double> glide;
  final int changes;
  final VoidCallback onMoved;
  final Animation<double> select;
  final Key? selected;
  final Rect? selectedFrom;

  @override
  _RenderGlideColumn createRenderObject(BuildContext context) =>
      _RenderGlideColumn(
        gap: gap,
        glide: glide,
        changes: changes,
        onMoved: onMoved,
        select: select,
        selected: selected,
        selectedFrom: selectedFrom,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderGlideColumn renderObject,
  ) {
    renderObject
      ..gap = gap
      ..changes = changes
      ..onMoved = onMoved
      ..selected = selected
      ..selectedFrom = selectedFrom;
  }
}

class _RenderGlideColumn extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _GlideParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _GlideParentData>
    implements StillColumn {
  _RenderGlideColumn({
    required this._gap,
    required this._glide,
    required this._changes,
    required this.onMoved,
    required this._select,
    required this._selected,
    required this._selectedFrom,
  });

  final Animation<double> _glide;
  final Animation<double> _select;

  /// The room above each child, which the selection leaves out. The first
  /// child's lies above the column.
  double _gap;
  set gap(double value) {
    if (value == _gap) return;
    _gap = value;
    markNeedsLayout();
  }

  /// Starts the glide from where the children were drawn.
  VoidCallback onMoved;

  /// The child that stays where it stands in the view through the layout it
  /// is about to make ([StillColumn]); null for none.
  @override
  RenderBox? held;

  int _changes;
  set changes(int value) {
    if (value == _changes) return;
    _changes = value;
    markNeedsLayout();
  }

  /// The [_changes] the children's places were last measured against.
  late int _measured = _changes;

  Key? _selected;
  set selected(Key? value) {
    if (value == _selected) return;
    _selected = value;
    markNeedsLayout();
  }

  Rect? _selectedFrom;
  set selectedFrom(Rect? value) {
    if (value == _selectedFrom) return;
    _selectedFrom = value;
    markNeedsLayout();
  }

  /// A layer of its own, so that the glide's ticks place its children's
  /// layers again with nothing around it painted (A210).
  @override
  bool get isRepaintBoundary => true;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _glide.addListener(markNeedsPaint);
    // The selection is laid out at its size on its way, which can change.
    _select.addListener(markNeedsLayout);
  }

  @override
  void detach() {
    _glide.removeListener(markNeedsPaint);
    _select.removeListener(markNeedsLayout);
    super.detach();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _GlideParentData) {
      child.parentData = _GlideParentData();
    }
  }

  Iterable<RenderBox> get _children sync* {
    var child = firstChild;
    while (child != null) {
      yield child;
      child = childAfter(child);
    }
  }

  Iterable<RenderBox> get _rows =>
      _children.where((child) => !_dataOf(child).selection);

  RenderBox? get _selection =>
      _children.where((child) => _dataOf(child).selection).firstOrNull;

  static _GlideParentData _dataOf(RenderBox child) =>
      child.parentData! as _GlideParentData;

  /// Where [row] is drawn now, partway through its glide.
  Offset _drawnAt(RenderBox row) {
    final data = _dataOf(row);
    return data.laidOutAt! + _glide.leftOf(data.from);
  }

  /// Where the selection is drawn now: on its way from where it was to the
  /// selected child, as that child is drawn. Nowhere once that child is gone.
  Rect? get selectionRect {
    final row = _rows.where((row) => _dataOf(row).id == _selected).firstOrNull;
    final to = row == null || _dataOf(row).laidOutAt == null
        ? null
        : _drawnAt(row).translate(0, _gap) &
              Size(
                row.size.width,
                (row.size.height - _gap).clamp(0, .infinity),
              );
    return switch ((_selectedFrom, to)) {
      (final from?, final to?) => Rect.lerp(from, to, _select.value),
      (_, final to) => to,
    };
  }

  @override
  void performLayout() {
    final width = constraints.maxWidth;
    final measure = _measured != _changes;
    final held = this.held;
    final heldAt = held == null ? null : _dataOf(held).laidOutAt;
    final glides = <_GlideParentData>[];
    final height = _place(
      width,
      (row, constraints) {
        row.layout(constraints, parentUsesSize: true);
        return row.size;
      },
      (row, at, {inLines}) {
        final data = _dataOf(row);
        if (inLines != null) data.inLines = inLines;
        if (measure) {
          final was = data.laidOutAt;
          data.from = was == null
              ? Offset.zero
              : _glide.turned(data.from, was: was, now: at);
          if (was != null) glides.add(data);
        }
        data
          ..laidOutAt = at
          ..offset = at;
      },
    );
    size = constraints.constrain(Size(width, math.max(0, height)));
    if (measure) {
      _measured = _changes;
      // The scroll goes by as much as the one held moved: each glides from
      // where it was drawn in the view, that one from where it stands.
      if (heldAt != null) {
        final by = _dataOf(held!).laidOutAt!.dy - heldAt.dy;
        for (final data in glides) {
          data.from = data.from.translate(0, by);
        }
      }
      if (glides.any((data) => data.from != Offset.zero)) onMoved();
    }
    _selection?.layout(
      BoxConstraints.tight(selectionRect?.size ?? Size.zero),
      parentUsesSize: true,
    );
  }

  /// Places the children down a column [width] wide, as [measure] sizes
  /// each in the room it gets, telling [put] where each goes, when given,
  /// and where a [GlideTile] goes from the top of its lines: each as wide
  /// as the column under the one before, and [GlideTile]s in lines, each
  /// line as tall as its tallest. One as wide as the column that folds away
  /// within a line stands under that line, so that the tiles it came
  /// between share theirs as they glide. A tile folding away takes no place
  /// in its line and stands where it stood in its lines, which reach down
  /// as far as it did, less as it folds. Returns how tall they stand.
  double _place(
    double width,
    Size Function(RenderBox row, BoxConstraints constraints) measure, [
    void Function(RenderBox row, Offset at, {Offset? inLines})? put,
  ]) {
    var y = -_gap;
    void across(RenderBox row) {
      final size = measure(row, BoxConstraints.tightFor(width: width));
      put?.call(row, Offset(0, y));
      y += size.height;
    }

    // The tiles' lines being filled: how they stand, where they start, and
    // how many there are; the line being filled, its top, how many it
    // holds and how tall it is so far; those as wide as the column folding
    // away within it; and the tiles folding away among them.
    _Line? lines;
    var start = 0.0;
    var count = 0;
    var top = 0.0;
    var held = 0;
    var tallest = 0.0;
    final under = <RenderBox>[];
    final folding = <({double top, double height, double open})>[];
    void endLine() {
      if (held == 0) return;
      y = top + tallest;
      held = 0;
      tallest = 0;
      under
        ..forEach(across)
        ..clear();
    }

    void endLines() {
      final line = lines;
      if (line == null) return;
      endLine();
      // Their foot, under the last, or where they start with none; each
      // tile folding away reaches from it to as far as it did, the less as
      // it folds, so that what's below rises with it and stays as it goes.
      final foot = count > 0 ? y + line.inset.bottom : start;
      y = foot;
      for (final tile in folding) {
        final reached = tile.top + line.inset.bottom - foot;
        y = math.max(y, foot + reached * tile.open + tile.height);
      }
      lines = null;
      folding.clear();
    }

    for (final row in _rows) {
      final data = _dataOf(row);
      final line = data.line;
      if (line == null) {
        if (held > 0 && data.leaving) {
          under.add(row);
        } else {
          endLines();
          across(row);
        }
        continue;
      }
      // One folding away folds where it stood, though the lines it leaves
      // hold more tiles or fewer now.
      if (line != lines && !(data.leaving && lines != null)) {
        endLines();
        lines = line;
        start = y;
        count = 0;
      }
      final cell = math.max(
        0.0,
        (width - line.inset.horizontal - line.across * (line.columns - 1)) /
            line.columns,
      );
      final size = measure(row, BoxConstraints.tightFor(width: cell));
      if (data.leaving) {
        final at = data.inLines ?? Offset(line.inset.left, line.inset.top);
        put?.call(row, at.translate(0, start));
        folding.add((
          top: start + at.dy,
          height: size.height,
          open: data.fold?.value ?? 0,
        ));
        continue;
      }
      if (held == line.columns) endLine();
      if (held == 0) {
        top = count == 0 ? start + line.inset.top : y + line.down;
        count++;
      }
      final at = Offset(line.inset.left + held * (cell + line.across), top);
      put?.call(row, at, inLines: at.translate(0, -start));
      tallest = math.max(tallest, size.height);
      held++;
    }
    endLines();
    return y;
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final width = constraints.maxWidth;
    final height = _place(
      width,
      (row, constraints) => row.getDryLayout(constraints),
    );
    return constraints.constrain(Size(width, math.max(0, height)));
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if ((_selection, selectionRect) case (final selection?, final rect?)) {
      context.paintChild(selection, offset + rect.topLeft);
    }
    for (final row in _painted) {
      if (_shut(row)) continue;
      context.paintChild(row, offset + _drawnAt(row));
    }
  }

  /// The children in the order they're painted: down the column, and each
  /// line of [GlideTile]s from its end, so that what a tile draws past its
  /// corner, as a badge, stands over the ground of the one beside it.
  Iterable<RenderBox> get _painted sync* {
    final line = <RenderBox>[];
    for (final row in _rows) {
      final data = _dataOf(row);
      final ends =
          line.isNotEmpty &&
          (data.line == null ||
              data.laidOutAt!.dy != _dataOf(line.last).laidOutAt!.dy);
      if (ends) {
        yield* line.reversed;
        line.clear();
      }
      if (data.line == null) {
        yield row;
      } else {
        line.add(row);
      }
    }
    yield* line.reversed;
  }

  /// Whether [row] left and folded away whole, so that it draws nothing.
  bool _shut(RenderBox row) {
    final data = _dataOf(row);
    return data.leaving && data.fold?.value == 0;
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (final row in _rows.toList().reversed) {
      if (_shut(row)) continue;
      final hit = result.addWithPaintOffset(
        offset: _drawnAt(row),
        position: position,
        hitTest: (result, transformed) =>
            row.hitTest(result, position: transformed),
      );
      if (hit) return true;
    }
    return false;
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final at = _dataOf(child).selection
        ? selectionRect?.topLeft ?? Offset.zero
        : _drawnAt(child);
    transform.translateByDouble(at.dx, at.dy, 0, 1);
  }
}
