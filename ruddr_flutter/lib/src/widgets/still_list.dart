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
///   scroll in its place. As a reply grows it, it grows down from its head,
///   which stays (L310); one too low in the view to read it in comes up, its
///   foot in sight, until it shows in half the view. With you in none in
///   sight, the first one in sight stays so, but for a list at its top, which
///   stays at its top.
/// - The box you write in stays before them all, in a card of any height, what
///   comes above it growing up (A721); its card's foot stays in sight as it
///   grows.
/// - A press of yours that opens or folds something in a card, as an earlier
///   message its line or with Alt them all, keeps what you pressed where it
///   stands before that while it moves ([StillOpens]); so does one that puts
///   you in the card, which then brings nothing more of itself into sight.
/// - One taller than the view scrolls with the list. One you fold with its
///   head scrolled away keeps its foot where it stood until its head shows.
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
       of = StillList;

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

  /// The room its scroll keeps around it.
  final EdgeInsets padding;

  final Widget child;

  HeldCards get _held => (
    open: open,
    whole: whole,
    reads: reads,
    cards: cards,
    of: of,
    padding: padding,
  );

  @override
  State<StillList> createState() => _StillListState();
}

/// What a still list hears of its scroll, and how what opens in it comes into
/// sight.
mixin _HearsScroll<T extends StatefulWidget>
    on State<T>, SingleTickerProviderStateMixin<T> {
  /// How far what doesn't fit of the card that opens has come into sight.
  late final _coming = AnimationController(vsync: this, value: 1);
  late final _eased = CurvedAnimation(parent: _coming, curve: Motion.curve);

  ScrollPosition? _position;

  /// You start to scroll it, and it scrolled.
  void _letsGo();
  void _scrolled();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _coming.duration = Motion.of(context).medium;
    final position = Scrollable.of(context).position;
    if (position == _position) return;
    _unhear();
    _position = position
      ..isScrollingNotifier.addListener(_hearsStart)
      ..addListener(_hearsScroll);
  }

  void _unhear() => _position
    ?..isScrollingNotifier.removeListener(_hearsStart)
    ..removeListener(_hearsScroll);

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

  /// Whether a layout is under way, whose own scrolls are none of yours.
  bool get _layingOut =>
      SchedulerBinding.instance.schedulerPhase ==
      SchedulerPhase.persistentCallbacks;

  /// You start to scroll it: the scroll is yours from there.
  void _hearsStart() {
    if (_layingOut || !(_position?.isScrollingNotifier.value ?? false)) return;
    _letsGo();
    _coming.value = 1;
  }

  void _hearsScroll() {
    if (!_layingOut) _scrolled();
  }
}

class _StillListState extends State<StillList>
    with SingleTickerProviderStateMixin, _HearsScroll {
  /// Glides the head of what you read to the view's top, from the frame
  /// after the one that lays it out; false for at once.
  bool _heads() {
    if (_coming.duration == Duration.zero) return false;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_coming.forward(from: 0));
    });
    return true;
  }

  /// None once it's gone: a finger that was on it then still lifts there.
  _RenderStillList? get _list =>
      mounted ? context.findRenderObject() as _RenderStillList? : null;

  @override
  void _letsGo() => _list?.letGo();

  @override
  void _scrolled() => _list?.scrolled();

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

  /// Whose press that is, the last one's.
  _StillOpensState? _openedBy;

  /// The room over what it holds.
  double get _roomOver => 0;

  /// Whether what a block's words are in ([StillItem.ofWords]) is among what it
  /// holds.
  bool get _takesWords => true;

  /// Its blocks with something to read, those that hold others apart, from the
  /// first down.
  List<StillStood> get blocks => _downFrom(_read);

  /// What the words of each of its blocks are in, by that block's id, from the
  /// first down ([StillItem.ofWords]).
  Map<Object, List<StillStood>> get words => {
    for (final MapEntry(key: block, value: words) in _words.entries)
      if (block != null) block.id: _downFrom(words),
  };

  /// The least of what's read in it, from the first down: its blocks, and what
  /// words are in, those that hold others apart.
  List<StillStood> get reads =>
      _downFrom(_placed((item) => item._holds == 0 && item._wordsIn == 0));

  static List<StillStood> _downFrom(Iterable<(_RenderStillItem, Rect)> read) =>
      [
        for (final (item, place) in read)
          (
            id: item.id,
            top: place.top,
            foot: place.bottom,
            leaves: item.leaves,
          ),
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
      if (at is _RenderStillItem && at._holder == this && !at.ofWords) {
        return at;
      }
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
  Iterable<(_RenderStillItem, Rect)> get _read =>
      _placed((item) => !item.ofWords && item._holds == 0);

  /// What words are in, those that hold others apart, by the block they're of;
  /// null for those of none.
  Map<_RenderStillItem?, List<(_RenderStillItem, Rect)>> get _words {
    final words = <_RenderStillItem?, List<(_RenderStillItem, Rect)>>{};
    for (final each in _placed((item) => item.ofWords && item._wordsIn == 0)) {
      (words[each.$1._block] ??= []).add(each);
    }
    return words;
  }

  Iterable<(_RenderStillItem, Rect)> _placed(
    bool Function(_RenderStillItem item) which,
  ) sync* {
    for (final item in _items) {
      if (!which(item)) continue;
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

  /// Whether a press of yours opens or folds something of its own, in none of
  /// its blocks, while that moves ([StillOpens]).
  bool get opensOver => _opensOver.isNotEmpty;

  /// Whose presses those are, each until what it moves rests.
  final _opensOver = <_StillOpensState>{};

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

  /// How far down it the block named [id] starts, as it was last laid out;
  /// null with none.
  double? topOf(Object id) {
    final item = _items.where((item) => item.id == id).firstOrNull;
    return item == null ? null : _placeOf(item)?.top;
  }

  @override
  void performLayout() => holding(stays, () => super.performLayout());
}

class _RenderStillList extends RenderProxyBox
    with StillBlocks
    implements CardPlaces {
  _RenderStillList(
    this._list,
    this._position,
    this._coming,
    this.onOpens,
    this.onHeads,
  ) {
    if (_list._blocks) return;
    _cards = StillCards(
      _list._held,
      position: position,
      coming: _coming,
      onOpens: onOpens,
    )..places = this;
  }

  /// What keeps its cards still; null where it holds what you read.
  StillCards? _cards;

  final Animation<double> _coming;
  final VoidCallback onOpens;
  final bool Function() onHeads;
  ScrollPosition _position;
  ScrollPosition get position => _position;
  set position(ScrollPosition value) {
    _position = value;
    _cards?.position = value;
  }

  StillList _list;
  set list(StillList value) {
    final was = _list;
    _list = value;
    if (value.starts != was.starts && attached) {
      was.starts?.removeListener(markNeedsLayout);
      value.starts?.addListener(markNeedsLayout);
    }
    if (_cards case final cards?) {
      cards.held = value._held;
    } else {
      if (value.yours.difference(was.yours).isNotEmpty) {
        _opening = true;
        onOpens();
      }
      if (value.padding != was.padding) markNeedsLayout();
    }
  }

  @override
  double get _roomOver => _over;

  @override
  bool get _takesWords => _cards == null;

  _RenderStillItem? _itemOf(Object? id) =>
      id == null ? null : _items.where((item) => item.id == id).firstOrNull;

  /// Whether something of what you read is opening ([StillList.yours]).
  var _opening = false;

  /// The room it keeps under its last block, so that it doesn't slide down.
  var _room = 0.0;

  /// The room over what it holds, and how far down the screen its view
  /// started ([StillList.starts]), as it was last laid out.
  var _over = 0.0;
  var _started = 0.0;

  /// How tall its view is, as its scroll last stood.
  double get _view => position.hasViewportDimension
      ? position.viewportDimension
      : double.infinity;

  void letGo() {
    _opening = false;
    _cards?.letGo();
  }

  @override
  CardPlace? placeOf(Object card) => switch (_itemOf(card)) {
    _RenderStillItem(:final top?, :final foot?) => (top: top, foot: foot),
    _ => null,
  };

  @override
  Iterable<(Object, CardPlace)> get laidOut sync* {
    for (final item in _items) {
      if (item case _RenderStillItem(:final id, :final top?, :final foot?)) {
        yield (id, (top: top, foot: foot));
      }
    }
  }

  /// No card of a column has a box to write in.
  @override
  PartIn? get written => null;

  @override
  double? downIn(PartIn part) => null;

  @override
  void laysOut() => markNeedsLayout();

  /// It scrolled: the room under its cards goes as they come down to it, and
  /// what you read is another.
  void scrolled() {
    _reading.scrolled();
    _heading = null;
    if (_room > 0 || (_cards?.room ?? 0) > 0) markNeedsLayout();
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
    for (final (what: item, top: _, foot: _, :leaves) in _readIn(
      position.pixels,
    )) {
      if (item.ofWords && leaves) continue;
      if (_placeOf(item)?.contains(at) ?? false) return item;
    }
    return null;
  }

  /// What's read of it with its scroll at [pixels] ([readOf]).
  Iterable<StillPlace<_RenderStillItem>> _readIn(double pixels) {
    StillPlace<_RenderStillItem> placed((_RenderStillItem, Rect) each) => (
      what: each.$1,
      top: each.$2.top,
      foot: each.$2.bottom,
      leaves: each.$1.leaves,
    );
    final words = _words;
    return [
      for (final each in _read)
        ...readOf(
          placed(each),
          [...?words[each.$1]?.map(placed)],
          from: pixels,
          to: pixels + position.viewportDimension,
        ),
    ];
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
      _readIn(pixels),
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
    final cards = _cards;
    if (cards == null) return _layOutRead();
    final pixels = cards.pixels;
    cards.begins(pixels);
    child!.layout(constraints, parentUsesSize: true);
    for (final item in _items) {
      item.top =
          _list.padding.top +
          MatrixUtils.transformPoint(item.getTransformTo(this), Offset.zero).dy;
    }
    final to = cards.settles(pixels, content: child!.size.height);
    size = constraints.constrain(
      Size(child!.size.width, child!.size.height + cards.room),
    );
    if (position.hasPixels && (to - pixels).abs() > precisionErrorTolerance) {
      position.correctBy(to - pixels);
    }
    cards.ends();
  }
}

/// Where a card stands down its list's scroll, as it was last laid out.
typedef CardPlace = ({double top, double foot});

/// A [part] of a [card], by what draws it: the box you write in, or what a press
/// of yours opens something in.
typedef PartIn = ({Object card, RenderObject part});

/// What a list tells [StillCards] of its cards, each by its id.
abstract interface class CardPlaces {
  /// Where [card] stands, as it was last laid out, or, for one a list hasn't
  /// built, as it takes it to stand; null for one it doesn't have.
  CardPlace? placeOf(Object card);

  /// Those it built, where they stand.
  Iterable<(Object, CardPlace)> get laidOut;

  /// The box you write in, with its card, in sight as they were last laid out;
  /// null for none.
  PartIn? get written;

  /// How far down its card [part] was last laid out; null once it's gone.
  double? downIn(PartIn part);

  /// Lays the list out again.
  void laysOut();
}

/// What a still list's cards are, as it's built: [StillList]'s own words.
typedef HeldCards = ({
  Object? open,
  Set<Object> whole,
  bool reads,
  Set<Object> cards,
  Object of,
  EdgeInsets padding,
});

/// Where a card's head and its foot stood in the view before a layout, whether
/// the head was in sight, and how much room the view had under the foot, with
/// that in sight.
typedef _CardStood = ({double? at, double? foot, bool head, double? under});

/// Which of a list's cards stays where it stands in the view as the list is
/// laid out, and where its scroll goes for that (threads.md, *Nothing opens as
/// the pointer passes*; small-r3/p1 A): one piece for the cards of a column
/// ([StillList]) and for those of a list that builds the ones in sight alone
/// ([GlideList.still]; A719), which it knows by their [places] and never asks
/// to be built.
///
/// A list tells it before it's laid out ([begins]), after ([settles]), as often
/// as it takes the scroll to stand where that says, and once it does ([ends]).
final class StillCards {
  StillCards(
    this._held, {
    required this.position,
    required this.coming,
    required this.onOpens,
  }) {
    if (_held.open != null) _opens();
  }

  ScrollPosition position;

  /// Where its scroll stands.
  double get pixels => position.hasPixels ? position.pixels : 0;

  /// How far what doesn't fit of the card that opens has come into sight, and
  /// what starts it.
  final Animation<double> coming;
  final VoidCallback onOpens;

  CardPlaces? places;

  HeldCards _held;
  set held(HeldCards value) {
    final was = _held;
    _held = value;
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
    if (value.padding != was.padding ||
        value.open != was.open ||
        !setEquals(value.whole, was.whole) ||
        value.reads != was.reads ||
        !setEquals(value.cards, was.cards)) {
      places?.laysOut();
    }
  }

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

  /// What a press of yours opens or folds something in, as an earlier message
  /// its line, in its card, while that moves ([StillOpens]).
  PartIn? _pressed;

  /// Whose press that is, the last one's.
  _StillOpensState? _pressedBy;

  /// Whether it moves as any list does, until you open one or scroll it: as
  /// it comes, its cards still reading what they hold and its scroll going
  /// where you left it; as it lists something else; or as the open one
  /// leaves it.
  var _plain = true;

  /// The room it keeps under its cards, so that they don't slide down, and as
  /// it was before this layout.
  double get room => _room;
  var _room = 0.0;
  var _roomed = 0.0;

  /// How tall its view was as it was last laid out.
  double? _viewed;

  /// How much of the open card, whole in sight, its foot is followed to show
  /// as it grows; null for none.
  double? _grows;

  /// The part of a card that stays in the layout under way, what you pressed,
  /// else the box you write in, and how far down its card it stood; null for
  /// neither.
  PartIn? _part;
  var _down = 0.0;

  /// How tall its view is, as its scroll last stood.
  double get _view => position.hasViewportDimension
      ? position.viewportDimension
      : double.infinity;

  CardPlace? _placeOf(Object? card) =>
      card == null ? null : places?.placeOf(card);

  void _opens() {
    // You're in it by a press on a part of it, which stays under your pointer.
    if (_pressed?.card == _held.open) return letGo();
    final top = _placeOf(_held.open)?.top;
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

  /// Whether what stands at [place] shows with the scroll at [pixels], as it
  /// was last laid out.
  bool _inSight(CardPlace? place, double pixels) =>
      place != null &&
      place.foot > pixels &&
      place.top < pixels + (_viewed ?? _view);

  /// Where [card]'s head stood in the view with the scroll at [pixels], as it
  /// was last laid out, and what of it was in sight, which stays in sight:
  /// its head and its foot, both for one that opens, its foot alone for one you
  /// write in, and neither for one you pressed. Its foot by the room under it in
  /// the view, no more than the list's own: a list that builds those in sight
  /// alone is laid out at each step of a scroll, which goes on past it. The foot
  /// is followed for what comes, with the head in sight too, and never for what
  /// you open in it.
  _CardStood _stoodOf(Object? card, double pixels) {
    if (_opening && _part == null) {
      return (
        at: _openedAt,
        foot: null,
        head: true,
        under: _held.padding.bottom,
      );
    }
    final place = _placeOf(card);
    if (place == null) return _nowhere;
    final at = place.top - pixels;
    final under = (_viewed ?? _view) - (place.foot - pixels);
    final part = _part != null;
    final head = !part && at >= _held.padding.top - .5;
    return (
      at: at,
      foot: place.foot - pixels,
      head: head,
      under: under >= -.5 && (part || head) && card != _pressed?.card
          ? math.min(math.max(0, under), _held.padding.bottom)
          : null,
    );
  }

  static const _CardStood _nowhere = (
    at: null,
    foot: null,
    head: false,
    under: null,
  );

  /// The card that stays where it stands with the scroll at [pixels], as
  /// they were last laid out: the one you pressed a part of, else the one whose
  /// box you write in, else the one you're in, in sight or on its way there, or
  /// the one you folded, else the first in sight; none for a list at its top
  /// with none of these.
  Object? _staying(double pixels) {
    if (_part?.card case final stays?) return stays;
    if (_plain) return null;
    final open = _held.open;
    if (_opening || _inSight(_placeOf(open), pixels)) return open;
    if (_inSight(_placeOf(_folded), pixels)) return _folded;
    if (pixels <= 0) return null;
    (Object, CardPlace)? first;
    for (final each in places?.laidOut ?? const <(Object, CardPlace)>[]) {
      final (card, place) = each;
      if (!_held.cards.contains(card) || !_inSight(place, pixels)) continue;
      if (first == null || place.top < first.$2.top) first = each;
    }
    return first?.$1;
  }

  /// The card that stays in the layout under way, where it stood before it,
  /// and the scroll then; and one you folded over it, how far apart the two
  /// stood.
  Object? _stays;
  _CardStood _stood = _nowhere;
  var _from = 0.0;
  ({Object card, _CardStood stood, double apart})? _over;

  /// The card that stays in the layout under way; null for none.
  Object? get stays => _stays;

  /// A layout starts, the scroll at [pixels]: which card stays, by where they
  /// last stood.
  void begins(double pixels) {
    _from = pixels;
    _roomed = _room;
    _part = _pressed ?? (_opening ? null : places?.written);
    _down = switch (_part) {
      final part? => places?.downIn(part) ?? 0,
      null => 0,
    };
    final stays = _stays = _staying(pixels);
    final stood = _stood = _stoodOf(stays, pixels);
    final place = _placeOf(stays);
    // One you folded over the one you're in, whose head stays while it folds
    // though the other rises after it.
    final folded = _folded;
    final foldedAt = _placeOf(folded);
    _over =
        folded != null &&
            foldedAt != null &&
            place != null &&
            folded != stays &&
            _inSight(foldedAt, pixels) &&
            foldedAt.top < place.top
        ? (
            card: folded,
            stood: _stoodOf(folded, pixels),
            apart: place.top - foldedAt.top,
          )
        : null;
    final most = math.max(0.0, _view - _held.padding.vertical);
    _grows = !_opening && place != null && stood.head && stood.under != null
        ? math.min(
            most,
            math.max(
              math.max(place.foot - place.top, most / 2),
              _view - _held.padding.bottom - stood.at!,
            ),
          )
        : null;
  }

  /// The cards laid out, [content] tall in all, the scroll now at [pixels]:
  /// where it goes for the one that stays to stand where it does. Asked again
  /// once it's there, it says so again.
  double settles(double pixels, {required double content}) {
    final padding = _held.padding;
    final view = _view;
    if (_over case final over?) {
      if ((_placeOf(_stays), _placeOf(over.card)) case (
        final place?,
        final folded?,
      ) when place.top - folded.top < over.apart) {
        _stays = over.card;
        _stood = over.stood;
        _over = null;
        _part = null;
      }
    }
    // One that opens may come only now, as a new thread's card.
    _stays ??= _opening ? _held.open : null;
    var to = pixels;
    if (_placeOf(_stays) case (:final top, :final foot)) {
      final stood = _stood;
      // A part of it stays by how much further down its card it is.
      final down = switch (_part) {
        final part? => (places?.downIn(part) ?? _down) - _down,
        null => 0.0,
      };
      var holds = switch (stood.at) {
        final at? => top - at + down,
        null => _from,
      };
      var shows = holds;
      if (stood.under case final under?) {
        final follows = foot + under - view;
        shows = math.max(shows, switch (_grows) {
          final grows? => math.min(
            follows,
            top - (view - padding.bottom - grows),
          ),
          null => follows,
        });
      }
      if (stood.head) {
        shows = math.min(shows, top - padding.top);
      } else if (stood.foot case final down? when _stays == _folded) {
        shows = math.min(shows, math.max(top - padding.top, foot - down));
      }
      // From far off, it goes near at once and glides the rest of the way
      // (motion.md: a landing far down jumps, then glides).
      if (_far) {
        _far = false;
        final way = shows - holds;
        if (way.abs() > Motion.landingGlide) {
          holds = shows - Motion.landingGlide * way.sign;
          _openedAt = top - holds;
          _stood = (
            at: _openedAt,
            foot: null,
            head: stood.head,
            under: stood.under,
          );
        }
      }
      // One that came with its list is held from where it first stands.
      if (_opening && !_fresh && _openedAt == null) {
        _openedAt = top - holds;
        _stood = (
          at: _openedAt,
          foot: null,
          head: stood.head,
          under: stood.under,
        );
      }
      to = math.max(0, holds + (shows - holds) * coming.value);
    }
    // The room the list needs under its cards to stand there: made for the
    // card you opened or folded alone, and only less of it once made.
    final needs = math.max(0.0, to + view - padding.vertical - content);
    final makes =
        _part != null ||
        _stays != null && (_stays == _held.open || _stays == _folded);
    _room = makes ? needs : math.min(_roomed, needs);
    return to;
  }

  /// The layout under way is done, the scroll where [settles] said.
  void ends() {
    _viewed = _view;
    // One that came with its list is laid out once more, as its scroll first
    // goes where you left it.
    if (_fresh) {
      _fresh = false;
      if (_opening) {
        WidgetsBinding.instance.addPostFrameCallback((_) => places?.laysOut());
        return;
      }
    }
    if (coming.value == 1 && !_held.reads) _opening = false;
  }
}

/// What keeps the cards of a list still that builds those in sight alone
/// ([StillCards]), as [StillList] does a column's: [sliver] makes the list, a
/// [GlideList] with [GlideList.still], each of its cards in a [StillItem] of
/// the same, known by its key.
class SliverStillList extends StatefulWidget {
  const SliverStillList({
    super.key,
    required this.open,
    required this.whole,
    this.reads = false,
    required this.cards,
    required this.of,
    this.padding = EdgeInsets.zero,
    required this.sliver,
  });

  /// As [StillList]'s own.
  final Key? open;
  final Set<Key> whole;
  final bool reads;
  final Set<Key> cards;
  final Object of;
  final EdgeInsets padding;

  final Widget Function(StillCards still) sliver;

  @override
  State<SliverStillList> createState() => _SliverStillListState();
}

class _SliverStillListState extends State<SliverStillList>
    with SingleTickerProviderStateMixin, _HearsScroll {
  HeldCards get _held => (
    open: widget.open,
    whole: widget.whole,
    reads: widget.reads,
    cards: widget.cards,
    of: widget.of,
    padding: widget.padding,
  );

  late final _cards = StillCards(
    _held,
    position: _position!,
    coming: _eased,
    onOpens: _opens,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _cards.position = _position!;
  }

  @override
  void didUpdateWidget(SliverStillList oldWidget) {
    super.didUpdateWidget(oldWidget);
    _cards.held = _held;
  }

  @override
  void _letsGo() => _cards.letGo();

  @override
  void _scrolled() {
    if (_cards.room > 0) _cards.places?.laysOut();
  }

  @override
  Widget build(BuildContext context) => widget.sliver(_cards);
}

/// A column in a [StillList.read] whose children glide: told, for the layout
/// it's about to make, which of them stays where it stands in the view, the
/// scroll moving by as much as it does, so that it glides nowhere itself and
/// the others glide from where they were drawn.
abstract interface class StillColumn {
  set held(RenderBox? row);
}

/// A card of a [StillList]'s, [child], known by [id] among its cards; or a
/// block of a [StillList.read]'s, with
/// the room [over] what it holds, which isn't it, and whether it [leaves],
/// folding away. One that's what some words are in, [ofWords], as each of a
/// comment's paragraphs with a picture among them, is read for its block once that
/// starts over the view ([readOf]); in a [StillRow], whose top has gone over it, as
/// any other.
class StillItem extends SingleChildRenderObjectWidget {
  const StillItem({
    super.key,
    required this.id,
    this.over = 0,
    this.leaves = false,
    this.still,
    this.ofWords = false,
    required super.child,
  });

  final Object id;
  final double over;
  final bool leaves;

  final bool ofWords;

  /// What keeps it still in a [SliverStillList]; null in a [StillList], which
  /// it finds around it.
  final StillCards? still;

  @override
  RenderProxyBox createRenderObject(BuildContext context) =>
      _RenderStillItem(id, still, ofWords: ofWords)
        ..over = over
        ..leaves = leaves;

  @override
  void updateRenderObject(BuildContext context, RenderProxyBox renderObject) =>
      (renderObject as _RenderStillItem)
        ..id = id
        ..still = still
        ..over = over
        ..leaves = leaves;
}

/// [child], in the place of what comes later and stands taller, as the line of a
/// picture whose size nobody knows yet (A813): until then, the block it's in isn't
/// the one that stays while another is in sight, so that what you read under it
/// does, and what comes grows up out of the view.
class StillGrows extends SingleChildRenderObjectWidget {
  const StillGrows({super.key, required super.child});

  @override
  RenderProxyBox createRenderObject(BuildContext context) =>
      _RenderStillGrows();
}

class _RenderStillGrows extends RenderProxyBox {
  _RenderStillItem? _block;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    var above = parent;
    while (above != null && above is! _RenderStillItem) {
      above = above.parent;
    }
    _block = (above as _RenderStillItem?)?.._grow.add(this);
  }

  @override
  void detach() {
    _block?._grow.remove(this);
    _block = null;
    super.detach();
  }
}

/// What a press of yours opens or folds in a block you read ([StillItem]), as
/// a thread's earlier message its line: from the press until it has moved, over
/// [moves], that block stays where it stands, and its scroll follows no foot
/// for it, neither a thread's own nor the code's (threads.md, *A long thread,
/// at a glance*; A722), nor a chat's list for the card it's in
/// ([SliverStillList]), which that block stays in by the same rule. In a list
/// that holds what's in sight ([GlideList.holdsSight]), as an issue's, it's the
/// row it's in that stays, or its block of a [StillRow]'s, and its scroll follows
/// no foot either (L772).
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

  /// That block as a part of its card in a [SliverStillList], and what keeps
  /// that still; null in none.
  ({StillCards still, PartIn part})? _card;

  /// The row of a list it's in, where it's in none of its blocks, and the scroll
  /// of that list; null in none.
  RenderStillRow? _row;
  WheelGlidePosition? _position;

  /// Whether a press opened something since this was last built.
  var _pressed = false;

  void _opens() {
    RenderObject? at = context.findRenderObject();
    for (; at != null && at is! StillBlocks; at = at.parent) {
      if (at is! _RenderStillItem || at._holder == null) continue;
      if (at._holder is RenderStillRow) _holdsScroll();
      at._holder!
        .._opened = _item = at
        .._openedBy = this;
      for (RenderObject? over = at._holder; over != null; over = over.parent) {
        if (over case _RenderStillItem(:final _still?, :final id)) {
          final part = (card: id, part: at);
          _still
            .._pressed = part
            .._pressedBy = this;
          _card = (still: _still, part: part);
          break;
        }
      }
      setState(() => _pressed = true);
      return;
    }
    if (at case final RenderStillRow row) _row = row.._opensOver.add(this);
    if (at == null || at is RenderStillRow) _holdsScroll();
    setState(() => _pressed = true);
  }

  void _holdsScroll() {
    if (Scrollable.maybeOf(context)?.position
        case final WheelGlidePosition position) {
      _position = position..opens(this);
    }
  }

  /// The row and the scroll it's in follow what comes again, once no other press
  /// moves anything there.
  void _letsGo(RenderStillRow? row, WheelGlidePosition? position) {
    row?._opensOver.remove(this);
    position?.opened(this);
  }

  void _rests(_RenderStillItem? item, ({StillCards still, PartIn part})? card) {
    if (item?._holder case final holder? when holder._openedBy == this) {
      holder._opened = holder._openedBy = null;
    }
    if (card != null && card.still._pressedBy == this) {
      card.still._pressed = card.still._pressedBy = null;
    }
  }

  AnimationController _moves() =>
      AnimationController(vsync: this)..addStatusListener((status) {
        if (!status.isCompleted) return;
        // Once the frame it came to rest in is laid out.
        final (item, card, row, position) = (_item, _card, _row, _position);
        _item = _card = _row = _position = null;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _rests(item, card);
          _letsGo(row, position);
        });
      });

  @override
  void dispose() {
    // What a press opened may leave before it has moved.
    _rests(_item, _card);
    _letsGo(_row, _position);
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
  _RenderStillItem(this.id, this._still, {this.ofWords = false});

  Object id;
  final bool ofWords;

  StillCards? _still;
  set still(StillCards? value) {
    if (value == _still) return;
    _still = value;
    markNeedsLayout();
  }

  double over = 0;

  bool _leaves = false;
  set leaves(bool value) => _leaves = value;

  /// What in it something taller comes in place of ([StillGrows]).
  final _grow = <_RenderStillGrows>{};

  /// Whether it's not the one that stays: it folds away, or something in it grows.
  bool get leaves => _folds || _grow.isNotEmpty;

  /// Whether it folds away, or, what words are in, the block they're of.
  bool get _folds => _leaves || ofWords && (_within?._folds ?? false);

  /// What holds it among its blocks, the nearest.
  StillBlocks? _holder;

  /// The item of the same list it stands in, and how many stand in it, those that
  /// words are in apart.
  _RenderStillItem? _within;
  var _holds = 0;
  var _wordsIn = 0;

  /// The block it is, or whose words it's in; null for words of none.
  _RenderStillItem? get _block => ofWords ? _within?._block : this;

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
    if (_still != null) return;
    var above = parent;
    while (above != null && above is! StillBlocks) {
      if (above is _RenderStillItem) _within ??= above;
      above = above.parent;
    }
    final holder = above as StillBlocks?;
    if (ofWords && !(holder?._takesWords ?? false)) {
      _within = null;
      return;
    }
    _holder = holder?.._items.add(this);
    ofWords ? _within?._wordsIn++ : _within?._holds++;
  }

  @override
  void detach() {
    _holder?._items.remove(this);
    if (_holder?._opened == this) _holder?._opened = _holder?._openedBy = null;
    _holder = null;
    ofWords ? _within?._wordsIn-- : _within?._holds--;
    _within = null;
    laid = null;
    top = null;
    super.detach();
  }

  @override
  void performLayout() {
    child!.layout(constraints, parentUsesSize: true);
    size = child!.size;
    laid = size;
    _tall = size.height;
  }
}
