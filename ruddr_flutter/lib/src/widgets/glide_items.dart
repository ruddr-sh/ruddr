import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../theme/motion.dart';

/// An edge of what a list builds ([GlideList]): its top or its foot.
enum GlideEdge { top, foot }

/// A child of a list whose children glide ([GlideItems]): the widget the
/// list last gave it, how open it stands, and whether it left the list and
/// folds away where it stood, or glides off past what the list builds.
class GlideItem {
  GlideItem._(this.child);

  /// The child as the list last gave it, keyed.
  Widget child;

  Key get key => child.key!;

  /// Whether [child] is this child of the list, as given again.
  bool _holds(Widget child) => child == this.child || child.key == key;

  /// Whether it left the list, and folds away where it stood.
  bool get leaving => _leaving;
  bool _leaving = false;

  /// Whether it left the list and folded away, kept built, shut where it
  /// stood, for when it comes back ([GlideItems.update]'s `keeps`).
  bool get shut => _shut;
  bool _shut = false;

  /// The edge of what its list builds it glides off past, to a place the
  /// list doesn't build; it stands where it stood until the glide ends.
  GlideEdge? get goingOff => _goingOff;
  GlideEdge? _goingOff;

  /// The edge it came in from, from a place its list didn't build, in the
  /// change that brought it.
  GlideEdge? get cameFrom => _cameFrom;
  GlideEdge? _cameFrom;

  /// Whether it changed place among those that stayed, in the last change,
  /// or took its place in it, having glided off.
  bool get moved => _moved;
  bool _moved = false;

  /// How open it stands, on the one curve: whole while nothing opens or
  /// folds it, and shut once it folded away kept.
  Animation<double> get size =>
      _fold?.size ??
      (_shut ? kAlwaysDismissedAnimation : kAlwaysCompleteAnimation);

  _Fold? _fold;
}

/// One opening or folding, shared by the children that open or fold in
/// the same change. Its [curve] is the one its motion started on, from
/// rest: [Motion.curve] opening, [Motion.reverseCurve] folding, kept
/// through any turn until it rests, as [Motion.curved] keeps it.
class _Fold {
  _Fold(
    TickerProvider vsync, {
    required double from,
    required Duration duration,
    required this.curve,
  }) : controller = AnimationController(
         vsync: vsync,
         value: from,
         duration: duration,
       ) {
    size = CurvedAnimation(parent: controller, curve: curve);
  }

  final AnimationController controller;
  final Curve curve;
  late final CurvedAnimation size;
  final users = <GlideItem>{};

  void dispose() {
    size.dispose();
    controller.dispose();
  }
}

/// The children of a list whose children glide (motion.md, *Lists*), as
/// they come, go and come back: one set of books for [GlideColumn] and
/// [GlideList], so that both move the same way. A new child opens in at
/// its place. One that left stays where it was, after the child it
/// followed, as it folds away, and goes once it has. One that comes back as
/// it folds opens again from where it stands. The children that open or
/// fold in one change share one motion, so that a fold of a hundred rows
/// opening runs one. [changes] counts the changes of their order or number,
/// which the list measures its moves against. One that left and that the
/// list keeps stays once folded away, shut where it stood, built, until it
/// comes back and opens again as it stood, or the list keeps it no more
/// (A181).
///
/// Each change arranges the children from the first that changed place, came
/// or left to the last, and those still on their way from the change before;
/// the others keep where they stand (A464).
///
/// A list that builds only what shows tells it what it [update]s with what
/// it builds and the room it has (GlideList):
/// - One that leaves where the list doesn't build goes at once, as under
///   reduced motion.
/// - One that moves to where the list doesn't build glides off past the
///   edge of what it builds, standing where it stood until the glide ends
///   ([glided]), and one that moves from there glides in from that edge.
/// - New ones open into the room the list has where they arrive: those past
///   it wait, opening with them as the list finds room once they have
///   heights, and come whole once the others have opened; and new ones
///   where the list builds nothing come whole at once.
///
/// A child the list's owner moves to it from a list beside it, or from it
/// to one, in the same group of lists, stands where it stood: it comes
/// whole, and goes at once, one still folding away from a change before too
/// ([update]'s `whole`).
class GlideItems {
  GlideItems({
    required this.vsync,
    required Iterable<Widget> children,
    required this._duration,
    required this.onChanged,
  }) : _items = [for (final child in children) GlideItem._(child)],
       _children = [...children] {
    _kept = [..._items];
  }

  final TickerProvider vsync;

  /// Tells the list's owner that a child finished opening or folding away,
  /// or took its place after a glide, for it to build them again; never
  /// during [update].
  final VoidCallback onChanged;

  /// The children, those folding away or gliding off among them where they
  /// stood: a list of its own at each change, for the list to build from.
  List<GlideItem> get items => _items;
  List<GlideItem> _items;

  /// How many times the children changed order or number.
  int get changes => _changes;
  var _changes = 0;

  Duration _duration;
  final _folds = <_Fold>{};
  var _updating = false;

  /// The children as the list last gave them, their items in that order,
  /// and what the list builds and the room it has, as last told.
  List<Widget> _children;
  late List<GlideItem> _kept;
  Set<Key>? Function() _built = _all;
  bool Function(Key key) _keeps = _never;
  bool Function(Key key) _whole = _never;
  int? Function(Key? after) _room = _anyRoom;
  int? Function(List<Key> opening) _more = _noMore;

  /// The new ones past the room they arrived into, each with the opening
  /// it waits on, and those whose opening ended while it arranged them.
  final _waiting = <GlideItem, _Fold>{};
  final _joining = <GlideItem>{};

  /// Gives every opening and folding the time it takes now ([Motion.of]):
  /// none in a frame that moves nothing, so one that starts in it ends at
  /// once (L191).
  void retime(Duration duration) {
    _duration = duration;
    for (final fold in _folds) {
      fold.controller.duration = duration;
    }
  }

  /// Takes [children], the list's now, each keyed: a new one opens in, one
  /// gone folds away where it was, and one back opens again; [built] gives
  /// those the list builds now, null for all, [room] how many children as
  /// short as its shortest fit where a new one arrives after the child it
  /// names, or at the top for none, and [more] how many more fit past those
  /// [opening] together, by their heights: null for no end, or not known
  /// yet.
  /// [keeps] says which of those that leave stay once folded away, shut
  /// ([GlideItem.shut]); [whole], which come and go moved from or to a list
  /// beside it, where they stand: they come whole, and go at once.
  void update(
    List<Widget> children, {
    Set<Key>? Function() built = _all,
    bool Function(Key key) keeps = _never,
    bool Function(Key key) whole = _never,
    int? Function(Key? after) room = _anyRoom,
    int? Function(List<Key> opening) more = _noMore,
  }) {
    _children = children;
    _built = built;
    _keeps = keeps;
    _whole = whole;
    _room = room;
    _more = more;
    _arrange(hold: true);
  }

  /// The glide ended: those gliding off take their places, past what the
  /// list builds.
  void glided() {
    if (_updating || !_items.any((item) => item._goingOff != null)) return;
    _arrange(hold: false);
    onChanged();
  }

  /// Arranges the children afresh from those last given, [joined] among
  /// them, whole or opening [into] a motion; those whose opening ended as it
  /// did come after.
  void _arrange({
    required bool hold,
    Set<GlideItem> joined = const {},
    _Fold? into,
  }) {
    _updating = true;
    try {
      _arrangeNow(hold: hold, joined: joined, into: into);
    } finally {
      _updating = false;
    }
    if (_joining.isNotEmpty) {
      final joining = {..._joining};
      _joining.clear();
      _arrange(hold: hold, joined: joining);
    }
  }

  void _arrangeNow({
    required bool hold,
    required Set<GlideItem> joined,
    required _Fold? into,
  }) {
    final before = _kept;
    final children = _children;
    late final building = _built();
    bool builds(GlideItem item) => building?.contains(item.key) ?? true;
    // One kept shut that the list builds no more is gone: it comes back as
    // a new one does.
    final old = [
      for (final item in _items)
        if (!item._shut || builds(item)) item,
    ];

    // The children before the first that changed and after the last have the
    // items they had; those between are looked up among those that changed
    // and those that left and still stand.
    final most = math.min(before.length, children.length);
    var head = 0;
    while (head < most && before[head]._holds(children[head])) {
      head++;
    }
    var tail = 0;
    while (tail < most - head &&
        before[before.length - 1 - tail]._holds(
          children[children.length - 1 - tail],
        )) {
      tail++;
    }
    final byKey = {
      for (final item in before.getRange(head, before.length - tail))
        item.key: item,
      for (final item in old)
        if (item._leaving || item._goingOff != null) item.key: item,
    };
    final arriving = <GlideItem>{};
    final back = <GlideItem>{};
    GlideItem itemOf(Widget child) {
      if (byKey[child.key] case final item?) {
        if (item._leaving) {
          item
            .._leaving = false
            .._shut = false;
          back.add(item);
        }
        return item;
      }
      final item = GlideItem._(child);
      // One moved in from a list beside it stands whole where it came.
      if (!_whole(child.key!)) arriving.add(item);
      return item;
    }

    final kept = [
      ...before.getRange(0, head),
      for (final child in children.getRange(head, children.length - tail))
        itemOf(child),
      ...before.getRange(before.length - tail, before.length),
    ];
    for (var index = 0; index < kept.length; index++) {
      kept[index]
        ..child = children[index]
        .._cameFrom = null
        .._moved = false;
    }
    _kept = kept;

    final (:first, :last, :lastBefore, :top, :foot) = _changed(
      before,
      kept,
      old,
    );
    final stood = old.sublist(top, foot);
    final arranged = kept.sublist(first, last);
    final among = arranged.toSet();
    final was = before.sublist(first, lastBefore);
    for (final item in was) {
      if (!among.contains(item)) _waiting.remove(item);
    }

    // Moves past what the list builds: one that moved where the list
    // doesn't build glides off past the edge it goes by, and one that
    // moved from there glides in from the edge it comes by. One moved when
    // both its neighbours changed.
    final wasGoingOff = {for (final item in stood) item: item._goingOff};
    final moved = _moved(was, arranged);
    for (final item in arranged) {
      item
        .._goingOff = null
        .._moved = wasGoingOff[item] != null || moved.contains(item);
    }
    if (_duration > Duration.zero) {
      bool built(GlideItem item) => !arriving.contains(item) && builds(item);
      // Whether the first on the [step] side of [index] that was there
      // before is built: new ones beside it stand where it does.
      bool builtBeside(int index, int step) {
        for (var at = index + step; at >= 0 && at < kept.length; at += step) {
          if (!arriving.contains(kept[at])) return built(kept[at]);
        }
        return false;
      }

      // The first and the last the list builds, and the first it built.
      late final firstBuilt = kept.indexWhere(built);
      late final lastBuilt = kept.lastIndexWhere(built);
      late final builtFrom = before.indexWhere(builds);
      for (var index = first; index < last; index++) {
        final item = kept[index];
        if (!moved.contains(item) || back.contains(item)) continue;
        if (_waiting.containsKey(item) || joined.contains(item)) continue;
        final near = builtBeside(index, -1) || builtBeside(index, 1);
        if (built(item) && !near && hold) {
          if (firstBuilt == lastBuilt) continue;
          item._goingOff = index == firstBuilt ? GlideEdge.top : GlideEdge.foot;
        } else if (!built(item) && near && builtFrom >= 0) {
          item._cameFrom = before.indexOf(item) < builtFrom
              ? GlideEdge.top
              : GlideEdge.foot;
        }
      }
    }

    // New ones open into the room where they arrive; those past it wait,
    // and those where the list builds nothing come whole.
    final opening = <GlideItem>[];
    final waiting = <GlideItem>{};
    for (var index = first; index < last;) {
      if (!arriving.contains(kept[index])) {
        index++;
        continue;
      }
      final start = index;
      while (index < last && arriving.contains(kept[index])) {
        index++;
      }
      final run = kept.sublist(start, index);
      final fits = _duration > Duration.zero
          ? _room(start == 0 ? null : kept[start - 1].key) ?? run.length
          : run.length;
      if (fits == 0) continue;
      opening.addAll(run.take(fits));
      waiting.addAll(run.skip(fits));
    }

    // What left folds away where it was, after the child it followed; one
    // the list doesn't build goes at once. One gliding off stands where it
    // stood, after the same.
    final stays = {
      for (final item in arranged)
        if (item._goingOff == null &&
            !_waiting.containsKey(item) &&
            !waiting.contains(item))
          item,
    };
    final following = <GlideItem?, List<GlideItem>>{};
    final leaving = <GlideItem>[];
    GlideItem? after;
    for (final item in stood) {
      if (stays.contains(item)) {
        after = item;
        continue;
      }
      if (item._goingOff == null && among.contains(item)) continue;
      // One shut stays where it stood while it's kept.
      if (item._shut) {
        if (_keeps(item.key)) (following[after] ??= []).add(item);
        continue;
      }
      if (item._goingOff == null &&
          (_whole(item.key) || (!item._leaving && !builds(item)))) {
        _detach(item);
        continue;
      }
      (following[after] ??= []).add(item);
      if (item._goingOff == null && !item._leaving) leaving.add(item);
    }
    final stand = [
      ...?following[null],
      for (final item in arranged)
        if (stays.contains(item)) ...[item, ...?following[item]],
    ];
    if (!listEquals(stood, stand) ||
        leaving.isNotEmpty ||
        back.isNotEmpty ||
        arranged.any((item) => item._goingOff != wasGoingOff[item])) {
      _changes++;
    }
    _items = [
      ...old.getRange(0, top),
      ...stand,
      ...old.getRange(foot, old.length),
    ];
    _move([...opening, ...back], open: true);
    if (into != null && _folds.contains(into)) {
      for (final item in joined) {
        if (item._fold != null || !stays.contains(item)) continue;
        item._fold = into;
        into.users.add(item);
      }
    }
    if (opening.firstOrNull?._fold case final fold? when waiting.isNotEmpty) {
      for (final item in waiting) {
        _waiting[item] = fold;
      }
      fold.controller.addListener(() => _topUp(fold));
    }
    for (final item in leaving) {
      item._leaving = true;
    }
    _move(leaving, open: false);
  }

  /// What a change from the children [before] to those [kept] arranges, from
  /// the first that changed place, came, left or wasn't in its place yet to
  /// the last: from [first] to [last] of [kept], from [first] to
  /// [lastBefore] of [before], and from [top] to [foot] of [items], those
  /// that stood. The rest stand there as they stood, those that left among
  /// them.
  ({int first, int last, int lastBefore, int top, int foot}) _changed(
    List<GlideItem> before,
    List<GlideItem> kept,
    List<GlideItem> items,
  ) {
    var first = 0;
    var top = 0;
    while (first < math.min(before.length, kept.length)) {
      final item = kept[first];
      if (item != before[first] || item._goingOff != null) break;
      // One that waits to open stands nowhere yet.
      if (!_waiting.containsKey(item)) {
        var at = top;
        while (at < items.length && _staysGone(items[at])) {
          at++;
        }
        if (at == items.length || items[at] != item) break;
        top = at + 1;
      }
      first++;
    }
    var last = kept.length;
    var lastBefore = before.length;
    var foot = items.length;
    while (last > first && lastBefore > first) {
      final item = kept[last - 1];
      if (item != before[lastBefore - 1] || item._goingOff != null) break;
      if (!_waiting.containsKey(item)) {
        var at = foot - 1;
        while (at >= top && _staysGone(items[at])) {
          at--;
        }
        if (at < top || items[at] != item) break;
        foot = at;
      }
      last--;
      lastBefore--;
    }
    return (
      first: first,
      last: last,
      lastBefore: lastBefore,
      top: top,
      foot: foot,
    );
  }

  /// Whether [item] left the list and stays where it stood, after the child
  /// it followed: folding away, but one that goes at once now, or shut and
  /// kept.
  bool _staysGone(GlideItem item) =>
      item._leaving && (item._shut ? _keeps(item.key) : !_whole(item.key));

  /// Lets more of those waiting on [fold] open with it, as many as the list
  /// finds room for past those opening with it, once they have heights.
  void _topUp(_Fold fold) {
    if (_updating || !_folds.contains(fold)) return;
    final waiting = [
      for (final MapEntry(key: item, value: waitedOn) in _waiting.entries)
        if (waitedOn == fold) item,
    ];
    if (waiting.isEmpty) return;
    final more = _more([
      for (final item in _items)
        if (item._fold == fold && !item._leaving) item.key,
    ]);
    if (more == null || more <= 0) return;
    final joined = waiting.take(more).toSet();
    _waiting.removeWhere((item, _) => joined.contains(item));
    _arrange(hold: true, joined: joined, into: fold);
    onChanged();
  }

  /// Those of [now] whose neighbours both changed since [before], among
  /// those in both.
  static Set<GlideItem> _moved(List<GlideItem> before, List<GlideItem> now) {
    final both = before.toSet().intersection(now.toSet());
    final was = before.where(both.contains).toList();
    final order = now.where(both.contains).toList();
    final wasAt = {for (final (index, item) in was.indexed) item: index};
    GlideItem? at(List<GlideItem> list, int index) =>
        index >= 0 && index < list.length ? list[index] : null;
    return {
      for (final (index, item) in order.indexed)
        if (at(was, wasAt[item]! - 1) != at(order, index - 1) &&
            at(was, wasAt[item]! + 1) != at(order, index + 1))
          item,
    };
  }

  /// Opens [items], or folds them away: those standing whole or shut
  /// together, in one motion, and each partway open from where it stands,
  /// on the curve it was on.
  void _move(List<GlideItem> items, {required bool open}) {
    final still = <GlideItem>[];
    for (final item in items) {
      final fold = item._fold;
      if (fold == null) {
        still.add(item);
        continue;
      }
      final (from, curve) = (fold.controller.value, fold.curve);
      _detach(item);
      _run(_Fold(vsync, from: from, duration: _duration, curve: curve), [
        item,
      ], open: open);
    }
    if (still.isNotEmpty) {
      _run(
        _Fold(
          vsync,
          from: open ? 0 : 1,
          duration: _duration,
          curve: open ? Motion.curve : Motion.reverseCurve,
        ),
        still,
        open: open,
      );
    }
  }

  void _run(_Fold fold, List<GlideItem> items, {required bool open}) {
    for (final item in items) {
      item._fold = fold;
      fold.users.add(item);
    }
    _folds.add(fold);
    fold.controller.addStatusListener((status) {
      if (status.isCompleted && open) _ended(fold);
      if (status.isDismissed && !open) _ended(fold);
    });
    if (open) {
      fold.controller.forward();
    } else {
      fold.controller.reverse();
    }
    // Under reduced motion it ended as it started, its listener hearing
    // nothing for one that stood where it ends.
    if (_folds.contains(fold) &&
        (open ? fold.controller.isCompleted : fold.controller.isDismissed)) {
      _ended(fold);
    }
  }

  /// [fold] is done: those it opened stand whole, those it folded away go,
  /// and those waiting on it come, whole.
  void _ended(_Fold fold) {
    if (!_folds.remove(fold)) return;
    final gone = <GlideItem>{};
    for (final item in fold.users) {
      if (item._fold != fold) continue;
      item._fold = null;
      if (item._leaving && _keeps(item.key)) {
        item._shut = true;
      } else if (item._leaving) {
        gone.add(item);
      }
    }
    if (gone.isNotEmpty) {
      _items = [
        for (final item in _items)
          if (!gone.contains(item)) item,
      ];
    }
    fold.users.clear();
    // Its animations go after the frame, as what draws it may still hear
    // from them until then.
    WidgetsBinding.instance.addPostFrameCallback((_) => fold.dispose());
    _release(fold);
    if (!_updating) onChanged();
  }

  /// Those waiting on [fold], which ended or went, come: at once, or once
  /// what's arranging them ends.
  void _release(_Fold fold) {
    final joined = {
      for (final MapEntry(key: item, value: waitedOn) in _waiting.entries)
        if (waitedOn == fold) item,
    };
    if (joined.isEmpty) return;
    _waiting.removeWhere((item, _) => joined.contains(item));
    if (_updating) {
      _joining.addAll(joined);
    } else {
      _arrange(hold: true, joined: joined);
    }
  }

  /// Takes [item] out of the motion it shares, which goes once none is in
  /// it.
  void _detach(GlideItem item) {
    final fold = item._fold;
    if (fold == null) return;
    item._fold = null;
    fold.users.remove(item);
    if (fold.users.isEmpty && _folds.remove(fold)) {
      WidgetsBinding.instance.addPostFrameCallback((_) => fold.dispose());
      _release(fold);
    }
  }

  void dispose() {
    for (final fold in _folds) {
      fold.dispose();
    }
    _folds.clear();
  }

  static Set<Key>? _all() => null;
  static bool _never(Key key) => false;
  static int? _anyRoom(Key? after) => null;
  static int? _noMore(List<Key> opening) => null;
}

/// How a child glides to its place, on its list's glide
/// ([GlideMotion.gliding]): from where it was drawn as the list last changed,
/// so far from its place, which it was given then.
extension GlideWay on Animation<double> {
  /// How far from its place one that started [from] it is drawn now.
  Offset leftOf(Offset from) => from * (1 - value);

  /// How far from its place [now] one that had its place at [was] starts, to
  /// glide on from where it's drawn: there, or on its way there from [from].
  Offset turned(Offset from, {required Offset was, required Offset now}) =>
      was + leftOf(from) - now;
}

/// The motion of a list whose children glide, shared by [GlideColumn],
/// [GlideList] and a team's avatars: its children's books ([GlideItems]), the
/// glide that takes those that change place from where they were drawn, and
/// the selection that glides from child to child, fading in from none and out
/// to none.
class GlideMotion {
  GlideMotion({
    required TickerProvider vsync,
    required List<Widget> children,
    required Key? selected,
    required this.onChanged,
  }) : items = GlideItems(
         vsync: vsync,
         children: children,
         duration: Duration.zero,
         onChanged: onChanged,
       ),
       _glide = AnimationController(vsync: vsync),
       _select = AnimationController(vsync: vsync, value: 1),
       _shown = AnimationController(
         vsync: vsync,
         value: selected == null ? 0 : 1,
       ),
       _selected = selected {
    _gliding = Motion.curved(_glide);
    _selecting = Motion.curved(_select);
    _showing = Motion.curved(_shown);
    // Those gliding off take their places once it ends.
    _glide.addStatusListener((status) {
      if (status.isCompleted) items.glided();
    });
    _shown.addStatusListener((status) {
      if (status.isDismissed) {
        _selected = null;
        onChanged();
      }
    });
  }

  /// Its children as they come and go.
  final GlideItems items;

  /// Tells the list's owner to build it again.
  final VoidCallback onChanged;

  final AnimationController _glide;
  final AnimationController _select;
  final AnimationController _shown;
  late final CurvedAnimation _gliding;
  late final CurvedAnimation _selecting;
  late final CurvedAnimation _showing;

  /// How far those that change place have come from where they were drawn.
  Animation<double> get gliding => _gliding;

  /// How far the selection has come from where it was drawn.
  Animation<double> get selecting => _selecting;

  /// How much the selection shows.
  Animation<double> get showing => _showing;

  /// The child the selection is drawn under, kept while it fades out.
  Key? get selected => _selected;
  Key? _selected;

  /// Where the selection was drawn when it last moved on, as the list
  /// measures it.
  Rect? get selectedFrom => _selectedFrom;
  Rect? _selectedFrom;

  /// Gives each of its motions the time it takes now: none in a frame that
  /// moves nothing, so one that starts in it ends at once (L191).
  void retime(Duration duration) {
    for (final controller in [_glide, _select, _shown]) {
      controller.duration = duration;
    }
    items.retime(duration);
  }

  /// Starts the glide from where the children were drawn.
  void glideFromHere() => _glide.forward(from: 0);

  /// Moves the selection on to the child [key] names, or away for none,
  /// from where it's drawn now, [from].
  void select(Key? key, {required Rect? from}) {
    _selectedFrom = _shown.value > 0 ? from : null;
    if (key != null) {
      _selected = key;
      _select.forward(from: 0);
      _shown.forward();
    } else {
      _shown.reverse();
      if (_shown.isDismissed) _selected = null;
    }
  }

  void dispose() {
    items.dispose();
    _gliding.dispose();
    _glide.dispose();
    _selecting.dispose();
    _select.dispose();
    _showing.dispose();
    _shown.dispose();
  }
}
