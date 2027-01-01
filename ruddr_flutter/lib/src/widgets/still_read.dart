import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/widgets.dart';

/// Where one of what you read down a scroll stands, a block of a decision's
/// or a row of code, as it was last laid out: from [top] to [foot], and
/// whether it [leaves], folding away.
typedef StillPlace<T> = ({T what, double top, double foot, bool leaves});

/// Which of what you read down a scroll stays where it stands in the view,
/// whatever changes around it (A434, A567, A575):
///
/// - the one the pointer or your finger rests on, at the scroll's top too;
/// - else, once you scrolled, the one you tapped last, or the first whole
///   in sight, or the first whose head is, or the one that fills the view,
///   until you scroll again;
/// - none at the scroll's top with neither, where what opens shows.
///
/// What rests on it is told by a [RestsOn] around the scroll.
class StillRead<T extends Object> {
  /// Where the pointer or your finger rests, down the scroll's view, and
  /// whether it scrolled since you pressed; the one you pressed last, and
  /// the one that has stayed without either ([keeps]), until you scroll.
  Offset? _on;
  var _swiped = false;
  T? _pressed;
  T? _kept;

  void restsAt(Offset on) {
    _on = on;
    _pressed = _kept = null;
  }

  void restsNowhere() => _on = _pressed = _kept = null;

  void presses() => _swiped = false;

  /// You let go of the one [under] finds, a pointer that [hovers] still
  /// resting there.
  void lifts(T? Function(Offset on) under, {required bool hovers}) {
    if (_on case final on? when !_swiped) _pressed = under(on);
    if (!hovers) _on = null;
  }

  /// It scrolled: what you read is another.
  void scrolled() {
    _swiped = true;
    _pressed = _kept = null;
  }

  /// [what] stayed as something around it changed: it does until you scroll,
  /// whatever comes whole into sight over it meanwhile.
  void keeps(T? what) => _kept = what;

  /// The one that stays, of those that stand at [places], the view from
  /// [from] to [to] and [atTop] of its scroll; [under] finds the one the
  /// pointer rests on. While what changed around it still [moves], the one
  /// that stayed as it began does, whatever comes under the pointer
  /// meanwhile, as lines growing open from the row you clicked. Null for
  /// none.
  T? stays(
    Iterable<StillPlace<T>> places, {
    required double from,
    required double to,
    required bool atTop,
    required T? Function(Offset on) under,
    bool moves = false,
  }) {
    final sight = [
      for (final place in places)
        if (place.foot > from && place.top < to) place,
    ];
    StillPlace<T>? inSight(T? what) => what == null
        ? null
        : sight.where((place) => place.what == what).firstOrNull;
    if (moves) {
      if (inSight(_kept) case final kept?) return kept.what;
    }
    // One you pressed that leaves, as N more does, keeps its top until it's
    // gone: what comes in its place comes under it.
    final pressed = inSight(_pressed);
    if (pressed != null && pressed.leaves) return pressed.what;
    if (_on case final on?) {
      if (under(on) case final under?) return under;
    }
    if (atTop) return null;
    if (pressed != null) return pressed.what;
    if (inSight(_kept) case final kept? when !kept.leaves) return kept.what;
    // Whole in sight first, then with its head there, each the highest;
    // then the last that starts over the view.
    int rank(StillPlace<T> place) => place.top < from - .5
        ? 2
        : place.foot > to + .5
        ? 1
        : 0;
    StillPlace<T>? first;
    var firstRank = 3;
    for (final place in sight) {
      if (place.leaves) continue;
      final ranked = rank(place);
      final higher =
          first != null &&
          (ranked == 2 ? place.top > first.top : place.top < first.top);
      if (ranked < firstRank || (ranked == firstRank && higher)) {
        (first, firstRank) = (place, ranked);
      }
    }
    return first?.what;
  }
}

/// What's read of [block], whose [words] are each in a block of their own, as a
/// comment's paragraphs with a picture among them (A813), the view from [from] to
/// [to]: itself, while its top is in sight; gone over the view, as a comment longer
/// than it, those words, where some that stay are in sight.
List<StillPlace<T>> readOf<T extends Object>(
  StillPlace<T> block,
  List<StillPlace<T>> words, {
  required double from,
  required double to,
}) {
  final byWords =
      block.top < from - .5 &&
      words.any((each) => !each.leaves && each.foot > from && each.top < to);
  return byWords ? words : [block];
}

/// Tells where the pointer or your finger rests on [child], what you read
/// down a scroll: where it comes to rest, not where a view opens under it.
/// It hears, and takes nothing from what's under it, behind it or around it.
class RestsOn extends StatelessWidget {
  const RestsOn({
    super.key,
    required this.onRests,
    required this.onPresses,
    required this.onLifts,
    required this.onLeaves,
    required this.child,
  });

  final void Function(PointerEvent event) onRests;
  final VoidCallback onPresses;

  /// You let go, a pointer that hovers still resting there.
  final void Function({required bool hovers}) onLifts;
  final VoidCallback onLeaves;
  final Widget child;

  void _lifts(PointerEvent event) =>
      onLifts(hovers: event.kind == PointerDeviceKind.mouse);

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.translucent,
    onPointerHover: onRests,
    onPointerDown: (event) {
      onPresses();
      onRests(event);
    },
    onPointerMove: onRests,
    onPointerUp: _lifts,
    onPointerCancel: _lifts,
    // As opaque as [child] is: with `opaque: false`, it would say that nothing
    // under the pointer was hit, and what's around it would hear no press.
    child: MouseRegion(
      hitTestBehavior: HitTestBehavior.translucent,
      onExit: (_) => onLeaves(),
      child: child,
    ),
  );
}
