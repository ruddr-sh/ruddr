import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:positioned_sliver_list/positioned_sliver_list.dart'
    show ListController, SuperSliverList;

import '../theme/motion.dart';
import 'fold.dart';
import 'glide_items.dart';
import 'key_stops.dart' show KeyList;
import 'leaving.dart';
import 'opens_in_sight.dart';
import 'out_of_sight.dart';
import 'rows_ground.dart';
import 'selection_lines.dart';
import 'still_list.dart';
import 'still_read.dart';
import 'wheel_glide.dart' show WheelGlidePosition;
import 'written_field.dart';

/// A list whose children move as a [GlideColumn]'s do (motion.md, *Lists*),
/// built only as far as it shows (A161): a sliver, on positioned_sliver_list's
/// list as the thread's is, that builds the children on screen and a little
/// past it, and nothing else.
///
/// One that changes place glides there from where it was drawn. A new one
/// opens in at its place while the rest glide aside, and one that leaves
/// folds away in place while what's below glides up. The first children
/// show at once. Past what it builds, as [GlideItems] keeps them:
/// - One that moves to where it doesn't build glides off past the edge of
///   what it builds, those it passes over gliding aside, and one that moves
///   from there glides in from that edge.
/// - New ones open into the room it builds where they arrive, and those
///   past it come whole once they have; one that leaves where it doesn't
///   build goes at once.
///
/// Each child needs a key of its own. [gap] is the room over each child,
/// which opens and folds with it: the list's top is its first child's.
/// [selection] is drawn under the child [selected] names, at its size less
/// that gap, and glides from child to child as that changes, fading in from
/// none and out to none.
///
/// In a selection, what each child holds is copied apart from the next
/// one's, a line break between them, as the thread's pieces are
/// ([SelectionLines]; L144), since the list's own joins them with nothing;
/// a child copied alone is its words alone ([SelectionLines.row]; A194).
///
/// The child [held] names stays where it stands on screen, whatever opens,
/// folds or goes above it: the list scrolls by as much, down to its top,
/// past which that child rises with the rest (A412).
///
/// With [holdsSight], the first child in sight stays so as others come, open,
/// grow or go above it, out of sight, so that what you read stays where it is
/// (A475); at the list's top, where nothing is above it, they come in. One in
/// sight that grows by itself, as a note does as you type, grows down; but one
/// with blocks of its own ([StillRow]), its top gone over the view's, has one
/// of them stay where it stands, by the rule of what you read ([StillRead]), so
/// that what comes over that in the same child moves it no more (A749). The
/// child [holdsUnder] names is never the one that stays: with it in sight too,
/// the first under it does, as far as the list has scrolled.
///
/// With [still], its children are cards that open and fold, each in a
/// [StillItem] of it: which one stays, and where the scroll goes for it, is
/// what that says ([SliverStillList]), by those the list builds and, for one it
/// doesn't, where it takes it to stand. The room it needs under them for that
/// stands at the list's foot.
class GlideList extends StatefulWidget {
  const GlideList({
    super.key,
    required this.children,
    this.gap = 0,
    this.gapOverFirst = true,
    this.glides = true,
    this.selected,
    this.selection,
    this.chosen,
    this.oneStop = true,
    this.keepsAlive = false,
    this.whole = const {},
    this.keeps,
    this.extentOf,
    this.rows,
    this.held,
    this.opensAt,
    this.holdsSight = false,
    this.holdsUnder,
    this.still,
    this.fillsAtOnce = false,
  }) : assert(
         still == null || held == null && !holdsSight,
         'A GlideList that is still holds the card its StillCards says.',
       );

  final List<Widget> children;

  /// Which children that leave it it keeps built once they folded away, as
  /// a [GlideColumn] does ([GlideColumn.keeps]), so that one that comes back
  /// opens again as it stood (A181), of those it builds as they leave; none
  /// when null.
  final bool Function(Key key)? keeps;

  /// Tells where its rows stand, and goes to one, for what stands over the
  /// list ([GlideRows]).
  final GlideRows? rows;

  /// The key of the child whose top stands at the view's top as the list is
  /// first laid out, before its first frame, as a chat's thread opens where
  /// you left it; none for the list's top. Later changes go unheard: it
  /// only says where the list opens.
  final Key? opensAt;

  /// The children moved to it from a list beside it, or from it to one, in
  /// the same group of lists, which stand where they stood: they come whole
  /// and go at once ([GlideItems.update]'s `whole`).
  final Set<Key> whole;

  /// How tall a child stands whole, by its key, as last laid out in any
  /// list of its group: what the list takes a child it hasn't laid out to
  /// be, so that one moved to it above the view stands as tall as it does
  /// and nothing below moves for it; none for one never laid out.
  final double? Function(Key key)? extentOf;

  /// The key of the child that stays where it stands on screen as what's
  /// above it opens, folds or goes, as the row you clicked; none for none.
  final Key? held;

  /// Whether the field you write in stays where it stands on screen as what's
  /// above it changes, in its own child too, while it's in sight, and at the
  /// foot of a view that follows it with a child under it (A721), with room
  /// under its last where the view has more than it holds
  /// ([WheelGlidePosition.keepsWritten]); with none, the child [held], as far
  /// as the list has scrolled and while it's in sight; and with neither, the
  /// first child in sight.
  final bool holdsSight;

  /// With [holdsSight], the key of a child that stands over what you read and
  /// is none of it, as a card that folds into one line; none for none.
  final Key? holdsUnder;

  /// What says which of its cards stays where it stands; none for null.
  final StillCards? still;

  /// The room over each child, which opens and folds with it.
  final double gap;

  /// Whether the first child's [gap] stands in the list; else it stands
  /// over the list's top, as a [GlideColumn]'s does, whichever child comes
  /// first as they move.
  final bool gapOverFirst;

  /// Whether its children glide as they come, go and move; else each stands
  /// where it goes at once, as the rows of a page you type in do.
  final bool glides;

  /// The key of the child [selection] is drawn under.
  final Key? selected;

  /// What marks the selected child, drawn under it at its size.
  final Decoration? selection;

  /// Whether a child is the one chosen, where its own row marks it: asked as
  /// Tab comes on the list, which goes to it, built or not ([KeyList]).
  final bool Function(Widget child)? chosen;

  /// Whether it's one stop of Tab's, its rows by the arrows ([KeyList]); not
  /// where you're in one of its children, whose boxes and buttons Tab then
  /// goes through.
  final bool oneStop;

  /// Whether what it builds past what shows comes in the frame that scrolls
  /// or folds to it, as in a view as tall as its list, a layout of which
  /// lays out what holds it too; else in the frame after, as the list opens
  /// and once some of what it built went, so that a list of thousands opens
  /// on what shows, and a fast scroll builds that first.
  final bool fillsAtOnce;

  /// Whether a child that asks stays built as the list scrolls it away:
  /// an open note, or a text field while it holds the focus, its words, its
  /// focus and its caret kept (A317). Under a selection, a child holding
  /// part of it stays built whatever this says, so that what it selected
  /// still copies.
  final bool keepsAlive;

  @override
  State<GlideList> createState() => _GlideListState();
}

/// Where a [GlideList]'s rows stand, as it last laid them out, and a way to
/// any of them, for what stands over the list as they scroll under it
/// ([KeptHeads]). One list has it at a time: of two that stand at once, as one
/// view of the same rows comes over another, the one that came last, and the
/// other again as that goes.
///
/// It keeps how tall each row stood whole, so that a list built again with
/// it takes the rows it hasn't laid out yet to be as tall as they were, and
/// stands where its scroll was left ([ScrollSpot]).
class GlideRows {
  /// Those that have it, the last to come last.
  final _lists = <_GlideListState>[];
  _GlideListState? get _list => _lists.lastOrNull;

  final _wholes = <Key, double>{};

  /// How far down the view what stands over the list ends, as it last laid
  /// out ([KeptHeads]): the rows there are out of sight.
  double over = 0;

  /// Each row the list builds, down it, by its key: its top, in the list's
  /// scroll offsets, and how tall it stands.
  Iterable<({Key id, double top, double height})> get laidOut sync* {
    for (final row in _list?._sliver?._laidOut ?? const <_RenderGlideRow>[]) {
      if (row.laidOutAt case final top?) {
        yield (id: row.id, top: top, height: row.laidOutHeight);
      }
    }
  }

  /// How far down its scroll the list's rows start, after what stands over
  /// it there; null before it's laid out.
  double? get startsAt => _list?._sliver?.startsAt;

  /// How far down its scroll the top of row [key] stands, built or not, one
  /// that isn't by how tall the list takes those over it to be; null for one
  /// not in it, or before it's laid out.
  double? offsetOf(Key key) => _list?._sliver?.offsetOf(key);

  /// Takes the list to its row [key], built or not, its top [under] down the
  /// view, as a landing goes (motion.md, *The review*): from far, a jump to
  /// near it on the side it comes from, then a glide the rest of the way.
  Future<void> goTo(Key key, {required double under}) async =>
      _list?._goTo(key, under);

  /// Takes the list to its row [key] as [goTo] does, where it isn't in sight
  /// already: where its top isn't, or, [whole], any of it.
  Future<void> bring(
    Key key, {
    required double under,
    required bool whole,
  }) async {
    final list = _list;
    if (list == null || list._shows(key, whole: whole)) return;
    await list._goTo(key, under);
  }
}

/// How tall a list's child it has never laid out stands, as
/// positioned_sliver_list takes it to be.
const _unknownExtent = 100.0;

/// Where a list has one of its children, built or not: how far down it, and how
/// tall, the gap over it in it.
typedef _Stands = ({double at, double height});

class _GlideListState extends State<GlideList> with TickerProviderStateMixin {
  /// Its children as they come and go, their glide and its selection's
  /// ([GlideMotion], as [GlideColumn]'s).
  late final _motion = GlideMotion(
    vsync: this,
    children: widget.children,
    selected: widget.selected,
    onChanged: () {
      if (mounted) setState(() {});
    },
  );

  /// What goes to a row of it, for its [GlideList.rows], and tells where the
  /// list has one it doesn't build.
  final _controller = ListController();

  _RenderGlideList? get _sliver =>
      mounted ? context.findRenderObject() as _RenderGlideList? : null;

  @override
  void initState() {
    super.initState();
    assert(
      widget.children.map((child) => child.key).toSet().length ==
          widget.children.length,
      'Each child of a GlideList needs a key of its own.',
    );
    _come(widget.rows);
  }

  /// How long its children take to come, go and move.
  Duration get _time =>
      (widget.glides ? Motion.of(context) : Motion.instant).medium;

  /// It goes, for good or to come back elsewhere in the same frame, which lays
  /// out what stands without it.
  @override
  void deactivate() {
    _leave(widget.rows);
    super.deactivate();
  }

  @override
  void activate() {
    super.activate();
    _come(widget.rows);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _motion.retime(_time);
  }

  @override
  void didUpdateWidget(GlideList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.rows != oldWidget.rows) {
      _leave(oldWidget.rows);
      _come(widget.rows);
    }
    _motion.retime(_time);
    final list = context.findRenderObject() as _RenderGlideList?;
    _motion.items.update(
      widget.children,
      built: () => list?.built ?? const {},
      whole: widget.whole.contains,
      keeps: widget.keeps ?? _never,
      room: (after) => list?.roomAfter(after),
      more: (opening) => list?.moreAfter(opening),
    );
    if (widget.selected != oldWidget.selected) {
      _motion.select(widget.selected, from: list?.selectionRect);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _motion.dispose();
    super.dispose();
  }

  static bool _never(Key key) => false;

  /// Each item's row as the list last built it, with what it built it from,
  /// so that a build of the list builds again only the rows whose child, fold
  /// or place changed, as when its selection moves: as [GlideColumn] keeps
  /// its slots (A323). And each row as [_Rows] last wrapped it.
  final _slots = Expando<({Object from, Widget row})>();
  final _wrapped = Expando<Widget>();

  void _come(GlideRows? rows) => rows?._lists.add(this);
  void _leave(GlideRows? rows) => rows?._lists.remove(this);

  /// Whether the top of row [key] shows in the view, or, [whole], all of it.
  bool _shows(Key key, {required bool whole}) {
    final top = _sliver?.rowTopIn(key);
    final view = _controller.scrollPosition?.viewportDimension;
    if (top == null || view == null || top < 0 || top >= view) return false;
    return !whole || top + _sliver!.rowHeightOf(key)! <= view;
  }

  /// [GlideRows.goTo].
  Future<void> _goTo(Key key, double under) async {
    int place() => _motion.items.items.indexWhere((item) => item.key == key);
    final at = place();
    final position = _controller.scrollPosition;
    if (at < 0 || position == null) return;
    final glide = Motion.of(context).medium;
    // How far down the list still has to go; none where it doesn't build
    // the row, which is far, its place not known for sure.
    final way = switch (_sliver?.rowTopIn(key)) {
      final top? => top - under,
      null => null,
    };
    if (glide > Duration.zero &&
        (way == null || way.abs() > Motion.landingGlide)) {
      final down =
          way ?? _controller.estimateOffsetToReveal(at, 0) - position.pixels;
      await _controller.jumpToIndex(
        at,
        offset: under + (down < 0 ? -1 : 1) * Motion.landingGlide,
      );
      if (!mounted || place() < 0) return;
    }
    await _controller.scrollToIndex(
      place(),
      offset: under,
      duration: glide,
      curve: Motion.curve,
    );
  }

  @override
  Widget build(BuildContext context) {
    final items = _motion.items.items;
    final selected = _motion.selected;
    final selection = selected != null && items.any((i) => i.key == selected)
        ? widget.selection
        : null;
    final alignment = RestsOnFoot.alignmentOf(context);
    final selecting = SelectionContainer.maybeOf(context) != null;
    Widget rowOf(GlideItem item) {
      final from = (
        item.child,
        item.size,
        item.shut,
        item.goingOff,
        item.cameFrom,
        item.leaving,
        item.moved,
        widget.gap,
        widget.keeps == null,
        widget.keepsAlive,
        alignment,
        selecting,
      );
      final row = switch (_slots[item]) {
        (from: final last, :final row) when last == from => row,
        _ => _GlideRow(
          key: item.key,
          id: item.key,
          glide: _motion.gliding,
          open: item.size,
          goingOff: item.goingOff,
          cameFrom: item.cameFrom,
          leaving: item.leaving,
          moved: item.moved,
          child: RepaintBoundary(
            child: FoldTransition(
              sizeFactor: item.size,
              // It keeps its top as it opens or folds, or its foot
              // under a RestsOnFoot.
              alignment: alignment,
              child: Padding(
                padding: EdgeInsets.only(top: widget.gap),
                child: Leaving(
                  leaves: item.leaving,
                  child: _held(
                    item,
                    selecting
                        ? SelectionLines(row: true, child: item.child)
                        : item.child,
                  ),
                ),
              ),
            ),
          ),
        ),
      };
      _slots[item] = (from: from, row: row);
      return row;
    }

    final wholes = widget.rows?._wholes;
    final extentOf = wholes == null
        ? widget.extentOf
        : (Key key) => wholes[key] ?? widget.extentOf?.call(key);
    // Where each child stands, by its key, read down the list as far as the
    // list looks for those it built.
    final places = <Key, int>{};
    var read = 0;
    int? placeOf(Key key) {
      for (; !places.containsKey(key) && read < items.length; read++) {
        places[items[read].key] = read;
      }
      return places[key];
    }

    _Stands? standsAt(Key key) => switch (placeOf(key)) {
      final at? when _controller.isAttached => (
        at:
            _controller.estimateOffsetToReveal(at, 0) -
            _controller.estimateOffsetToReveal(0, 0),
        height: _controller.extentForIndex(at).$1,
      ),
      _ => null,
    };

    return _GlideSliver(
      gap: widget.gap,
      over: widget.gapOverFirst ? 0 : widget.gap,
      glide: _motion.gliding,
      changes: _motion.items.changes,
      rows: widget.rows,
      onMoved: _motion.glideFromHere,
      select: _motion.selecting,
      shown: _motion.showing,
      selected: selection == null ? null : selected,
      selectedFrom: _motion.selectedFrom,
      selection: selection,
      held: widget.held,
      holdsSight: widget.holdsSight,
      holdsUnder: widget.holdsUnder,
      still: widget.still,
      fillsAtOnce: widget.fillsAtOnce,
      standsAt: standsAt,
      // positioned_sliver_list's list, as the thread's (thread_view.dart),
      // which builds what shows and a little past it; each child's own box
      // is the list's, so that it glides where the list lays it out, its
      // place kept by its key as the children move.
      // One stop of Tab's, its rows by the arrows (A681).
      sliver: KeyList(
        on: widget.oneStop,
        controller: _controller,
        count: items.length,
        chosenAt: () => items.indexWhere(
          (item) =>
              !item.leaving &&
              (item.key == widget.selected ||
                  (widget.chosen?.call(item.child) ?? false)),
        ),
        child: SuperSliverList(
          listController: _controller,
          initialIndex: switch (widget.opensAt) {
            final key? => switch (items.indexWhere((item) => item.key == key)) {
              final at when at >= 0 => at,
              _ => null,
            },
            null => null,
          },
          extentEstimation: switch (extentOf) {
            final extentOf? => (index, _) {
              // None for the list as a whole, so that it asks for each.
              if (index == null || index >= items.length) return 0;
              final item = items[index];
              final whole = extentOf(item.key);
              return whole == null
                  ? _unknownExtent
                  : (widget.gap + whole) * item.size.value;
            },
            null => null,
          },
          // The list keeps how tall each child stood by its place, so it reads
          // them again as one that folded away goes too, which moves up those
          // under it and is no change of the children's own.
          estimationKey: extentOf == null
              ? null
              : (_motion.items.changes, items.length),
          delayPopulatingCacheArea: !widget.fillsAtOnce,
          delegate: _Rows(
            (context, index) => rowOf(items[index]),
            childCount: items.length,
            findChildIndexCallback: placeOf,
            wrapped: _wrapped,
            addAutomaticKeepAlives: selecting || widget.keepsAlive,
            addRepaintBoundaries: false,
            addSemanticIndexes: false,
          ),
        ),
      ),
    );
  }

  /// [child], [item]'s, still and out of sight while [item] stands shut,
  /// where the list [GlideList.keeps].
  Widget _held(GlideItem item, Widget child) => widget.keeps == null
      ? child
      : OutOfSight(hidden: item.shut, excludesFocus: false, child: child);
}

/// A [GlideList]'s rows, each wrapped as the list's sliver needs it once for
/// as long as it's the same row, kept in [wrapped]: Flutter's own wraps each
/// anew as any of them changes, which builds them all.
class _Rows extends SliverChildBuilderDelegate {
  const _Rows(
    super.builder, {
    required int super.childCount,
    required super.findChildIndexCallback,
    required this.wrapped,
    required super.addAutomaticKeepAlives,
    required super.addRepaintBoundaries,
    required super.addSemanticIndexes,
  });

  final Expando<Widget> wrapped;

  @override
  Widget? build(BuildContext context, int index) {
    if (index < 0 || index >= childCount!) return null;
    return wrapped[builder(context, index)!] ??= super.build(context, index);
  }
}

/// A child of a [GlideList], the list's own box, drawn where its glide has
/// it: [from] away from where it stands, less as [glide] goes, where it
/// stands being [target] away from where the list laid it out.
class _GlideRow extends SingleChildRenderObjectWidget {
  const _GlideRow({
    required super.key,
    required this.id,
    required this.glide,
    required this.open,
    required this.goingOff,
    required this.cameFrom,
    required this.leaving,
    required this.moved,
    required super.child,
  });

  final Key id;
  final Animation<double> glide;
  final Animation<double> open;
  final GlideEdge? goingOff;
  final GlideEdge? cameFrom;
  final bool leaving;
  final bool moved;

  @override
  _RenderGlideRow createRenderObject(BuildContext context) => _RenderGlideRow(
    id: id,
    glide: glide,
    open: open,
    goingOff: goingOff,
    cameFrom: cameFrom,
    leaving: leaving,
    moved: moved,
  );

  @override
  void updateRenderObject(BuildContext context, _RenderGlideRow renderObject) {
    renderObject
      ..id = id
      ..glide = glide
      ..open = open
      ..goingOff = goingOff
      ..cameFrom = cameFrom
      ..leaving = leaving
      ..moved = moved;
  }
}

class _RenderGlideRow extends RenderProxyBox
    implements StillRowHost, HoldsGround {
  _RenderGlideRow({
    required this.id,
    required this._glide,
    required this._open,
    required this.goingOff,
    required this.cameFrom,
    required this.leaving,
    required this.moved,
  });

  /// Which child it is, for the selection.
  Key id;

  /// What it holds with blocks of its own ([StillRow]); null for none.
  @override
  RenderStillRow? stillRow;

  /// How open it stands ([GlideItem.size]). One that comes back from shut
  /// opens in at its place, as a new one does, rather than gliding from
  /// where it was shut.
  Animation<double> get open => _open;
  Animation<double> _open;
  set open(Animation<double> value) {
    if (value == _open) return;
    if (_open == kAlwaysDismissedAnimation) laidOutAt = null;
    _open = value;
  }

  /// The edge of what the list builds it glides off past ([GlideItem]).
  GlideEdge? goingOff;

  /// The edge it came in from ([GlideItem]).
  GlideEdge? cameFrom;

  /// Whether it left the list, and whether it changed place in the list's
  /// last change ([GlideItem]).
  bool leaving;
  bool moved;

  Animation<double> _glide;
  set glide(Animation<double> value) {
    if (value == _glide) return;
    if (attached) _glide.removeListener(_glided);
    _glide = value;
    if (attached) _glide.addListener(_glided);
    markNeedsPaint();
  }

  /// Where the list last laid it out, in its scroll offsets, and how tall
  /// it was then.
  double? laidOutAt;
  double laidOutHeight = 0;

  /// How tall it was last laid out, for the list around the list to
  /// measure by as it lays out, which a box's size isn't for, and how tall
  /// it stands whole, from how open it was: unknown while shut.
  double height = 0;
  double? whole;

  @override
  void performLayout() {
    super.performLayout();
    height = size.height;
    final shown = open.value;
    whole = shown > 0 ? height / shown : null;
  }

  /// How far from [laidOutAt] it stands: past the edge it glides off by,
  /// or aside as one glides off past it.
  double target = 0;

  /// Where it stood as the list last laid it out, in its scroll offsets.
  double? get stoodAt => switch (laidOutAt) {
    final at? => at + target,
    null => null,
  };

  /// Whether it's on its way: opening, folding or gliding off.
  bool get onItsWay => open.isAnimating || goingOff != null;

  /// How far from where it stands its glide starts.
  double from = 0;

  /// How far from where the list lays it out it's drawn now.
  double get shift => target + from * (1 - _glide.value);

  void _glided() {
    if (from != 0) markNeedsPaint();
    settle();
  }

  @override
  final grounds = <RenderRowGrounds>{};

  /// Whether it stands open where the list laid it out, neither coming, going
  /// nor gliding ([settle]).
  @override
  bool get holdsStill => _holdsStill;
  bool _holdsStill = false;

  /// Reads anew whether it [holdsStill], as it's laid out and as it glides: what
  /// stands on it is the list's to paint while it does, its own else.
  void settle() {
    final still = open.value == 1 && !leaving && goingOff == null && shift == 0;
    if (still == _holdsStill) return;
    _holdsStill = still;
    for (final ground in grounds) {
      ground.moved();
    }
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _glide.addListener(_glided);
  }

  @override
  void detach() {
    _glide.removeListener(_glided);
    super.detach();
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      super.paint(context, offset.translate(0, shift));

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) =>
      result.addWithPaintOffset(
        offset: Offset(0, shift),
        position: position,
        hitTest: (result, transformed) =>
            super.hitTest(result, position: transformed),
      );

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    transform.translateByDouble(0, shift, 0, 1);
  }
}

class _GlideSliver extends SingleChildRenderObjectWidget {
  const _GlideSliver({
    required this.gap,
    required this.over,
    required this.glide,
    required this.changes,
    required this.rows,
    required this.onMoved,
    required this.select,
    required this.shown,
    required this.selected,
    required this.selectedFrom,
    required this.selection,
    required this.held,
    required this.holdsSight,
    required this.holdsUnder,
    required this.still,
    required this.fillsAtOnce,
    required this.standsAt,
    required Widget sliver,
  }) : super(child: sliver);

  final double gap;
  final double over;
  final Animation<double> glide;
  final int changes;
  final GlideRows? rows;
  final VoidCallback onMoved;
  final Animation<double> select;
  final Animation<double> shown;
  final Key? selected;
  final Rect? selectedFrom;
  final Decoration? selection;
  final Key? held;
  final bool holdsSight;
  final Key? holdsUnder;
  final StillCards? still;
  final bool fillsAtOnce;
  final _Stands? Function(Key key) standsAt;

  @override
  _RenderGlideList createRenderObject(BuildContext context) => _RenderGlideList(
    gap: gap,
    over: over,
    glide: glide,
    changes: changes,
    rows: rows,
    onMoved: onMoved,
    select: select,
    shown: shown,
    selected: selected,
    selectedFrom: selectedFrom,
    selection: selection,
    held: held,
    holdsSight: holdsSight,
    holdsUnder: holdsUnder,
    still: still,
    fillsAtOnce: fillsAtOnce,
    standsAt: standsAt,
    textDirection: Directionality.maybeOf(context),
  );

  @override
  void updateRenderObject(BuildContext context, _RenderGlideList renderObject) {
    renderObject
      ..gap = gap
      ..over = over
      ..changes = changes
      ..rows = rows
      ..onMoved = onMoved
      ..selected = selected
      ..selectedFrom = selectedFrom
      ..selection = selection
      ..held = held
      ..holdsSight = holdsSight
      ..holdsUnder = holdsUnder
      ..still = still
      ..fillsAtOnce = fillsAtOnce
      ..standsAt = standsAt
      ..textDirection = Directionality.maybeOf(context);
  }
}

/// The selection a [GlideList] draws under its selected child, which no
/// widget of its own stands for: read off the list's render object.
abstract interface class GlideSelection {
  /// Where it's drawn now, from the top left of what the list draws; null
  /// while it draws none.
  Rect? get drawnAt;

  /// How opaque it's drawn, from 0 to 1.
  double get drawnOpacity;
}

/// Around a [GlideList]'s list: as the list lays its children out after a
/// change of their order or number, it gives each it built where its glide
/// starts, from where it was drawn, in the list's own scroll offsets, so
/// that a scroll never glides; it draws those the list leaves out, laid out
/// past the screen but drawn on it as they glide; it draws the selection
/// under the selected child, on its way from where it was; and it scrolls
/// what it shows by what opens, folds or goes above the child held, so that
/// this one stays where it stands.
class _RenderGlideList extends RenderProxySliver
    with OpensInSight
    implements GlideSelection, CardPlaces, LaysGrounds {
  _RenderGlideList({
    required this._gap,
    required this._over,
    required this._glide,
    required this._changes,
    required this.rows,
    required this.onMoved,
    required this._select,
    required this._shown,
    required this._selected,
    required this._selectedFrom,
    required this._selection,
    required this._held,
    required this.holdsSight,
    required this.holdsUnder,
    required this._still,
    required this.fillsAtOnce,
    required this.standsAt,
    required this._textDirection,
  });

  final Animation<double> _glide;
  final Animation<double> _select;
  final Animation<double> _shown;

  double _gap;
  set gap(double value) {
    if (value == _gap) return;
    _gap = value;
    markNeedsPaint();
  }

  /// How much of its head stands over its top, out of the scroll's extent:
  /// it's drawn that much higher than its list is laid out, which is
  /// scrolled no further for it, as one scrolled holds what it shows in
  /// place as rows come over it.
  double _over;
  set over(double value) {
    if (value == _over) return;
    _over = value;
    markNeedsLayout();
  }

  /// What it tells how tall each child it has laid out stood whole, and what
  /// tells it how far down the view the heads over it end ([GlideRows]).
  GlideRows? rows;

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
    markNeedsPaint();
  }

  Rect? _selectedFrom;
  set selectedFrom(Rect? value) {
    if (value == _selectedFrom) return;
    _selectedFrom = value;
    markNeedsPaint();
  }

  Decoration? _selection;
  BoxPainter? _painter;
  set selection(Decoration? value) {
    if (value == _selection) return;
    _selection = value;
    _painter?.dispose();
    _painter = null;
    markNeedsPaint();
  }

  /// The child that stays where it stands on screen, as its list names it.
  Key? _held;
  set held(Key? value) {
    if (value == _held) return;
    _held = value;
    _holdAt = null;
  }

  /// Whether the child you write in does, else the one [held] while it's in
  /// sight, else the first in sight.
  bool holdsSight;

  /// The child that never does, for what's under it to
  /// ([GlideList.holdsUnder]).
  Key? holdsUnder;

  /// What says which of its cards stays ([GlideList.still]).
  StillCards? _still;
  set still(StillCards? value) {
    if (value == _still) return;
    if (attached) {
      _hush(_still);
      _hear(value);
    }
    _still = value;
    markNeedsLayout();
  }

  void _hear(StillCards? still) => still
    ?..places = this
    ..coming.addListener(markNeedsLayout);

  void _hush(StillCards? still) {
    if (still == null) return;
    if (still.places == this) still.places = null;
    still.coming.removeListener(markNeedsLayout);
  }

  /// Whether a layout with [_still] is under way, from its first pass to its
  /// last, and whether this pass has laid its rows out.
  var _stilling = false;
  var _placed = false;

  @override
  CardPlace? placeOf(Object card) {
    final row = _rows.where((row) => row.id == card).firstOrNull;
    if (row != null) return _cardOf(row);
    // Not in a list yet laid out, or not in this one, or come since it was.
    final stands = _laidOutIn == null ? null : _stoodAt?.call(card as Key);
    if (stands == null) return null;
    // As tall as the list last found it, in the layout under way too: one that
    // folds from far taller than the view in one slow frame leaves what the
    // list builds as it's laid out.
    final top = _starts + stands.at;
    final foot = top + stands.height;
    return (top: math.min(foot, top + _gap), foot: foot);
  }

  @override
  Iterable<(Object, CardPlace)> get laidOut sync* {
    for (final row in _rows) {
      if (row.leaving || row.goingOff != null) continue;
      if (_cardOf(row) case final place?) yield (row.id, place);
    }
  }

  @override
  PartIn? get written => switch (_written) {
    (:final row, :final field) => (card: row, part: field),
    null => null,
  };

  @override
  double? downIn(PartIn part) {
    final row = _rows.where((row) => row.id == part.card).firstOrNull;
    return row == null ? null : laidOutIn(row, part.part);
  }

  @override
  void laysOut() => markNeedsLayout();

  /// Where [row]'s card stands down the scroll, the gap over it left out: as
  /// this layout has it, once that placed its rows, else as the last did.
  CardPlace? _cardOf(_RenderGlideRow row) {
    final at = _placed
        ? _list.childScrollOffset(row)! + _asideOf(row)
        : row.stoodAt;
    if (at == null) return null;
    final foot = _starts + at + (_placed ? row.height : row.laidOutHeight);
    return (top: math.min(foot, _starts + at + _gap), foot: foot);
  }

  /// How far down the scroll its rows start.
  double get _starts =>
      (_placed ? constraints : _laidOutIn ?? constraints)
          .precedingScrollExtent -
      _over;

  /// Whether what it builds past what shows comes with it
  /// ([GlideList.fillsAtOnce]).
  bool fillsAtOnce;

  @override
  bool get opensWhole => fillsAtOnce;

  /// How far down the list the child [key] names stands, built or not, by how
  /// tall the list takes each over it to be, and how tall it takes that one to
  /// be, the gap over it in it; null for one not in it. The list
  /// knows them by their places, as it was last laid out, so this is asked once
  /// a layout has laid out the children it has now; until then, [_stoodAt].
  _Stands? Function(Key key) standsAt;

  /// [standsAt] as the list was last laid out, by the children it had then: one
  /// that came since has no place yet, and those it moved stand where they did.
  _Stands? Function(Key key)? _stoodAt;

  /// The child this layout holds: the one [held], or with [holdsSight] the
  /// one you write in, else the one [held] while it's in sight, else the first
  /// in sight before it.
  Key? _holding;

  /// The field in it you write in, which is what then stands still; null
  /// where it holds the child.
  RenderObject? _writing;

  /// The block of its own that stays where it stands in that child, in place
  /// of its top ([StillRow]); null for its top. And which that is, kept until
  /// you scroll.
  ({RenderStillRow row, Object id})? _block;
  final _reading = StillRead<(Key, Object)>();

  /// Whether any child was on its way as it last laid them out.
  var _moving = false;

  /// How far under the view's top the child it holds stands once this layout is
  /// done, from its first pass on: a list that corrects where it stands is laid
  /// out again at once. None between layouts.
  double? _holdAt;

  TextDirection? _textDirection;
  set textDirection(TextDirection? value) {
    if (value == _textDirection) return;
    _textDirection = value;
    markNeedsPaint();
  }

  /// The constraints it was last laid out in.
  SliverConstraints? _laidOutIn;

  RenderSliverMultiBoxAdaptor get _list =>
      child! as RenderSliverMultiBoxAdaptor;

  /// Its rows as the list built them, in its order.
  Iterable<_RenderGlideRow> get _rows sync* {
    final list = child as RenderSliverMultiBoxAdaptor?;
    if (list == null) return;
    var row = list.firstChild;
    while (row != null) {
      yield row as _RenderGlideRow;
      row = list.childAfter(row);
    }
  }

  /// How far down the view the top of the child [key] names stands; null
  /// while the list doesn't build it.
  double? rowTopIn(Key key) {
    final row = _rows.where((row) => row.id == key).firstOrNull;
    final at = row?.laidOutAt;
    final laidOutIn = _laidOutIn;
    if (at == null || laidOutIn == null) return null;
    final view = RenderAbstractViewport.maybeOf(this);
    if (view == null) return null;
    return MatrixUtils.transformPoint(
      getTransformTo(view),
      Offset(0, at - laidOutIn.scrollOffset),
    ).dy;
  }

  /// How tall the row [key] names stands; null while the list doesn't build
  /// it.
  double? rowHeightOf(Key key) =>
      _rows.where((row) => row.id == key).firstOrNull?.laidOutHeight;

  /// How far down its scroll its rows start ([GlideRows.startsAt]).
  double? get startsAt => switch (_laidOutIn) {
    final laidOutIn? => laidOutIn.precedingScrollExtent - _over,
    null => null,
  };

  /// How far down its scroll the top of the child [key] names stands
  /// ([GlideRows.offsetOf]).
  double? offsetOf(Key key) {
    final row = _rows.where((row) => row.id == key).firstOrNull;
    return switch ((startsAt, row?.laidOutAt ?? _stoodAt?.call(key)?.at)) {
      (final startsAt?, final at?) => startsAt + at,
      _ => null,
    };
  }

  /// The field you write in and the one of its rows it's in, in sight before
  /// this layout; null for none.
  ({Key row, RenderObject field})? get _written {
    final field = writtenField();
    if (field == null) return null;
    for (final row in _rows) {
      final down = laidOutIn(row, field);
      if (down == null) continue;
      final stoodAt = row.leaving ? null : row.stoodAt;
      if (stoodAt == null) return null;
      final at = stoodAt - constraints.scrollOffset;
      return at + row.laidOutHeight > 0 &&
              at + down < constraints.remainingPaintExtent
          ? (row: row.id, field: field)
          : null;
    }
    return null;
  }

  /// How far down [row], the one held, what stands still of it was last laid
  /// out: its top, the field you write in, or a block of its own.
  double _downHeld(_RenderGlideRow row) => switch ((_writing, _block)) {
    (final field?, _) => laidOutIn(row, field) ?? 0,
    (null, (row: final still, :final id)) =>
      (laidOutIn(row, still) ?? 0) + (still.topOf(id) ?? 0),
    (null, null) => 0,
  };

  /// The one [held], while it's in sight as far as the list has scrolled
  /// ([holdsSight]).
  Key? get _heldInSight {
    if (constraints.scrollOffset <= 0) return null;
    final row = _rows.where((row) => row.id == _held).firstOrNull;
    final stoodAt = row == null || row.leaving ? null : row.stoodAt;
    if (stoodAt == null) return null;
    final at = stoodAt - constraints.scrollOffset;
    return at + row!.laidOutHeight > 0 && at < constraints.remainingPaintExtent
        ? _held
        : null;
  }

  /// The first of its rows in sight before this layout, under the heads over
  /// it or what overlaps it, for what comes, goes or grows above to leave
  /// where it stands: one that stays in the list and in its place there. None
  /// at the list's top, nor while the list's first row is in sight.
  ///
  /// It's read at each layout, so that it's what's in sight now, wherever the
  /// list was scrolled since (A475's review, round 1); but while children are
  /// on their way, the one that change began with stays the one, as what's
  /// above comes into sight in the place of what leaves.
  Key? get _firstInSight {
    final laidOutIn = _laidOutIn;
    final changed = _measured != _changes;
    if (laidOutIn == null || constraints.scrollOffset <= 0) return null;
    if (_moving &&
        !changed &&
        constraints.scrollOffset == laidOutIn.scrollOffset) {
      return _holding;
    }
    final from =
        constraints.scrollOffset +
        math.max(rows?.over ?? 0, constraints.overlap);
    _RenderGlideRow? first;
    for (final row in _rows) {
      if (row.leaving ||
          row.goingOff != null ||
          row.id == holdsUnder ||
          (changed && row.moved)) {
        continue;
      }
      final at = row.stoodAt;
      if (at == null || at + row.laidOutHeight <= from + _close) continue;
      if (first == null || at < first.stoodAt!) first = row;
    }
    return first == null || first.laidOutAt! <= 0 ? null : first.id;
  }

  /// How far down the view its own top stands, over the view's once it's
  /// scrolled past that. A scroll moves it by as much as it scrolls, where what
  /// stands before the list is in sight too, as its scroll's padding.
  double get _top {
    final before =
        constraints.viewportMainAxisExtent - constraints.remainingPaintExtent;
    // A view with no end of its own scrolls nothing.
    return (before.isFinite ? before : 0) - constraints.scrollOffset;
  }

  /// How far under the top of the view [row] stood before this layout, for it
  /// to be held there; null where a scroll took it out of sight, which the list
  /// lets go of rather than come back to.
  double? _heldAt(_RenderGlideRow row) {
    final stoodAt = row.stoodAt;
    if (stoodAt == null) return null;
    final at = stoodAt - constraints.scrollOffset;
    final inSight =
        at + row.laidOutHeight > 0 && at < constraints.remainingPaintExtent;
    final scrolled = constraints.scrollOffset != _laidOutIn?.scrollOffset;
    return scrolled && !inSight ? null : stoodAt + _top;
  }

  /// The block of [row]'s own that stays, [row] standing [at] under the top of
  /// what shows before this layout, over what shows under the heads there: by
  /// the rule of what you read down a scroll ([StillRead]).
  ({RenderStillRow row, Object id})? _blockIn(_RenderGlideRow row, double at) {
    final still = row.stillRow;
    final from = math.max(rows?.over ?? 0, constraints.overlap);
    if (row.id == _held || still == null || at >= from) return null;
    // What you press in it stays: its own block, or, in none, its top.
    if (still.opened case final id?) return (row: still, id: id);
    if (still.opensOver) return null;
    final down = at + (laidOutIn(row, still) ?? 0);
    final stays = _reading.stays(
      [
        for (final block in still.blocks)
          (
            what: (row.id, block.id),
            top: down + block.top,
            foot: down + block.foot,
            leaves: block.leaves,
          ),
      ],
      from: from,
      to: constraints.remainingPaintExtent,
      atTop: false,
      under: (_) => null,
    );
    if (stays == null) return null;
    _reading.keeps(stays);
    return (row: still, id: stays.$2);
  }

  /// The children the list builds now, by their keys.
  Set<Key> get built => {for (final row in _rows) row.id};

  /// The shortest a child of it has stood whole, as far as it has laid
  /// them out.
  double? _shortest;

  /// How many children as short as the shortest it has had fit between the
  /// foot of the one [after] names, or its top for none, and the end of
  /// what the list builds: none where that's outside what it builds, and
  /// one while it has had none, the rest coming as [moreAfter] finds room.
  int? roomAfter(Key? after) {
    final laidOutIn = _laidOutIn;
    if (laidOutIn == null) return null;
    final start = laidOutIn.scrollOffset + laidOutIn.cacheOrigin;
    final end = start + laidOutIn.remainingCacheExtent;
    final double from;
    if (after == null) {
      from = 0;
    } else {
      final row = _rows
          .where((row) => row.id == after && row.laidOutAt != null)
          .firstOrNull;
      if (row == null) return 0;
      from = row.laidOutAt! + row.height;
    }
    if (from < start || from >= end) return 0;
    final shortest = _shortest;
    if (shortest == null) return 1;
    return ((end - from) / shortest).ceil() + 1;
  }

  /// How many more children, as tall as those [opening] together stand
  /// whole, fit between where those end, whole, and the end of what the list
  /// builds: none once they reach it, or some aren't built, and null while
  /// they have no heights yet.
  int? moreAfter(List<Key> opening) {
    final laidOutIn = _laidOutIn;
    if (laidOutIn == null || opening.isEmpty) return null;
    final byId = {for (final row in _rows) row.id: row};
    final rows = [for (final key in opening) byId[key]];
    if (rows.any((row) => row?.laidOutAt == null)) return 0;
    final wholes = [for (final row in rows) row!.whole];
    if (wholes.any((whole) => whole == null)) return null;
    final tall = wholes.fold(0.0, (sum, whole) => sum + whole!);
    final foot = rows.first!.laidOutAt! + tall;
    final end =
        laidOutIn.scrollOffset +
        laidOutIn.cacheOrigin +
        laidOutIn.remainingCacheExtent;
    if (foot >= end || tall <= 0) return 0;
    return ((end - foot) / (tall / rows.length)).ceil() + 1;
  }

  /// Where the selection is drawn now, in the list's scroll offsets: on its
  /// way from where it was to the selected child, as that child is drawn.
  /// Nowhere while that child isn't built.
  Rect? get selectionRect {
    final row = _rows.where((row) => row.id == _selected).firstOrNull;
    final at = row?.laidOutAt;
    final to = row == null || at == null
        ? null
        : Rect.fromLTWH(
            0,
            at + row.shift + _gap,
            row.size.width,
            math.max(0, row.size.height - _gap),
          );
    return switch ((_selectedFrom, to)) {
      (final from?, final to?) => Rect.lerp(from, to, _select.value),
      (_, final to) => to,
    };
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _glide.addListener(markNeedsPaint);
    _select.addListener(markNeedsPaint);
    _shown.addListener(markNeedsPaint);
    _hear(_still);
  }

  @override
  void detach() {
    _glide.removeListener(markNeedsPaint);
    _select.removeListener(markNeedsPaint);
    _shown.removeListener(markNeedsPaint);
    _hush(_still);
    _painter?.dispose();
    _painter = null;
    super.detach();
  }

  @override
  void performLayout() {
    assert(
      constraints.axisDirection == AxisDirection.down,
      'A GlideList scrolls down.',
    );
    final still = _still;
    _placed = false;
    if (still != null) {
      if (!_stilling) still.begins(still.pixels);
      _stilling = true;
    } else if (_holdAt == null) {
      final written = holdsSight ? _written : null;
      _writing = written?.field;
      _holding =
          written?.row ?? (holdsSight ? _heldInSight ?? _firstInSight : _held);
      if (constraints.scrollOffset != _laidOutIn?.scrollOffset) {
        _reading.scrolled();
      }
      if (_rowHeld case final row?) {
        if (_heldAt(row) case final at?) {
          _block = _writing == null ? _blockIn(row, at) : null;
          _block?.row.stays = _block?.id;
          _holdAt = at + _downHeld(row);
        }
      }
    }
    super.performLayout();
    _stoodAt = standsAt;
    fillAfterOpening();
    // A list that corrects where it stands is laid out again at once: for what
    // came out of sight over what you write too, which then stands still by it.
    if (geometry?.scrollOffsetCorrection != null) {
      if (_writing != null) _keeps?.keepsWritten();
      return;
    }
    if ((still == null ? _holds() : _stills(still)) case final correction?) {
      geometry = SliverGeometry(scrollOffsetCorrection: correction);
      return;
    }
    if (_over > 0) geometry = _drawnOver(geometry!);
    if (still != null) {
      geometry = _roomed(geometry!, still.room);
      _stilling = false;
      still.ends();
    }
    _laidOutIn = constraints;
    for (final row in _rows) {
      if (row.whole case final whole? when whole > 0) {
        _shortest = math.min(_shortest ?? whole, whole);
        this.rows?._wholes[row.id] = whole - _gap;
      }
    }
    final rows = _rows.toList();
    final at = {for (final row in rows) row: _list.childScrollOffset(row)!};
    final edges = _edges(rows, at);
    if (_measured != _changes) {
      _measure(rows, at, edges);
    } else if (rows.any((row) => row.goingOff != null)) {
      // Where one glides off to, and those it passes over, follow its
      // height as it changes, as a note does that closes as it goes.
      final target = _targets(rows, at, edges);
      for (final row in rows) {
        row.target = target[row]!;
      }
    }
    for (final row in rows) {
      row
        ..laidOutAt = at[row]
        ..laidOutHeight = row.height
        ..settle();
    }
    _laidOut = rows;
    _moving = rows.any((row) => row.onItsWay);
    // A view that follows its foot leaves what you write where it stands as
    // what comes under it takes the foot on.
    if (_writing != null && rows.lastOrNull?.id != _holding) {
      _keeps?.keepsRead(by: 0, atFoot: false);
    }
  }

  /// The scroll it stands in, for what you write to stand still in; null for
  /// one of another kind, or on its way to its foot.
  WheelGlidePosition? get _keeps =>
      switch (RenderAbstractViewport.maybeOf(this)) {
        RenderViewportBase(offset: final WheelGlidePosition position)
            when !position.headsToFoot =>
          position,
        _ => null,
      };

  _RenderGlideRow? get _rowHeld => _holding == null
      ? null
      : _rows.where((row) => row.id == _holding).firstOrNull;

  /// How far it scrolls for the held child to stand where it stood, down to
  /// its top at the most; none once it does, or with none held, when this
  /// layout is done.
  double? _holds() {
    final by = math.max(_awayFromHeld() ?? 0, -constraints.scrollOffset);
    if (by.abs() > _close) {
      if (_writing != null) _keeps?.keepsWritten();
      return by;
    }
    _holdAt = null;
    _block?.row.stays = null;
    _block = null;
    return null;
  }

  /// How far it scrolls for the card that stays to stand where [still] says;
  /// none once it does, when this layout is done.
  double? _stills(StillCards still) {
    _placed = true;
    final pixels = still.pixels;
    final to = still.settles(
      pixels,
      content: math.max(0, geometry!.scrollExtent - _over),
    );
    _holding = still.stays as Key?;
    final by = to - pixels;
    return by.abs() > _close ? by : null;
  }

  /// [laid], with [room] more under its last row.
  SliverGeometry _roomed(SliverGeometry laid, double room) {
    if (room <= 0) return laid;
    final extent = laid.scrollExtent + room;
    final paint = math.max(
      laid.paintExtent,
      calculatePaintOffset(constraints, from: 0, to: extent),
    );
    return SliverGeometry(
      scrollExtent: extent,
      paintOrigin: laid.paintOrigin,
      paintExtent: paint,
      maxPaintExtent: laid.maxPaintExtent + room,
      cacheExtent: math.max(
        laid.cacheExtent,
        calculateCacheOffset(constraints, from: 0, to: extent),
      ),
      hitTestExtent: math.max(paint, laid.hitTestExtent),
      hasVisualOverflow: laid.hasVisualOverflow,
    );
  }

  /// How much further down than it stood the held child stands; null with
  /// none held.
  ///
  /// Where more came or went above that child than the list builds past the
  /// view, the list was laid out too far from it to build it. It's then read
  /// from where the list has it, which takes the list there, to be laid out
  /// again around it. One that stood partly over the view is first brought
  /// just into it: the list may take it to be shorter than it is, and leave
  /// it out as over the view.
  double? _awayFromHeld() {
    final holdAt = _holdAt;
    final holding = _holding;
    if (holdAt == null || holding == null) return null;
    final (at, stood) = switch (_rowHeld) {
      final row? => (
        _list.childScrollOffset(row)! + _asideOf(row) + _downHeld(row),
        holdAt,
      ),
      null => (standsAt(holding)?.at, math.max(_justInView, holdAt)),
    };
    return at == null ? null : at + _top - stood;
  }

  /// How far under the view's top a child is sure to be built.
  static const _justInView = 1.0;

  /// How far from where the list lays [row] out it stands, one that stays:
  /// aside by the height of each that glides off past it, as [_targets] has
  /// it.
  double _asideOf(_RenderGlideRow row) {
    var aside = 0.0;
    var below = false;
    for (final each in _rows) {
      if (each == row) {
        below = true;
      } else if (each.goingOff == GlideEdge.top && below) {
        aside += each.height;
      } else if (each.goingOff == GlideEdge.foot && !below) {
        aside -= each.height;
      }
    }
    return aside;
  }

  /// How near where it stood the held child stands there.
  static const _close = .001;

  /// The list, drawn [_over] higher than it's laid out, shows that much more of
  /// itself at the view's end, where a click lands on it too.
  @override
  bool hitTestChildren(
    SliverHitTestResult result, {
    required double mainAxisPosition,
    required double crossAxisPosition,
  }) => _over > 0
      ? _list.hitTestChildren(
          result,
          mainAxisPosition: mainAxisPosition,
          crossAxisPosition: crossAxisPosition,
        )
      : super.hitTestChildren(
          result,
          mainAxisPosition: mainAxisPosition,
          crossAxisPosition: crossAxisPosition,
        );

  /// [laid], its list's, drawn as much higher as stands over its top. What
  /// follows it starts at its end, once that's in view: while it runs on
  /// past the view's end it fills the view, as [laid] does.
  SliverGeometry _drawnOver(SliverGeometry laid) {
    final extent = math.max(0.0, laid.scrollExtent - _over);
    return laid.copyWith(
      scrollExtent: extent,
      paintOrigin: laid.paintOrigin - _over,
      layoutExtent: math.min(
        laid.layoutExtent,
        math.max(0.0, extent - constraints.scrollOffset),
      ),
      maxPaintExtent: math.max(laid.paintExtent, laid.maxPaintExtent - _over),
      hitTestExtent: laid.hitTestExtent + _over,
    );
  }

  @override
  double childScrollOffset(RenderObject child) => -_over;

  /// Its rows as it last laid them out, in their order then.
  var _laidOut = <_RenderGlideRow>[];

  /// The edges of what the list builds, of [rows] that stay in it, [at]
  /// where it lays them out.
  ({double top, double foot}) _edges(
    List<_RenderGlideRow> rows,
    Map<_RenderGlideRow, double> at,
  ) {
    final staying = [
      for (final row in rows)
        if (row.goingOff == null &&
            (row.laidOutAt != null || row.cameFrom == null))
          row,
    ];
    return (
      top: staying.map((row) => at[row]!).fold(double.infinity, math.min),
      foot: staying
          .map((row) => at[row]! + row.height)
          .fold(double.negativeInfinity, math.max),
    );
  }

  /// How far from where the list lays each of [rows] out it stands: one
  /// gliding off, past the edge of what the list builds that it goes by,
  /// and those it passes over aside by its height.
  Map<_RenderGlideRow, double> _targets(
    List<_RenderGlideRow> rows,
    Map<_RenderGlideRow, double> at,
    ({double top, double foot}) edges,
  ) {
    final target = {for (final row in rows) row: 0.0};
    if (!edges.top.isFinite) return target;
    for (final (index, row) in rows.indexed) {
      final height = row.height;
      switch (row.goingOff) {
        case GlideEdge.top:
          target[row] = target[row]! + edges.top - at[row]!;
          for (final above in rows.take(index)) {
            target[above] = target[above]! + height;
          }
        case GlideEdge.foot:
          target[row] = target[row]! + edges.foot - height - at[row]!;
          for (final below in rows.skip(index + 1)) {
            target[below] = target[below]! - height;
          }
        case null:
      }
    }
    return target;
  }

  /// Gives each row where it stands, [at] its place or, gliding off, past
  /// the edge of what the list builds, those it passes over aside by its
  /// height; and where its glide starts, from where it was drawn, or for one
  /// that came in, from the edge it came by.
  void _measure(
    List<_RenderGlideRow> rows,
    Map<_RenderGlideRow, double> at,
    ({double top, double foot}) edges,
  ) {
    final progress = _glide.value;
    final (:top, :foot) = edges;
    final target = _targets(rows, at, edges);
    // How far those above each row as it was last laid out have since grown
    // or shrunk, opening or folding, which would have moved it this frame
    // with nothing else changed.
    final still = rows.toSet();
    final grown = <_RenderGlideRow, double>{};
    var above = 0.0;
    for (final row in _laidOut) {
      grown[row] = above;
      if (still.contains(row)) above += row.height - row.laidOutHeight;
    }
    // How far the held child was moved by what came or went at once above
    // it, unbuilt: it stays where it stood on screen, so none of the rest
    // glides for that.
    // Where it stood is read off its row as last laid out, which the list
    // made again if it went too far from it to keep it.
    final heldWas = _laidOut.where((row) => row.id == _holding).firstOrNull;
    final aside = switch ((_rowHeld, heldWas?.stoodAt)) {
      (final row?, final stoodAt?) =>
        at[row]! + target[row]! - stoodAt - (grown[heldWas] ?? 0),
      _ => 0.0,
    };
    var moved = false;
    for (final row in rows) {
      final now = at[row]! + target[row]!;
      final was = switch ((row.laidOutAt, row.cameFrom)) {
        (final laidOutAt?, _) =>
          laidOutAt +
              aside +
              (grown[row] ?? 0) +
              row.target +
              row.from * (1 - progress),
        (null, GlideEdge.top) when top.isFinite => top - row.height,
        (null, GlideEdge.foot) when foot.isFinite => foot,
        _ => null,
      };
      row
        ..from = was == null ? 0 : was - now
        ..target = target[row]!;
      moved = moved || row.from != 0;
    }
    _measured = _changes;
    if (moved) onMoved();
  }

  @override
  double get drawnOpacity => _shown.value;

  @override
  Rect? get drawnAt => _selection == null || drawnOpacity == 0
      ? null
      : selectionRect?.shift(Offset(0, -constraints.scrollOffset));

  @override
  void paint(PaintingContext context, Offset offset) {
    final selection = _selection;
    final shown = drawnOpacity;
    if ((selection, drawnAt) case (final selection?, final at?)) {
      void draw(PaintingContext context, Offset offset) {
        (_painter ??= selection.createBoxPainter(markNeedsPaint)).paint(
          context.canvas,
          offset + at.topLeft,
          ImageConfiguration(size: at.size, textDirection: _textDirection),
        );
      }

      if (shown < 1) {
        context.pushOpacity(offset, (shown * 255).round(), draw);
      } else {
        draw(context, offset);
      }
    }
    final list = child as RenderSliverMultiBoxAdaptor?;
    final extent = constraints.remainingPaintExtent;
    if (list != null) _paintGrounds(context, offset, list, extent);
    super.paint(context, offset);
    // The list draws only those it lays out on the screen; those laid out
    // past it that their glide draws on it, it draws over the rest.
    if (list == null) return;
    for (final row in _rows) {
      final laid = list.childMainAxisPosition(row);
      final height = row.size.height;
      if (laid < extent && laid + height > 0) continue;
      final drawn = laid + row.shift;
      if (drawn < extent && drawn + height > 0) {
        context.paintChild(
          row,
          offset + Offset(list.childCrossAxisPosition(row), laid),
        );
      }
    }
  }

  @override
  void groundMoved() => markNeedsPaint();

  /// Paints what its rows stand on, once under them all: each part of it that a
  /// row in sight that [HoldsGround.holdsStill] lays.
  void _paintGrounds(
    PaintingContext context,
    Offset offset,
    RenderSliverMultiBoxAdaptor list,
    double extent,
  ) {
    final ground = RowsGround();
    for (final row in _rows) {
      if (!row.holdsStill || row.grounds.isEmpty) continue;
      final at = list.childMainAxisPosition(row);
      if (at >= extent || at + row.size.height <= 0) continue;
      for (final each in row.grounds) {
        each.lay(ground, offset + Offset(list.childCrossAxisPosition(row), at));
      }
    }
    if (!ground.isEmpty) ground.paint(context.canvas);
  }
}
