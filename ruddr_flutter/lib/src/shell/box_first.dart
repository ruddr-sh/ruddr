import 'package:flutter/scheduler.dart' show SchedulerBinding;
import 'package:flutter/widgets.dart';

import '../widgets/fold.dart' show Fold;
import '../widgets/popover.dart' show SheetPanel, SheetSizes;
import '../widgets/zoom.dart' show inShortWindow;
import 'composer.dart' show BoxRoomsShort;

/// Gives a box you write in all the room a keyboard leaves, in a window that
/// short, as a phone turned sideways is, where that room doesn't hold the
/// box's least, one of its lines with the rest of it: your words and their
/// button come first (phone.md; A418), so all that stands over the box goes
/// out of sight, whole. It's back as the keyboard goes, or as the window's
/// size changes, as when you turn the phone, the next layout deciding again
/// for the new one. A page's sheet does it, and a phone's screen ([BoxFirst]).
mixin GivesBoxAll<T extends StatefulWidget> on State<T> {
  /// Whether its box has all the room: from when the box was short of it
  /// until the keyboard goes or the window's size changes from [_givenIn],
  /// whatever the room the box then has.
  bool get givesAll => _givesAll;
  var _givesAll = false;

  /// The window's size when it gave all of it.
  Size? _givenIn;

  /// Whether the box was last told short of room.
  var _short = false;

  /// Where it says whether it gives all of it, for its place to put away
  /// what stands over it.
  ValueNotifier<bool>? get toldGivesAll;

  /// Whether you write in its box, rather than elsewhere in the window.
  bool get writes => true;

  /// Whether it gives its box all the room in this window: a short one, as a
  /// phone's turned sideways is.
  bool get givesHere => inShortWindow(context);

  /// Its box is [short] of room, or no longer is ([BoxRoomsShort]).
  void boxShort(bool short) {
    _short = short;
    decide();
  }

  /// Gives its box all the room where it's to have it.
  void decide() {
    if (!mounted || !_short || _givesAll || !writes) return;
    if (MediaQuery.viewInsetsOf(context).bottom <= 0) return;
    if (!givesHere) return;
    _givenIn = MediaQuery.sizeOf(context);
    setState(() => _givesAll = true);
    toldGivesAll?.value = true;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    // Its place is told once this frame is built.
    if (_givesAll &&
        (keyboard <= 0 || MediaQuery.sizeOf(context) != _givenIn)) {
      _givesAll = false;
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_givesAll) toldGivesAll?.value = false;
      });
    } else if (_short && !_givesAll && keyboard > 0) {
      // Short of room before the keyboard came up.
      SchedulerBinding.instance.addPostFrameCallback((_) => decide());
    }
  }
}

/// Whether the box in [child] has all the room a keyboard leaves
/// ([GivesBoxAll]), for what stands in that room with it.
class BoxHasAll extends InheritedWidget {
  const BoxHasAll({super.key, required this.all, required super.child});

  final bool all;

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<BoxHasAll>()?.all ?? false;

  @override
  bool updateShouldNotify(BoxHasAll oldWidget) => all != oldWidget.all;
}

/// What a phone's screen holds under its head, [child], whose box takes all
/// the room the keyboard leaves while you write in it where it's short
/// ([GivesBoxAll]): it says so in [givesAll], and the screen puts its head
/// away meanwhile. The keyboard's steps build none of [child] (A178).
class BoxFirst extends StatefulWidget {
  const BoxFirst({super.key, required this.givesAll, required this.child});

  final ValueNotifier<bool> givesAll;
  final Widget child;

  @override
  State<BoxFirst> createState() => _BoxFirstState();
}

class _BoxFirstState extends State<BoxFirst> with GivesBoxAll {
  /// Whether something in it has the focus: a field in the screen's head,
  /// as a chat's name or its Find, keeps the head you type in.
  var _focused = false;

  @override
  bool get writes => _focused;

  /// A screen's head goes in any window its box is short in, as on a small
  /// phone upright with its text large (A649).
  @override
  bool get givesHere => true;

  @override
  ValueNotifier<bool> get toldGivesAll => widget.givesAll;

  @override
  Widget build(BuildContext context) => Focus(
    canRequestFocus: false,
    skipTraversal: true,
    includeSemantics: false,
    onFocusChange: (focused) {
      _focused = focused;
      decide();
    },
    child: BoxHasAll(
      all: givesAll,
      child: BoxRoomsShort(onShort: boxShort, child: widget.child),
    ),
  );
}

/// A sheet that holds a box you write in, [child], on the desktop and the
/// phone ([SheetPanel]): on the phone, its box takes all the room the
/// keyboard leaves where it's short ([GivesBoxAll]), the sheet's grab and
/// what [child] puts away ([BoxHasAll]) out of sight meanwhile (L686).
class BoxSheet extends StatefulWidget {
  const BoxSheet({
    super.key,
    required this.width,
    required this.padding,
    this.phoneSides = SheetSizes.side,
    this.onPage = false,
    this.line,
    required this.child,
  });

  final double width;
  final EdgeInsets padding;
  final double phoneSides;

  /// Its ground and its line on the desktop ([SheetPanel]).
  final bool onPage;
  final Color? line;
  final Widget child;

  @override
  State<BoxSheet> createState() => _BoxSheetState();
}

class _BoxSheetState extends State<BoxSheet> with GivesBoxAll {
  @override
  ValueNotifier<bool>? get toldGivesAll => null;

  @override
  Widget build(BuildContext context) => SheetPanel(
    width: widget.width,
    padding: widget.padding,
    phoneSides: widget.phoneSides,
    onPage: widget.onPage,
    line: widget.line,
    tight: givesAll,
    child: BoxHasAll(
      all: givesAll,
      child: BoxRoomsShort(onShort: boxShort, child: widget.child),
    ),
  );
}

/// What stands over a box in its sheet, [child], and the room under it,
/// [gap]: out of sight while the box has all the room ([BoxHasAll]).
class OverBox extends StatelessWidget {
  const OverBox({super.key, required this.gap, required this.child});

  final double gap;
  final Widget child;

  @override
  Widget build(BuildContext context) => Fold(
    cutsOpen: false,
    child: BoxHasAll.of(context)
        ? null
        : Padding(
            padding: EdgeInsets.only(bottom: gap),
            child: child,
          ),
  );
}
