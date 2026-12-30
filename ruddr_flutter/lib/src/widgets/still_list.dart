import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart'
    show ValueListenable, precisionErrorTolerance, setEquals;
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart' show SchedulerBinding, SchedulerPhase;
import 'package:flutter/widgets.dart';

import '../theme/motion.dart';
import 'still_read.dart';
import 'wheel_glide.dart' show WheelGlidePosition;
import 'written_field.dart';

/// A list down a scroll, [child], that never moves under you by itself
/// (threads.md, *Nothing opens as the pointer passes*; small-r3/p1 A), each
/// of its [cards] in a [StillItem]:
///
/// - One you open grows down from where its head stood, those that stand
///   [whole] already staying so (small-r3/p2 A); what of it doesn't fit comes
///   into sight as it opens, its foot clear of the view's and its head never
///   past the view's top. Any you fold keeps its head where it stood, and
///   those below close up to it.
/// - What grows, comes or goes above the one you're in, [open], moves the
///   scroll in its place. As a reply grows it, it grows down within the room
///   under its head, its thread following its own foot, so that neither its
///   head nor its box moves (L310); one too short to read it in grows to half
///   the view, its foot kept in sight. With you in none in sight, the first
///   one in sight stays so, but for a list at its top, which stays at its
///   top.
/// - None stands taller than the [view], where it's given one.
/// - Another list in its place, as another filter's, [of], starts plain.
///
/// It moves the scroll as it's laid out, in the same frame, so that nothing
/// shows out of its place first. Where the cards left would let the list
/// slide down as one folds, it keeps the room under them until you scroll
/// back.
///
/// [KeptInSight] brings a row into sight after the frame that opened it,
/// the least way, and holds no head: the card you're in would shake at each
/// frame as a reply grows one above it.
///
/// What you read down a scroll, as a decision or a thread, stands still by
/// the same piece, its blocks in place of cards ([StillList.read]).
class StillList extends StatefulWidget {
  const StillList({
    super.key,
    required this.open,
    required this.whole,
    this.reads = false,
    required this.cards,
    required this.of,
    this.view,
    this.padding = EdgeInsets.zero,
    required this.child,
  }) : _blocks = false,
       atFoot = null,
       thread = null,
       yours = const {},
       starts = null;

  /// What you read down its scroll, [child], as a decision or a thread, its
  /// blocks each in a [StillItem], as a [GlideColumn.still]'s are. Whatever
  /// changes around it, one of them stays where it stands in the view, its
  /// top where it is itself what changes (A434, A567):
  ///
  /// - the field you write in, itself, while it's in sight, at the scroll's
  ///   top too, and at its foot with a block under it, as a draft you edit in
  ///   its thread as its agent replies (A721);
  /// - else, the one the pointer or your finger rests on, there too;
  /// - else, once you scrolled, the one you tapped last, or the first whole
  ///   in sight, or the first whose head is, or the one that fills the view,
  ///   until you scroll again;
  /// - none at the scroll's top with neither, where what opens shows, and
  ///   none at its foot, which it follows ([atFoot]);
  /// - before them all, the one you open or fold something in by a press of
  ///   yours, while that moves ([StillOpens]): a foot is followed for what
  ///   comes, never for what you open (A722).
  ///
  /// Where too little is left under it to stand there, the list keeps the
  /// room under its last until you scroll back. Where nothing of it is left
  /// in sight, as one you read far down shrank to a few lines, its head
  /// glides to the view's top.
  const StillList.read({
    super.key,
    this.atFoot,
    this.thread,
    this.yours = const {},
    this.starts,
    this.padding = EdgeInsets.zero,
    required this.child,
  }) : _blocks = true,
       open = null,
       whole = const {},
       reads = false,
       cards = const {},
       of = StillList,
       view = null;

  /// Whether it holds blocks you read, rather than cards.
  final bool _blocks;

  /// Tells whether its scroll stands at its foot, for one that follows it as
  /// what's there grows; null for one that follows none.
  final bool Function(ScrollMetrics metrics)? atFoot;

  /// The block its thread stands in, by its [StillItem.id], where it holds
  /// more over that, as a decision does its question and its options. While
  /// its view holds it whole, at its top and its foot alike, it follows its
  /// foot for what comes in that block alone, and keeps its top for what
  /// changes over it; and what the pointer or your finger rests on over
  /// both. Null for one that is all a thread.
  final Object? thread;

  /// What your own presses did that it shows, as a decision's band says the
  /// answer you gave here and its thread the note you sent. As one comes,
  /// it shows, whatever the pointer rests on: a scroll at its top stays
  /// there, or follows its foot for what comes in its [thread].
  final Set<Object> yours;

  /// How far down the screen its scroll's view starts, where what stands
  /// over that can come or go, as an option's picture over its words: what
  /// stays, stays on the screen. Told as that is laid out, before this is;
  /// null for a view that starts where it does.
  final ValueListenable<double>? starts;

  /// The card you're in, by its [StillItem.id]; null for none.
  final Object? open;

  /// The cards that stand whole, the one you're in among them.
  final Set<Object> whole;

  /// Whether what the one you're in holds is still on its way: it opens
  /// again as that comes.
  final bool reads;

  /// The cards it holds, none that folds away.
  final Set<Object> cards;

  /// What it lists, compared as it's built again.
  final Object of;

  /// How tall its scroll's view is; null for a list that opens none of its
  /// cards, as a team's rows, which reads it off its scroll as it's laid out.
  /// So nothing above it has to build as its room changes, and a card that
  /// builds lays out nothing around it (A507).
  final double? view;

  /// The room its scroll keeps around it.
  final EdgeInsets padding;

  final Widget child;

  @override
  State<StillList> createState() => _StillListState();
}

class _StillListState extends State<StillList>
    with SingleTickerProviderStateMixin {
  /// How far what doesn't fit of the card that opens has come into sight.
  late final _coming = AnimationController(vsync: this, value: 1);
  late final _eased = CurvedAnimation(parent: _coming, curve: Motion.curve);

  ScrollPosition? _position;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _coming.duration = Motion.of(context).medium;
    final position = Scrollable.of(context).position;
    if (position == _position) return;
    _unhear();
    _position = position
      ..isScrollingNotifier.addListener(_scrolls)
      ..addListener(_scrolled);
  }

  void _unhear() => _position
    ?..isScrollingNotifier.removeListener(_scrolls)
    ..removeListener(_scrolled);

  @override
  void dispose() {
    _unhear();
    _eased.dispose();
    _coming.dispose();
    super.dispose();
  }

  /// Brings the card that opens into sight.
  void _opens() {
    if (_coming.duration == Duration.zero) {
      _coming.value = 1;
    } else {
      unawaited(_coming.forward(from: 0));
    }
  }

  /// Glides the head of what you read to the view's top, from the frame
  /// after the one that lays it out; false for at once.
  bool _heads() {
    if (_coming.duration == Duration.zero) return false;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_coming.forward(from: 0));
    });
    return true;
  }

  _RenderStillList? get _list =>
      context.findRenderObject() as _RenderStillList?;

  /// Whether a layout is under way, whose own scrolls are none of yours.
  bool get _layingOut =>
      SchedulerBinding.instance.schedulerPhase ==
      SchedulerPhase.persistentCallbacks;

  /// You start to scroll it: the scroll is yours from there.
  void _scrolls() {
    if (_layingOut || !(_position?.isScrollingNotifier.value ?? false)) return;
    _list?.letGo();
    _coming.value = 1;
  }

  void _scrolled() {
    if (!_layingOut) _list?.scrolled();
  }

  @override
  Widget build(BuildContext context) => _StillList(
    list: widget,
    position: _position!,
    coming: _eased,
    onOpens: _opens,
    onHeads: _heads,
    child: !widget._blocks
        ? widget.child
        : RestsOn(
            onRests: (event) => _list?.restsAt(event.position),
            onPresses: () => _list?.presses(),
            onLifts: ({required hovers}) => _list?.lifts(hovers: hovers),
            onLeaves: () => _list?.restsNowhere(),
            child: widget.child,
          ),
  );
}

class _StillList extends SingleChildRenderObjectWidget {
  const _StillList({
    required this.list,
    required this.position,
    required this.coming,
    required this.onOpens,
    required this.onHeads,
    super.child,
  });

  final StillList list;
  final ScrollPosition position;
  final Animation<double> coming;
  final VoidCallback onOpens;
  final bool Function() onHeads;

  @override
  _RenderStillList createRenderObject(BuildContext context) =>
      _RenderStillList(list, position, coming, onOpens, onHeads);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderStillList renderObject,
  ) => renderObject
    ..position = position
    ..list = list;
}

/// A block of what you read down a scroll ([StillItem]), as a [StillBlocks]
/// last laid it out: from [top] to [foot] down it, and whether it [leaves],
/// folding away.
typedef StillStood = ({Object id, double top, double foot, bool leaves});

/// What holds blocks you read down a scroll, each a [StillItem]: a
/// [StillList.read], whose own scroll keeps one of them still; a thread's
/// card under a review's lines, whose blocks the code's scroll carries (A708);
/// or a row of a list that does ([StillRow]).
mixin StillBlocks on RenderBox {
  final _items = <_RenderStillItem>{};

  /// The block you open or fold something in, while that moves
  /// ([StillOpens]).
  _RenderStillItem? _opened;

  /// That block, by its id; null while you open and fold nothing.
  Object? get opened => _opened?.id;

  /// The room over what it holds.
  double get _roomOver => 0;

  /// Its blocks with something to read, those that hold others apart, from the
  /// first down.
  List<StillStood> get blocks => [
    for (final (item, place) in _read)
      (id: item.id, top: place.top, foot: place.bottom, leaves: item.leaves),
  ]..sort((one, other) => one.top.compareTo(other.top));

  /// The block [within] is in, as it was last laid out; null for none.
  StillStood? blockOf(RenderObject within) {
    final id = _itemOver(within)?.id;
    return id == null
        ? null
        : blocks.where((each) => each.id == id).firstOrNull;
  }

  /// The nearest of its blocks over [within]; null for none.
  _RenderStillItem? _itemOver(RenderObject within) {
    for (RenderObject? at = within; at != null && at != this; at = at.parent) {
      if (at is _RenderStillItem && at._holder == this) return at;
    }
    return null;
  }

  /// Lays out [layout] while the block named [id], none for null, stands where
  /// it is: each column it's in glides the others round it ([StillColumn]).
  void holding(Object? id, VoidCallback layout) => _holding(
    id == null ? null : _items.where((item) => item.id == id).firstOrNull,
    layout,
  );

  void _holding(_RenderStillItem? stays, VoidCallback layout) {
    final columns = <StillColumn>[];
    for (RenderObject? node = stays; node != null && node != this;) {
      final parent = node.parent;
      if (parent case final StillColumn column) {
        columns.add(column..held = node as RenderBox);
      }
      node = parent;
    }
    layout();
    for (final column in columns) {
      column.held = null;
    }
  }

  /// Where [item] stands down its scroll and how large, less the room it
  /// keeps over what it holds, as the layout put it: a row that glides is
  /// drawn off its place. Null for one never laid out.
  Rect? _placeOf(_RenderStillItem item) {
    final laid = item.laid;
    if (laid == null) return null;
    var at = Offset(0, _roomOver + item.over);
    for (RenderObject? node = item; node != this; node = node?.parent) {
      if (node?.parentData case BoxParentData(:final offset)) at += offset;
    }
    return at & Size(laid.width, math.max(0, laid.height - item.over));
  }

  /// Its blocks with something to read and their places, those that hold
  /// others apart, as they were last laid out.
  Iterable<(_RenderStillItem, Rect)> get _read sync* {
    for (final item in _items) {
      if (item._holds > 0) continue;
      final place = _placeOf(item);
      if (place != null && place.height > 0) yield (item, place);
    }
  }
}

/// [child], in a row of a list that holds what's in sight
/// ([GlideList.holdsSight]), with blocks of its own that you read, each a
/// [StillItem], as a review's card in Conversation holds what's said on lines
/// (A749): with its top gone over the view's, one of them stays where it
/// stands, as those down a [StillList.read] do, whatever comes or goes above
/// it in the row.
class StillRow extends SingleChildRenderObjectWidget {
  const StillRow({super.key, required super.child});

  @override
  RenderStillRow createRenderObject(BuildContext context) => RenderStillRow();
}

/// A list's row, told of what it holds with blocks ([StillRow]).
abstract interface class StillRowHost {
  RenderStillRow? stillRow;
}

class RenderStillRow extends RenderProxyBox with StillBlocks {
  /// The block that stays where it stands through the layout it is about to
  /// make, by its id, as its list says; null for none.
  Object? stays;

  StillRowHost? _host;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    var above = parent;
    while (above != null && above is! StillRowHost) {
      above = above.parent;
    }
    _host = (above as StillRowHost?)?..stillRow = this;
  }

  @override
  void detach() {
    if (_host?.stillRow == this) _host?.stillRow = null;
    _host = null;
    super.detach();
  }

  /// How far down its list's row it starts, as it was last laid out.
  double get down {
    var down = 0.0;
    for (RenderObject? at = this; at != null; at = at.parent) {
      if (identical(at, _host)) break;
      if (at.parentData case BoxParentData(:final offset)) down += offset.dy;
    }
    return down;
  }

  /// How far down it the block named [id] starts, as it was last laid out;
  /// null with none.
  double? topOf(Object id) {
    final item = _items.where((item) => item.id == id).firstOrNull;
    return item == null ? null : _placeOf(item)?.top;
  }

  @override
  void performLayout() => holding(stays, () => super.performLayout());
}

class _RenderStillList extends RenderProxyBox with StillBlocks {
  _RenderStillList(
    this._list,
    this.position,
    this._coming,
    this.onOpens,
    this.onHeads,
  ) {
    if (_list.open != null) _opens();
  }

  final Animation<double> _coming;
  final VoidCallback onOpens;
  final bool Function() onHeads;
  ScrollPosition position;

  StillList _list;
  set list(StillList value) {
    final was = _list;
    _list = value;
    if (value.starts != was.starts && attached) {
      was.starts?.removeListener(markNeedsLayout);
      value.starts?.addListener(markNeedsLayout);
    }
    if (value.view != was.view || value.padding != was.padding) {
      for (final item in _items) {
        item.markNeedsLayout();
      }
    }
    final folded = was.whole.difference(value.whole);
    if (value.yours.difference(was.yours).isNotEmpty) {
      _opens();
    } else if (value.open != null &&
        (value.open != was.open || (was.reads && !value.reads))) {
      _opens();
    } else if (value.of != was.of) {
      letGo();
      _plain = true;
    } else if (folded.isNotEmpty) {
      letGo();
      _folded = folded.where(value.cards.contains).firstOrNull;
      _plain = _folded == null && value.open == null;
    }
    if (value.view != was.view ||
        value.padding != was.padding ||
        value.open != was.open ||
        !setEquals(value.whole, was.whole) ||
        value.reads != was.reads ||
        !setEquals(value.cards, was.cards)) {
      markNeedsLayout();
    }
  }

  @override
  double get _roomOver => _over;

  _RenderStillItem? _itemOf(Object? id) =>
      id == null ? null : _items.where((item) => item.id == id).firstOrNull;

  /// Whether the open card is opening, and where its head stood in the view
  /// as you clicked it; null where it stood nowhere, coming with its list.
  var _opening = false;
  double? _openedAt;

  /// Whether the scroll has yet to go near a card that opens far off, and
  /// whether this has yet to be laid out.
  var _far = false;
  var _fresh = true;

  /// The card you folded last, which stays where it stands until you scroll.
  Object? _folded;

  /// Whether it moves as any list does, until you open one or scroll it: as
  /// it comes, its cards still reading what they hold and its scroll going
  /// where you left it; as it lists something else; or as the open one
  /// leaves it.
  var _plain = true;

  /// The room it keeps under its cards, so that they don't slide down.
  var _room = 0.0;

  /// How tall its view was as it was last laid out.
  double? _viewed;

  /// The room over what it holds, and how far down the screen its view
  /// started ([StillList.starts]), as it was last laid out.
  var _over = 0.0;
  var _started = 0.0;

  /// How tall the open card grows at the most, standing whole in sight; null
  /// for as tall as any.
  double? _grows;

  /// How tall [item] stands at the most.
  double mostOf(_RenderStillItem item) => switch (_grows) {
    final grows? when item.id == _list.open => grows,
    _ => _most,
  };
  double get _most =>
      math.max(0, (_list.view ?? double.infinity) - _list.padding.vertical);

  /// How tall its view is: as it's given, or as its scroll last stood.
  double get _view =>
      _list.view ??
      (position.hasViewportDimension
          ? position.viewportDimension
          : double.infinity);

  void _opens() {
    final top = _itemOf(_list.open)?.top;
    _openedAt = top != null && position.hasPixels
        ? top - position.pixels
        : null;
    _opening = true;
    _far = true;
    _folded = null;
    _plain = false;
    onOpens();
  }

  void letGo() {
    _opening = false;
    _openedAt = null;
    _far = false;
    _folded = null;
    _plain = false;
  }

  /// It scrolled: the room under its cards goes as they come down to it, and
  /// what you read is another.
  void scrolled() {
    _reading.scrolled();
    _heading = null;
    if (_room > 0) markNeedsLayout();
  }

  /// Which of its blocks stays ([StillList.read]).
  final _reading = StillRead<_RenderStillItem>();

  /// The block whose head glides to the view's top, none of it left in sight
  /// where it stood, how far off it that head started, and whether the glide
  /// has yet to start.
  _RenderStillItem? _heading;
  var _headOff = 0.0;
  var _headWaits = false;

  void restsAt(Offset global) => _reading.restsAt(
    globalToLocal(global).translate(0, _over - position.pixels),
  );

  void restsNowhere() => _reading.restsNowhere();

  void presses() => _reading.presses();

  void lifts({required bool hovers}) => _reading.lifts(_under, hovers: hovers);

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _coming.addListener(markNeedsLayout);
    _list.starts?.addListener(markNeedsLayout);
  }

  @override
  void detach() {
    _coming.removeListener(markNeedsLayout);
    _list.starts?.removeListener(markNeedsLayout);
    super.detach();
  }

  /// Whether [item] shows with the scroll at [pixels], as it was last laid
  /// out.
  bool _inSight(_RenderStillItem? item, double pixels) =>
      item?.top != null &&
      item!.foot! > pixels &&
      item.top! < pixels + (_viewed ?? _view);

  /// Where [item]'s head stood in the view with the scroll at [pixels], as it
  /// was last laid out, and what of it was in sight, which stays in sight:
  /// its head and its foot, both for one that opens.
  ({double? at, bool head, bool foot}) _stood(
    _RenderStillItem? item,
    double pixels,
  ) {
    if (_opening) return (at: _openedAt, head: true, foot: true);
    if (item == null) return (at: null, head: false, foot: false);
    final at = item.top! - pixels;
    return (
      at: at,
      head: at >= _list.padding.top - .5,
      foot: item.foot! - pixels <= (_viewed ?? _view) + .5,
    );
  }

  /// The card that stays where it stands with the scroll at [pixels], as
  /// they were last laid out: the one you're in, in sight or on its way
  /// there, or the one you folded, else the first in sight; none for a list
  /// at its top with neither.
  _RenderStillItem? _staying(double pixels) {
    if (_plain) return null;
    bool inSight(_RenderStillItem? item) => _inSight(item, pixels);
    final open = _itemOf(_list.open);
    if (_opening || inSight(open)) return open;
    final folded = _itemOf(_folded);
    if (inSight(folded)) return folded;
    if (pixels <= 0) return null;
    _RenderStillItem? first;
    for (final item in _items) {
      if (!_list.cards.contains(item.id) || !inSight(item)) continue;
      if (first == null || item.top! < first.top!) first = item;
    }
    return first;
  }

  /// Where [StillList.thread]'s block stands, as it was last laid out; null
  /// with none.
  Rect? get _threadStands => switch (_itemOf(_list.thread)) {
    final item? => _placeOf(item),
    null => null,
  };

  /// Whether that block grew since it stood at [was], in its place, nothing
  /// over it having moved it.
  bool _threadGrew(Rect? was) => switch ((was, _threadStands)) {
    (final was?, final now?) => now.top == was.top && now.height > was.height,
    _ => false,
  };

  /// The block at [on], down its view; null between two and past them.
  _RenderStillItem? _under(Offset on) {
    if (!position.hasContentDimensions ||
        on.dy < 0 ||
        on.dy >= position.viewportDimension) {
      return null;
    }
    final at = on.translate(0, position.pixels);
    for (final (item, place) in _read) {
      if (place.contains(at)) return item;
    }
    return null;
  }

  /// The field you write in and the block it's in, while they were last laid
  /// out in sight with the scroll at [pixels]; null for none.
  ({RenderObject field, _RenderStillItem block})? _written(double pixels) {
    if (!position.hasContentDimensions) return null;
    final field = writtenField();
    final block = field == null ? null : _itemOver(field);
    final place = block == null ? null : _placeOf(block);
    final at = field == null ? null : _downTo(field);
    if (place == null || at == null) return null;
    return place.bottom > pixels && at < pixels + position.viewportDimension
        ? (field: field!, block: block!)
        : null;
  }

  /// How far down its scroll [part] of it was last laid out.
  double? _downTo(RenderObject part) => switch (laidOutIn(this, part)) {
    final down? => down + _roomOver,
    null => null,
  };

  /// Whether a block of it stands under [block], as they were last laid out.
  bool _hasUnder(_RenderStillItem block) {
    final foot = _placeOf(block)?.bottom;
    return foot != null && _read.any((each) => each.$2.top >= foot - .5);
  }

  /// The block that stays with the scroll at [pixels], as they were last
  /// laid out ([StillList.read]); null for none.
  _RenderStillItem? _staysRead(double pixels) {
    if (!position.hasContentDimensions) return null;
    final top = pixels <= position.minScrollExtent;
    if (_items.contains(_heading)) return _heading;
    if (_opening && top) return null;
    final stays = _reading.stays(
      [
        for (final (item, place) in _read)
          (what: item, top: place.top, foot: place.bottom, leaves: item.leaves),
      ],
      from: pixels,
      to: pixels + position.viewportDimension,
      atTop: top,
      under: _under,
    );
    if (stays != null) _reading.keeps(stays);
    return stays;
  }

  /// The most its scroll's view can stand, and whether it stands or will
  /// stand as tall, with [content] in it: one that grows with what it holds
  /// has no room to scroll until then.
  (double, bool) _mostOf(double content) {
    final constraints = switch (RenderAbstractViewport.maybeOf(this)) {
      final RenderBox view => view.constraints,
      _ => null,
    };
    if (constraints == null || !constraints.hasBoundedHeight) {
      return (_view, true);
    }
    final most = constraints.maxHeight;
    return (
      most,
      constraints.hasTightHeight ||
          content >= most ||
          (position.hasViewportDimension &&
              position.viewportDimension >= most - .5),
    );
  }

  /// Lays out what you read ([StillList.read]), the scroll going by as much
  /// as the block that stays moved, in the same frame.
  void _layOutRead() {
    final pixels = position.hasPixels ? position.pixels : 0.0;
    final roomed = _room > 0;
    // At its foot, but for one whose list keeps room under its last: that
    // stands where it was read, not at its foot.
    final atFoot =
        !roomed &&
        position.hasContentDimensions &&
        (_list.atFoot?.call(position) ?? false);
    final scrolls =
        position.hasContentDimensions &&
        position.maxScrollExtent > position.minScrollExtent;
    final thread = _threadStands;
    // On its way to its foot, it keeps nothing either.
    final heads = switch (position) {
      final WheelGlidePosition position => position.headsToFoot,
      _ => false,
    };
    // What you open stays where you pressed it, at its foot too, before the
    // field you write in.
    final opened = _opened?.laid == null ? null : _opened;
    if (opened != null) _reading.keeps(opened);
    final written = opened != null || heads || _items.contains(_heading)
        ? null
        : _written(pixels);
    var stays =
        opened ??
        (heads || (atFoot && scrolls && written == null)
            ? null
            : written?.block ?? _staysRead(pixels));
    double? stands() => switch ((written, stays)) {
      (final written?, _) => _downTo(written.field),
      (_, final stays?) => _placeOf(stays)?.top,
      _ => null,
    };
    final stood = stands();
    final tall = child!.hasSize ? child!.size.height : null;
    _holding(stays, () => child!.layout(constraints, parentUsesSize: true));
    // At its foot, with nothing under it, it goes with the foot.
    final overMore = written != null && _hasUnder(written.block);
    if (atFoot && written != null && !overMore) stays = null;
    _over = _list.padding.top;
    final started = _started;
    _started = _list.starts?.value ?? 0;
    final place = stays == null ? null : _placeOf(stays);
    final now = place == null ? null : stands();
    final by = now == null || stood == null
        ? 0.0
        : now - stood + _started - started;
    var to = by == 0 ? pixels : math.max(0.0, pixels + by);
    if (place != null && written == null) to = _headed(stays!, place, to);
    final content = child!.size.height + _list.padding.vertical;
    final (most, full) = _mostOf(content);
    // Not for what an overscroll has it past its end.
    final past = position.hasContentDimensions
        ? math.max(0.0, pixels - position.maxScrollExtent)
        : 0.0;
    final needs = full && to > 0
        ? math.max(0.0, to - past + most - content)
        : 0.0;
    final changed = to != pixels || child!.size.height != tall;
    _room = stays != null && changed ? needs : math.min(_room, needs);
    size = constraints.constrain(
      Size(child!.size.width, child!.size.height + _room),
    );
    if (position.hasPixels) {
      final moved = to - pixels;
      if (position case final WheelGlidePosition position) {
        // While its view holds it whole, what the pointer rests on stays as
        // its thread grows under it.
        final follows =
            opened == null &&
            (scrolls ||
                _list.thread == null ||
                (stays == null && _threadGrew(thread)));
        position.keepsRead(by: moved, atFoot: atFoot && follows && !overMore);
      } else if (moved != 0) {
        position.correctBy(moved);
      }
    }
    if (_coming.value == 1) {
      _opening = false;
      if (!_headWaits) _heading = null;
    }
  }

  /// Where the scroll goes for [item], which stays, at [place] now: [to],
  /// where its top stays, but with nothing of it left in sight there, to its
  /// head at the view's top, as near at once as a landing far off glides
  /// from ([Motion.landingGlide]).
  double _headed(_RenderStillItem item, Rect place, double to) {
    final head = math.max(
      0.0,
      place.top - math.max(item.over, _list.padding.top),
    );
    if (_heading != item) {
      _heading = null;
      if (item.leaves || to <= 0 || place.bottom > to) return to;
      _headWaits = onHeads();
      if (!_headWaits) return head;
      _heading = item;
      _headOff = math.min(to - head, Motion.landingGlide);
    }
    if (_coming.value < 1) _headWaits = false;
    return head + _headOff * (_headWaits ? 1 : 1 - _coming.value);
  }

  @override
  void performLayout() {
    if (_list._blocks) return _layOutRead();
    final padding = _list.padding;
    final view = _view;
    final pixels = position.hasPixels ? position.pixels : 0.0;
    var stays = _staying(pixels);
    var stood = _stood(stays, pixels);
    // One you folded over the one you're in, whose head stays while it folds
    // though the other rises after it.
    final over = switch (_itemOf(_folded)) {
      final folded?
          when stays != null &&
              folded != stays &&
              _inSight(folded, pixels) &&
              folded.top! < stays.top! =>
        (
          item: folded,
          stood: _stood(folded, pixels),
          apart: stays.top! - folded.top!,
        ),
      _ => null,
    };

    _grows =
        !_opening &&
            stays != null &&
            stays.id == _list.open &&
            stood.head &&
            stood.foot
        ? math.min(
            _most,
            math.max(
              math.max(stays._tall, _most / 2),
              view - padding.bottom - stood.at!,
            ),
          )
        : null;
    child!.layout(constraints, parentUsesSize: true);
    for (final item in _items) {
      item.top =
          padding.top +
          MatrixUtils.transformPoint(item.getTransformTo(this), Offset.zero).dy;
    }
    _viewed = view;
    if (over != null && stays!.top! - over.item.top! < over.apart) {
      stays = over.item;
      stood = over.stood;
    }
    // One that opens may come only now, as a new thread's card.
    stays ??= _opening ? _itemOf(_list.open) : null;
    var to = pixels;
    if (stays != null) {
      final top = stays.top!;
      var holds = switch (stood.at) {
        final at? => top - at,
        null => pixels,
      };
      var shows = holds;
      if (stood.foot) {
        shows = math.max(shows, stays.foot! + padding.bottom - view);
      }
      if (stood.head) shows = math.min(shows, top - padding.top);
      // From far off, it goes near at once and glides the rest of the way
      // (motion.md: a landing far down jumps, then glides).
      if (_far) {
        _far = false;
        final way = shows - holds;
        if (way.abs() > Motion.landingGlide) {
          holds = shows - Motion.landingGlide * way.sign;
          _openedAt = top - holds;
        }
      }
      // One that came with its list is held from where it first stands.
      if (_opening && !_fresh) _openedAt ??= top - holds;
      to = math.max(0, holds + (shows - holds) * _coming.value);
    }
    // The room the list needs under its cards to stand there: made for the
    // card you opened or folded alone, and only less of it once made.
    final needs = math.max(
      0.0,
      to + view - padding.vertical - child!.size.height,
    );
    final makes =
        stays != null && (stays.id == _list.open || stays.id == _folded);
    _room = makes ? needs : math.min(_room, needs);
    size = constraints.constrain(
      Size(child!.size.width, child!.size.height + _room),
    );
    if (position.hasPixels && (to - pixels).abs() > precisionErrorTolerance) {
      position.correctBy(to - pixels);
    }
    // One that came with its list is laid out once more, as its scroll first
    // goes where you left it.
    if (_fresh) {
      _fresh = false;
      if (_opening) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (attached) markNeedsLayout();
        });
        return;
      }
    }
    if (_coming.value == 1 && !_list.reads) _opening = false;
  }
}

/// A column in a [StillList.read] whose children glide: told, for the layout
/// it's about to make, which of them stays where it stands in the view, the
/// scroll moving by as much as it does, so that it glides nowhere itself and
/// the others glide from where they were drawn.
abstract interface class StillColumn {
  set held(RenderBox? row);
}

/// A card of a [StillList]'s, [child], known by [id] among its cards, no
/// taller than its list lets it be; or a block of a [StillList.read]'s, with
/// the room [over] what it holds, which isn't it, and whether it [leaves],
/// folding away.
class StillItem extends SingleChildRenderObjectWidget {
  const StillItem({
    super.key,
    required this.id,
    this.over = 0,
    this.leaves = false,
    required super.child,
  });

  final Object id;
  final double over;
  final bool leaves;

  @override
  RenderProxyBox createRenderObject(BuildContext context) =>
      _RenderStillItem(id)
        ..over = over
        ..leaves = leaves;

  @override
  void updateRenderObject(BuildContext context, RenderProxyBox renderObject) =>
      (renderObject as _RenderStillItem)
        ..id = id
        ..over = over
        ..leaves = leaves;
}

/// What a press of yours opens or folds in a block you read ([StillItem]), as
/// a thread's earlier message its line: from the press until it has moved, over
/// [moves], that block stays where it stands, and its scroll follows no foot
/// for it, neither a thread's own nor the code's (threads.md, *A long thread,
/// at a glance*; A722).
///
/// It's told by [opens], at the press; what the press opens moves from the
/// frame that builds it, as this does.
class StillOpens extends StatefulWidget {
  const StillOpens({super.key, required this.moves, required this.child});

  /// How long what a press opens takes to move.
  final Duration moves;
  final Widget child;

  /// Tells the block [context] stands in that a press opens or folds
  /// something in it now.
  static void opens(BuildContext context) =>
      context.findAncestorStateOfType<_StillOpensState>()?._opens();

  @override
  State<StillOpens> createState() => _StillOpensState();
}

class _StillOpensState extends State<StillOpens>
    with SingleTickerProviderStateMixin {
  /// What moves with what a press opened; null until one did.
  AnimationController? _moving;
  _RenderStillItem? _item;

  /// Whether a press opened something since this was last built.
  var _pressed = false;

  void _opens() {
    for (
      RenderObject? at = context.findRenderObject();
      at != null && at is! StillBlocks;
      at = at.parent
    ) {
      if (at is! _RenderStillItem || at._holder == null) continue;
      at._holder!._opened = _item = at;
      setState(() => _pressed = true);
      return;
    }
  }

  static void _rests(_RenderStillItem? item) {
    if (item?._holder case final holder? when holder._opened == item) {
      holder._opened = null;
    }
  }

  AnimationController _moves() =>
      AnimationController(vsync: this)..addStatusListener((status) {
        if (!status.isCompleted) return;
        // Once the frame it came to rest in is laid out.
        final item = _item;
        _item = null;
        WidgetsBinding.instance.addPostFrameCallback((_) => _rests(item));
      });

  @override
  void dispose() {
    // What a press opened may leave before it has moved.
    _rests(_item);
    _moving?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_pressed) {
      _pressed = false;
      final moving = _moving ??= _moves();
      moving.duration = widget.moves;
      unawaited(moving.forward(from: 0));
    }
    return widget.child;
  }
}

class _RenderStillItem extends RenderProxyBox {
  _RenderStillItem(this.id);

  Object id;
  double over = 0;
  bool leaves = false;

  /// What holds it among its blocks, the nearest; and the list that holds it,
  /// where that is one.
  StillBlocks? _holder;
  _RenderStillList? get _list => switch (_holder) {
    final _RenderStillList list => list,
    _ => null,
  };

  /// The item of the same list it stands in, and how many stand in it.
  _RenderStillItem? _within;
  var _holds = 0;

  /// Its size as it was last laid out; null before.
  Size? laid;

  /// Where its head stands down its list's scroll, and how tall it is, as
  /// its list last laid it out.
  double? top;
  var _tall = 0.0;

  /// Where its foot stands down its list's scroll.
  double? get foot => switch (top) {
    final top? => top + _tall,
    null => null,
  };

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    var above = parent;
    while (above != null && above is! StillBlocks) {
      if (above is _RenderStillItem) _within ??= above;
      above = above.parent;
    }
    _holder = (above as StillBlocks?)?.._items.add(this);
    _within?._holds++;
  }

  @override
  void detach() {
    _holder?._items.remove(this);
    if (_holder?._opened == this) _holder?._opened = null;
    _holder = null;
    _within?._holds--;
    _within = null;
    laid = null;
    top = null;
    super.detach();
  }

  @override
  void performLayout() {
    final most = _list?.mostOf(this) ?? double.infinity;
    child!.layout(
      constraints.copyWith(maxHeight: math.min(constraints.maxHeight, most)),
      parentUsesSize: true,
    );
    size = child!.size;
    laid = size;
    _tall = size.height;
  }
}
