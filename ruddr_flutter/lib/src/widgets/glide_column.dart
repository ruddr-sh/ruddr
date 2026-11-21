import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../theme/motion.dart';
import 'fold.dart';

/// A column whose children move from where they were to where they go
/// (motion.md): one that changes place glides there, a new one opens in at its
/// place while the rest glide aside, and one that leaves folds away in place
/// while what's below glides up. The first children show at once.
///
/// Each child needs a key of its own. [selection] is drawn under the child
/// [selected] names and glides from child to child as that changes.
class GlideColumn extends StatefulWidget {
  const GlideColumn({
    super.key,
    required this.children,
    this.gap = 0,
    this.selected,
    this.selection,
  });

  final List<Widget> children;

  /// The room between two children, which opens and folds with the child
  /// under it.
  final double gap;

  /// The key of the child [selection] is drawn under.
  final Key? selected;

  /// What marks the selected child, drawn under it at its size.
  final Widget? selection;

  @override
  State<GlideColumn> createState() => _GlideColumnState();
}

/// A child of a [GlideColumn] that stands in a line beside the tiles before
/// it, as a gallery's pictures do (pages.md; motion.md, *Lists*): [columns]
/// a line, [across] apart, a line as tall as its tallest and lines [down]
/// apart, [inset] in from the column's sides, the first line its top under
/// what's above and the last its bottom over what's below. Tiles one after
/// another fill a line, then the next; any other child ends their lines.
/// One that changes place glides there along its line and down the
/// column, as a row does; one that leaves gives its place up at once and
/// folds away where it stood, the tiles after it gliding up.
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

/// A child of the column, kept while it folds away.
class _Item {
  _Item(this.child, this.fold) : size = Motion.curved(fold);

  Widget child;
  final AnimationController fold;
  final CurvedAnimation size;
  bool leaving = false;

  Key get key => child.key!;

  void dispose() {
    size.dispose();
    fold.dispose();
  }
}

class _GlideColumnState extends State<GlideColumn>
    with TickerProviderStateMixin {
  late final _glide = AnimationController(vsync: this);
  late final _gliding = Motion.curved(_glide);
  late final _select = AnimationController(vsync: this, value: 1);
  late final _selecting = Motion.curved(_select);
  late final _shown = AnimationController(
    vsync: this,
    value: widget.selected == null ? 0 : 1,
  );
  late final _showing = Motion.curved(_shown);

  late var _items = [for (final child in widget.children) _item(child, 1)];

  /// How many times the children changed order or number, which the column
  /// measures its moves against.
  var _changes = 0;

  /// The child the selection is drawn under, kept while it fades out.
  late Key? _selected = widget.selected;

  /// Where the selection was drawn when it last moved on.
  Rect? _selectedFrom;

  @override
  void initState() {
    super.initState();
    assert(
      widget.children.map((child) => child.key).toSet().length ==
          widget.children.length,
      'Each child of a GlideColumn needs a key of its own.',
    );
    _shown.addStatusListener((status) {
      if (status.isDismissed && mounted) setState(() => _selected = null);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _timeMotions();
  }

  /// Gives each of its motions the time it takes now: none in a frame that
  /// moves nothing, so one that starts in it ends at once (L191).
  void _timeMotions() {
    final duration = Motion.of(context).medium;
    for (final controller in [_glide, _select, _shown]) {
      controller.duration = duration;
    }
    for (final item in _items) {
      item.fold.duration = duration;
    }
  }

  _Item _item(Widget child, double open) {
    final item = _Item(
      child,
      AnimationController(
        vsync: this,
        value: open,
        duration: Motion.of(context).medium,
      ),
    );
    item.fold.addStatusListener((status) {
      if (status.isDismissed && item.leaving && _items.contains(item)) {
        setState(() => _drop(item));
      }
    });
    return item;
  }

  /// Takes [item] out once it has folded away. Its animations go after the
  /// frame, as the transition drawing it may still hear from them until then.
  void _drop(_Item item) {
    _items.remove(item);
    WidgetsBinding.instance.addPostFrameCallback((_) => item.dispose());
  }

  @override
  void didUpdateWidget(GlideColumn oldWidget) {
    super.didUpdateWidget(oldWidget);
    _timeMotions();
    final old = _items;
    final byKey = {for (final item in old) item.key: item};
    final next = <_Item>[];
    // Whether one that folded away comes back, which moves tiles in their
    // lines as much as a change of order does.
    var back = false;
    for (final child in widget.children) {
      switch (byKey[child.key]) {
        case final item?:
          item.child = child;
          if (item.leaving) {
            item.leaving = false;
            item.fold.forward();
            back = true;
          }
          next.add(item);
        case null:
          next.add(_item(child, 0)..fold.forward());
      }
    }
    // What left folds away where it was, after the child it followed.
    final leaving = <_Item>[];
    for (final (index, item) in old.indexed) {
      if (next.contains(item)) continue;
      final before = old.take(index).where(next.contains).lastOrNull;
      next.insert(before == null ? 0 : next.indexOf(before) + 1, item);
      if (!item.leaving) leaving.add(item);
    }
    // One that starts folding away stands under the line it was in, which
    // takes the tiles it came between together ([_RenderGlideColumn._place]).
    if (!listEquals(old, next) || leaving.isNotEmpty || back) _changes++;
    _items = next;
    for (final item in leaving) {
      item.leaving = true;
      item.fold.reverse();
      // Under reduced motion it folds at once, and a fold that started open
      // never reported it, so its listener heard nothing.
      if (item.fold.isDismissed && _items.contains(item)) _drop(item);
    }

    if (widget.selected != oldWidget.selected) {
      final column = context.findRenderObject() as _RenderGlideColumn?;
      _selectedFrom = _shown.value > 0 ? column?.selectionRect : null;
      if (widget.selected case final selected?) {
        _selected = selected;
        _select.forward(from: 0);
        _shown.forward();
      } else {
        _shown.reverse();
        if (_shown.isDismissed) _selected = null;
      }
    }
  }

  @override
  void dispose() {
    for (final item in _items) {
      item.dispose();
    }
    _gliding.dispose();
    _glide.dispose();
    _selecting.dispose();
    _select.dispose();
    _showing.dispose();
    _shown.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // The selection shows while its child is in the column.
    final selection = switch ((widget.selection, _selected)) {
      (final selection?, final key?)
          when _items.any((item) => item.key == key) =>
        selection,
      _ => null,
    };
    return _Glide(
      gap: widget.gap,
      glide: _gliding,
      changes: _changes,
      onMoved: () => _glide.forward(from: 0),
      select: _selecting,
      selected: _selected,
      selectedFrom: _selectedFrom,
      children: [
        if (selection != null)
          _Slot(
            key: const ValueKey(_Slot),
            selection: true,
            child: FadeTransition(opacity: _showing, child: selection),
          ),
        for (final item in _items)
          _Slot(
            key: item.key,
            id: item.key,
            line: switch (item.child) {
              final GlideTile tile => tile._line,
              _ => null,
            },
            leaving: item.leaving,
            fold: item.size,
            // Open, its child may draw past it, as a line's ground does.
            child: FoldTransition(
              sizeFactor: item.size,
              // It keeps its top as it opens or folds, or its foot under a
              // RestsOnFoot.
              alignment: RestsOnFoot.alignmentOf(context),
              child: Padding(
                padding: EdgeInsets.only(top: widget.gap),
                child: item.child,
              ),
            ),
          ),
      ],
    );
  }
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
        RenderBoxContainerDefaultsMixin<RenderBox, _GlideParentData> {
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
    return data.laidOutAt! + data.from * (1 - _glide.value);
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
    final progress = _glide.value;
    var moved = false;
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
              : was + data.from * (1 - progress) - at;
          moved = moved || data.from != Offset.zero;
        }
        data
          ..laidOutAt = at
          ..offset = at;
      },
    );
    size = constraints.constrain(Size(width, math.max(0, height)));
    if (measure) {
      _measured = _changes;
      if (moved) onMoved();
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
      if (line != lines) {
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
    for (final row in _rows) {
      context.paintChild(row, offset + _drawnAt(row));
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (final row in _rows.toList().reversed) {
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
