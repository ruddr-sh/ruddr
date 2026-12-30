import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';

/// An ask to put you in a box, one of its own each time you ask, as Edit on a
/// draft makes or a chat opened from its row. The first box that takes the keys
/// for it answers it, and no box does again: what asked may keep it for as long
/// as it likes, and a box built again, as a thread's card the code scrolls back
/// to, leaves the keys where you have them (A716).
class KeysAsk {
  bool _answered = false;
}

/// Has the box in [focus] answer [ask], the one it's built with and each other
/// after it, unless a box did already: it takes the keys, once its field is in
/// the tree.
void useKeysAsk(KeysAsk? ask, FocusNode focus) => useEffect(() {
  if (ask == null || ask._answered) return null;
  void moved() {
    if (focus.hasFocus) ask._answered = true;
  }

  focus
    ..addListener(moved)
    ..requestFocus();
  moved();
  return () => focus.removeListener(moved);
}, [ask]);
