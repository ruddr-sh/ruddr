import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/gestures.dart' show GestureBinding;
import 'package:flutter/widgets.dart';

import '../theme/motion.dart';

/// The one rule of what a hover opens, a list, a card, a peek or a bar
/// (A259; the owner, 2026-12-07: "Hover is showing too fast, everywhere.
/// It makes a passing mouse sometimes show unexpected content"):
///
/// - It shows only once the pointer has rested on its element for [wait],
///   staying within [slop] of where the wait began: each move past that
///   begins the wait again, so a pointer passing over opens nothing, and a
///   hand's tremble holds nothing off.
/// - Once it shows, leaving the element closes it [leaveAfter] later,
///   unless the pointer comes back to the element, or into what opened,
///   which keeps it.
/// - A press on the element, a click, a right-click or a drag that begins
///   there, ends the wait, and nothing opens there until the pointer has
///   left the element and come back: you're past looking at it (the owner,
///   2026-12-29: "I still can't click on a chat on the chat list without
///   seeing the hover of pending decisions"; L740).
/// - A wait that comes due late, the app busy meanwhile, opens nothing yet:
///   the pointer may have left with its leaving still to be heard, so it
///   waits [heardWithin] more, and opens what the pointer is still on then.
/// - Where the keyboard opens it too ([keysCome]), the two hold it each on its
///   own: what one of them waits for or opened stays as the other leaves (A801).
///
/// What the pointer rests on is [T], as a code's name is, or the element
/// itself where it opens one thing: moving onto another begins the wait
/// again. Tips keep their own wait, and the phone's long press its own.
class HoverRest<T extends Object> {
  HoverRest({
    required this.onRest,
    this.onLeave,
    this.wait = Motion.hoverDelay,
  });

  /// How far the pointer moves from where the wait began, and still rests.
  static const slop = 4.0;

  /// How long what opened stays once the pointer has left its element, or
  /// it, for the pointer to cross between them.
  static const leaveAfter = Duration(milliseconds: 120);

  /// How long after its time a wait may come due and count as on time, and
  /// how long one that came later waits again, for what the pointer did
  /// while the app was busy to be heard.
  static const heardWithin = Duration(milliseconds: 50);

  /// How long the pointer rests before what it rests on opens.
  final Duration wait;

  /// Opens what the pointer rested on.
  final void Function(T on) onRest;

  /// Closes what opened, once the pointer has left it and its element;
  /// none where what opened folds by rules of its own, as a margin's card.
  final VoidCallback? onLeave;

  /// The element the pointer is on, until it leaves it, and whether it was
  /// pressed there since it came.
  T? _over;
  var _pressed = false;

  /// What the pointer waits on or rested on, and where its wait began, while
  /// it waits.
  T? _on;
  Offset? _from;
  Timer? _waiting;
  Timer? _leaving;

  /// Whether the pointer is in what opened, and whether the keys, on the
  /// element, hold its wait or what it opened, until they leave it or that
  /// closes.
  var _inOpened = false;
  var _keyed = false;

  /// What the pointer waits on, until it has rested there.
  T? get waiting => _waiting == null ? null : _on;

  /// The pointer is at [position], on [on], or on nothing that opens: on
  /// another, its wait begins; on the same, it begins again past [slop]
  /// from where it began, until it has rested. What opened stays, the
  /// pointer back on its element.
  void move(Offset position, T? on) {
    if (on == null) return leave();
    _leaving?.cancel();
    if (on != _over) _come(on);
    if (_pressed) return;
    if (on != _on) {
      _on = on;
      return _begin(position, on);
    }
    final from = _from;
    if (from != null && (position - from).distance > slop) {
      _begin(position, on);
    }
  }

  void _begin(Offset position, T on) {
    _from = position;
    _wait(on, wait);
  }

  /// Opens [on] in [time], if the pointer is still on it then: one that comes
  /// due later than [heardWithin] after that waits again, for as long.
  void _wait(T on, Duration time) {
    _waiting?.cancel();
    final since = clock.stopwatch()..start();
    _waiting = Timer(time, () {
      if (since.elapsed > time + heardWithin) return _wait(on, heardWithin);
      _waiting = null;
      _from = null;
      onRest(on);
    });
  }

  /// The keys came onto [on]: they wait there as the pointer does, or share the
  /// wait it's in, which its moves no longer begin again.
  void keysCome(T on) {
    _leaving?.cancel();
    _keyed = true;
    if (on != _on) {
      _on = on;
      _wait(on, wait);
    }
    _from = null;
  }

  /// The keys left the element: their wait ends, and what opened closes, as when
  /// the pointer leaves, unless the pointer is on the element or in what opened.
  void keysGo() {
    if (!_keyed) return;
    _keyed = false;
    if (_over == null && !_inOpened) leave();
  }

  /// The pointer came onto [on], where a press is heard until it leaves.
  void _come(T on) {
    if (_over == null) {
      GestureBinding.instance.pointerRouter.addGlobalRoute(_heard);
    }
    _over = on;
    _pressed = false;
  }

  /// The pointer is on no element.
  void _go() {
    if (_over == null) return;
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_heard);
    _over = null;
    _pressed = false;
  }

  /// A press while the pointer is on the element ends its wait there.
  void _heard(PointerEvent event) {
    if (event is! PointerDownEvent) return;
    _pressed = true;
    _waiting?.cancel();
    _waiting = null;
    _from = null;
  }

  /// The pointer left the element, or what opened: its wait ends, and what
  /// opened closes [leaveAfter] later, unless the pointer comes back. Its
  /// moves on, over what opens nothing, keep that time: they never put the
  /// close off.
  void leave() {
    _go();
    _inOpened = false;
    if (_keyed) return;
    _end();
    if (_leaving?.isActive ?? false) return;
    if (onLeave case final onLeave?) _leaving = Timer(leaveAfter, onLeave);
  }

  /// The pointer came into what opened: it stays.
  void stay() {
    _inOpened = true;
    _leaving?.cancel();
  }

  /// What opened closed by rules of its own, as a tip its name's language
  /// says nothing of: what would close it goes, and a wait on another goes
  /// on.
  void closed() {
    _inOpened = false;
    _leaving?.cancel();
  }

  /// What opened closes or gives way otherwise, as to a definition: the
  /// wait and the leaving end, and the next move begins a wait, but on an
  /// element pressed since the pointer came onto it.
  void cancel() {
    _inOpened = false;
    _keyed = false;
    _end();
    _leaving?.cancel();
  }

  void _end() {
    _waiting?.cancel();
    _waiting = null;
    _on = null;
    _from = null;
  }

  void dispose() {
    _go();
    cancel();
  }
}

/// [child], an element that opens what [rest] opens once the pointer rests
/// on it, as [on].
class RestsOn<T extends Object> extends StatelessWidget {
  const RestsOn({
    super.key,
    required this.rest,
    required this.on,
    this.cursor = MouseCursor.defer,
    required this.child,
  });

  final HoverRest<T> rest;
  final T on;
  final MouseCursor cursor;
  final Widget child;

  @override
  Widget build(BuildContext context) => MouseRegion(
    cursor: cursor,
    onEnter: (event) => rest.move(event.position, on),
    onHover: (event) => rest.move(event.position, on),
    onExit: (_) => rest.leave(),
    child: child,
  );
}

/// [child], what [rest] opened, which stays while the pointer is in it.
class KeepsOpen extends StatelessWidget {
  const KeepsOpen({super.key, required this.rest, required this.child});

  final HoverRest<Object> rest;
  final Widget child;

  @override
  Widget build(BuildContext context) => MouseRegion(
    onEnter: (_) => rest.stay(),
    onExit: (_) => rest.leave(),
    child: child,
  );
}
