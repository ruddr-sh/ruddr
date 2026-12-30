import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart' show TextField;
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:positioned_sliver_list/positioned_sliver_list.dart'
    show ListController;

import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import 'leaving.dart';
import 'lent_keys.dart';
import 'menu_keys.dart';
import 'touch_target.dart';
import 'wheel_glide.dart' show KeptInSight;

/// Tab in the window (navigation.md, *Tab reaches every button*; A681): it
/// goes through what can be pressed, in the order it's read, and Shift+Tab
/// back; Enter and Space press the one it's on, which is ringed.
///
/// - **What it stops at is what a screen reader can press,** read from the
///   same widgets as Tab is pressed, and the boxes you write in. So a control
///   builds nothing for it, and says nothing of it.
/// - **What it stops at has the focus,** by a node made as the keyboard gets
///   there and gone once it has left: the keys bound around it go on working,
///   and its own come before theirs. A click rings nothing.
/// - **A list is one stop** ([KeyList]), its rows by the arrows.
/// - **What opened over the window holds Tab** ([LentKeys.tab]), and a menu
///   closes by it ([MenuKeys]).
class KeyStops extends StatefulWidget {
  const KeyStops({super.key, required this.child});

  final Widget child;

  @override
  State<KeyStops> createState() => _KeyStopsState();
}

/// A list in [child], or a sliver of one, that is one stop of Tab's: it comes
/// on the row that's chosen, else on the first in sight, and ↑, ↓, Home and End
/// go through its rows.
class KeyList extends StatelessWidget {
  const KeyList({
    super.key,
    required ListController this.controller,
    required this.count,
    this.chosenAt,
    required this.child,
  }) : pieces = false,
       on = true;

  /// One that builds all its rows, as a column. It's a list only while it's
  /// [on].
  const KeyList.whole({super.key, this.on = true, required this.child})
    : pieces = false,
      controller = null,
      count = 0,
      chosenAt = null;

  /// One whose rows are its children whole, whether they can be pressed or
  /// not, as a thread's messages, which Tab comes on at the newest
  /// ([chosenAt]). Enter presses the one thing a row holds.
  const KeyList.pieces({
    super.key,
    required ListController this.controller,
    required this.count,
    required int Function() this.chosenAt,
    required this.child,
  }) : pieces = true,
       on = true;

  /// Where its rows stand, those it hasn't built too; none for one that builds
  /// them all.
  final ListController? controller;

  /// How many children it has, built or not.
  final int count;

  /// Which child Tab comes on, asked as it does, built or not: the one chosen,
  /// -1 for none. A row it builds may say it's chosen by itself.
  final int Function()? chosenAt;
  final bool pieces;
  final bool on;
  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}

/// A part of the window read whole before what stands beside it, as the rail.
/// What scrolls is one by itself.
class KeyArea extends StatelessWidget {
  const KeyArea({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}

/// What takes the keys itself once they're in it: code, whose [focus] has them
/// as Tab gets there; or a terminal, ringed, which Enter goes in by [onEnter].
class TakesKeys extends StatelessWidget {
  const TakesKeys({
    super.key,
    required FocusNode this.focus,
    required this.child,
  }) : onEnter = null;

  const TakesKeys.byEnter({
    super.key,
    required VoidCallback this.onEnter,
    required this.child,
  }) : focus = null;

  final FocusNode? focus;
  final VoidCallback? onEnter;
  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}

/// A view's code, whose keys [onKeyEvent] hears while [focusNode] has them,
/// as Tab gets there or a click in it ([TakesKeys]).
class KeysTaken extends StatelessWidget {
  const KeysTaken({
    super.key,
    required this.focusNode,
    required this.onKeyEvent,
    required this.child,
  });

  final FocusNode focusNode;
  final FocusOnKeyEventCallback onKeyEvent;
  final Widget child;

  @override
  Widget build(BuildContext context) => TakesKeys(
    focus: focusNode,
    child: Focus(focusNode: focusNode, onKeyEvent: onKeyEvent, child: child),
  );
}

/// Over [child], where a click closes or lets go of what stands over it, which
/// Escape does with the keyboard: Tab doesn't stop there.
class NoKeyStop extends StatelessWidget {
  const NoKeyStop({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}

/// The state of what is pressed, as a `Control`'s, which Tab stops at whole.
abstract interface class KeyPressed {
  /// What a press does; null while it can't be pressed, or doesn't show.
  VoidCallback? get keyPress;

  /// Whether it's the one chosen of its list.
  bool get keyChosen;

  /// Whether it's out of sight, as what only a hover shows: neither it nor
  /// what it draws can be reached.
  bool get keyHidden;

  /// The keyboard came on it, or left it.
  void keyReached({required bool reached});
}

/// What Tab stops at, or a part that holds some.
sealed class _Item {
  Rect get rect;
}

final class _Stop extends _Item {
  _Stop(
    this.element,
    this.box,
    this.rect, {
    this.press,
    this.chosen = false,
    this.link,
  });

  final Element element;
  final RenderBox box;

  /// Which link it is of the words [box] draws; null for what isn't one.
  final int? link;

  /// Which of its list's children it's in; null where the list builds all.
  int? row;

  /// Where it stands in the window.
  @override
  final Rect rect;

  final VoidCallback? press;
  final bool chosen;

  /// Of a box you write in, or code: what has the focus there.
  FocusNode? field;

  /// What a [KeyList.pieces]' row holds.
  _Part? holds;

  /// The part it's in.
  late final _Part part;
}

final class _Part extends _Item {
  _Part({this.element, this.list, this.view, this.around, this.room});

  final Element? element;
  final KeyList? list;

  /// The part it's in.
  final _Part? around;

  /// Of a list, the children it has built, and the one being read.
  final built = <int>{};
  int? _reading;

  /// The list it's in, or is.
  _Part? get inList => list == null ? around?.inList : this;

  /// What it scrolls in: its own view's, or that of the part around it.
  final RenderBox? view;

  /// Where it stands, whatever it holds; none for what stands only where what
  /// it holds does.
  Rect? room;
  final items = <_Item>[];

  /// Whether it's a list none of whose children is built, though it has some.
  bool get _unbuilt => built.isEmpty && (list?.count ?? 0) > 0;

  @override
  Rect get rect =>
      room ??
      items
          .map((item) => item.rect)
          .reduce((one, other) => one.expandToInclude(other));

  void add(_Item item) {
    if (item is _Stop) {
      item
        ..part = this
        ..row = inList?._reading;
    }
    items.add(item);
  }

  /// Its items as they're read, the lists whole and the other parts by theirs.
  Iterable<_Item> get read sync* {
    for (final item in _asRead(items)) {
      switch (item) {
        case _Part(list: null):
          yield* item.read;
        case _:
          yield item;
      }
    }
  }

  /// The stops of it, as they're read.
  Iterable<_Stop> get stops => read.whereType<_Stop>();

  /// [items] line by line from the top, and each from its start: a line holds
  /// what has its middle beside the item that stands highest.
  static Iterable<_Item> _asRead(List<_Item> items) sync* {
    final left = [
      for (final item in items)
        if (item is! _Part || item.items.isNotEmpty || item._unbuilt)
          (item, item.rect),
    ];
    while (left.isNotEmpty) {
      final (_, top) = left.reduce(
        (one, other) => other.$2.top < one.$2.top ? other : one,
      );
      final next = left
          .where((each) {
            final middle = each.$2.center.dy;
            return each.$2 == top || middle >= top.top && middle <= top.bottom;
          })
          .reduce((one, other) => other.$2.left < one.$2.left ? other : one);
      left.remove(next);
      yield next.$1;
    }
  }
}

/// Reads what [Element]s hold that Tab stops at.
abstract final class _Reading {
  /// What [root] holds.
  static _Part of(Element root) {
    final part = _Part(element: root);
    _read(root, part, null);
    return part;
  }

  static void _within(Element element, _Part into, _Stop? over) =>
      element.visitChildren((child) => _read(child, into, over));

  static void _read(Element element, _Part into, _Stop? over) {
    final widget = element.widget;
    switch (widget) {
      case Offstage(offstage: true) ||
          ExcludeFocus(excluding: true) ||
          ExcludeSemantics(excluding: true) ||
          IgnorePointer(ignoring: true) ||
          AbsorbPointer(absorbing: true) ||
          Leaving(leaves: true) ||
          NoKeyStop():
        return;
      case InheritedNotifier<FocusNode>(:final notifier?)
          when !notifier.descendantsAreFocusable:
        return;
      case final KeyList list when list.on:
        final rows = _Part(
          element: element,
          list: list,
          view: into.view,
          around: into,
        );
        _within(element, rows, null);
        if (rows.items.isEmpty) {
          final sliver = element.renderObject;
          if (sliver is! RenderSliver || !sliver.attached) return;
          final at = MatrixUtils.transformPoint(
            sliver.getTransformTo(null),
            Offset.zero,
          );
          rows.room = at & Size.zero;
        }
        return into.add(rows);
      case KeyArea():
        final box = _boxOf(element);
        if (box == null) return;
        final area = _Part(
          element: element,
          view: into.view,
          around: into,
          room: _rectOf(box),
        );
        into.add(area);
        return _within(element, area, null);
      case Scrollable():
        final box = _boxOf(element);
        if (box == null) return;
        final view = _Part(
          element: element,
          view: box,
          around: into,
          room: _rectOf(box),
        );
        into.add(view);
        return _within(element, view, over);
      case TextField() || EditableText():
        return _field(element, into);
      case TakesKeys(:final focus?):
        final stop = _stopOf(element);
        if (stop != null && focus.canRequestFocus) {
          into.add(stop..field = focus);
        }
        return _within(element, into, null);
      case TakesKeys(:final onEnter):
        final stop = _stopOf(element, press: onEnter);
        if (stop != null) into.add(stop);
        return;
    }
    if (into.list case final list?) {
      if (_rowOf(element) case final row?) {
        into
          ..built.add(row)
          .._reading = row;
        if (list.pieces) return _piece(element, into);
      }
    }
    if (_hides(element)) return;
    if (widget is RichText) _links(element, widget.text, into);
    final stop = _pressedAt(element, over);
    if (stop != null && !stop.box.size.isEmpty) into.add(stop);
    if (widget is Semantics && widget.excludeSemantics) return;
    // What a list's row holds is the row's own, which the arrows pass.
    if (stop != null && into.inList != null) return;
    _within(element, into, stop ?? over);
  }

  /// Which of a list's children [element] is, as the list lays them out; null
  /// for what isn't one.
  static int? _rowOf(Element element) =>
      switch (element.renderObject?.parentData) {
        SliverMultiBoxAdaptorParentData(:final index?) => index,
        _ => null,
      };

  static bool _hides(Element element) => switch (element) {
    StatefulElement(state: final KeyPressed pressed) => pressed.keyHidden,
    _ => false,
  };

  /// The links in [text], which [element] draws.
  static void _links(Element element, InlineSpan text, _Part into) {
    final box = element.renderObject;
    if (box is! RenderParagraph || !box.attached || !box.hasSize) return;
    for (final (at, link) in linksOf(text).indexed) {
      final lines = linesOf(box, link);
      if (lines.isEmpty) continue;
      into.add(
        _Stop(
          element,
          box,
          MatrixUtils.transformRect(box.getTransformTo(null), lines.first),
          press: link.press,
          link: at,
        ),
      );
    }
  }

  /// The words of each link of [text].
  static List<String> linkWordsOf(InlineSpan text) {
    final words = text.toPlainText(includeSemanticsLabels: false);
    return [
      for (final (:from, :to, press: _) in linksOf(text))
        words.substring(from, to),
    ];
  }

  /// Each link of [text]: from where to where it runs, and what a tap on it
  /// does. One drawn in several ways, as with a word in bold, is one.
  static List<({int from, int to, VoidCallback press})> linksOf(
    InlineSpan text,
  ) {
    final links = <({int from, int to, VoidCallback press})>[];
    GestureRecognizer? last;
    var at = 0;
    text.visitChildren((span) {
      final from = at;
      at += span is TextSpan ? span.text?.length ?? 0 : 1;
      final tap = span is TextSpan ? span.recognizer : null;
      if (tap case TapGestureRecognizer(:final onTap?)) {
        links.add((
          from: identical(tap, last) ? links.removeLast().from : from,
          to: at,
          press: onTap,
        ));
      }
      last = tap;
      return true;
    });
    return links;
  }

  /// Where [link] stands in [box], line by line.
  static List<Rect> linesOf(
    RenderParagraph box,
    ({int from, int to, VoidCallback press}) link,
  ) {
    final lines = <Rect>[];
    for (final part in box.getBoxesForSelection(
      TextSelection(baseOffset: link.from, extentOffset: link.to),
    )) {
      final rect = part.toRect();
      if (lines.isNotEmpty &&
          rect.center.dy > lines.last.top &&
          rect.center.dy < lines.last.bottom) {
        lines.last = lines.last.expandToInclude(rect);
      } else {
        lines.add(rect);
      }
    }
    return lines;
  }

  static void _piece(Element element, _Part into) {
    final row = _stopOf(element);
    if (row == null || row.box.size.isEmpty) return;
    final holds = _Part(element: element, view: into.view);
    _within(element, holds, null);
    into.add(row..holds = holds);
  }

  static void _field(Element element, _Part into) {
    EditableText? field;
    void find(Element at) {
      if (field != null) return;
      if (at.widget case final EditableText found) {
        field = found;
      } else {
        at.visitChildren(find);
      }
    }

    find(element);
    final node = field?.focusNode;
    if (node == null || !node.canRequestFocus) return;
    final stop = _stopOf(element);
    if (stop != null) into.add(stop..field = node);
  }

  /// What a press at [element] itself does, unless it's what [over], around
  /// it, does already.
  static _Stop? _pressedAt(Element element, _Stop? over) {
    final press = pressOf(element);
    if (press == null || identical(press.$1, over?.press)) return null;
    final stop = _stopOf(element, press: press.$1, chosen: press.$2);
    return stop?.rect == over?.rect ? null : stop;
  }

  /// What a press at [element] does, as its widget stands now, and whether it's
  /// the one chosen; null for none, or none that a screen reader hears of.
  static (VoidCallback, bool)? pressOf(Element element, {int? link}) {
    if (link != null) {
      final words = element.widget;
      if (words is! RichText) return null;
      final at = linksOf(words.text).elementAtOrNull(link);
      return at == null ? null : (at.press, false);
    }
    if (element case StatefulElement(state: final KeyPressed pressed)) {
      final press = pressed.keyPress;
      return press == null || pressed.keyHidden
          ? null
          : (press, pressed.keyChosen);
    }
    switch (element.widget) {
      case GestureDetector(:final onTap?, excludeFromSemantics: false):
        return (onTap, false);
      case Semantics(:final properties)
          when properties.onTap != null && properties.enabled != false:
        return (properties.onTap!, properties.selected ?? false);
      case TakesKeys(:final onEnter?):
        return (onEnter, false);
    }
    return null;
  }

  static _Stop? _stopOf(
    Element element, {
    VoidCallback? press,
    bool chosen = false,
  }) {
    final box = _boxOf(element);
    if (box == null) return null;
    return _Stop(element, box, _rectOf(box), press: press, chosen: chosen);
  }

  static RenderBox? _boxOf(Element element) => switch (element.renderObject) {
    final RenderBox box when box.attached && box.hasSize => box,
    _ => null,
  };

  static Rect _rectOf(RenderBox box) => MatrixUtils.transformRect(
    box.getTransformTo(null),
    Offset.zero & box.size,
  );
}

/// Where the keyboard is, or was, as something that opened from there has its
/// keys: [node] has them at [element].
class _Reached {
  _Reached(_Stop stop, this.node)
    : element = stop.element,
      link = stop.link,
      _links = switch (stop.element.widget) {
        RichText(:final text) when stop.link != null => _Reading.linkWordsOf(
          text,
        ),
        _ => const [],
      },
      row = stop.row,
      list = stop.part.inList?.element,
      view = stop.part.view;

  final Element element;
  final FocusNode node;

  /// Which link of [element]'s words it is, and which of its list's children
  /// it's in ([_Stop]).
  final int? link;
  final int? row;

  /// The words of each of those links as the keyboard came.
  final List<String> _links;

  /// Whether the link it's on is the one the keyboard came on: the words may
  /// have been drawn anew since, with more links after those there were, but
  /// none of those changed or gone.
  bool get holds {
    if (link == null) return true;
    if (!stands) return false;
    final now = switch (element.widget) {
      RichText(:final text) => _Reading.linkWordsOf(text),
      _ => const <String>[],
    };
    return now.length >= _links.length &&
        listEquals(now.sublist(0, _links.length), _links);
  }

  /// The [KeyList] whose row it is.
  final Element? list;

  /// What it scrolls in.
  final RenderBox? view;

  bool get stands => element.mounted;

  RenderBox? get box => stands ? element.renderObject as RenderBox? : null;

  bool isAt(_Stop stop) =>
      identical(element, stop.element) && link == stop.link;

  /// Where it stands in [box]: a link, line by line.
  List<Rect> get places {
    final box = this.box;
    if (box == null || !box.hasSize) return const [];
    final link = this.link;
    if (link == null) return [Offset.zero & box.size];
    if (!holds) return const [];
    final at = switch (element.widget) {
      RichText(:final text) => _Reading.linksOf(text).elementAtOrNull(link),
      _ => null,
    };
    return at == null || box is! RenderParagraph
        ? const []
        : _Reading.linesOf(box, at);
  }
}

class _KeyStopsState extends State<KeyStops>
    with SingleTickerProviderStateMixin {
  final _focus = FocusManager.instance;
  final _ring = GlobalKey();

  /// Where the keyboard is, and where it was, which goes on being its place as
  /// long as what opened from there may give it the keys back.
  final _reached = <FocusNode, _Reached>{};
  _Reached? _on;

  /// Where the ring was, as it fades out there.
  _Reached? _from;
  late final AnimationController _came;

  var _following = false;

  /// The jump to a row its list hadn't built, which has the keyboard once it's
  /// there; null for none under way, or one that a click called off.
  Object? _jump;

  /// How many children a list had as none of them, all come, could be pressed.
  final _bare = Expando<int>();

  @override
  void initState() {
    super.initState();
    _came = AnimationController(vsync: this, value: 1)..addListener(_draws);
    _focus.addListener(_moved);
    GestureBinding.instance.pointerRouter.addGlobalRoute(_pointed);
  }

  @override
  void dispose() {
    _focus.removeListener(_moved);
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_pointed);
    for (final node in _reached.keys) {
      node.dispose();
    }
    _came.dispose();
    super.dispose();
  }

  /// What Tab goes through now: what opened over the window last, where it
  /// holds Tab, else the window.
  Element get _root {
    if (LentKeys.last case final lent? when lent.holdsTab) {
      final within = lent.within?.call()?.context;
      if (within is Element && within.mounted) return within;
    }
    Route<void>? top;
    _navigator?.popUntil((route) {
      top = route;
      return true;
    });
    if (top case final PopupRoute<void> route) {
      final within = route.subtreeContext;
      if (within is Element) return within;
    }
    return context as Element;
  }

  /// The window's own navigator, whose routes stand over all of it.
  NavigatorState? get _navigator {
    NavigatorState? found;
    void find(Element at) {
      if (found != null) return;
      if (at case StatefulElement(state: final NavigatorState state)) {
        found = state;
      } else {
        at.visitChildren(find);
      }
    }

    context.visitChildElements(find);
    return found;
  }

  void _step({required bool on}) {
    final items = _Reading.of(_root).read.toList();
    final at = _standsAt(items, on: on);
    for (var step = 1; step <= items.length; step++) {
      final next = switch (at) {
        null => on ? step - 1 : items.length - step,
        final at => (at + (on ? step : -step)) % items.length,
      };
      switch (items[next]) {
        case final _Stop stop when _reaches(stop):
          return _go(stop);
        case final _Part list when _enter(list, on: on):
          return;
        case _:
      }
    }
  }

  /// Which of [items] has the keys, or holds what has them; for what holds
  /// some of them itself, as the words you last clicked in, the last it holds,
  /// or the first on the way back.
  int? _standsAt(List<_Item> items, {required bool on}) {
    final focus = _focus.primaryFocus;
    final reached = _on;
    final now = reached?.element ?? focus?.context;
    if (now is! Element || !now.mounted) return null;
    final around = <Element>{now};
    now.visitAncestorElements((element) {
      around.add(element);
      return true;
    });
    int? holder;
    for (final (index, item) in items.indexed) {
      switch (item) {
        case _Stop(:final field?) when identical(field, focus):
          return index;
        case final _Stop stop when reached?.isAt(stop) ?? false:
          return index;
        case _Stop(:final element, link: null) || _Part(:final element?)
            when identical(element, now):
          return index;
        case _Stop(:final element) || _Part(:final element?)
            when around.contains(element):
          holder = index;
        case _:
      }
    }
    if (holder != null) return holder;
    bool holds(_Item item) {
      final element = switch (item) {
        _Stop(:final element) => element,
        _Part(:final element) => element,
      };
      var found = false;
      element?.visitAncestorElements((at) => !(found = identical(at, now)));
      return found;
    }

    final held = on ? items.lastIndexWhere(holds) : items.indexWhere(holds);
    return held < 0 ? null : held;
  }

  /// Has Tab come on [list], and returns whether it could: on the row chosen,
  /// built or not, or the newest of a thread's; else on the first in sight.
  bool _enter(_Part list, {required bool on}) {
    final KeyList(:chosenAt, :count) = list.list!;
    final rows = list.stops.toList();
    final view = list.view;
    final reached =
        view == null || _isHit(view, [_Reading._rectOf(view).center]);
    if (chosenAt?.call() case final to? when to >= 0 && reached) {
      if (!list.built.contains(to)) {
        _toRow(list.element!, to, on: on);
        return true;
      }
      if (_nearest(rows, to) case final row? when _reaches(row)) {
        _go(row);
        return true;
      }
    }
    final can = rows.where(_reaches);
    final row =
        can.where((row) => row.chosen).firstOrNull ??
        can
            .where((row) => _viewOf(row)?.contains(row.rect.center) ?? true)
            .firstOrNull ??
        can.firstOrNull;
    if (row != null) {
      _go(row);
      return true;
    }
    if (!list._unbuilt || !reached || _bare[list.element!] == count) {
      return false;
    }
    _toRow(list.element!, on ? 0 : count - 1, on: on);
    return true;
  }

  /// The row of [rows] nearest to the list's child [to].
  static _Stop? _nearest(List<_Stop> rows, int to) {
    int off(_Stop row) => ((row.row ?? 0) - to).abs();
    return rows.isEmpty
        ? null
        : rows.reduce((one, other) => off(other) < off(one) ? other : one);
  }

  static Rect? _viewOf(_Stop stop) => switch (stop.part.view) {
    final view? => _Reading._rectOf(view),
    null => null,
  };

  /// Whether a click could reach [stop], where it is or once it's scrolled to:
  /// nothing is drawn over it, and what it's in takes clicks.
  bool _reaches(_Stop stop) {
    final view = stop.part.view;
    final inView = _viewOf(stop);
    if (view != null && inView != null) {
      if (inView.isEmpty) return false;
      if (!inView.contains(stop.rect.center)) {
        return _isHit(view, [inView.center]);
      }
    }
    final Rect(:left, :width, :center) = stop.rect;
    return _isHit(stop.box, [
      center,
      Offset(left + width / 4, center.dy),
      Offset(left + width * 3 / 4, center.dy),
      Offset(left + math.min(6, width / 2), center.dy),
    ]);
  }

  bool _isHit(RenderBox box, List<Offset> at) {
    final view = View.of(context).viewId;
    return at.any((position) {
      final hit = HitTestResult();
      RendererBinding.instance.hitTestInView(hit, position, view);
      return hit.path.any((entry) => identical(entry.target, box));
    });
  }

  void _go(_Stop stop) {
    if (stop.field case final field?) {
      field.requestFocus();
    } else if (!(_on?.isAt(stop) ?? false)) {
      final node = FocusNode(debugLabel: 'Key stop', skipTraversal: true);
      _reached[node] = _Reached(stop, node);
      node
          .attach(stop.element, onKeyEvent: _heard)
          .reparent(
            parent: Focus.maybeOf(
              stop.element,
              scopeOk: true,
              createDependency: false,
            ),
          );
      node.requestFocus();
    }
    if (stop.part.view != null) KeptInSight.show(stop.element);
  }

  KeyEventResult _heard(FocusNode node, KeyEvent event) {
    final keyboard = HardwareKeyboard.instance;
    final on = _reached[node];
    if (on == null ||
        event is KeyUpEvent ||
        keyboard.isControlPressed ||
        keyboard.isAltPressed ||
        keyboard.isMetaPressed) {
      return KeyEventResult.ignored;
    }
    switch (event.logicalKey) {
      case LogicalKeyboardKey.enter ||
          LogicalKeyboardKey.numpadEnter ||
          LogicalKeyboardKey.space:
        // Held, it presses once, whatever has the keys by then.
        if (event is KeyDownEvent) {
          MenuKeys.hold(event.logicalKey);
          _press(on);
        }
      case LogicalKeyboardKey.arrowDown:
        _stepInList(on, by: 1);
      case LogicalKeyboardKey.arrowUp:
        _stepInList(on, by: -1);
      case LogicalKeyboardKey.home:
        _toEnd(on, first: true);
      case LogicalKeyboardKey.end:
        _toEnd(on, first: false);
      case LogicalKeyboardKey.arrowLeft || LogicalKeyboardKey.arrowRight:
        break;
      case _:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  void _press(_Reached on) {
    if (!on.stands || !on.holds) return;
    if (_Reading.pressOf(on.element, link: on.link) case (final press, _)?) {
      return press();
    }
    // A thread's row, which holds what it opens.
    if (on.list?.widget case KeyList(pieces: true)) {
      final holds = _Part(element: on.element);
      _Reading._within(on.element, holds, null);
      if (holds.stops.toList() case [_Stop(:final press?)]) press();
    }
  }

  void _stepInList(_Reached on, {required int by}) {
    if (on.list case final list? when list.mounted) {
      final rows = _rowsOf(list);
      final to = rows.indexWhere(on.isAt) + by;
      if (to >= 0 && to < rows.length) return _go(rows[to]);
      // Past those it has built.
      final next = (on.row ?? 0) + (_goesUp(list) ? -by : by);
      final KeyList(:controller, :count) = list.widget as KeyList;
      if (controller != null && next >= 0 && next < count) _toRow(list, next);
    }
  }

  /// Whether [list]'s first child stands at its foot, as a thread's newest.
  static bool _goesUp(Element list) => switch (Scrollable.maybeOf(list)) {
    final scroll? => axisDirectionIsReversed(scroll.axisDirection),
    null => false,
  };

  List<_Stop> _rowsOf(Element list) {
    final view = Scrollable.maybeOf(list)?.context.findRenderObject();
    final around = _Part(view: view is RenderBox ? view : null);
    _Reading._read(list, around, null);
    return switch (around.items) {
      [final _Part rows] => rows.stops.toList(),
      _ => const [],
    };
  }

  /// Goes to the first or the last row of the list [on] is in, built or not.
  void _toEnd(_Reached on, {required bool first}) {
    final list = on.list;
    if (list == null || !list.mounted) return;
    final KeyList(:controller, :count) = list.widget as KeyList;
    if (controller != null) {
      return _toRow(list, first == _goesUp(list) ? count - 1 : 0);
    }
    final rows = _rowsOf(list);
    if (rows.isNotEmpty) _go(first ? rows.first : rows.last);
  }

  /// Goes to [list]'s child [to], or the row nearest to it, once the list has
  /// built it there. Where none it builds can be pressed, Tab goes [on] past
  /// it, or back.
  void _toRow(Element list, int to, {bool? on}) {
    final KeyList(:controller!, :count) = list.widget as KeyList;
    final position = Scrollable.maybeOf(list)?.position;
    if (position == null || !controller.isAttached) return;
    final offset = controller.estimateOffsetToReveal(to, .5);
    if (offset.isFinite) {
      position.jumpTo(
        offset.clamp(position.minScrollExtent, position.maxScrollExtent),
      );
    }
    final jump = _jump = Object();
    final had = _focus.primaryFocus;
    SchedulerBinding.instance
      ..addPostFrameCallback((_) {
        if (!identical(_jump, jump)) return;
        _jump = null;
        // Something else took the keys meanwhile.
        if (!identical(_focus.primaryFocus, had)) return;
        if (!mounted || !list.mounted) return;
        if (_nearest(_rowsOf(list), to) case final row?) {
          _go(row);
        } else if (on != null) {
          _bare[list] = count;
          _step(on: on);
        }
        // At once: what follows the keyboard looks where it is later in this
        // frame, and would take it from the row it left, which the jump took
        // down, to the one in that one's place.
        _focus.applyFocusChangesIfNeeded();
      })
      ..scheduleFrame();
  }

  /// A click rings nothing: the keys are where it left them.
  void _pointed(PointerEvent event) {
    if (event is! PointerDownEvent) return;
    _jump = null;
    _on?.node.unfocus();
  }

  void _moved() {
    final now = _reached[_focus.primaryFocus];
    if (!identical(now, _on)) {
      final was = _on;
      _from = was;
      _on = now;
      if (was != null) _tell(was, reached: false);
      if (now != null) _tell(now, reached: true);
      _came
        ..duration = Motion.of(context).short
        ..forward(from: 0);
      _follow();
    }
    // Once whoever else hears of it has read where they were.
    if (_reached.isNotEmpty) scheduleMicrotask(_forget);
  }

  /// Lets go of the places the keyboard left, but the one that what opened
  /// from there gives the keys back to, and the last while nothing has them.
  void _forget() {
    final now = _focus.primaryFocus;
    if (now == null || now is FocusScopeNode) return;
    _reached.removeWhere((node, _) {
      final leaves = !identical(node, now) && !LentKeys.lends(node);
      if (leaves) node.dispose();
      return leaves;
    });
  }

  /// Has what draws and says [at] know whether the keyboard is on it.
  void _tell(_Reached at, {required bool reached}) {
    final box = at.box;
    if (box == null || !box.attached) return;
    if (at.element case StatefulElement(state: final KeyPressed pressed)) {
      pressed.keyReached(reached: reached);
    }
    _targetOf(box)?.keyed = reached;
    if (reached &&
        SemanticsBinding.instance.semanticsEnabled &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS)) {
      box.sendSemanticsEvent(const FocusSemanticEvent());
    }
  }

  /// The [TouchTarget] of what's drawn in [box], which says it to screen
  /// readers: itself, or the one just around it.
  static RenderTouchTarget? _targetOf(RenderBox box) {
    for (RenderObject? at = box; at is RenderBox; at = at.parent) {
      if (at is RenderTouchTarget) return at;
      if (at.size != box.size) return null;
    }
    return null;
  }

  /// Follows what's ringed as it moves, in each frame there is, and lets go of
  /// it once it's gone.
  void _follow() {
    if (_following) return;
    _following = true;
    SchedulerBinding.instance
      ..scheduleFrameCallback((_) {
        _following = false;
        if (!mounted) return;
        _draws();
        if (_on != null || _came.isAnimating) _follow();
      }, scheduleNewFrame: false)
      ..addPostFrameCallback((_) {
        if (!mounted) return;
        if (_on case final on? when _jump == null && !_shows(on)) {
          _reached.remove(on.node);
          // To none first: Flutter would give them to a box it was in before,
          // which on the phone raises the keyboard.
          on.node.unfocus();
          _focus.applyFocusChangesIfNeeded();
          on.node.dispose();
        }
      });
  }

  /// Whether [on] is still there to be pressed.
  bool _shows(_Reached on) {
    final box = on.box;
    if (box == null || !box.attached || box.size.isEmpty || !on.holds) {
      return false;
    }
    for (RenderObject? at = box; at != null; at = at.parent) {
      if (at is RenderOffstage && at.offstage) return false;
    }
    if (on.list?.widget case KeyList(pieces: true)) return true;
    return _Reading.pressOf(on.element, link: on.link) != null;
  }

  void _draws() => _ring.currentContext?.findRenderObject()?.markNeedsPaint();

  @override
  Widget build(BuildContext context) => Actions(
    actions: {
      NextFocusIntent: CallbackAction<NextFocusIntent>(
        onInvoke: (_) {
          _step(on: true);
          return null;
        },
      ),
      PreviousFocusIntent: CallbackAction<PreviousFocusIntent>(
        onInvoke: (_) {
          _step(on: false);
          return null;
        },
      ),
    },
    child: Stack(
      fit: StackFit.passthrough,
      children: [
        widget.child,
        Positioned.fill(
          child: IgnorePointer(
            child: RepaintBoundary(
              child: CustomPaint(
                key: _ring,
                painter: _Ring(this, Palette.of(context).accent),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

/// Draws the ring round what the keyboard is on, and as it fades out round what
/// it was on (motion.md, *A small change of state*).
class _Ring extends CustomPainter {
  const _Ring(this._stops, this._ink);

  final _KeyStopsState _stops;
  final Color _ink;

  /// How thick it is, and how far out of what it's round, but round a list's
  /// row, which runs from edge to edge of its list, just inside.
  static const _line = 1.5;
  static const _gap = 2.0;

  @override
  void paint(Canvas canvas, Size size) {
    final came = Motion.curve.transform(_stops._came.value);
    if (_stops._from case final from? when came < 1) {
      _round(canvas, from, 1 - came);
    }
    if (_stops._on case final on?) _round(canvas, on, came);
  }

  void _round(Canvas canvas, _Reached at, double shown) {
    final box = at.box;
    final own = _stops._ring.currentContext?.findRenderObject();
    if (box == null || !box.attached || !box.hasSize || own is! RenderBox) {
      return;
    }
    final toOwn = Matrix4.tryInvert(own.getTransformTo(null));
    if (toOwn == null) return;
    Rect here(RenderBox box, Rect place) => MatrixUtils.transformRect(
      toOwn,
      MatrixUtils.transformRect(box.getTransformTo(null), place),
    );
    canvas.save();
    if (at.view case final view? when view.attached) {
      canvas.clipRect(
        here(view, Offset.zero & view.size).inflate(_gap + _line),
      );
    }
    final gap = at.list == null ? _gap : -_line;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _line
      ..color = _ink.withValues(alpha: _ink.a * shown);
    for (final place in at.places) {
      final corners = at.link == null
          ? _cornersOf(box)
          : BorderRadius.circular(Radii.control(place.height));
      canvas.drawRRect(
        corners.toRRect(here(box, place)).inflate(gap + _line / 2),
        paint,
      );
    }
    canvas.restore();
  }

  /// The corners of what [box] draws as large as it is, else a control's.
  static BorderRadius _cornersOf(RenderBox box) {
    final Size(:height, :shortestSide) = box.size;
    RenderObject? at = box;
    while (at is RenderBox && at.hasSize && at.size == box.size) {
      if (at is RenderDecoratedBox) {
        switch (at.decoration) {
          case ControlDecoration():
            return BorderRadius.circular(Radii.control(height));
          case BoxDecoration(shape: BoxShape.circle):
            return BorderRadius.circular(shortestSide / 2);
          case BoxDecoration(borderRadius: final BorderRadius corners):
            return corners;
        }
      }
      RenderObject? only;
      var held = 0;
      at.visitChildren((child) {
        only = child;
        held++;
      });
      at = held == 1 ? only : null;
    }
    return BorderRadius.circular(math.min(Radii.control(height), Radii.card));
  }

  @override
  bool shouldRepaint(_Ring oldDelegate) => _ink != oldDelegate._ink;
}
