import 'dart:async';

import 'package:flutter/widgets.dart';

import '../theme/motion.dart';
import '../widgets/glide_size.dart';
import '../widgets/out_of_sight.dart';
import '../widgets/view_swap.dart';
import 'in_turn.dart';
import 'news.dart' show ThreadCover;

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

/// How many times the chat's view under it came back into sight from where
/// it was kept or was on its way out (A131), in the chat area or the
/// phone's stack: each comes back as it stood, but what you opened in it
/// stands open for the visit you opened it in alone, as each of its runs
/// rests folded each time the chat opens (A396).
class ChatVisit extends InheritedWidget {
  const ChatVisit({super.key, required this.visit, required super.child});

  final int visit;

  /// The visit of the chat's view over [context], [context] building again
  /// as another begins; 0 outside any.
  static int of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ChatVisit>()?.visit ?? 0;

  @override
  bool updateShouldNotify(ChatVisit oldWidget) => visit != oldWidget.visit;
}

/// A view of the desktop's chat area in place of the one before it: it
/// fades in, rising by [rise] of its height when that is not zero, over the
/// one before, which only fades (motion.md); [atOnce], it takes the other's
/// place with nothing moving. A chat's view that goes stays where it is,
/// hidden, while it is one of the chats left last ([KeptChats]), and the
/// next time it shows it fades in from there; so does the other view it
/// keeps, the one left last, a project's Overview, so that going between
/// Chats and Projects builds neither anew (A181).
///
/// [expand]ed, its views fill the room it's given. Else it takes the size of
/// the view that comes, gliding there from the last one's, as a `ViewSwap`
/// does: Changes and its Licences, in one sheet (A412).
class KeptSwitcher extends StatefulWidget {
  const KeptSwitcher({
    super.key,
    required this.child,
    this.known,
    this.keeps = false,
    this.rise = 0,
    this.atOnce = false,
    this.expand = true,
    this.opens,
    this.ahead,
    this.modelOf,
  });

  /// What shows, by its key.
  final Widget child;

  /// What [child] is known by when it is a chat's view or a new chat's,
  /// which carries on in place once it starts; null for any other view.
  final Object? known;

  /// Whether [child], a chat's view or a project's, stays built out of
  /// sight once it goes: a chat's while it is one of the chats left last, a
  /// project's while it is the one left last.
  final bool keeps;

  final double rise;
  final bool atOnce;
  final bool expand;

  /// What a chat's view opens by, with its panel, a part a frame
  /// ([Turns.open]; A687): it comes once all of it is there, over the one
  /// before, which stands as it stood until then. With none, it comes at
  /// once.
  final Opening Function()? opens;

  /// What shows at the top of the room from the press's own frame, while
  /// [child] comes by [opens], and under it until it has come in; it's given
  /// how far [child] has, where that also moves ([rise]).
  final Widget Function(Animation<double>? arrives)? ahead;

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
  _Entry(this.id, this.child, this.going, this.shown, {required this.chat});

  /// What it is known by: its chat, else its key.
  final Object? id;

  /// Whether it is a chat's view, rather than a project's.
  final bool chat;
  Widget child;
  var keeps = false;
  final AnimationController going;
  final CurvedAnimation shown;

  /// How far it rises as it comes, as a share of its height.
  double rise = 0;

  /// The model of its chat as it went.
  Object? left;

  /// How many times it came back into sight ([ChatVisit]).
  var visits = 0;

  /// What it was built by ([KeptSwitcher.opens]).
  Opening? opening;
}

class _KeptSwitcherState extends State<KeptSwitcher>
    with TickerProviderStateMixin {
  /// The views, the one in sight last, over those going, over those kept.
  final _entries = <_Entry>[];
  _Entry? _current;
  final _kept = KeptChats();

  /// The other view it keeps that was left last, a project's Overview,
  /// kept out of sight as a chat's is.
  Object? _keptPage;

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
      chat: widget.known != null,
    )..keeps = widget.keeps;
    going.addStatusListener((status) {
      if (status.isDismissed && entry != _current) setState(() => _gone(entry));
      if (status.isCompleted &&
          entry == _current &&
          (_ahead != null || _lets)) {
        setState(() {
          _ahead = null;
          _trim();
        });
      }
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
      _trim(comes: _opening != null && !last.going.isCompleted);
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
    // It comes back as it stood, what was opened in it folding (A396).
    if (again != null) shown.visits++;
    final opening = widget.known == null || widget.atOnce
        ? null
        : widget.opens?.call();
    if (again == null) shown.opening = opening;
    shown
      ..child = widget.child
      ..keeps = widget.keeps
      ..rise = widget.rise;
    _entries
      ..remove(shown)
      ..add(shown);
    _current = shown;
    if (widget.known != null) _kept.shows(id);
    if (id == _keptPage) _keptPage = null;
    // One left before it was whole, which you never saw, isn't kept.
    if (!(last.opening?.whole ?? true)) last.keeps = false;
    // The one that goes only fades.
    last
      ..rise = 0
      ..left = widget.modelOf?.call(last.id);
    if (last.keeps && last.chat) _kept.leaves(last.id);
    if (last.keeps && !last.chat) _keptPage = last.id;
    if (widget.atOnce) {
      shown.going.value = 1;
      last.going.value = 0;
    } else if (opening == null) {
      _comes();
    } else {
      opening.onceWhole(() {
        if (!mounted || _current != shown) return;
        setState(() => _comes(over: opening.fadeOf(Motion.of(context))));
      });
    }
    _opening = opening;
    _ahead = opening == null
        ? null
        : widget.ahead?.call(widget.rise == 0 ? null : shown.shown);
    _trim(comes: opening != null);
  }

  /// What the view in sight opens by, with its panel; null for none.
  Opening? _opening;

  /// What shows ahead of it ([KeptSwitcher.ahead]); null once it has come in.
  Widget? _ahead;

  /// The view that shows comes, and those before it go, [over] so long, or as
  /// long as any view does.
  void _comes({Duration? over}) {
    final current = _current!;
    if (current.going.isCompleted) {
      _ahead = null;
      if (_lets) _trim();
    }
    final lasts = over ?? Motion.of(context).medium;
    for (final entry in _entries) {
      entry.going.duration = lasts;
    }
    unawaited(current.going.forward());
    // With motion off, one goes from them at once.
    for (final entry in [..._entries]) {
      if (entry != current && entry.going.isForwardOrCompleted) {
        unawaited(entry.going.reverse());
      }
    }
  }

  /// [entry] has gone out of sight: kept, while its chat is one of those
  /// left last, else gone.
  void _gone(_Entry entry) {
    if (!_entries.contains(entry)) return;
    if (entry.keeps &&
        (entry.chat ? _kept.keeps(entry.id) : entry.id == _keptPage) &&
        identical(widget.modelOf?.call(entry.id), entry.left)) {
      return;
    }
    _entries.remove(entry);
    _dispose(entry);
  }

  /// Lets the views kept go of chats no longer left last, or whose models
  /// moved since they went, which would be drawn anew as they show. While a
  /// chat [comes] by what opens it, those wait until it has come in: letting
  /// one go takes as long as a part of the chat, which the press's own frame
  /// would wait for (A692). One that was never whole goes at once, with the
  /// parts it still waits for.
  void _trim({bool comes = false}) {
    _lets = false;
    for (final entry in [..._entries]) {
      if (entry == _current || !entry.going.isDismissed) continue;
      if (comes && entry.keeps) {
        _lets = true;
      } else {
        _gone(entry);
      }
    }
  }

  /// Whether some view kept may go once the one that comes has come in.
  var _lets = false;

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
  Widget build(BuildContext context) {
    // Each view its own, so that one drawn anew is.
    final views = [
      for (final entry in _entries)
        (
          entry,
          _EntryView(
            key: ObjectKey(entry),
            leaving: entry != _current,
            stands: !(_opening?.whole ?? true),
            opening: entry.opening,
            kept: entry != _current && entry.going.isDismissed,
            shows: entry.going.isForwardOrCompleted,
            shown: entry.shown,
            rise: entry.rise,
            visit: entry.visits,
            child: entry.child,
          ),
        ),
    ];
    if (widget.expand) {
      return Stack(
        fit: StackFit.expand,
        children: [
          for (final (entry, view) in views) ...[
            if (entry == _current)
              if (_ahead case final ahead?)
                Positioned(top: 0, left: 0, right: 0, child: ahead),
            view,
          ],
        ],
      );
    }
    return GlideSize(
      alignment: Alignment.topCenter,
      glidesOn: ObjectKey(_current),
      child: Swapping(
        fills: true,
        children: [
          for (final (entry, view) in views)
            SwapMoves(
              key: ObjectKey(entry),
              animation: entry.going,
              child: SwapView(going: entry != _current, child: view),
            ),
        ],
      ),
    );
  }
}

/// An entry of a [KeptSwitcher] as it fades and rises, [leaving] as it
/// fades out, standing as it was laid out, or [kept]: hidden where it
/// stands, the same widgets around it either way, so that it is never built
/// anew.
class _EntryView extends StatelessWidget {
  const _EntryView({
    super.key,
    required this.leaving,
    required this.stands,
    required this.opening,
    required this.kept,
    required this.shows,
    required this.shown,
    required this.rise,
    required this.visit,
    required this.child,
  });

  final bool leaving;

  /// Whether what comes in its place isn't whole yet, so that it stands as it
  /// stood until then ([OutOfSight.stands]).
  final bool stands;
  final Opening? opening;
  final bool kept;

  /// Whether it's the view that shows: from when it comes until what takes its
  /// place does. A chat's thread is read in no other ([ThreadCover]).
  final bool shows;
  final Animation<double> shown;
  final double rise;

  /// Its [ChatVisit].
  final int visit;
  final Widget child;

  @override
  Widget build(BuildContext context) => OutOfSight(
    hidden: kept,
    leaving: leaving,
    stands: leaving && stands,
    child: ChatVisit(
      visit: visit,
      child: FadeTransition(
        opacity: shown,
        child: SlideTransition(
          position: Tween(
            begin: Offset(0, rise),
            end: Offset.zero,
          ).animate(shown),
          child: ThreadCover(
            covered: !shows,
            child: Opens(opening: opening, child: child),
          ),
        ),
      ),
    ),
  );
}
