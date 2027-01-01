import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'glide_list.dart';
import 'wheel_glide.dart' show BarLine;
import 'width_builder.dart' show RenderBuiltAsLaidOut;

/// What a list's pinned head and its kept heads tell each other as they lay
/// out ([PinnedHead], [KeptHeads]), the head first.
class HeadRoom {
  /// Whether the list is tall enough for the whole head, and so for the
  /// heads kept under it.
  bool _whole = true;

  /// How much of the head stays over the list as it scrolls.
  double _stays = 0;

  /// How tall the heads kept under the pinned head stand.
  double _kept = 0;
}

/// A long list's head, which stays over it as its rows scroll under it
/// (review.md, *The list's head stays too*): [first], then [last], on their
/// own ground, the first sliver of their scroll. Where they'd take more than
/// [most] of the view's height, as on a phone turned sideways, [first]
/// scrolls away and [last] alone stays. What stands [under] that goes beneath it
/// first, where the rest has the room without it; and [foot] always stays, coming up
/// to [last] (A814).
///
/// A row the scroll brings into view, for a screen reader or for the
/// keyboard, comes under the head and the heads kept under it, never beneath
/// them.
class PinnedHead
    extends SlottedMultiChildRenderObjectWidget<HeadPart, RenderBox> {
  const PinnedHead({
    super.key,
    required this.room,
    required this.ground,
    required this.first,
    required this.last,
    this.under,
    this.foot,
  });

  final HeadRoom room;

  /// What it stands on, the list's own ground.
  final Color ground;
  final Widget first;
  final Widget last;
  final Widget? under;
  final Widget? foot;

  /// How much of the view's height it takes at the most, whole.
  static const most = 1 / 3;

  @override
  Iterable<HeadPart> get slots => HeadPart.values;

  // Each a node of its own, as Flutter's own pinned header is, so that it
  // stays out of what its scroll takes a screen reader through.
  @override
  Widget? childForSlot(HeadPart slot) => switch (switch (slot) {
    HeadPart.first => first,
    HeadPart.last => last,
    HeadPart.under => under,
    HeadPart.foot => foot,
  }) {
    final part? => Semantics(
      container: true,
      explicitChildNodes: true,
      child: part,
    ),
    null => null,
  };

  @override
  SlottedContainerRenderObjectMixin<HeadPart, RenderBox> createRenderObject(
    BuildContext context,
  ) => _RenderPinnedHead(room, ground);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderPinnedHead)
        ..room = room
        ..ground = ground;
}

/// The parts of a [PinnedHead], from its top.
enum HeadPart { first, last, under, foot }

class _RenderPinnedHead extends RenderSliver
    with
        RenderSliverHelpers,
        SlottedContainerRenderObjectMixin<HeadPart, RenderBox> {
  _RenderPinnedHead(this._room, this._ground);

  HeadRoom _room;
  set room(HeadRoom value) {
    if (value == _room) return;
    _room = value;
    markNeedsLayout();
  }

  Color _ground;
  set ground(Color value) {
    if (value == _ground) return;
    _ground = value;
    markNeedsPaint();
  }

  RenderBox get _first => childForSlot(HeadPart.first)!;
  RenderBox get _last => childForSlot(HeadPart.last)!;

  @override
  Iterable<RenderBox> get children => [
    for (final part in HeadPart.values) ?childForSlot(part),
  ];

  @override
  void setupParentData(RenderObject child) {
    if (child.parentData is! SliverPhysicalParentData) {
      child.parentData = SliverPhysicalParentData();
    }
  }

  RenderBox? get _under => childForSlot(HeadPart.under);
  RenderBox? get _foot => childForSlot(HeadPart.foot);

  /// How far down it its [last] starts.
  double get _above => _first.size.height;

  /// How much of it scrolls away, and how much has: none while it stays whole.
  double _goes = 0;
  double _gone = 0;

  @override
  void performLayout() {
    final box = constraints.asBoxConstraints();
    for (final child in children) {
      child.layout(box, parentUsesSize: true);
    }
    final under = _under?.size.height ?? 0;
    final tall = _above + _last.size.height + under + (_foot?.size.height ?? 0);
    final most = constraints.viewportMainAxisExtent * PinnedHead.most;
    final whole = tall - under <= most;
    _goes = (tall <= most ? 0 : under) + (whole ? 0 : _above);
    _room
      .._whole = whole
      .._stays = tall - _goes;
    _gone = math.min(constraints.scrollOffset, _goes);
    final shown = math.min(
      tall - _gone,
      math.max(0.0, constraints.remainingPaintExtent - constraints.overlap),
    );
    // [last] comes to the top and stays there, what's under it going on.
    final last = _above - (whole ? 0 : math.min(_gone, _above));
    void stands(RenderBox? part, double at) =>
        (part?.parentData as SliverPhysicalParentData?)?.paintOffset = Offset(
          0,
          at,
        );
    stands(_first, last - _above);
    stands(_last, last);
    stands(_under, _above + _last.size.height - _gone);
    stands(_foot, _above + _last.size.height + under - _gone);
    geometry = _PinnedGeometry(
      room: _room,
      scrollExtent: tall,
      paintOrigin: constraints.overlap,
      paintExtent: shown,
      layoutExtent: clampDouble(tall - constraints.scrollOffset, 0, shown),
      maxPaintExtent: tall,
      cacheExtent: calculateCacheOffset(constraints, from: 0, to: tall),
      hasVisualOverflow: true,
    );
  }

  @override
  double childMainAxisPosition(RenderBox child) =>
      (child.parentData! as SliverPhysicalParentData).paintOffset.dy;

  /// Where [child] stands in the scroll: where it's drawn, for one that
  /// stays, so that a key that takes the focus scrolls nothing.
  @override
  double childScrollOffset(RenderBox child) =>
      _goes == 0 ||
          child == _last ||
          child == _foot ||
          child == _first && _room._whole
      ? constraints.scrollOffset + childMainAxisPosition(child)
      : 0;

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) =>
      (child.parentData! as SliverPhysicalParentData).applyPaintTransform(
        transform,
      );

  @override
  void paint(PaintingContext context, Offset offset) {
    if (!geometry!.visible) return;
    // One ground for both, with no seam a row beneath shows through, from a point
    // over its top, where the list's own edge cuts it: between two of the
    // screen's pixels, it would fill the one it starts in in part alone.
    void ground(double foot) => context.canvas.drawRect(
      Rect.fromLTRB(
        offset.dx,
        offset.dy - 1,
        offset.dx + constraints.crossAxisExtent,
        offset.dy + foot,
      ),
      Paint()..color = _ground,
    );
    void paints(RenderBox child) => context.paintChild(
      child,
      offset + (child.parentData! as SliverPhysicalParentData).paintOffset,
    );
    ground(geometry!.paintExtent);
    if (_under case final under?) {
      paints(under);
      // What scrolls away under the last goes beneath it.
      ground(childMainAxisPosition(_last) + _last.size.height);
    }
    for (final child in children) {
      if (child != _under) paints(child);
    }
  }

  // Its ground takes the pointer from the rows beneath.
  @override
  bool hitTestSelf({
    required double mainAxisPosition,
    required double crossAxisPosition,
  }) => true;

  @override
  bool hitTestChildren(
    SliverHitTestResult result, {
    required double mainAxisPosition,
    required double crossAxisPosition,
  }) => children.any(
    (child) =>
        // Nothing of what went beneath the last is there to touch.
        (child != _under ||
            mainAxisPosition >=
                childMainAxisPosition(_last) + _last.size.height) &&
        hitTestBoxChild(
          BoxHitTestResult.wrap(result),
          child,
          mainAxisPosition: mainAxisPosition,
          crossAxisPosition: crossAxisPosition,
        ),
  );

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    // As Flutter's pinned header, once what comes after it goes under it.
    if (geometry case final geometry?
        when geometry.layoutExtent < geometry.scrollExtent) {
      config.addTagForChildren(RenderViewport.excludeFromScrolling);
    }
  }
}

/// A [PinnedHead]'s geometry: over what comes after it, what stays of it and
/// the heads kept under it hide the scroll, as tall as those stand now, since
/// they lay out after it.
class _PinnedGeometry extends SliverGeometry {
  const _PinnedGeometry({
    required this.room,
    required super.scrollExtent,
    required super.paintOrigin,
    required super.paintExtent,
    required super.layoutExtent,
    required super.maxPaintExtent,
    required super.cacheExtent,
    required super.hasVisualOverflow,
  });

  final HeadRoom room;

  @override
  double get maxScrollObstructionExtent => room._stays + room._kept;
}

/// The heads a row of a long list stands under, by [KeptHeads]' levels, the
/// outermost first, each its row's key, null for a level it has none at; a
/// head's own row stands under itself.
typedef RowHeads = List<Key?>;

/// [list]'s heads kept over it, under its [PinnedHead], as its rows scroll
/// under them (review.md, *The list's head stays too*): at each level, the
/// head the first row in sight stands under, while the head's own row is out
/// of sight, as [builder] draws it. A head's own row that comes to one kept
/// at its level, or further in, takes it up out of sight, and stays in its
/// place once there. Past them, a hairline while rows go beneath, as under
/// the code's kept scopes (scroll.md, *A line where something goes under*).
///
/// They follow the list as it lays out, in the same frame, and are built
/// again only as another head comes to stay: [heads] gives each row's by its
/// key, [rows] where they stand.
class KeptHeads extends SlottedMultiChildRenderObjectWidget<int, RenderObject> {
  const KeptHeads({
    super.key,
    required this.room,
    required this.ground,
    required this.rows,
    required this.heads,
    required this.builder,
    required this.list,
  });

  final HeadRoom room;

  /// What the heads stand on, the list's own ground.
  final Color ground;
  final GlideRows rows;
  final Map<Key, RowHeads> heads;

  /// Draws the head whose own row is [head], over [ground]; [toRow] takes the list to that row, under the heads around it.
  final Widget Function(BuildContext context, Key head, VoidCallback toRow)
  builder;

  /// The sliver that holds the [GlideList] whose [rows] these are, with no
  /// room over it.
  final Widget list;

  /// The levels it keeps a head at: a part's, a folder's or a unit's in it,
  /// and a tree's folder in that.
  static const levels = 3;

  static const _list = -1;
  static const _line = levels;

  @override
  Iterable<int> get slots => const [_list, 0, 1, 2, _line];

  @override
  Widget childForSlot(int slot) => switch (slot) {
    _list => list,
    _line => _Told<bool>(
      builder: (context, beneath) => BarLine(shown: beneath),
    ),
    _ => _Told<Key?>(
      builder: (context, head) => switch (head) {
        final head? => ColoredBox(
          key: ValueKey(head),
          color: ground,
          child: builder(context, head, () => _goTo(context, head)),
        ),
        null => const SizedBox.shrink(),
      },
    ),
  };

  void _goTo(BuildContext context, Key head) =>
      context.findAncestorRenderObjectOfType<_RenderKeptHeads>()?.goTo(head);

  @override
  SlottedContainerRenderObjectMixin<int, RenderObject> createRenderObject(
    BuildContext context,
  ) => _RenderKeptHeads(room, ground, rows, heads);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderKeptHeads)
        ..room = room
        ..ground = ground
        ..rows = rows
        ..heads = heads;
}

/// A row the list built, and the heads it stands under.
typedef _Row = ({Key id, double top, double foot, RowHeads heads});

class _RenderKeptHeads extends RenderSliver
    with
        RenderSliverHelpers,
        SlottedContainerRenderObjectMixin<int, RenderObject> {
  _RenderKeptHeads(this._room, this._ground, this._rows, this._heads);

  HeadRoom _room;
  set room(HeadRoom value) {
    if (value == _room) return;
    _room = value;
    markNeedsLayout();
  }

  Color _ground;
  set ground(Color value) {
    if (value == _ground) return;
    _ground = value;
    markNeedsPaint();
  }

  GlideRows _rows;
  set rows(GlideRows value) {
    if (value == _rows) return;
    _rows = value;
    markNeedsLayout();
  }

  Map<Key, RowHeads> _heads;
  set heads(Map<Key, RowHeads> value) {
    if (value == _heads) return;
    _heads = value;
    _used = _levelsOf(value);
    markNeedsLayout();
  }

  /// The levels some row stands under a head at.
  late Set<int> _used = _levelsOf(_heads);

  static Set<int> _levelsOf(Map<Key, RowHeads> heads) => {
    for (final over in heads.values)
      for (final (level, head) in over.indexed)
        if (head != null) level,
  };

  /// How tall each level's kept head stands, as last laid out.
  final _tall = List.filled(KeptHeads.levels, 0.0);

  /// The room the kept heads take, down the view: none where none is kept.
  ({double top, double foot}) _over = (top: 0, foot: 0);

  RenderSliver get _list => childForSlot(KeptHeads._list)! as RenderSliver;
  RenderBox get _line => childForSlot(KeptHeads._line)! as RenderBox;
  RenderBox _headAt(int level) => childForSlot(level)! as RenderBox;

  /// What it holds, the first drawn over the rest.
  @override
  Iterable<RenderObject> get children => [
    ?childForSlot(KeptHeads._line),
    for (var level = 0; level < KeptHeads.levels; level++) ?childForSlot(level),
    ?childForSlot(KeptHeads._list),
  ];

  @override
  void setupParentData(RenderObject child) {
    if (child.parentData is! SliverPhysicalParentData) {
      child.parentData = SliverPhysicalParentData();
    }
  }

  @override
  void performLayout() {
    _list.layout(constraints, parentUsesSize: true);
    geometry = _list.geometry;
    if (geometry!.scrollOffsetCorrection != null) return;
    final rows = [
      for (final (:id, :top, :height) in _rows.laidOut)
        if (_heads[id] case final heads?)
          (id: id, top: top, foot: top + height, heads: heads),
    ];
    // In the list's own offsets, where what stays over it ends, a head at a
    // time.
    final start = constraints.scrollOffset + constraints.overlap;
    var under = start;
    var foot = start;
    for (var level = 0; level < KeptHeads.levels; level++) {
      ({Key head, double top})? kept() =>
          _room._whole ? _keptAt(rows, level, under) : null;
      final head = _headAt(level);
      var now = kept();
      head.layout(_Telling(now?.head, constraints), parentUsesSize: true);
      // Its height tells which row is the first in sight under it.
      if (now != null && head.size.height != _tall[level]) {
        _tall[level] = head.size.height;
        now = kept();
        head.layout(_Telling(now?.head, constraints), parentUsesSize: true);
      }
      if (now == null) continue;
      _put(head, now.top);
      foot = math.max(foot, now.top + _tall[level]);
      under += _tall[level];
    }
    _over = (
      top: start - constraints.scrollOffset,
      foot: foot - constraints.scrollOffset,
    );
    _rows.over = _over.foot;
    _line.layout(_Telling(start > .5, constraints));
    _put(_line, foot);
    _room._kept = _room._whole
        ? _used.fold(0, (tall, level) => tall + _tall[level])
        : 0;
  }

  /// Puts [box]'s top at [top], in the list's offsets.
  void _put(RenderBox box, double top) =>
      (box.parentData! as SliverPhysicalParentData).paintOffset = Offset(
        0,
        top - constraints.scrollOffset,
      );

  /// The head kept at [level], whose place starts at [under], and where its
  /// top stands: there, or on its way up out of it as the next head's own
  /// row comes to it. None where the rows there stand under none, or its own
  /// row is in sight.
  ({Key head, double top})? _keptAt(List<_Row> rows, int level, double under) {
    final foot = under + _tall[level];
    // The first of the rows in its place that's a head itself, else the
    // first in sight below it; and the row before that one.
    _Row? before;
    _Row? next;
    var pushed = false;
    for (final row in rows) {
      final inSight = row.top > under - _slop;
      final head = inSight && row.heads.take(level + 1).contains(row.id);
      if (head || row.foot > foot + _slop) {
        next = row;
        pushed = head;
        break;
      }
      before = row;
    }
    final head = (pushed ? before : next ?? before)?.heads[level];
    if (head == null) return null;
    final own = rows.where((row) => row.id == head).firstOrNull;
    if (own != null && own.top > under - _slop) return null;
    final top = pushed ? math.min(under, next!.top - _tall[level]) : under;
    return top + _tall[level] > under + _slop || _tall[level] == 0
        ? (head: head, top: top)
        : null;
  }

  /// What two places may differ by and still be one.
  static const _slop = .01;

  /// Takes the list to [head]'s own row, under what stays over it there.
  void goTo(Key head) {
    final heads = _heads[head];
    if (heads == null) return;
    var under = _room._stays;
    for (final (level, over) in heads.indexed) {
      if (over == head) break;
      if (over != null) under += _tall[level];
    }
    _rows.goTo(head, under: under);
  }

  @override
  double childMainAxisPosition(RenderObject child) =>
      (child.parentData! as SliverPhysicalParentData).paintOffset.dy;

  /// Where [child] stands in the scroll: a kept head, where it's drawn, so
  /// that one that takes the focus scrolls nothing.
  @override
  double childScrollOffset(RenderObject child) => child == _list
      ? 0
      : constraints.scrollOffset + childMainAxisPosition(child) + _room._kept;

  @override
  void applyPaintTransform(RenderObject child, Matrix4 transform) =>
      (child.parentData! as SliverPhysicalParentData).applyPaintTransform(
        transform,
      );

  @override
  void paint(PaintingContext context, Offset offset) {
    for (final child in children.toList().reversed) {
      if (child is! RenderSliver || child.geometry!.visible) {
        context.paintChild(
          child,
          offset + (child.parentData! as SliverPhysicalParentData).paintOffset,
        );
      }
      // One ground under the heads, over the rows, from a point under the
      // pinned head's foot, with no seam a row beneath shows through.
      if (child == _list && _over.foot > _over.top) {
        context.canvas.drawRect(
          Rect.fromLTRB(
            offset.dx,
            offset.dy + _over.top - 1,
            offset.dx + constraints.crossAxisExtent,
            offset.dy + _over.foot,
          ),
          Paint()..color = _ground,
        );
      }
    }
  }

  @override
  bool hitTestChildren(
    SliverHitTestResult result, {
    required double mainAxisPosition,
    required double crossAxisPosition,
  }) => children.any(
    (child) => switch (child) {
      final RenderBox box => hitTestBoxChild(
        BoxHitTestResult.wrap(result),
        box,
        mainAxisPosition: mainAxisPosition,
        crossAxisPosition: crossAxisPosition,
      ),
      final RenderSliver list =>
        list.geometry!.hitTestExtent > 0 &&
            list.hitTest(
              result,
              mainAxisPosition: mainAxisPosition,
              crossAxisPosition: crossAxisPosition,
            ),
      _ => false,
    },
  );
}

/// The room a [_Told] is laid out in, the scroll's width, with what its list
/// has [told] it as it laid out.
class _Telling<T> extends BoxConstraints {
  _Telling(this.told, SliverConstraints scroll)
    : super.tightFor(width: scroll.crossAxisExtent);

  final T told;

  @override
  bool operator ==(Object other) =>
      super == other && other is _Telling<T> && other.told == told;

  @override
  int get hashCode => Object.hash(super.hashCode, told);
}

/// What [builder] builds of what its list tells it as it lays out
/// ([_Telling]), again only as that changes, or as it's built anew.
class _Told<T> extends AbstractLayoutBuilder<T> {
  const _Told({required this.builder});

  @override
  final Widget Function(BuildContext context, T told) builder;

  @override
  RenderAbstractLayoutBuilderMixin<T, RenderBox> createRenderObject(
    BuildContext context,
  ) => _RenderTold<T>();
}

class _RenderTold<T> extends RenderBuiltAsLaidOut<T> {
  @override
  T get layoutInfo => (constraints as _Telling<T>).told;
}
