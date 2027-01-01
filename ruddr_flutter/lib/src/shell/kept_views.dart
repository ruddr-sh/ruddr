import 'dart:async';

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';

import '../theme/motion.dart';
import '../widgets/glide_size.dart';
import '../widgets/out_of_sight.dart';
import '../widgets/view_swap.dart';
import 'in_turn.dart';
import 'kept_places.dart' show ChatPlace, ChatPlaces;
import 'news.dart' show ThreadCover;

/// How many chats' screens the phone keeps built out of sight once you leave them
/// (A131): the chats you left last, each of which comes back as it stood,
/// in a frame that builds nothing of it anew. The wide window's are its places'
/// ([ChatPlaces]).
const keptViews = 3;

/// Which chats' screens the phone keeps built out of sight (A131): its one
/// cache, of views and never of data. It keeps the screens of the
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
class ChatVisit extends StatefulWidget {
  const ChatVisit({super.key, required this.visit, required this.child});

  final int visit;
  final Widget child;

  /// The visits of the chat's view over [context], which tell as another begins and
  /// build nothing for it: only what you opened has anything to fold (A811). Null
  /// outside any.
  static ValueListenable<int>? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_Visits>()?.visits;

  @override
  State<ChatVisit> createState() => _ChatVisitState();
}

class _ChatVisitState extends State<ChatVisit> {
  late final _visits = ValueNotifier(widget.visit);

  @override
  void didUpdateWidget(ChatVisit oldWidget) {
    super.didUpdateWidget(oldWidget);
    _visits.value = widget.visit;
  }

  @override
  void dispose() {
    _visits.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _Visits(visits: _visits, child: widget.child);
}

class _Visits extends InheritedWidget {
  const _Visits({required this.visits, required super.child});

  final ValueListenable<int> visits;

  @override
  bool updateShouldNotify(_Visits oldWidget) =>
      !identical(visits, oldWidget.visits);
}

/// A view of the desktop's chat area in place of the one before it: it
/// fades in, rising by [rise] of its height when that is not zero, over the
/// one before, which only fades (motion.md); [atOnce], it takes the other's
/// place with nothing moving. A chat's view that goes stays where it is,
/// hidden, for as long as the window keeps its place ([places]), and the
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
    this.places,
    this.owner,
    this.ahead,
  });

  /// What shows, by its key.
  final Widget child;

  /// What [child] is known by when it is a chat's view or a new chat's,
  /// which carries on in place once it starts; null for any other view.
  final Object? known;

  /// Whether [child], a project's view, stays built out of sight once it goes, while
  /// it is the one left last. A chat's does as its place does ([places]).
  final bool keeps;

  final double rise;
  final bool atOnce;
  final bool expand;

  /// The window's places, which say what stays of a chat, and how one comes: with
  /// its panel, a part a frame ([ChatPlaces.opening]; A687), once all of it is there,
  /// over the one before, which stands as it stood until then; or at once.
  final ChatPlaces? places;

  /// The chat whose view [child] is, by which its place is known ([ChatPlaces.of]); null
  /// for any other view, and for a new chat until its agent starts.
  final Object? owner;

  /// What shows at the top of the room from the press's own frame, while
  /// [child] comes a part at a time, and under it until it has come in; it's given
  /// how far [child] has, where that also moves ([rise]).
  final Widget Function(Animation<double>? arrives)? ahead;

  /// How far into its fade a view that stood built already is drawn first: a frame's
  /// worth, so that the press's own frame shows it (A811).
  static const aFrame = Duration(milliseconds: 16);

  /// Has what stood built already come by [coming], seen from this frame on, [aFrame]
  /// into its way, and take [lasts] whole over the rest.
  static void comesDrawn(AnimationController coming, Duration lasts) {
    if (lasts <= Duration.zero) {
      coming.value = coming.upperBound;
      return;
    }
    final drawn = aFrame.inMicroseconds / lasts.inMicroseconds;
    coming.duration = lasts * (1 / (1 - drawn));
    unawaited(coming.forward(from: drawn));
  }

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

  /// Its chat, and its place in the window ([ChatPlaces.of]); null for none.
  Object? owner;
  ChatPlace? place;

  /// How many times it came back into sight ([ChatVisit]).
  var visits = 0;

  /// What it was built by ([ChatPlaces.opening]).
  Opening? opening;

  _EntryView? _view;

  /// It as it stands, [leaving] or not: the same widget while nothing of that
  /// changed, so that those kept build nothing as another comes or goes.
  _EntryView view({required bool leaving}) {
    final view = _EntryView(
      key: ObjectKey(this),
      leaving: leaving,
      airing: chat ? place?.airing ?? Airing.none : null,
      opening: opening,
      kept: leaving && going.isDismissed,
      shows: going.isForwardOrCompleted,
      shown: shown,
      rise: rise,
      visit: visits,
      child: child,
    );
    return _view = switch (_view) {
      final was? when was.standsAs(view) => was,
      _ => view,
    };
  }
}

class _KeptSwitcherState extends State<KeptSwitcher>
    with TickerProviderStateMixin {
  /// The views, the one in sight last, over those going, over those kept.
  final _entries = <_Entry>[];
  _Entry? _current;

  /// The other view it keeps that was left last, a project's Overview,
  /// kept out of sight as a chat's is.
  Object? _keptPage;

  Object? _idOf(KeptSwitcher widget) => widget.known ?? widget.child.key;

  @override
  void initState() {
    super.initState();
    widget.places?.went.addListener(_placeWent);
  }

  /// A place it kept goes, its chat gone from the window.
  void _placeWent() => setState(() => _trim(comes: _comesIn));

  /// Whether the view in sight is on its way in.
  bool get _comesIn => _current != null && !_current!.going.isCompleted;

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
      if (status.isCompleted && entry == _current) {
        widget.places?.settles();
        if (_ahead != null || _lets) {
          setState(() {
            _ahead = null;
            _trim();
          });
        }
      }
    });
    _owns(entry, widget);
    return entry;
  }

  /// [entry] shows [widget]'s chat, whose place it stands in.
  void _owns(_Entry entry, KeptSwitcher widget) {
    final place = widget.places?.of(widget.owner);
    entry.owner = widget.owner;
    // One come back to as it went has another by now.
    if (identical(place, entry.place)) return;
    entry.place = place;
    place?.isBuilt = true;
  }

  @override
  void didUpdateWidget(KeptSwitcher oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(widget.places, oldWidget.places)) {
      oldWidget.places?.went.removeListener(_placeWent);
      widget.places?.went.addListener(_placeWent);
    }
    final last = _current!;
    final id = _idOf(widget);
    // The same view as it stands now, or the same chat's by another key in
    // its place.
    if (id == last.id) {
      last
        ..child = widget.child
        ..keeps = widget.keeps;
      _owns(last, widget);
      // A new chat that started, say, whose view stood already.
      if (last.going.isCompleted) widget.places?.settles();
      _trim(comes: _comesIn);
      return;
    }
    // The view it comes back to, from where it was kept or on its way out,
    // as it stood: by another key, as the one its preview drew (A65), that
    // one in its place.
    final again = _entries.where((entry) => entry.id == id).firstOrNull;
    final shown = again ?? _entryFor(widget);
    _owns(shown, widget);
    // It comes back as it stood, what was opened in it folding (A396).
    if (again != null) shown.visits++;
    final opening = widget.known == null || widget.atOnce
        ? null
        : widget.places?.opening;
    if (again == null) shown.opening = opening;
    shown
      ..child = widget.child
      ..keeps = widget.keeps
      ..rise = widget.rise;
    _entries
      ..remove(shown)
      ..add(shown);
    _current = shown;
    if (id == _keptPage) _keptPage = null;
    // The one that goes only fades.
    last.rise = 0;
    if (last.keeps && !last.chat) _keptPage = last.id;
    if (widget.atOnce) {
      shown.going.value = 1;
      last.going.value = 0;
    } else if (opening == null) {
      _comes(drawn: again != null && shown.chat);
    } else {
      opening.onceWhole(() {
        if (!mounted || _current != shown) return;
        setState(() => _comes(over: opening.fadeOf(Motion.of(context))));
      });
    }
    _ahead = opening == null
        ? null
        : widget.ahead?.call(widget.rise == 0 ? null : shown.shown);
    _trim(comes: opening != null);
  }

  /// What shows ahead of it ([KeptSwitcher.ahead]); null once it has come in.
  Widget? _ahead;

  /// The view that shows comes, and those before it go, [over] so long, or as
  /// long as any view does. One [drawn] already is seen in this frame, whose share
  /// of the way it has come by then (A811).
  void _comes({Duration? over, bool drawn = false}) {
    final current = _current!;
    if (current.going.isCompleted) {
      _ahead = null;
      if (_lets) _trim();
    }
    final lasts = over ?? Motion.of(context).medium;
    for (final entry in _entries) {
      entry.going.duration = lasts;
    }
    if (current.going.isCompleted) {
      widget.places?.settles();
    } else if (drawn && lasts > Duration.zero && current.going.isDismissed) {
      KeptSwitcher.comesDrawn(current.going, lasts);
    } else {
      unawaited(current.going.forward());
    }
    // With motion off, one goes from them at once.
    for (final entry in [..._entries]) {
      if (entry != current && entry.going.isForwardOrCompleted) {
        unawaited(entry.going.reverse());
      }
    }
  }

  /// Whether [entry] stays once it's out of sight: a chat's while the window keeps
  /// its place, a project's view while it's the one left last.
  bool _stays(_Entry entry) => entry.chat
      ? entry.place != null && widget.places!.keeps(entry.owner)
      : entry.keeps && entry.id == _keptPage;

  /// [entry] has gone out of sight: kept, or gone.
  void _gone(_Entry entry) {
    if (!_entries.contains(entry) || _stays(entry)) return;
    _entries.remove(entry);
    _dispose(entry);
  }

  /// Lets the views go that no longer stay. While one [comes], those wait until it
  /// has come in: letting one go takes as long as a part of a chat, which the
  /// press's own frame would wait for (A692). One that was never whole goes at once,
  /// with the parts it still waits for.
  void _trim({bool comes = false}) {
    _lets = false;
    for (final entry in [..._entries]) {
      if (entry == _current || !entry.going.isDismissed) continue;
      if (_stays(entry)) continue;
      if (comes && (entry.opening?.whole ?? true)) {
        _lets = true;
      } else {
        _gone(entry);
      }
    }
  }

  /// Whether some view kept may go once the one that comes has come in.
  var _lets = false;

  void _dispose(_Entry entry) {
    entry.place?.isBuilt = false;
    entry.shown.dispose();
    entry.going.dispose();
  }

  @override
  void dispose() {
    widget.places?.went.removeListener(_placeWent);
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
        (entry, entry.view(leaving: entry != _current)),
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
    required this.airing,
    required this.opening,
    required this.kept,
    required this.shows,
    required this.shown,
    required this.rise,
    required this.visit,
    required this.child,
  });

  final bool leaving;

  /// How it's brought up to date while it's [kept] ([ChatPlaces]); null for one that
  /// isn't.
  final Airing? airing;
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

  /// Whether [other] is it, standing as it does.
  bool standsAs(_EntryView other) =>
      identical(child, other.child) &&
      identical(airing, other.airing) &&
      identical(opening, other.opening) &&
      leaving == other.leaving &&
      kept == other.kept &&
      shows == other.shows &&
      rise == other.rise &&
      visit == other.visit;

  @override
  Widget build(BuildContext context) => OutOfSight(
    hidden: kept,
    leaving: leaving,
    // A chat's stands in its own room until it's out of sight, whatever room the
    // one that comes has beside its panel.
    stands: leaving && airing != null,
    airing: airing,
    child: ChatVisit(
      visit: visit,
      child: FadeTransition(
        opacity: shown,
        child: SlideTransition(
          position: Tween(
            begin: Offset(0, rise),
            end: Offset.zero,
          ).animate(shown),
          // Its own layer, so that it shows as it was last painted.
          child: RepaintBoundary(
            child: ThreadCover(
              covered: !shows,
              child: Opens(opening: opening, child: child),
            ),
          ),
        ),
      ),
    ),
  );
}
