import 'dart:async';

import 'package:flutter/widgets.dart';

import '../theme/motion.dart';

/// How many chats' views stay built out of sight once you leave them
/// (A131): the chats you left last, each of which comes back as it stood,
/// in a frame that builds nothing of it anew.
const keptViews = 3;

/// Which chats' views stay built out of sight (A131): the window's one
/// cache, of views and never of data. A chat area keeps the views of the
/// [keptViews] chats it left last where they stand, hidden there: still,
/// taking no key, tap or focus, found by no screen reader, what they watch
/// waiting until they show again, when each takes what came meanwhile in
/// its first frame. A view is never moved to be kept, which would build it
/// again.
class KeptChats {
  /// What the chats left are known by, the last left first.
  final _left = <Object?>[];

  /// What the chats left are known by, the last left first, [keptViews] of
  /// them.
  List<Object?> get left => List.unmodifiable(_left);

  /// Whether the view of the chat known by [known] is kept.
  bool keeps(Object? known) => _left.contains(known);

  /// The chat known by [known] shows again: it is no longer one left.
  void shows(Object? known) => _left.remove(known);

  /// The chat known by [known] is left: the last left, the one left
  /// [keptViews] chats before it no longer kept.
  void leaves(Object? known) {
    _left
      ..remove(known)
      ..insert(0, known);
    if (_left.length > keptViews) _left.removeRange(keptViews, _left.length);
  }
}

/// A view of the desktop's chat area in place of the one before it: it
/// fades in, rising by [rise] of its height when that is not zero, over the
/// one before, which only fades (motion.md); [atOnce], it takes the other's
/// place with nothing moving. A chat's view that goes stays where it is,
/// hidden, while it is one of the chats left last ([KeptChats]), and the
/// next time it shows it fades in from there.
class KeptSwitcher extends StatefulWidget {
  const KeptSwitcher({
    super.key,
    required this.child,
    this.known,
    this.keeps = false,
    this.rise = 0,
    this.atOnce = false,
    this.modelOf,
  });

  /// What shows, by its key.
  final Widget child;

  /// What [child] is known by when it is a chat's view or a new chat's,
  /// which carries on in place once it starts; null for any other view.
  final Object? known;

  /// Whether [child], a chat's view, stays built out of sight once it goes.
  final bool keeps;

  final double rise;
  final bool atOnce;

  /// The model of the chat known by [known], whose view is kept as long as
  /// it is the model the view left: one that moved meanwhile, as a working
  /// agent's does, is drawn anew from it, as any chat opens, so that
  /// nothing in it changes after its first frame.
  final Object? Function(Object? known)? modelOf;

  @override
  State<KeptSwitcher> createState() => _KeptSwitcherState();
}

/// A view of a [KeptSwitcher]: the one in sight, one going, or one kept.
class _Entry {
  _Entry(this.id, this.child, this.going, this.shown);

  /// What it is known by: its chat, else its key.
  final Object? id;
  Widget child;
  var keeps = false;
  final AnimationController going;
  final CurvedAnimation shown;

  /// How far it rises as it comes, as a share of its height.
  double rise = 0;

  /// The model of its chat as it went.
  Object? left;
}

class _KeptSwitcherState extends State<KeptSwitcher>
    with TickerProviderStateMixin {
  /// The views, the one in sight last, over those going, over those kept.
  final _entries = <_Entry>[];
  _Entry? _current;
  final _kept = KeptChats();

  Object? _idOf(KeptSwitcher widget) => widget.known ?? widget.child.key;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final duration = Motion.of(context).medium;
    if (_current == null) {
      final first = _entryFor(widget)..going.value = 1;
      _entries.add(first);
      _current = first;
    }
    for (final entry in _entries) {
      entry.going.duration = duration;
    }
  }

  _Entry _entryFor(KeptSwitcher widget) {
    final going = AnimationController(
      vsync: this,
      duration: Motion.of(context).medium,
    );
    final entry = _Entry(
      _idOf(widget),
      widget.child,
      going,
      CurvedAnimation(
        parent: going,
        curve: Motion.curve,
        reverseCurve: Motion.reverseCurve,
      ),
    )..keeps = widget.keeps;
    going.addStatusListener((status) {
      if (status.isDismissed && entry != _current) setState(() => _gone(entry));
    });
    return entry;
  }

  @override
  void didUpdateWidget(KeptSwitcher oldWidget) {
    super.didUpdateWidget(oldWidget);
    final last = _current!;
    final id = _idOf(widget);
    // The same view as it stands now, or the same chat's by another key in
    // its place.
    if (id == last.id) {
      last
        ..child = widget.child
        ..keeps = widget.keeps;
      _trim();
      return;
    }
    // The view it comes back to, from where it was kept or on its way out,
    // as it stood: by another key, as the one its preview drew (A65), that
    // one in its place; one whose chat's model moved since, anew, as
    // a new one.
    var again = _entries.where((entry) => entry.id == id).firstOrNull;
    if (again != null && !identical(widget.modelOf?.call(id), again.left)) {
      _entries.remove(again);
      _dispose(again);
      again = null;
    }
    final shown = again ?? _entryFor(widget);
    shown
      ..child = widget.child
      ..keeps = widget.keeps
      ..rise = widget.rise;
    _entries
      ..remove(shown)
      ..add(shown);
    _current = shown;
    if (widget.known != null) _kept.shows(id);
    // The one that goes only fades.
    last
      ..rise = 0
      ..left = widget.modelOf?.call(last.id);
    if (last.keeps) _kept.leaves(last.id);
    if (widget.atOnce) {
      shown.going.value = 1;
      last.going.value = 0;
    } else {
      unawaited(shown.going.forward());
      unawaited(last.going.reverse());
    }
    _trim();
  }

  /// [entry] has gone out of sight: kept, while its chat is one of those
  /// left last, else gone.
  void _gone(_Entry entry) {
    if (!_entries.contains(entry)) return;
    if (entry.keeps &&
        _kept.keeps(entry.id) &&
        identical(widget.modelOf?.call(entry.id), entry.left)) {
      return;
    }
    _entries.remove(entry);
    _dispose(entry);
  }

  /// Lets the views kept go of chats no longer left last, or whose models
  /// moved since they went, which would be drawn anew as they show.
  void _trim() {
    for (final entry in [..._entries]) {
      if (entry == _current || !entry.going.isDismissed) continue;
      _gone(entry);
    }
  }

  void _dispose(_Entry entry) {
    entry.shown.dispose();
    entry.going.dispose();
  }

  @override
  void dispose() {
    for (final entry in _entries) {
      _dispose(entry);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      for (final entry in _entries)
        _EntryView(
          // Each view its own, so that one drawn anew is.
          key: ObjectKey(entry),
          kept: entry != _current && entry.going.isDismissed,
          shown: entry.shown,
          rise: entry.rise,
          child: entry.child,
        ),
    ],
  );
}

/// An entry of a [KeptSwitcher] as it fades and rises, or [kept]: hidden
/// where it stands, the same widgets around it either way, so that it is
/// never built anew.
class _EntryView extends StatelessWidget {
  const _EntryView({
    super.key,
    required this.kept,
    required this.shown,
    required this.rise,
    required this.child,
  });

  final bool kept;
  final Animation<double> shown;
  final double rise;
  final Widget child;

  @override
  Widget build(BuildContext context) => Offstage(
    offstage: kept,
    child: TickerMode(
      enabled: !kept,
      child: ExcludeFocus(
        excluding: kept,
        child: FadeTransition(
          opacity: shown,
          child: SlideTransition(
            position: Tween(
              begin: Offset(0, rise),
              end: Offset.zero,
            ).animate(shown),
            child: child,
          ),
        ),
      ),
    ),
  );
}
