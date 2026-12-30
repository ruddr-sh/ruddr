import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'key_stops.dart' show KeyPlace;
import 'leaving.dart';
import 'lent_keys.dart';
import 'popover.dart' show Popover, SheetFade;
import 'view_swap.dart' show ViewSwap;
import 'wheel_glide.dart' show KeptInSight;

/// The keyboard in a menu, one rule for every menu there is (navigation.md,
/// *Doors, menus and keys*; A680): what floats holds one, and each item of its
/// panel is a [MenuEntry] in it.
///
/// - Opened by a key, it starts on its first item; opened by the pointer, on
///   none, and the keys stay where they were until ↑ or ↓ takes them, from
///   the item under the pointer if there's one.
/// - ↑ and ↓ go through its items in the order they're read, past lines and
///   what can't be picked, and round at the ends; Home and End go to the first
///   and the last, and a letter to the next item that begins with it.
/// - Enter and Space press the item. → opens the menu it has of its own, and ←
///   closes that one, as one that → opened from a list's row. In an item with
///   no menu, → goes through its own buttons, and ← back to it (A690).
/// - Escape closes the menu alone. Tab closes it too, and goes on from what
///   has the focus.
/// - What you write in while it's open, a field in it or the search it drops
///   from, keeps its own keys: ↑ and ↓ alone go to the items, and Enter to the
///   one they're on. One that completes what you type in a list of its own, as
///   a folder's path, keeps those too, and Tab ([KeepsKeys]; L732).
///
/// What has the focus keeps it all along: a box its cursor, a message the
/// words you selected in it. The menu open last over the window takes its keys
/// before they get there ([HearsMenuKeys]).
class MenuKeys {
  /// Those open, the last to open last.
  static final _open = <MenuKeys>[];

  /// The key you pressed last in the window; null once you pressed in it by the
  /// pointer since.
  static LogicalKeyboardKey? _last;

  /// Whether what you did last in the window was a key, not a press.
  static bool get byKey => _last != null;

  /// Whether the keyboard is on an item of one that's open, or on a button of
  /// the item's: there, and no longer at what has the focus, for screen readers
  /// ([KeyStops]).
  static ValueListenable<bool> get onItem => _onItem;
  static final _onItem = ValueNotifier(false);
  static void _tells() =>
      _onItem.value = _open.any((menu) => menu._keyed != null);

  /// The key that pressed an item, until you let go of it: held, it's nothing
  /// to what the item opened.
  static LogicalKeyboardKey? _held;

  /// [key] pressed something: held, it's nothing to what that opened.
  static void hold(LogicalKeyboardKey key) => _held = key;

  /// Its items, as they stand in the tree.
  final _entries = <_MenuEntryState>{};

  bool Function()? _takes;
  VoidCallback? _close;
  var _dropsFromField = false;

  /// What was open last over the window as this opened, itself for a popover.
  LentKeys? _over;

  /// Whether the keys are its own: opened by one, or once ↑ or ↓ took them.
  var _has = false;

  /// Whether it's still to start on its first item.
  var _starts = false;

  /// Whether → opened it, from what has it, which ← goes back to.
  var _byRight = false;

  /// The item the keyboard is on, its last if that has gone.
  _MenuEntryState? _keyed;

  /// The button of [_keyed]'s own that it's on; null for the item itself.
  KeyPlace? _own;

  /// Its items as the keyboard came to [_keyed].
  var _stood = const <_MenuEntryState>[];

  /// The item the pointer is on.
  _MenuEntryState? _pointed;

  var _settling = false;
  var _following = false;

  /// It opens, over all that is open. It hears its keys while [takes] says so,
  /// and [close] closes it. With [dropsFromField], it drops from a field that
  /// you go on typing in, as a model's search. What it returns ends it.
  VoidCallback open({
    required bool Function() takes,
    required VoidCallback close,
    bool dropsFromField = false,
  }) {
    _takes = takes;
    _close = close;
    _dropsFromField = dropsFromField;
    _over = LentKeys.last;
    _has = _starts = byKey;
    _byRight = _last == LogicalKeyboardKey.arrowRight;
    _pointed = null;
    _keyOn(null);
    _open
      ..remove(this)
      ..add(this);
    _settle();
    return () {
      _open.remove(this);
      _tells();
    };
  }

  static KeyEventResult _heard(KeyEvent event) {
    if (event.logicalKey == _held) {
      if (event is KeyRepeatEvent) return KeyEventResult.handled;
      _held = null;
    }
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    return _open.lastOrNull?._hear(event) ?? KeyEventResult.ignored;
  }

  KeyEventResult _hear(KeyEvent event) {
    final keyboard = HardwareKeyboard.instance;
    // One held with a key is another's, as Ctrl+C.
    if (keyboard.isControlPressed ||
        keyboard.isAltPressed ||
        keyboard.isMetaPressed ||
        !_onTop) {
      return KeyEventResult.ignored;
    }
    final items = _inOrder();
    if (items.isEmpty) return KeyEventResult.ignored;
    if (_writes && KeepsKeys.has(FocusManager.instance.primaryFocus)) {
      _keyOn(null);
      return KeyEventResult.ignored;
    }
    final on = _keyed ?? _pointed;
    final at = on == null ? -1 : items.indexOf(on);
    void go(int to) => _keyOn(items[to % items.length], among: items);
    switch (event.logicalKey) {
      case LogicalKeyboardKey.arrowDown:
        go(at + 1);
        return KeyEventResult.handled;
      case LogicalKeyboardKey.arrowUp:
        go(at < 0 ? items.length - 1 : at - 1 + items.length);
        return KeyEventResult.handled;
      case LogicalKeyboardKey.tab:
        return event is KeyDownEvent ? _goOn() : KeyEventResult.ignored;
      case final key when _writes:
        final enters =
            key == LogicalKeyboardKey.enter ||
            key == LogicalKeyboardKey.numpadEnter;
        if (enters && items.contains(_keyed)) return _press(_keyed!, event);
        _keyOn(null);
        return KeyEventResult.ignored;
      case _ when !_has:
        return KeyEventResult.ignored;
      case LogicalKeyboardKey.home:
        go(0);
      case LogicalKeyboardKey.end:
        go(items.length - 1);
      case LogicalKeyboardKey.enter ||
          LogicalKeyboardKey.numpadEnter ||
          LogicalKeyboardKey.space:
        if (at >= 0) return _press(items[at], event);
      // Those that open or close a menu, by their first press alone: held,
      // Escape would close the one under it too.
      case LogicalKeyboardKey.arrowRight:
        if (event is! KeyDownEvent || at < 0) break;
        if (items[at]._opensOwn case final opens?) {
          opens();
        } else {
          _stepIn(items[at], by: 1, among: items);
        }
      case LogicalKeyboardKey.arrowLeft:
        if (event is! KeyDownEvent) break;
        if (at >= 0 && _own != null) {
          _stepIn(items[at], by: -1, among: items);
        } else if (_overMenu || _byRight) {
          _close!();
        }
      case LogicalKeyboardKey.escape:
        if (event is KeyDownEvent) _close!();
      case LogicalKeyboardKey.backspace ||
          LogicalKeyboardKey.delete ||
          LogicalKeyboardKey.pageUp ||
          LogicalKeyboardKey.pageDown:
        break;
      default:
        final letter = event.character?.toLowerCase();
        if (letter == null || letter.isEmpty) return KeyEventResult.ignored;
        for (var step = 1; step <= items.length; step++) {
          final to = (at + step) % items.length;
          if (!items[to].widget.label.toLowerCase().startsWith(letter)) {
            continue;
          }
          go(to);
          break;
        }
    }
    return KeyEventResult.handled;
  }

  KeyEventResult _press(_MenuEntryState item, KeyEvent event) {
    if (event is KeyDownEvent) {
      _held = event.logicalKey;
      switch (identical(item, _keyed) ? _own : null) {
        case final own?:
          own.press?.call();
        case null:
          item.widget.onPress!();
      }
    }
    return KeyEventResult.handled;
  }

  /// Goes [by] one on, or back, through the buttons that [item], one of those
  /// [among] which it stands, has of its own, and from the first back to it.
  void _stepIn(
    _MenuEntryState item, {
    required int by,
    required List<_MenuEntryState> among,
  }) {
    final own = KeyPlace.ownOf(item.context, press: item.widget.onPress);
    final on = _own;
    final to = on == null ? by - 1 : own.indexWhere(on.isSameAs) + by;
    if (to >= own.length) return;
    if (!identical(item, _keyed)) _keyOn(item, among: among);
    _ownOn(to < 0 ? null : own[to]);
    item._draws();
  }

  void _ownOn(KeyPlace? place) {
    _own?.light(on: false);
    _own = place?..light(on: true);
    if (place != null) _followOwn();
  }

  /// Once the button it's on has gone and its item stays, the keyboard is on
  /// the item again: looked at after each frame there is.
  void _followOwn() {
    if (_following) return;
    _following = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _following = false;
      final own = _own;
      if (own == null || !_open.contains(this)) return;
      if (own.press != null) return _followOwn();
      _ownOn(null);
      _keyed?._draws();
    });
  }

  /// Tab closes it, and the menus it opened from, and goes on from what has
  /// the focus; in a terminal, where it'd be typed, it only closes them.
  KeyEventResult _goOn() {
    var menu = this;
    while (true) {
      final over = menu._overMenu;
      menu._close!();
      final next = _open.lastOrNull;
      if (!over || next == null || identical(next, menu)) break;
      menu = next;
    }
    final focus = FocusManager.instance..applyFocusChangesIfNeeded();
    return focus.primaryFocus is TakenFocusNode
        ? KeyEventResult.handled
        : KeyEventResult.ignored;
  }

  /// Whether nothing that opened over the window since it did, as a note's
  /// dialog, is open still.
  bool get _onTop =>
      identical(_open.lastOrNull, this) &&
      identical(LentKeys.last, _over) &&
      _takes!();

  /// Whether it opened from another menu's item.
  bool get _overMenu {
    final at = _open.indexOf(this);
    return at > 0 && _open[at - 1]._inOrder().isNotEmpty;
  }

  /// Whether you write in it, or in the field it drops from.
  bool get _writes {
    final context = FocusManager.instance.primaryFocus?.context;
    if (context == null || !context.mounted) return false;
    if (context.findAncestorStateOfType<EditableTextState>() == null) {
      return false;
    }
    return _dropsFromField || identical(_Menu.of(context), this);
  }

  /// Its items that can be pressed, as they're read: from the top down, and
  /// from the start of a line to its end.
  List<_MenuEntryState> _inOrder() {
    final placed = [
      for (final entry in _entries)
        if (entry._standsAt case final at?) (entry: entry, at: at),
    ];
    placed.sort(
      (one, two) => (one.at.dy - two.at.dy).abs() > 1
          ? one.at.dy.compareTo(two.at.dy)
          : one.at.dx.compareTo(two.at.dx),
    );
    return [for (final (:entry, at: _) in placed) entry];
  }

  /// The keyboard goes on [item], one of those [among] which it stands, or on
  /// none.
  void _keyOn(_MenuEntryState? item, {List<_MenuEntryState> among = const []}) {
    final was = _keyed;
    if (item != null) {
      _has = true;
      _starts = false;
    }
    _ownOn(null);
    _keyed = item;
    _stood = among;
    for (final each in {was, item, _pointed}) {
      each?._draws();
    }
    _tells();
  }

  /// The pointer moved over [item], which takes the light from the keyboard's.
  void _pointedOn(_MenuEntryState item) {
    _pointed = item;
    _starts = false;
    if (_keyed != null) _keyOn(null);
  }

  /// Its items came or went: after the frame, a menu a key opened starts on its
  /// first; and where the item the keyboard was on has gone, it goes on the one
  /// in its place, or, all of them gone, as a goal's for a loop's intervals, on
  /// the first of what came.
  void _settle() {
    if (_settling || !_has) return;
    _settling = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _settling = false;
      final keyed = _keyed;
      if (!_open.contains(this) || !_starts && keyed == null) return;
      final items = _inOrder();
      if (items.isEmpty || items.contains(keyed)) return;
      if (_writes) return _keyOn(null);
      final stays = _stood.any((each) => each != keyed && items.contains(each));
      final at = stays ? _stood.indexOf(keyed!) : 0;
      _keyOn(items[at.clamp(0, items.length - 1)], among: items);
    });
  }

  void _came(_MenuEntryState item) {
    _entries.add(item);
    _settle();
  }

  void _went(_MenuEntryState item) {
    _entries.remove(item);
    if (identical(_pointed, item)) _pointed = null;
    _settle();
  }
}

/// Hears the keys for the menu open last ([MenuKeys]), under [child], the
/// window's screens, before what has the focus does; and whether a key or a
/// press opens a menu.
class HearsMenuKeys extends StatefulWidget {
  const HearsMenuKeys({super.key, required this.child});

  final Widget child;

  @override
  State<HearsMenuKeys> createState() => _HearsMenuKeysState();
}

class _HearsMenuKeysState extends State<HearsMenuKeys> {
  final _focus = FocusManager.instance;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_keyed);
    _focus.addEarlyKeyEventHandler(MenuKeys._heard);
    GestureBinding.instance.pointerRouter.addGlobalRoute(_pressed);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_keyed);
    _focus.removeEarlyKeyEventHandler(MenuKeys._heard);
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_pressed);
    MenuKeys._last = null;
    MenuKeys._held = null;
    super.dispose();
  }

  // Its own, not one for every window: another takes this one's place before
  // this one goes, as the demo's does, and would lose what it listens by as this
  // one stops.
  bool _keyed(KeyEvent event) {
    if (event is KeyDownEvent) MenuKeys._last = event.logicalKey;
    return false;
  }

  void _pressed(PointerEvent event) {
    if (event is PointerDownEvent) MenuKeys._last = null;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Holds, over [child], what a popover floats, the [keys] of the menu it may
/// be.
class MenuHeld extends InheritedWidget {
  const MenuHeld({super.key, required this.keys, required super.child});

  final MenuKeys keys;

  /// [child], what a menu's panel at [context] holds, whose items its popover's
  /// keys go through: a panel's alone, as a sheet you write in is none. Outside
  /// a popover, it's [child] alone.
  static Widget panel(BuildContext context, Widget child) =>
      switch (context.dependOnInheritedWidgetOfExactType<MenuHeld>()?.keys) {
        final keys? => _Menu(keys: keys, child: child),
        null => child,
      };

  @override
  bool updateShouldNotify(MenuHeld oldWidget) =>
      !identical(keys, oldWidget.keys);
}

/// Over a menu's items, the keys that go through them.
class _Menu extends InheritedWidget {
  const _Menu({required this.keys, required super.child});

  final MenuKeys keys;

  static MenuKeys? of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_Menu>()?.keys;

  @override
  bool updateShouldNotify(_Menu oldWidget) => !identical(keys, oldWidget.keys);
}

/// Over a field in a menu that completes what you type in a list of its own
/// under it, as a folder's path: while you write in it, every key is the
/// field's, ↑, ↓ and Tab too, which go through that list and not the menu's
/// items ([MenuKeys]). Outside a menu it's [child] alone.
class KeepsKeys extends InheritedWidget {
  const KeepsKeys({super.key, required super.child});

  /// Whether what [node] is on stands under one.
  static bool has(FocusNode? node) =>
      node?.context?.getElementForInheritedWidgetOfExactType<KeepsKeys>() !=
      null;

  @override
  bool updateShouldNotify(KeepsKeys oldWidget) => false;
}

/// An item of a menu for the keyboard ([MenuKeys]): [child], which it calls by
/// [label] and presses by [onPress], none for one that can't be picked. Kept in
/// sight in what scrolls as the keyboard comes on it, it draws itself as it
/// does under the pointer, by [litOf], and says so to a screen reader, by
/// [focusedOf]. Outside a menu it's [child] alone.
class MenuEntry extends StatefulWidget {
  const MenuEntry({
    super.key,
    required this.label,
    required this.onPress,
    required this.child,
  });

  final String label;
  final VoidCallback? onPress;
  final Widget child;

  /// Whether what the pointer is on, or not, [hovered], is lit at [context]:
  /// in an item, while the keyboard is on it, and never while that's on
  /// another.
  static bool litOf(BuildContext context, {required bool hovered}) =>
      switch (_Light.of(context)) {
        _Lit.keyed || _Lit.within => true,
        _Lit.elsewhere => false,
        null => hovered,
      };

  /// Whether the keyboard is on the item at [context], for its [Semantics];
  /// null where it isn't.
  static bool? focusedOf(BuildContext context) =>
      _Light.of(context) == _Lit.keyed ? true : null;

  /// Whether [context] is in a menu's item.
  static bool holds(BuildContext context) =>
      context.getElementForInheritedWidgetOfExactType<_Light>() != null;

  /// [child], in what may be an item at [context], which its light isn't for,
  /// as the buttons at its end.
  static Widget apart(BuildContext context, Widget child) =>
      holds(context) ? _Light(lit: null, child: child) : child;

  @override
  State<MenuEntry> createState() => _MenuEntryState();
}

class _MenuEntryState extends State<MenuEntry> {
  MenuKeys? _menu;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final menu = context.dependOnInheritedWidgetOfExactType<_Menu>()?.keys;
    if (identical(menu, _menu)) return;
    _menu?._went(this);
    _menu = menu?.._came(this);
  }

  @override
  void didUpdateWidget(MenuEntry oldWidget) {
    super.didUpdateWidget(oldWidget);
    if ((widget.onPress == null) != (oldWidget.onPress == null)) {
      _menu?._settle();
    }
  }

  @override
  void dispose() {
    _menu?._went(this);
    super.dispose();
  }

  /// Where it stands in its menu while it can be pressed; null while it can't,
  /// or as it goes.
  Offset? get _standsAt {
    if (!mounted ||
        widget.onPress == null ||
        Leaving.of(context) ||
        ViewSwap.goingOf(context)) {
      return null;
    }
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return null;
    final menu = context
        .getElementForInheritedWidgetOfExactType<_Menu>()
        ?.findRenderObject();
    return box.localToGlobal(Offset.zero, ancestor: menu);
  }

  /// What opens the menu it has of its own.
  VoidCallback? get _opensOwn =>
      switch (context.getInheritedWidgetOfExactType<OwnMenu>()) {
        final own? when identical(own.within, _menu) => own.onOpen,
        _ => null,
      };

  /// What it was last drawn by.
  _Lit? _drawn;

  _Lit? get _lit => switch (_menu?._keyed) {
    null => null,
    final keyed when identical(keyed, this) =>
      _menu?._own == null ? _Lit.keyed : _Lit.within,
    _ => _Lit.elsewhere,
  };

  /// Draws itself again where the light came on it or went from it.
  void _draws() {
    if (!mounted || _lit == _drawn) return;
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) => _draws());
    } else {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final menu = _menu;
    if (menu == null) return widget.child;
    final lit = _drawn = _lit;
    return MouseRegion(
      onEnter: (_) {
        menu._pointed = this;
        _draws();
      },
      // It moves over it, rather than coming to stand on it as the list goes
      // by under it.
      onHover: (_) => menu._pointedOn(this),
      onExit: (_) {
        if (identical(menu._pointed, this)) menu._pointed = null;
      },
      child: KeptInSight(
        kept: lit == _Lit.keyed || lit == _Lit.within,
        under: Popover.inSheet(context) ? SheetFade.fade : 0,
        child: _Light(lit: lit, child: widget.child),
      ),
    );
  }
}

/// Where a menu's light is while the keyboard has it: on the item, on a button
/// of the item's own, which stays lit under it, or on another.
enum _Lit { keyed, within, elsewhere }

/// What of a menu's light an item draws itself by; null while the pointer has
/// it.
class _Light extends InheritedWidget {
  const _Light({required this.lit, required super.child});

  final _Lit? lit;

  static _Lit? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_Light>()?.lit;

  @override
  bool updateShouldNotify(_Light oldWidget) => lit != oldWidget.lit;
}

/// Over [child], which has a menu of its own that → opens by [onOpen]: an item
/// [within] a menu, as a live page's row in the phone's sheet ([MenuKeys]); a
/// list's row, or what a hover lists something over, as Staged ([KeyStops]).
class OwnMenu extends InheritedWidget {
  OwnMenu.at(
    BuildContext context, {
    super.key,
    required this.onOpen,
    required super.child,
  }) : within = _Menu.of(context);

  final MenuKeys? within;

  /// None where it has none for now.
  final VoidCallback? onOpen;

  @override
  bool updateShouldNotify(OwnMenu oldWidget) => false;
}
