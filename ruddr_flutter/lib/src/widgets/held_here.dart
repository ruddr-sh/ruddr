import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';

/// What you began that this window alone holds, which the next start of
/// Ruddr would open without: a page's changes that wait for Save, a sheet
/// that's open, picks on a decision with nothing written beside them. Each
/// place that holds some joins it, and says whether it does as it's asked. A
/// new version that comes by itself waits while [any] does
/// (goes_on_closed.dart), or while what you write in a box does
/// (draft_sync.dart, holdsYours).
abstract final class HeldHere {
  static final _places = <_Place>{};

  /// Joins a place that [holds] something of yours, or not, when it's asked.
  /// What it returns leaves.
  static VoidCallback join(bool Function() holds) {
    final place = _Place(holds);
    _places.add(place);
    return () => _places.remove(place);
  }

  /// Whether any place holds something of yours now.
  static bool get any => _places.any((place) => place.holds());
}

/// A place in [HeldHere], left by itself even when another joins with the
/// same callback.
final class _Place {
  _Place(this.holds);

  final bool Function() holds;
}

/// Joins [HeldHere] for as long as the widget is built, [holds] as it was
/// last built with.
void useHeldHere(bool Function() holds) {
  final asked = useRef(holds)..value = holds;
  useEffect(() => HeldHere.join(() => asked.value()), const []);
}
