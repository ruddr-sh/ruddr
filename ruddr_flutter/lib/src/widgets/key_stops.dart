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
import 'field_drag.dart';
import 'leaving.dart';
import 'lent_keys.dart';
import 'menu_keys.dart';
import 'shown_fade.dart';
import 'touch_target.dart';
import 'wheel_glide.dart' show KeptInSight;
import 'written_field.dart';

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
/// - **A list is one stop** ([KeyList]), its rows by the arrows: ↑ and ↓ go
///   from row to row, → goes in a row, through its own buttons and links, and
///   ← back to it. What a row shows under the pointer it shows for the keyboard
///   too ([KeysWithin]), and what's past the last is the menu it has of its own
///   ([OwnMenu]; A690). A row that can't be pressed itself is one too, where
///   it shows more so ([KeysWithin.keyIsRow]); in a row that is, as a thread's
///   card, → comes on it, and then on what it shows (A696).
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
    this.on = true,
    required this.child,
  }) : pieces = false,
       newest = false;

  /// One that builds all its rows, as a column. It's a list only while it's
  /// [on], and while you write in none of it: a note in its box again is that
  /// box and its buttons. Within another list, or a row, it's a part of that.
  const KeyList.whole({
    super.key,
    this.on = true,
    this.newest = false,
    required this.child,
  }) : pieces = false,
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
       newest = false,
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

  /// Whether Tab comes on the last of its rows, as on a thread's newest note.
  final bool newest;

  /// Whether it's a list now: else Tab goes through all that its rows hold.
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
  Widget build(BuildContext context) =>
      onEnter == null ? child : HeardStop(child: child);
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
/// Escape does with the keyboard, or that a rest alone opened, whose rows stand
/// elsewhere for the keys: Tab doesn't stop there.
class NoKeyStop extends StatelessWidget {
  const NoKeyStop({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}

/// What a tap on it only shows, the keyboard shows by coming there, as a
/// message's Copy on the phone: a screen reader can press it, and in a list's
/// row the arrows pass it, to what it holds.
class TapShows extends Semantics {
  TapShows({super.key, super.button, super.label, super.onTap, super.child});
}

/// The state of what shows more of itself while the keyboard is on it, or on
/// what it holds, as it does under the pointer: a message its Copy, a row its
/// buttons (A690).
abstract interface class KeysWithin {
  /// Whether it's a row whole where it stands in a list, though it can't be
  /// pressed itself, as a note.
  bool get keyIsRow;

  /// The keyboard came in it, or left it.
  void keysWithin({required bool within});
}

/// [child], which the keyboard stops at though it's no button, as a message or
/// a terminal: while it's there, screen readers hear so with its words, as they
/// do of a button ([TouchTarget]; A696).
class HeardStop extends SingleChildRenderObjectWidget {
  const HeardStop({super.key, required Widget super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderHeardStop();
}

class _RenderHeardStop extends RenderProxyBox implements SaysKeyed {
  var _keyed = false;
  @override
  set keyed(bool value) {
    if (_keyed == value) return;
    _keyed = value;
    markNeedsSemanticsUpdate();
  }

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    // By itself then, never with the words of the rows beside it.
    if (_keyed) {
      config
        ..isSemanticBoundary = true
        ..isFocused = true;
    }
  }
}

/// The state of what is pressed, as a `Control`'s, which Tab stops at whole.
abstract interface class KeyPressed implements KeysWithin {
  /// What a press does; null while it can't be pressed, or doesn't show.
  VoidCallback? get keyPress;

  /// Whether it's the one chosen of its list.
  bool get keyChosen;

  /// Whether it's out of sight, as what only a hover shows: neither it nor
  /// what it draws can be reached.
  bool get keyHidden;

  /// Whether it comes and goes with the pointer or the keyboard, as a
  /// message's Copy, so that Enter on its row presses what else is there.
  bool get keyPasses;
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

  /// The part it's in.
  late final _Part part;

  /// Whether it comes and goes with the pointer or the keyboard ([KeyPressed]),
  /// by itself or in what does.
  bool get passes {
    if (element case StatefulElement(state: KeyPressed(keyPasses: true))) {
      return true;
    }
    var passes = false;
    element.visitAncestorElements((at) {
      passes = at.widget is ShownFade;
      return !passes && !identical(at, part.element);
    });
    return passes;
  }
}

final class _Part extends _Item {
  _Part({
    this.element,
    this.list,
    this.view,
    this.around,
    this.room,
    this.note,
    bool ofRow = false,
    bool? notes,
  }) : ofRow = ofRow || (around?.ofRow ?? false),
       notes = notes ?? (note == null && (around?.notes ?? false)) {
    note?.part = this;
  }

  final Element? element;
  final KeyList? list;

  /// The part it's in.
  final _Part? around;

  /// Whether it's what a list's row holds, or in that.
  final bool ofRow;

  /// Whether each note in it is a stop: in a row that's pressed itself.
  final bool notes;

  /// Such a note, whole, whose own this is, read before it.
  final _Stop? note;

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
      note?.rect ??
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
    if (note case final note?) yield note;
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
        if (item is! _Part ||
            item.items.isNotEmpty ||
            item.note != null ||
            item._unbuilt)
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
      case final KeyList list when list.on && !_isPartOf(list, into):
        final rows = _Part(
          element: element,
          list: list,
          view: into.view,
          around: into,
        );
        _within(element, rows, null);
        if (list.controller == null && rows.stops.any(_isWritten)) {
          return _within(element, into, null);
        }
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
      // Before the scroll a FieldDrag stands its field in, which is no view.
      case FieldDrag() || TextField _ || EditableText():
        return _field(element, into);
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
    if (into.inList != null && isRow(element)) return _piece(element, into);
    if (into.notes && isRow(element)) {
      final whole = _stopOf(element);
      if (whole == null || whole.box.size.isEmpty) return;
      final note = _Part(
        element: element,
        view: into.view,
        around: into,
        note: whole,
      );
      into.add(note);
      return _within(element, note, over);
    }
    if (widget is RichText) _links(element, widget.text, into);
    final stop = into.ofRow && widget is TapShows
        ? null
        : _pressedAt(element, over);
    if (stop != null && !stop.box.size.isEmpty) into.add(stop);
    if (widget is Semantics && widget.excludeSemantics) return;
    // What a list's row holds is the row's own, which → goes to ([ownOf]).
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

  /// Whether [list], which builds all its rows, is a part of the list or of the
  /// row it stands in ([into]).
  static bool _isPartOf(KeyList list, _Part into) =>
      list.controller == null && (into.inList != null || into.ofRow);

  /// Whether [stop] is a box you write in.
  static bool _isWritten(_Stop stop) =>
      stop.field != null && stop.element.widget is! TakesKeys;

  /// Whether [element] is a list's row whole, though it can't be pressed.
  static bool isRow(Element element) => switch (element) {
    StatefulElement(state: KeysWithin(keyIsRow: true)) => true,
    _ => false,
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
    if (row != null && !row.box.size.isEmpty) into.add(row);
  }

  /// What [row] holds of its own, in [view], as it's read: its buttons and its
  /// links, but what [press], on the row, does already; and with [notes], its
  /// notes whole.
  static List<_Stop> ownOf(
    Element row, {
    RenderBox? view,
    VoidCallback? press,
    bool notes = false,
  }) {
    final does = press ?? pressOf(row)?.$1;
    final own = _Part(element: row, view: view, ofRow: true, notes: notes);
    _within(row, own, does == null ? null : _stopOf(row, press: does));
    return own.stops.toList();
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

/// What has the focus where Tab or the arrows took the keyboard ([KeyStops]):
/// put there by your key, though it stands in text you only read, as a thread's
/// message does.
class KeyStopNode extends FocusNode {
  KeyStopNode() : super(debugLabel: 'Key stop', skipTraversal: true);
}

/// A place the keyboard can be at: what's pressed at [element], or a link of
/// its words.
class KeyPlace {
  KeyPlace._(_Stop stop)
    : element = stop.element,
      link = stop.link,
      _links = switch (stop.element.widget) {
        RichText(:final text) when stop.link != null => _Reading.linkWordsOf(
          text,
        ),
        _ => const [],
      };

  /// The buttons and the links that [row] holds of its own, as they're read,
  /// but what [press], on the row itself, does already: as a menu's item has
  /// them, which has the keyboard by its menu ([MenuKeys]).
  static List<KeyPlace> ownOf(BuildContext row, {VoidCallback? press}) => [
    for (final stop in _Reading.ownOf(row as Element, press: press))
      if (stop.press != null) KeyPlace._(stop),
  ];

  final Element element;

  /// Which link of [element]'s words it is ([_Stop]).
  final int? link;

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

  bool get stands => element.mounted;

  RenderBox? get box => stands ? element.renderObject as RenderBox? : null;

  /// What a press there does now; null once it's gone, hidden, or can't be
  /// pressed any more.
  VoidCallback? get press =>
      stands && holds ? _Reading.pressOf(element, link: link)?.$1 : null;

  bool _isAt(_Stop stop) =>
      identical(element, stop.element) && link == stop.link;

  bool isSameAs(KeyPlace other) =>
      identical(element, other.element) && link == other.link;

  /// Draws it as under the pointer while the keyboard is on it, or no longer,
  /// and has screen readers hear so.
  void light({required bool on}) {
    if (!stands) return;
    if (element case StatefulElement(state: final KeysWithin state)) {
      state.keysWithin(within: on);
    }
    say(on: on);
  }

  /// What was told last that the keyboard is on it, told the end of it too,
  /// whatever stands round it by then.
  SaysKeyed? _told;

  /// Has screen readers hear whether the keyboard is on it.
  void say({required bool on}) {
    // It may have gone since, as a row that its list took down.
    if (_told case final told? when told.attached) told.keyed = false;
    _told = null;
    final box = this.box;
    if (box == null || !box.attached || !on) return;
    // Words with a link in them make its node themselves, and say no focus on
    // it.
    final told = link == null ? _saysOf(box) : null;
    _told = told?..keyed = true;
    if (!SemanticsBinding.instance.semanticsEnabled ||
        defaultTargetPlatform != TargetPlatform.android &&
            defaultTargetPlatform != TargetPlatform.iOS) {
      return;
    }
    // Once the frame has made its node, as a row's, which it has only now.
    final at = told ?? box;
    SchedulerBinding.instance
      ..addPostFrameCallback((_) {
        if (at.attached && identical(_told, told)) {
          at.sendSemanticsEvent(const FocusSemanticEvent());
        }
      })
      ..ensureVisualUpdate();
  }

  /// What says it to screen readers of what's drawn in [box]: itself, or what
  /// stands just around it or just in it, as large.
  static SaysKeyed? _saysOf(RenderBox box) {
    for (final next in [(RenderObject at) => at.parent, _onlyIn]) {
      for (
        RenderObject? at = box;
        at is RenderBox && at.size == box.size;
        at = next(at)
      ) {
        if (at case final SaysKeyed says) return says;
      }
    }
    return null;
  }

  /// What [object] holds, if that's one thing alone.
  static RenderObject? _onlyIn(RenderObject object) {
    RenderObject? only;
    var held = 0;
    object.visitChildren((child) {
      only = child;
      held++;
    });
    return held == 1 ? only : null;
  }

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

/// Where the keyboard is, or was, as something that opened from there has its
/// keys: [node] has them there.
class _Reached extends KeyPlace {
  /// At [stop], or, on [of]'s row or in it, at what that row holds.
  _Reached(super.stop, this.node, {_Reached? of})
    : inRow = of?.rowElement,
      list = of == null ? stop.part.inList?.element : of.list,
      view = stop.part.view,
      super._();

  final FocusNode node;

  /// The row whose own it is; null for a row itself, or what's in no list.
  final Element? inRow;

  Element get rowElement => inRow ?? element;

  /// The [KeyList] whose row it is, or is in.
  final Element? list;

  /// What it scrolls in.
  final RenderBox? view;

  /// Where its row stood in the window as it was last drawn there, whatever
  /// came or went over it since the keyboard got there.
  Rect? stood;

  /// Notes where its row stands.
  void follow() {
    final box = rowElement.mounted ? rowElement.renderObject : null;
    if (box is RenderBox && box.attached && box.hasSize) {
      stood = _Reading._rectOf(box);
    }
  }

  /// Whether it's a row itself that stands whatever it holds, as a thread's, or
  /// a note in a row that's pressed.
  bool get isPiece =>
      inRow == null ? isInPiece : element.mounted && _Reading.isRow(element);

  /// Whether it's such a row, or in one.
  bool get isInPiece =>
      switch (list?.widget) {
        KeyList(:final pieces) => pieces,
        _ => false,
      } ||
      rowElement.mounted && _Reading.isRow(rowElement);

  /// What it's on, or in, that shows all it has more for the keyboard though it
  /// isn't pressed: such a row, or a note in one that is.
  Element? get piece {
    if (isInPiece) return rowElement.mounted ? rowElement : null;
    if (inRow == null || !stands) return null;
    Element? note;
    bool look(Element at) {
      if (identical(at, inRow)) return false;
      if (_Reading.isRow(at)) note = at;
      return true;
    }

    look(element);
    element.visitAncestorElements(look);
    return note;
  }

  /// Whether [stop], of its list, is the row it's on, or in.
  bool isOnRow(_Stop stop) =>
      inRow == null ? _isAt(stop) : identical(inRow, stop.element);
}

class _KeyStopsState extends State<KeyStops>
    with SingleTickerProviderStateMixin {
  final _focus = FocusManager.instance;
  final _ring = GlobalKey();

  /// Where the keyboard is, and where it was, which goes on being its place as
  /// long as what opened from there may give it the keys back.
  final _reached = <FocusNode, _Reached>{};
  _Reached? _on;

  /// What shows more of itself now, as the keyboard is in it, or as what opened
  /// from there gives it the keys back.
  var _within = <KeysWithin>{};

  /// Where the ring was, as it fades out there.
  _Reached? _from;
  late final AnimationController _came;

  int? _following;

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
    MenuKeys.onItem.addListener(_says);
    GestureBinding.instance.pointerRouter.addGlobalRoute(_pointed);
  }

  @override
  void dispose() {
    _focus.removeListener(_moved);
    MenuKeys.onItem.removeListener(_says);
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_pointed);
    if (_following case final follows?) {
      SchedulerBinding.instance.cancelFrameCallbackWithId(follows);
    }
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

  /// Whether a route came or went since the last frame, as a sheet that Tab
  /// closed, in the window's own navigator or in one round what has the keys,
  /// as the phone's. Until the next, that navigator lets no press reach
  /// anything.
  bool get _navigates {
    if (_letsNone(_navigator)) return true;
    var at = _focus.primaryFocus?.context;
    while (at != null && at.mounted) {
      final navigator = at.findAncestorStateOfType<NavigatorState>();
      if (_letsNone(navigator)) return true;
      at = navigator?.context;
    }
    return false;
  }

  static bool _letsNone(NavigatorState? navigator) =>
      navigator?.overlay?.context
          .findAncestorRenderObjectOfType<RenderAbsorbPointer>()
          ?.absorbing ??
      false;

  void _step({required bool on}) {
    if (_navigates) {
      SchedulerBinding.instance
        ..addPostFrameCallback((_) {
          if (mounted) _step(on: on);
        })
        ..scheduleFrame();
      return;
    }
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
        case final _Stop stop when reached?._isAt(stop) ?? false:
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
        (list.list!.newest
            ? can.where((row) => _Reading.isRow(row.element)).lastOrNull
            : null) ??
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

  /// Goes to [stop], which [of]'s row holds, if that's given.
  void _go(_Stop stop, {_Reached? of}) {
    if (stop.field case final field?) {
      field.requestFocus();
    } else if (!(_on?._isAt(stop) ?? false)) {
      _place(stop, of: of).node.requestFocus();
    }
    if (stop.part.view != null) KeptInSight.show(stop.element);
  }

  /// A place for the keyboard at [stop], which [of]'s row holds, if that's
  /// given.
  _Reached _place(_Stop stop, {_Reached? of}) {
    final node = KeyStopNode();
    node
        .attach(stop.element, onKeyEvent: _heard)
        .reparent(
          parent: Focus.maybeOf(
            stop.element,
            scopeOk: true,
            createDependency: false,
          ),
        );
    return _reached[node] = _Reached(stop, node, of: of)..follow();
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
      case LogicalKeyboardKey.arrowRight:
        _stepIn(on, by: 1, opens: event is KeyDownEvent);
      case LogicalKeyboardKey.arrowLeft:
        _stepIn(on, by: -1);
      case _:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  void _press(_Reached on) {
    if (on.press case final press?) return press();
    // A thread's row, which holds what it opens.
    if (on.stands && on.isPiece) {
      final own = _Reading.ownOf(on.element).where((stop) => !stop.passes);
      if (own.toList() case [_Stop(:final press?)]) press();
    }
  }

  /// Goes [by] one on, or back, through what the row [on] is on holds of its
  /// own, and from the first back to the row. Past the last, where it [opens]
  /// anything, is the menu the row has of its own.
  void _stepIn(_Reached on, {required int by, bool opens = false}) {
    if (by < 0 && on.inRow == null) return;
    final row = on.rowElement;
    final list = on.list;
    if (!row.mounted || !(list?.mounted ?? true)) return;
    final own = [
      if (list != null)
        ..._Reading.ownOf(
          row,
          view: _viewIn(list),
          notes: !on.isInPiece,
        ).where(_reaches),
    ];
    final to = own.indexWhere(on._isAt) + by;
    if (to < 0) {
      if (_rowsOf(list!).where(on.isOnRow).firstOrNull case final row?) {
        _go(row);
      }
    } else if (to < own.length) {
      _go(own[to], of: on);
    } else if (opens) {
      if (_menuOf(row, list) case final open?) {
        // Held, it's nothing to the menu.
        MenuKeys.hold(LogicalKeyboardKey.arrowRight);
        open();
      }
    }
  }

  /// What opens the menu that [row] has of its own ([OwnMenu]): the one round
  /// it in its [list], or, in none, round it alone.
  static VoidCallback? _menuOf(Element row, Element? list) {
    final own = row.getElementForInheritedWidgetOfExactType<OwnMenu>();
    if (own == null) return null;
    var its = list == null && own.size == row.size;
    if (list != null) {
      own.visitAncestorElements((at) => !(its = identical(at, list)));
    }
    return its ? (own.widget as OwnMenu).onOpen : null;
  }

  void _stepInList(_Reached on, {required int by}) {
    if (on.list case final list? when list.mounted) {
      final rows = _rowsOf(list);
      final at = rows.indexWhere(on.isOnRow);
      // Gone, it's put in the one in its place as the frame ends.
      if (at < 0) return;
      final to = at + by;
      if (to >= 0 && to < rows.length) return _go(rows[to]);
      // Past those it has built, from where it is among them all now.
      final next = (rows[at].row ?? 0) + (_goesUp(list) ? -by : by);
      final KeyList(:controller, :count) = list.widget as KeyList;
      if (controller != null && next >= 0 && next < count) _toRow(list, next);
    }
  }

  /// Whether [list]'s first child stands at its foot, as a thread's newest.
  static bool _goesUp(Element list) => switch (Scrollable.maybeOf(list)) {
    final scroll? => axisDirectionIsReversed(scroll.axisDirection),
    null => false,
  };

  /// What [list] scrolls in.
  static RenderBox? _viewIn(Element list) =>
      switch (Scrollable.maybeOf(list)?.context.findRenderObject()) {
        final RenderBox view => view,
        _ => null,
      };

  List<_Stop> _rowsOf(Element list) {
    final around = _Part(view: _viewIn(list));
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
      was?.say(on: false);
      _says();
      _came
        ..duration = Motion.of(context).short
        ..forward(from: 0);
      _follow();
    }
    // Once whoever else hears of it has read where they were.
    if (_reached.isNotEmpty || _within.isNotEmpty) {
      scheduleMicrotask(() {
        if (!mounted) return;
        _forget();
        _tellWithin();
      });
    }
  }

  /// Has screen readers hear that the keyboard is where it is, but for as long
  /// as it's on an item of a menu, which says so itself: neither what the menu
  /// opened from says so then, nor the box you go on writing in.
  void _says() {
    _on?.say(on: !MenuKeys.onItem.value);
    _boxSays();
    if (MenuKeys.onItem.value) _follow();
  }

  /// Has the box you write in say whether the keyboard is on it, in Flutter's
  /// own word of it, which screen readers alone hear.
  ///
  /// Each time it's built, it says that the keyboard is. So while that's on a
  /// menu's item, the box is told in each frame as the ring is drawn
  /// ([_follow]): after all that the frame builds and lays out, and before
  /// what screen readers hear of it goes out.
  void _boxSays() =>
      writtenBox()?.renderEditable.hasFocus = !MenuKeys.onItem.value;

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

  /// Has what the keyboard is in now show what it has for it, and what it has
  /// left no longer. A row whose button opened something stays as it was until
  /// that closes, for the keys to come back to.
  void _tellWithin() {
    final now = {
      for (final MapEntry(key: node, value: at) in _reached.entries)
        if (identical(at, _on) || LentKeys.lends(node)) ..._around(at),
    };
    final was = _within;
    _within = now;
    for (final left in was.difference(now)) {
      left.keysWithin(within: false);
    }
    for (final come in now.difference(was)) {
      come.keysWithin(within: true);
    }
  }

  /// What the keyboard is in at [at]: that itself and all that stands round it,
  /// and in a row that isn't pressed itself, or a note in one that is, all that
  /// shows more in it, as the message in a thread's.
  static Set<KeysWithin> _around(_Reached at) {
    final found = <KeysWithin>{};
    if (!at.stands) return found;
    void take(Element element) {
      if (element case StatefulElement(state: final KeysWithin state)) {
        found.add(state);
      }
    }

    void within(Element element) {
      // A button in it is lit by itself alone.
      if (element case StatefulElement(state: KeyPressed())) return;
      take(element);
      element.visitChildren(within);
    }

    take(at.element);
    at.element.visitAncestorElements((element) {
      take(element);
      return true;
    });
    at.piece?.visitChildren(within);
    return found;
  }

  /// Follows what's ringed as it moves, in each frame there is, and lets go of
  /// it once it's gone.
  void _follow() {
    if (_following != null) return;
    final scheduler = SchedulerBinding.instance;
    _following = scheduler.scheduleFrameCallback((_) {
      _following = null;
      _draws();
      if (_on != null ||
          _lent.isNotEmpty ||
          _came.isAnimating ||
          MenuKeys.onItem.value) {
        _follow();
      }
    }, scheduleNewFrame: false);
    scheduler.addPostFrameCallback((_) {
      if (!mounted) return;
      _lent.forEach(_followLent);
      final on = _on;
      if (on == null || _jump != null) return;
      if (_shows(on)) return on.follow();
      final instead = _insteadOf(on, covered: LentKeys.lends(on.node));
      _reached.remove(on.node);
      // To none where nothing takes its place: Flutter would give them to a
      // box it was in before, which on the phone raises the keyboard.
      instead == null ? on.node.unfocus() : _go(instead);
      _focus.applyFocusChangesIfNeeded();
      on.node.dispose();
    });
  }

  /// The places that what's open gives the keys back to as it closes.
  List<_Reached> get _lent => [
    for (final at in _reached.values)
      if (!identical(at, _on) && LentKeys.lends(at.node)) at,
  ];

  /// Has what opened from [at] give the keys back to what's in its place, once
  /// that has gone from under it, as a draft posted elsewhere meanwhile.
  void _followLent(_Reached at) {
    if (_shows(at)) return at.follow();
    final instead = _insteadOf(at, covered: true);
    if (instead == null) return;
    LentKeys.lendsInstead(at.node, _place(instead).node);
    _reached.remove(at.node);
    at.node.dispose();
    _tellWithin();
  }

  /// Whether [on] is still there to be pressed.
  bool _shows(_Reached on) {
    final box = on.box;
    if (box == null || !box.attached || box.size.isEmpty || !on.holds) {
      return false;
    }
    if (_isOff(box)) return false;
    if (on.list != null && Leaving.of(on.element)) return false;
    return on.isPiece || on.press != null;
  }

  static bool _isOff(RenderObject object) {
    for (RenderObject? at = object; at != null; at = at.parent) {
      if (at is RenderOffstage && at.offstage) return true;
    }
    return false;
  }

  /// Where the keyboard goes as [on], of a list, has gone: to the row it was
  /// in, or, with that gone too, to the one in its place, the first that stands
  /// past where it began, or the last. What's open may stand over them, where
  /// they're [covered].
  _Stop? _insteadOf(_Reached on, {bool covered = false}) {
    final list = on.list;
    final sliver = list != null && list.mounted ? list.renderObject : null;
    if (sliver == null || _isOff(sliver)) return null;
    final rows = [
      for (final row in _rowsOf(list!))
        if (!on._isAt(row) && (covered || _reaches(row))) row,
    ];
    final from = on.stood?.top ?? double.infinity;
    return rows.where(on.isOnRow).firstOrNull ??
        rows.where((row) => row.rect.bottom > from + .5).firstOrNull ??
        rows.lastOrNull;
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
                painter: _KeysRing(this, Palette.of(context).accent),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

/// The app's own ring, in the accent: round what the keyboard is on, and round a
/// picture or a drawing you took whole in a page you type in (A760).
abstract final class OwnRing {
  /// How thick it is, and how far out of what it's round.
  static const line = 1.5;
  static const gap = 2.0;

  /// The corners of what's [height] tall and says none of its own.
  static BorderRadius cornersOf(double height) =>
      BorderRadius.circular(math.min(Radii.control(height), Radii.card));

  /// Draws it round [box] in [ink], [gap] out of it.
  static void draw(Canvas canvas, RRect box, Color ink, {double out = gap}) =>
      canvas.drawRRect(
        box.inflate(out + line / 2),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = line
          ..color = ink,
      );
}

/// Draws the ring round what the keyboard is on, and as it fades out round what
/// it was on (motion.md, *A small change of state*).
class _KeysRing extends CustomPainter {
  const _KeysRing(this._stops, this._ink);

  final _KeyStopsState _stops;
  final Color _ink;

  @override
  void paint(Canvas canvas, Size size) {
    if (MenuKeys.onItem.value) _stops._boxSays();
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
        here(view, Offset.zero & view.size).inflate(OwnRing.gap + OwnRing.line),
      );
    }
    // Just inside a list's row, which runs from edge to edge of its list.
    final out = at.list == null || at.inRow != null
        ? OwnRing.gap
        : -OwnRing.line;
    for (final place in at.places) {
      final corners = at.link == null
          ? _cornersOf(box)
          : BorderRadius.circular(Radii.control(place.height));
      OwnRing.draw(
        canvas,
        corners.toRRect(here(box, place)),
        _ink.withValues(alpha: _ink.a * shown),
        out: out,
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
      at = KeyPlace._onlyIn(at);
    }
    return OwnRing.cornersOf(height);
  }

  @override
  bool shouldRepaint(_KeysRing oldDelegate) => _ink != oldDelegate._ink;
}
