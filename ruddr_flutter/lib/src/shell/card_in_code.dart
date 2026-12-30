import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../widgets/lent_keys.dart';
import '../widgets/still_list.dart';
import '../widgets/wheel_glide.dart' show KeptInSight;
import 'code_layout.dart';
import 'composer.dart' show BoxesWhole;
import 'window_keys.dart' show boxHasCursor, caretLine;

/// [child], a thread or a new note's box in the code's scroll, or in a pull
/// request's Conversation, which carries its boxes: each is as tall as its
/// words ([BoxesWhole]; A708), and while you're in one, the line you write is
/// kept in sight over what [covered] says stands over the view, and the box's
/// foot under it, with its buttons, wherever there's room for both
/// ([KeptInSight]; L617), on a file's last lines too.
///
/// The scroll goes to a box as you go into it, by a click, a key or an ask, and
/// never as your caret comes back there by itself (A716): the window in front
/// again, or a menu or a sheet closed ([LentKeys]). From when the keys leave it
/// for what's in front, the scroll stays still, however the box grows as they
/// come back, until you write in it or move your caret. You're in it until the
/// keys go to another place beside it, so it stays built meanwhile, though the
/// scroll took it away, and your caret has where to come back to.
class BoxesCarried extends StatefulWidget {
  const BoxesCarried({
    super.key,
    required this.covered,
    required this.view,
    this.footOf,
    required this.child,
  });

  final EdgeInsets Function() covered;

  /// How tall the scroll's view stands.
  final double view;

  /// How far down it what holds a field you write in ends ([CodeCard.footOf]);
  /// null for its own foot.
  final double? Function(RenderObject field)? footOf;
  final Widget child;

  @override
  State<BoxesCarried> createState() => _BoxesCarriedState();
}

class _BoxesCarriedState extends State<BoxesCarried>
    with AutomaticKeepAliveClientMixin {
  final _node = FocusNode(
    debugLabel: 'Boxes the scroll carries',
    canRequestFocus: false,
    skipTraversal: true,
  );

  /// The field you're in, none of its own while you're elsewhere.
  FocusNode? _field;

  /// Whether that field has the keys now, which what's in front of it may have
  /// meanwhile.
  var _written = false;

  /// Whether they went to what's in front of it, or came back by themselves,
  /// and you did nothing in it since.
  var _still = false;

  /// The words of that field, which tell as you write there or move your caret.
  TextEditingController? _words;

  @override
  bool get wantKeepAlive => _field != null;

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addListener(_focusMoved);
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_focusMoved);
    _words?.removeListener(_wrote);
    _node.dispose();
    super.dispose();
  }

  void _focusMoved() {
    final now = FocusManager.instance.primaryFocus;
    final written = _node.hasFocus && boxHasCursor();
    // Its scope still has the field for its own while something in front of
    // them has the keys.
    final field = written
        ? now
        : _field?.enclosingScope?.focusedChild == _field
        ? _field
        : null;
    final still =
        field != null &&
        (!written || (field == _field ? _still : LentKeys.gave(field)));
    _written = written;
    if (field == _field && still == _still) return;
    if (field != _field) {
      _words?.removeListener(_wrote);
      _words = field?.context
          ?.findAncestorWidgetOfExactType<EditableText>()
          ?.controller;
      _words?.addListener(_wrote);
    }
    setState(() {
      _field = field;
      _still = still;
    });
    updateKeepAlive();
  }

  /// You wrote in its field, or moved your caret there; words that come into it
  /// while it hasn't the keys, as from another device, are none of that.
  void _wrote() {
    if (_written && _still) setState(() => _still = false);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Focus(
      focusNode: _node,
      includeSemantics: false,
      child: KeptInSight(
        kept: _field != null && !_still,
        still: _still,
        covered: widget.covered,
        view: widget.view,
        foot: () => switch (FocusManager.instance.primaryFocus?.context
            ?.findRenderObject()) {
          final field? => widget.footOf?.call(field),
          null => null,
        },
        caret: caretLine,
        child: BoxesWhole(child: widget.child),
      ),
    );
  }
}

/// Tells a thread's card that it stands under a review's lines, a row of the
/// code ([CodeThread]; A708): as tall as what it shows, with no scroll of its
/// own, the code's scroll carrying it ([ThreadCardBody]).
class CardInCode extends InheritedWidget {
  const CardInCode({
    super.key,
    required this.layout,
    required this.id,
    required this.room,
    required this.under,
    required this.covered,
    required this.onFold,
    required super.child,
  });

  /// The code's rows, and the card's among them, by its id.
  final CodeLayout layout;
  final Object id;

  /// The code's room for a card, short of a line of the code over it and one
  /// under it: one taller keeps its head in sight as it passes.
  final double room;

  /// How far down the code's view what's kept over its rows reaches now, as
  /// the scopes around its top line.
  final double Function() under;

  /// How far down the code's view what stands over the card's words reaches
  /// now: that, and the card's own head while it's kept in sight.
  final double Function() covered;

  /// Told as a click on its head folds it, for that head to stay in sight.
  final VoidCallback onFold;

  static CardInCode? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CardInCode>();

  @override
  bool updateShouldNotify(CardInCode old) =>
      layout != old.layout || id != old.id || room != old.room;
}

/// A thread's card under a review's lines ([CardInCode]): its [head], then
/// [rest] under it. Taller than the code's room, its head stays at the top of
/// the code's view while the card passes, as the scopes around the code's top
/// line do (review.md, *The outer scopes stay*), its [line] under it where the
/// rest goes beneath, until the card's foot pushes it out. One that stands so
/// does until the card's own top comes back, however short it gets meanwhile,
/// as one that folds.
///
/// It tells the code's rows of the blocks it holds, for the one you read to
/// stay where it stands as others come or go ([CodeCard]), and which of them
/// are [news] to you.
class HeadInSight
    extends SlottedMultiChildRenderObjectWidget<CardPart, RenderBox> {
  const HeadInSight({
    super.key,
    required this.code,
    required this.head,
    required this.rest,
    required this.line,
    this.said = const {},
    this.news = const {},
  });

  final CardInCode code;
  final Widget head;
  final Widget rest;
  final Color line;

  /// The blocks that are messages of its thread, and those you haven't read,
  /// by their keys.
  final Set<Object> said;
  final Set<Object> news;

  @override
  Iterable<CardPart> get slots => CardPart.values;

  /// A screen reader goes through its head, then each part of the rest: said
  /// by themselves, or their words would all be the card's own, read before its
  /// head and what holds a button (L736).
  @override
  Widget childForSlot(CardPart slot) => Semantics(
    container: true,
    explicitChildNodes: true,
    sortKey: OrdinalSortKey(slot.index.toDouble()),
    child: switch (slot) {
      CardPart.head => head,
      CardPart.rest => rest,
    },
  );

  @override
  RenderHeadInSight createRenderObject(BuildContext context) =>
      RenderHeadInSight(
        this,
        Scrollable.of(context, axis: Axis.vertical).position,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    RenderHeadInSight renderObject,
  ) => renderObject.takes(
    this,
    Scrollable.of(context, axis: Axis.vertical).position,
  );
}

/// The parts of a card under a review's lines ([HeadInSight]).
enum CardPart { head, rest }

class RenderHeadInSight extends RenderBox
    with SlottedContainerRenderObjectMixin<CardPart, RenderBox>, StillBlocks
    implements CodeCard {
  RenderHeadInSight(this._of, this._scroll);

  HeadInSight _of;
  ScrollPosition _scroll;
  void takes(HeadInSight of, ScrollPosition scroll) {
    final was = _of;
    final elsewhere =
        !identical(scroll, _scroll) ||
        !identical(of.code.layout, was.code.layout) ||
        of.code.id != was.code.id;
    if (attached && elsewhere) _unhear();
    _of = of;
    _scroll = scroll;
    if (attached && elsewhere) _hear();
    if (was.code.room != of.code.room || was.line != of.line) markNeedsPaint();
  }

  CodeLayout get _layout => _of.code.layout;
  RenderBox get _head => childForSlot(CardPart.head)!;
  RenderBox get _rest => childForSlot(CardPart.rest)!;

  /// Whether its head stands in sight as it passes, since its top went over.
  var _keeps = false;

  void _hear() {
    _scroll.addListener(markNeedsPaint);
    _layout.moved.addListener(markNeedsPaint);
    _layout.cardStands(_of.code.id, this);
  }

  void _unhear() {
    _scroll.removeListener(markNeedsPaint);
    _layout.moved.removeListener(markNeedsPaint);
    _layout.cardGone(_of.code.id, this);
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _hear();
  }

  @override
  void detach() {
    _unhear();
    super.detach();
  }

  /// From under, as it paints them: neither yet as it comes into the tree,
  /// which fills its slots after.
  @override
  Iterable<RenderBox> get children => [
    ?childForSlot(CardPart.rest),
    ?childForSlot(CardPart.head),
  ];

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! BoxParentData) child.parentData = BoxParentData();
  }

  @override
  void performLayout() {
    final wide = BoxConstraints.tightFor(width: constraints.maxWidth);
    _head.layout(wide, parentUsesSize: true);
    headTall = _head.size.height;
    holding(
      _layout.staysIn(_of.code.id),
      () => _rest.layout(wide, parentUsesSize: true),
    );
    _dataOf(_rest).offset = Offset(0, headTall);
    final was = tall;
    tall = headTall + _rest.size.height;
    if (tall != was) _layout.blocksMoved();
    size = constraints.constrain(Size(constraints.maxWidth, tall));
    _stands = null;
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final wide = BoxConstraints.tightFor(width: constraints.maxWidth);
    return constraints.constrain(
      Size(
        constraints.maxWidth,
        _head.getDryLayout(wide).height + _rest.getDryLayout(wide).height,
      ),
    );
  }

  BoxParentData _dataOf(RenderBox child) => child.parentData! as BoxParentData;

  /// How far its head stands down it now, its top gone over the view's, as the
  /// code's rows were laid out this frame: so read as it's drawn, once they
  /// all are.
  double _headDown() {
    final view = RenderAbstractViewport.maybeOf(this);
    if (view == null) return 0;
    final top = MatrixUtils.transformPoint(
      getTransformTo(view),
      Offset.zero,
    ).dy;
    final over = _of.code.under() - top;
    if (over <= 0 || over >= size.height) {
      _keeps = false;
    } else if (size.height > _of.code.room) {
      _keeps = true;
    }
    return _keeps ? math.min(over, size.height - headTall) : 0;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    context.paintChild(_rest, offset + _dataOf(_rest).offset);
    final down = _headDown();
    final data = _dataOf(_head);
    if (data.offset.dy != down) {
      data.offset = Offset(0, down);
      markNeedsSemanticsUpdate();
    }
    context.paintChild(_head, offset + data.offset);
    if (down <= 0) return;
    final foot = offset.dy + down + headTall;
    context.canvas.drawRect(
      Rect.fromLTWH(offset.dx, foot - 1, size.width, 1),
      Paint()..color = _of.line,
    );
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (final child in [_head, _rest]) {
      final hit = result.addWithPaintOffset(
        offset: _dataOf(child).offset,
        position: position,
        hitTest: (result, at) => child.hitTest(result, position: at),
      );
      if (hit) return true;
    }
    return false;
  }

  /// Its blocks as last laid out, read once for each time it is, and how far
  /// down its row it starts, under the room over the card.
  List<StillStood>? _stands;
  var _down = 0.0;

  @override
  List<StillStood> get stands {
    if (_stands case final stands?) return stands;
    _down = 0;
    for (RenderObject? node = this; node != null; node = node.parent) {
      if (node is RenderCodeRowBox) break;
      if (node.parentData case BoxParentData(:final offset)) {
        _down += offset.dy;
      }
    }
    final held = blocks;
    final box = held.lastOrNull?.foot ?? headTall;
    return _stands = [
      for (final (:id, :top, :foot, :leaves) in held)
        (id: id, top: _down + top, foot: _down + foot, leaves: leaves),
      (
        id: CodeCard.box,
        top: _down + box,
        foot: _down + math.max(box, tall),
        leaves: false,
      ),
    ];
  }

  @override
  Object? get written {
    final focused = FocusManager.instance.primaryFocus?.context;
    if (focused == null || !focused.mounted) return null;
    // As the code goes, its place is read once what's over it has gone, the
    // keys' own place among it, which a debug build lets nobody look up.
    var gone = false;
    assert(() {
      gone = !(focused as Element).debugIsActive;
      return true;
    }());
    if (gone) return null;
    if (!boxHasCursor()) return null;
    final field = focused.findRenderObject();
    for (var at = field; at != null; at = at.parent) {
      if (at == this) return blockOf(field!)?.id ?? CodeCard.box;
    }
    return null;
  }

  @override
  double tall = 0;

  @override
  double headTall = 0;

  @override
  double get headFoot => switch (_dataOf(_head).offset.dy) {
    > 0 && final down => _down + down + headTall,
    _ => 0,
  };

  @override
  Object? get news => [
    for (final block in stands)
      if (_of.news.contains(block.id)) block.id,
  ].firstOrNull;

  @override
  bool says(Object id) => _of.said.contains(id);

  @override
  double? footOf(RenderObject field) {
    final block = blockOf(field);
    return block == null
        ? null
        : stands.where((each) => each.id == block.id).firstOrNull?.foot;
  }
}
