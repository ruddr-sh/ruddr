import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart'
    show precisionErrorTolerance, setEquals;
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart' show SchedulerBinding, SchedulerPhase;
import 'package:flutter/widgets.dart';

import '../theme/motion.dart';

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
  });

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
    child: widget.child,
  );
}

class _StillList extends SingleChildRenderObjectWidget {
  const _StillList({
    required this.list,
    required this.position,
    required this.coming,
    required this.onOpens,
    super.child,
  });

  final StillList list;
  final ScrollPosition position;
  final Animation<double> coming;
  final VoidCallback onOpens;

  @override
  _RenderStillList createRenderObject(BuildContext context) =>
      _RenderStillList(list, position, coming, onOpens);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderStillList renderObject,
  ) => renderObject
    ..position = position
    ..list = list;
}

class _RenderStillList extends RenderProxyBox {
  _RenderStillList(this._list, this.position, this._coming, this.onOpens) {
    if (_list.open != null) _opens();
  }

  final Animation<double> _coming;
  final VoidCallback onOpens;
  ScrollPosition position;

  StillList _list;
  set list(StillList value) {
    final was = _list;
    _list = value;
    if (value.view != was.view || value.padding != was.padding) {
      for (final item in _items) {
        item.markNeedsLayout();
      }
    }
    final folded = was.whole.difference(value.whole);
    if (value.open != null &&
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

  final _items = <_RenderStillItem>{};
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

  /// It scrolled: the room under its cards goes as they come down to it.
  void scrolled() {
    if (_room > 0) markNeedsLayout();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _coming.addListener(markNeedsLayout);
  }

  @override
  void detach() {
    _coming.removeListener(markNeedsLayout);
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

  @override
  void performLayout() {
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

/// A card of a [StillList]'s, [child], known by [id] among its cards, no
/// taller than its list lets it be.
class StillItem extends SingleChildRenderObjectWidget {
  const StillItem({super.key, required this.id, required super.child});

  final Object id;

  @override
  RenderProxyBox createRenderObject(BuildContext context) =>
      _RenderStillItem(id);

  @override
  void updateRenderObject(BuildContext context, RenderProxyBox renderObject) =>
      (renderObject as _RenderStillItem).id = id;
}

class _RenderStillItem extends RenderProxyBox {
  _RenderStillItem(this.id);

  Object id;
  _RenderStillList? _list;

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
    while (above != null && above is! _RenderStillList) {
      above = above.parent;
    }
    _list = (above as _RenderStillList?)?.._items.add(this);
  }

  @override
  void detach() {
    _list?._items.remove(this);
    _list = null;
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
    _tall = size.height;
  }
}
