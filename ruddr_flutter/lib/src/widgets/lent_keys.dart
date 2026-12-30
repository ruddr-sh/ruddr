import 'dart:async';

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// The keys as something opens over the window, a menu, a sheet, the note's
/// dialog, an image opened whole or the rail's Find: it only borrows them
/// ([borrow]), and gives them back as it closes ([giveBack]) to what had
/// them, a box or a terminal, whatever closes it (A394, round 4; A565). One
/// rule for all that opens so:
///
/// - A press that opens it borrows them too, though it took them first from
///   the box or the terminal it was outside of ([pressed]). One that opens
///   nothing took them for good, and one that closes it brings them back
///   ([closedByPress]).
/// - You put them elsewhere while it's open, as in another box: that has
///   them as it closes.
/// - What had them has gone meanwhile: what shows now has them, on the
///   desktop ([lenderGone]).
class LentKeys {
  LentKeys({required this.within, this.tab = TabStays.inside});

  /// What has the focus while any part of what opened does; null for a route
  /// of its own, which tells that by itself.
  final FocusNode? Function()? within;

  /// Where Tab goes while it's open.
  final TabStays tab;

  /// Whether Tab stays in it now.
  bool get holdsTab => switch (tab) {
    TabStays.inside => true,
    TabStays.whileThere => switch (FocusManager.instance.primaryFocus) {
      final now? => _has(now),
      null => false,
    },
    TabStays.nowhere => false,
  };

  /// Whether something open gives the keys back to [node] as it closes.
  static bool lends(FocusNode node) =>
      _open.any((each) => identical(each._from, node));

  /// What lent them, [from], has gone, and [instead] stands in its place: that
  /// has them as what's open closes.
  static void lendsInstead(FocusNode from, FocusNode instead) {
    for (final each in _open) {
      if (identical(each._from, from)) each._from = instead;
    }
  }

  /// Those open, the last to open last.
  static final _open = <LentKeys>[];

  /// What had the keys as you last pressed, until your next key.
  static FocusNode? _pressedFrom;

  /// What was given them back just now, for the press under way.
  static FocusNode? _back;

  /// How many opened so far, but by the pointer's rest, and as of your last
  /// press.
  static var _opened = 0;
  static var _openedByPress = 0;

  /// What opened last and is open still, but by the pointer's rest; null for
  /// nothing.
  static LentKeys? get last => _open.where((each) => !each._rested).lastOrNull;

  /// Tells as something closes and what lent it the keys has gone.
  static final lenderGone = _LenderGone();

  FocusNode? _from;

  /// Whether the pointer's rest opened it, which takes the keys from nothing.
  var _rested = false;

  FocusManager? _hears;

  /// You press, before the press moves the keys: what it opens borrows them
  /// from what has them now, or, where nothing has, from what lent them to
  /// what you press in. Returns what has them back where the press closed
  /// what had borrowed them ([closedByPress]).
  static FocusNode? pressed() {
    final now = FocusManager.instance.primaryFocus;
    _pressedFrom = _isPlace(now) ? now : _open.lastOrNull?._from;
    _openedByPress = _opened;
    return _back;
  }

  /// The click whose press closed something is over, and has left the keys
  /// nowhere, or on words you only read: [back] has them, unless the click
  /// opened something else.
  static void closedByPress(FocusNode back) {
    if (_opened == _openedByPress) give(back);
  }

  /// You type: your last press opens nothing any more.
  static void typed() => _pressedFrom = null;

  /// Whether [node] is in what opened over the window, which has the keys
  /// only until it closes.
  static bool holds(FocusNode node) {
    final context = node.context;
    if (context == null || !context.mounted) return false;
    return ModalRoute.of(context) is PopupRoute ||
        _open.any((each) => each._has(node));
  }

  bool _has(FocusNode node) {
    final within = this.within?.call();
    return within != null && node.ancestors.contains(within);
  }

  /// Whether [node] is a place of its own, no scope, which the keys stand in
  /// while nothing has them.
  static bool _isPlace(FocusNode? node) =>
      node != null && node is! FocusScopeNode;

  /// What has the keys now, or had them as the press under way began, though
  /// the press took them from it; null for nothing.
  static FocusNode? get holder {
    final now = FocusManager.instance.primaryFocus;
    return _isPlace(now) ? now : _pressedFrom;
  }

  /// It opens, by the pointer's rest where it [rested].
  void borrow({bool rested = false}) {
    final manager = FocusManager.instance;
    // What closed just before it, as the menu whose item opens it, gave them
    // back.
    if (SchedulerBinding.instance.schedulerPhase !=
        SchedulerPhase.persistentCallbacks) {
      manager.applyFocusChangesIfNeeded();
    }
    leave();
    final now = manager.primaryFocus;
    _rested = rested;
    _from = rested ? now : holder ?? now;
    _open.add(this);
    if (!rested) _opened++;
    _hears = manager..addListener(_moved);
    // With them still, it would hear Escape before what opened does.
    if (_from case final TakenFocusNode from when from.hasFocus && !rested) {
      from.unfocus();
    }
  }

  void _moved() {
    final now = _hears?.primaryFocus;
    if (now != null && _isPlace(now) && !holds(now)) _from = now;
  }

  /// It closes: what lent it the keys has them back.
  void giveBack() {
    final from = _from;
    final at = _open.indexOf(this);
    final over = at < 0
        ? null
        : _open.skip(at + 1).where((each) => !each._rested).firstOrNull;
    leave();
    final now = FocusManager.instance.primaryFocus;
    final inIt = now != null && _has(now);
    if (over != null) {
      // What opened from it since, as a menu's item opens a sheet, gives
      // them back in its place.
      final lent = over._from;
      if (!_isPlace(lent) || _has(lent!)) over._from = from;
    } else if (from != null) {
      if (_isPlace(from)) {
        _back = from;
        scheduleMicrotask(() => _back = null);
      }
      if (identical(from, now) || give(from)) return;
      if (_isPlace(from)) lenderGone._tell();
    }
    if (inIt) now.unfocus();
  }

  /// What's being given the keys, until it has them.
  static FocusNode? _gives;

  /// Whether [node] has the keys now as they were given to it ([give]), by no
  /// click, key or ask of yours that went into it.
  static bool gave(FocusNode? node) => node != null && identical(node, _gives);

  /// Gives [to] the keys, a terminal too, and returns whether it takes them:
  /// as what opened over the window closes, or as the view it's in, which
  /// went with them, comes back (L690).
  static bool give(FocusNode to) {
    final taken = to is TakenFocusNode;
    if (!(to.context?.mounted ?? false)) return false;
    if (!(taken ? to.mayTake : to.canRequestFocus)) return false;
    _gives = to;
    taken ? to.take() : to.requestFocus();
    // After the manager's own, which gives them to what asked last.
    scheduleMicrotask(() {
      if (gave(to)) _gives = null;
    });
    return true;
  }

  /// It goes, and gives nothing back.
  void leave() {
    _open.remove(this);
    _hears?.removeListener(_moved);
    _hears = null;
    _from = null;
  }
}

/// Where Tab goes while something is open over the window ([KeyStops]).
enum TabStays {
  /// Through what's in it alone, as in a sheet.
  inside,

  /// Through what's in it, while the keys are there: what stands beside the
  /// rest of the window, which goes on working, as the note's dialog.
  whileThere,

  /// Through the window as ever, which it's a part of, as the rail's Find.
  nowhere,
}

class _LenderGone extends ChangeNotifier {
  void _tell() => notifyListeners();
}

/// The focus of what has the keys only as [take] gives them to it, as a
/// terminal by a click in it: nothing else does, neither a drag that selects
/// in it nor Flutter, as what has them goes. It keeps them while the window
/// is behind another.
class TakenFocusNode extends FocusNode {
  TakenFocusNode({super.debugLabel}) {
    addListener(_moved);
  }

  /// Whether [take] just asked for them, until it has them, or what asked
  /// after it.
  var _taking = false;

  /// Whether the window went behind another as it had them: they come back
  /// with the window.
  var _waits = false;

  /// Whether [take] would give them to it: it's in what takes keys now.
  bool get mayTake => super.canRequestFocus;

  @override
  bool get canRequestFocus =>
      (_taking || _waits || hasFocus) && super.canRequestFocus;

  void take() {
    _taking = true;
    requestFocus();
    // After the manager's own, which gives them to what asked last.
    scheduleMicrotask(() => _taking = false);
  }

  void _moved() {
    final life = WidgetsBinding.instance.lifecycleState;
    _waits = !hasFocus && life != null && life != AppLifecycleState.resumed;
  }
}
