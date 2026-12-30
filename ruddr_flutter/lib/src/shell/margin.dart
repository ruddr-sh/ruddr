import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart' show SchedulerBinding, SchedulerPhase;
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../model/chat.dart';
import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import '../widgets/chips.dart' show Tabs;
import '../widgets/fold.dart';
import '../widgets/follows_foot.dart';
import '../widgets/giving_head.dart';
import '../widgets/glyph.dart';
import '../widgets/key_stops.dart' show KeyList, NoKeyStop;
import '../widgets/hover_rest.dart';
import '../widgets/least_height.dart';
import '../widgets/avatar.dart';
import '../widgets/beam.dart';
import '../widgets/buttons.dart' show IconButtonGhost;
import '../widgets/glide_column.dart';
import '../widgets/glide_size.dart';
import '../widgets/state_fade.dart';
import '../widgets/thread_keyboard.dart';
import '../widgets/touch_target.dart';
import '../widgets/unread_dot.dart';
import '../widgets/wheel_glide.dart';
import '../widgets/whole_pixels.dart';
import '../widgets/width_builder.dart';
import 'card_in_code.dart';
import 'card_lines.dart' show CardEntry, cardLinesOf;
import 'chat_draws.dart' show drawnOf, useDrawn;
import 'composer.dart' show BoxInRoom;
import 'decision_view.dart' show BackButtonGhost;
import 'time.dart';
import '../widgets/unselected.dart';

// A margin of cards (design page 9's `.margin`; L57, L113, L116): a page's
// threads and questions beside it, and a file's threads beside its lines,
// and the one card they share with a chat's Threads, a plain list since
// small-r3/p1 A, since chats, threads and messages share one core. One
// controller places every card of a margin by one rule (threads.md, *Beside
// a page, one controller places the cards*; patches/c6): each as near its
// element as it can be, always in its elements' order, with the card under
// the pointer anchored where it is.
// A rest, a click, a key and the wheel only change which card peeks, which
// is open and which is anchored, and every card glides to where the rule
// puts it. Those that don't fit stand in a pile at the margin's top or
// foot.

/// How far in from a margin's sides its cards stand (page 9's `.card`), and
/// apart.
const marginSide = 14.0;
const marginGap = 8.0;

/// How far in a thread or a note stands on the phone's sheet itself, with
/// no box of its own (page 9's `.psheet .card`): its top's alone, and its
/// sides', as far as the list's rows stand their words in, so that both
/// stand at the phone's sheet's side (L128).
const onSheetTop = 2.0;
const onSheetSide = 8.0;

/// What a margin's new card is known by among its cards.
const _composerKey = 'composer';

/// One card of a [MarginCards]: what it is known by, how it builds, given
/// whether it peeks, the pointer resting on it, and whether a rest peeks
/// it, as a thread's or a question's. One that doesn't, such as a card
/// folding away, is wrapped as the others are, so that one turning from one
/// to the other keeps what it holds.
@immutable
class MarginCard {
  const MarginCard(this.key, this.build, {this.rests = true});

  final String key;
  final Widget Function(bool resting) build;
  final bool rests;
}

/// Which of their threads a margin's cards show (threads.md and
/// decisions.md; patches/c6, rule 10): the open ones, the resolved ones, a
/// page's settled questions with them, or all of them, each a card as any
/// other.
enum ThreadsFilter {
  open('Open'),
  resolved('Resolved'),
  all('All');

  const ThreadsFilter(this.label);

  /// What its tab says.
  final String label;

  /// Whether it shows a thread [open], or resolved.
  bool shows({required bool open}) => switch (this) {
    ThreadsFilter.open => open,
    ThreadsFilter.resolved => !open,
    ThreadsFilter.all => true,
  };
}

/// A margin's filter (patches/c6, rule 10): Open, Resolved and All, the
/// rail's tabs, the one [chosen] raised, on a row of their own under the
/// margin's head, from its cards' left edge (look.md, *Tabs*; buttons/p3
/// A), in a page's margin, a chat's Threads and the phone's sheet alike.
class ThreadsFilterTabs extends StatelessWidget {
  const ThreadsFilterTabs({
    super.key,
    required this.chosen,
    required this.onChosen,
    this.side = marginSide,
  });

  final ThreadsFilter chosen;
  final ValueChanged<ThreadsFilter> onChosen;

  /// How far in from its sides it stands: as a margin's cards, or as a
  /// sheet's words.
  final double side;

  /// The room over the tabs, under the margin's head.
  static const _over = 8.0;

  /// How tall its row stands on [context]'s device, the room over its
  /// tabs and their track.
  static double heightOn(BuildContext context) =>
      _over + Tabs.inWell(Tabs.heightOn(context));

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(side, _over, side, 0),
    child: Align(
      alignment: Alignment.centerLeft,
      child: Tabs<ThreadsFilter>(
        values: ThreadsFilter.values,
        chosen: chosen,
        labelOf: (filter) => filter.label,
        onChosen: onChosen,
        height: Tabs.heightOn(context),
      ),
    ),
  );
}

/// A margin's head (design page 14's `.mh`), over a page's cards and a
/// file's alike, on the surface with its line under it: Threads and how
/// many wait open, [count], none before that's known; and ×, which puts the
/// margin away, saying where that goes, [closes] (navigation.md, *‹ goes up
/// one level*; A79). With [instead], a question whole's parts in the place
/// of Threads and its count, before ×; the one cross-fades into the other.
class MarginHead extends StatelessWidget {
  const MarginHead({
    super.key,
    required this.count,
    required this.closes,
    required this.onClose,
    this.instead,
  });

  final int? count;

  /// What × says, as `Back to the page`.
  final String closes;
  final VoidCallback onClose;
  final List<Widget>? instead;

  /// The type of what it says beside its title, as its count.
  static TextStyle styleOf(BuildContext context) =>
      TextStyle(fontSize: FontSizes.s, color: Palette.of(context).ink3);

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final small = styleOf(context);
    final instead = this.instead;
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 0, 8, 0),
      decoration: BoxDecoration(
        color: palette.surface,
        border: PixelBorder.of(
          context,
          bottom: BorderSide(color: palette.line),
        ),
      ),
      child: AnimatedSwitcher(
        duration: Motion.of(context).medium,
        switchInCurve: Motion.curve,
        switchOutCurve: Motion.reverseCurve,
        layoutBuilder: (current, previous) => Stack(
          alignment: Alignment.centerLeft,
          children: [...previous, ?current],
        ),
        child: Row(
          key: ValueKey(instead == null),
          spacing: 6,
          children: [
            if (instead != null)
              ...instead
            else ...[
              Text(
                'Threads',
                style: small.copyWith(
                  fontWeight: FontWeight.w600,
                  color: palette.ink,
                ),
              ),
              if (count case final count?) Text('$count', style: small),
              const Spacer(),
            ],
            IconButtonGhost(
              glyph: Glyphs.x,
              label: closes,
              color: palette.ink3,
              onPressed: onClose,
            ),
          ],
        ),
      ),
    );
  }
}

/// What a list of threads says under Resolved with none, a chat's and a
/// margin's alike.
const noResolvedThreads = 'No resolved threads';

/// What a margin says in its cards' place with none to show
/// ([MarginCards.empty]), as how to pin a note, [under] its head's and its
/// filter's room.
class MarginEmpty extends StatelessWidget {
  const MarginEmpty(this.words, {super.key, required this.under});

  final String words;
  final double under;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(20, under + 16, 20, 0),
    child: Text(
      words,
      style: TextStyle(
        fontSize: FontSizes.xs,
        height: 1.4,
        color: Palette.of(context).ink3,
      ),
    ),
  );
}

/// The cards that left a margin while it shows them, by their keys: one
/// whose note was deleted, or that left its [ThreadsFilter], resolved under
/// Open, each as it was, [T], for the margin to fold away at the top it
/// stood at ([MarginCards.held]). As another filter is chosen, cards stand
/// or go at once, as the others glide (patches/c6, rule 1). Kept by the
/// margin's state, told [now] as it builds.
class LeavingCards<T> {
  final _left = <String, ({T card, double top})>{};
  Map<String, T>? _carded;
  ThreadsFilter? _under;

  /// The cards that came since the margin last built, which open in; none
  /// at its first build, nor as another filter is chosen.
  Set<String> get came => _came;
  var _came = const <String>{};

  /// Told what the margin cards as it builds, [carded], under [filter],
  /// each where [at] says it last stood: those that left, folding away.
  Map<String, ({T card, double top})> now(
    Map<String, T> carded, {
    required ThreadsFilter filter,
    required Map<String, Rect> at,
  }) {
    final before = _under == filter ? _carded : null;
    _under = filter;
    _carded = carded;
    if (before == null) {
      _left.clear();
      _came = const {};
    } else {
      _came = {
        for (final key in carded.keys)
          if (!before.containsKey(key)) key,
      };
      for (final MapEntry(:key, value: card) in before.entries) {
        if (carded.containsKey(key)) continue;
        _left.putIfAbsent(key, () => (card: card, top: at[key]?.top ?? 0));
      }
      _left.removeWhere((key, _) => carded.containsKey(key));
    }
    return left;
  }

  /// Those that left, as it last built.
  Map<String, ({T card, double top})> get left => {..._left};

  /// The card [key] folded away.
  void gone(String key) => _left.remove(key);
}

/// A margin's cards (design page 9, *At rest*; design page 14, v9's step 3
/// and v10's rule 3; A78), placed by one rule
/// (patches/c6, rule 1): [cards] in their elements' order, each as near its
/// element, where [elementOf] says, as it can be, pushed past the one
/// before it rather than over it, those [pinned] and those whose element
/// isn't found at the margin's top, [top] down; those with no place beside
/// the page in the room the others leave, at the top and the foot, a pile
/// forming only of those that don't fit, a click on one of its rows
/// stepping it a card (margin/p1 A); and a new card, [composer], where you
/// write. The card the pointer moved onto is anchored where it stands
/// (rules 1 to 4):
///
/// - A rest of [Motion.cardRest] on one that [MarginCard.rests] peeks it,
///   as its builder says: it grows in place around the pointer, toward the
///   margin's centre, mostly up near its foot and mostly down near its
///   head, raised over the others, and the cards around it slide aside.
///   Folding, it folds to its top; left for another card or between them,
///   it folds toward its edge nearest the pointer, which stays, and the
///   cards past its other edge that stand against it, each within a gap of
///   the next, follow it in, while the first further off stays, with those
///   past it (threads.md, the rule under *threads/p9 B*; L170, L268).
/// - The others go back toward their places, as far as they can without
///   moving it, and once the pointer leaves the margin, every card glides
///   to its own.
/// - A card that moves under a still pointer isn't rested on until the
///   pointer moves, so that a click lands on what you saw.
///
/// The margin has no scroll of its own (rule 8): the wheel over it is the
/// page's, as the margin's owner scrolls it, and lets the anchor go, every
/// card following its element. A card whose thread is taller than its room is
/// a scroll in the page's, by the one rule of those ([ScrollsHeld]; A694):
/// anywhere over it, a scroll is the thread's to its last notch where the
/// thread could move as it began, else the page's. The wheel never peeks or
/// folds a card: one that peeks keeps peeking until the pointer moves.
///
/// The card [whole] and the one you write in never go into a pile's hidden
/// part; those [held], folding away, keep the top they stood at. [rects]
/// tells where each card went, as the margin last laid them out, and
/// [resting] the card that peeks, by its key, null for none. A click on the
/// margin around them calls [onTapAround]; with no card, it shows [empty].
/// A card that opens whole where its element shows calls [onLevel], once
/// it stands where it opens, with how far below it its element stands, in
/// the margin's points, for the page to scroll by and bring the element
/// level with it (patches/c6, rule 6).
class MarginCards extends StatefulWidget {
  const MarginCards({
    super.key,
    required this.cards,
    required this.elementOf,
    required this.levels,
    required this.rects,
    required this.top,
    this.relayout,
    this.pinned = const {},
    this.composer,
    this.held = const {},
    this.whole,
    this.onTapAround,
    this.empty,
    this.resting,
    this.onLevel,
    this.headFoot = 0,
    this.waits = false,
  });

  /// Whether where the elements are is on its way still: until it's here, no
  /// card is drawn, so that each shows first at its own (A742).
  final bool waits;

  final ValueChanged<double>? onLevel;

  /// How far down the margin what heads it ends, as its tabs' foot: no
  /// card nor pile's row is drawn above it, one a peek pushed past [top]
  /// cut there, so that the head never covers one (threads/p9 B).
  final double headFoot;

  final List<MarginCard> cards;
  final Rect? Function(String key) elementOf;

  /// What [elementOf] reads, compared as the margin lays out again: the
  /// same reads the same.
  final Object levels;

  /// What tells that [elementOf] reads otherwise now, as a page that
  /// scrolls.
  final Listenable? relayout;

  final ValueNotifier<Map<String, Rect>> rects;
  final double top;
  final Set<String> pinned;
  final ({double top, Widget child})? composer;
  final Map<String, double> held;
  final String? whole;
  final VoidCallback? onTapAround;
  final Widget? empty;
  final ValueNotifier<String?>? resting;

  /// Folds the card [context] stands in, as a click on it open does
  /// (threads.md, *A thread opens whole in its card*; L170): it no longer
  /// peeks, nor will a rest peek it until the pointer leaves it, and it
  /// folds to its top, where the pointer is, the cards below following it
  /// back up.
  static void foldCard(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_CardFold>()?.fold();

  /// Where the card you write in stands among [rects], as [MarginCards.rects]
  /// tells them; null for none.
  static Rect? composerIn(Map<String, Rect> rects) => rects[_composerKey];

  @override
  State<MarginCards> createState() => _MarginCardsState();
}

/// What a margin's card folds itself by ([MarginCards.foldCard]).
class _CardFold extends InheritedWidget {
  const _CardFold({required this.fold, required super.child});

  final VoidCallback fold;

  @override
  bool updateShouldNotify(_CardFold oldWidget) => false;
}

/// A card's clicks (threads.md, *Beside a page*, rule 5; patches/c6): a
/// click anywhere on [child] opens it ([onOpen]), and anywhere on it once
/// [open] folds it ([onFold]), but on a part that takes its own click: its
/// box, a link, an icon or anything else that shows the click's pointer,
/// or a part marked [OwnClick], as the title of one open, which neither opens
/// nor folds it; an earlier message's line, marked [OwnClick.opening], opens it
/// as it opens itself, and never folds it. Nor does a click that ends a text
/// selection, a drag or a double click. A click on its words open waits a
/// double click's time before it folds, so that a double click selects a word.
/// With no [onFold], a click on it open does nothing, as on the phone, where
/// Back folds it.
class CardClicks extends StatefulWidget {
  const CardClicks({
    super.key,
    required this.open,
    required this.onOpen,
    this.onFold,
    this.onUnder,
    required this.child,
  });

  final bool open;
  final VoidCallback onOpen;
  final VoidCallback? onFold;

  /// Told as the pointer comes over it and as it leaves.
  final ValueChanged<bool>? onUnder;

  final Widget child;

  @override
  State<CardClicks> createState() => _CardClicksState();
}

class _CardClicksState extends State<CardClicks> {
  /// The press a click may come of: its pointer, where it went down, and
  /// whether there it's on a part with its own click, or on words.
  int? _pressing;
  Offset _down = Offset.zero;
  var _own = false;
  var _opening = false;
  var _onWords = false;

  /// A double click's time from the last click, a press within it, by the
  /// same kind of pointer near where it was, being its second; and a fold
  /// waiting out a double click.
  Timer? _clicked;
  ({PointerDeviceKind kind, Offset at})? _lastClick;
  Timer? _folding;

  @override
  void dispose() {
    _clicked?.cancel();
    _folding?.cancel();
    super.dispose();
  }

  void _pressed(PointerDownEvent event) {
    final last = _lastClick;
    final doubled =
        _folding != null ||
        ((_clicked?.isActive ?? false) &&
            last != null &&
            last.kind == event.kind &&
            (event.position - last.at).distance <= kDoubleTapSlop);
    _folding?.cancel();
    _folding = null;
    final primary =
        event.kind != PointerDeviceKind.mouse ||
        event.buttons == kPrimaryMouseButton;
    _pressing = doubled || !primary ? null : event.pointer;
    _down = event.position;
    final parts = _partsAt(event.position);
    _own = parts.own;
    _opening = parts.opening;
    _onWords = parts.words;
  }

  void _released(PointerUpEvent event) {
    if (event.pointer != _pressing) return;
    _pressing = null;
    if ((event.position - _down).distance > kTouchSlop) return;
    _clicked?.cancel();
    _clicked = Timer(kDoubleTapTimeout, () {});
    _lastClick = (kind: event.kind, at: event.position);
    if (!widget.open) {
      if (!_own || _opening) widget.onOpen();
      return;
    }
    final onFold = widget.onFold;
    if (onFold == null || _own) return;
    if (!_onWords) return onFold();
    _folding = Timer(kDoubleTapTimeout, () {
      _folding = null;
      if (mounted && widget.open) onFold();
    });
  }

  /// Whether the click at [position], in the window, lands on a part of
  /// its own, whether that part opens the card as it takes the click, and
  /// whether it lands on words a double click would select.
  ({bool own, bool opening, bool words}) _partsAt(Offset position) {
    final hit = HitTestResult();
    RendererBinding.instance.hitTestInView(
      hit,
      position,
      View.of(context).viewId,
    );
    var own = false;
    var words = false;
    for (final entry in hit.path) {
      final target = entry.target;
      // The card's own, past which nothing is.
      if (target is RenderPointerListener && target.onPointerDown == _pressed) {
        break;
      }
      // A message's line lies over parts of its own, which it marks whole.
      if (target case RenderMetaData(
        :final metaData,
      ) when identical(metaData, OwnClick.opening)) {
        return (own: true, opening: true, words: false);
      }
      own =
          own ||
          switch (target) {
            TextSpan(:final recognizer) => recognizer != null,
            RenderEditable() => true,
            RenderMouseRegion(:final cursor) =>
              cursor == SystemMouseCursors.click,
            RenderMetaData(:final metaData) => identical(
              metaData,
              OwnClick.mark,
            ),
            _ => false,
          };
      if (!own && target is RenderParagraph && target.registrar != null) {
        words = true;
      }
    }
    return (own: own, opening: false, words: own ? false : words);
  }

  @override
  Widget build(BuildContext context) => MouseRegion(
    cursor: widget.open ? MouseCursor.defer : SystemMouseCursors.click,
    onEnter: switch (widget.onUnder) {
      final onUnder? => (_) => onUnder(true),
      null => null,
    },
    onExit: switch (widget.onUnder) {
      final onUnder? => (_) => onUnder(false),
      null => null,
    },
    child: Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: _pressed,
      onPointerUp: _released,
      onPointerCancel: (_) => _pressing = null,
      child: widget.child,
    ),
  );
}

/// A part of a margin's card that takes its own clicks, [child], as an
/// icon, or the title of one open, which renames: a click on it neither opens
/// its card nor folds it; or, [opens], an earlier message's line, whose click
/// opens its card as it takes it and never folds it ([CardClicks]).
class OwnClick extends StatelessWidget {
  const OwnClick({super.key, this.opens = false, required this.child});

  final bool opens;
  final Widget child;

  /// What marks it in the window, as a click's hit finds it, and one that
  /// [opens].
  static const mark = #ownClick;
  static const opening = #ownClickOpening;

  @override
  Widget build(BuildContext context) => MetaData(
    metaData: opens ? opening : mark,
    behavior: HitTestBehavior.translucent,
    child: child,
  );
}

/// The card anchored where it stands (patches/c6, rule 1), the one the
/// pointer moved onto: its [key], its [top] as it was anchored and how
/// [tall], and how far down the margin the [pointer] was, which shares
/// its growth between up and down; and, while it's open, the top it
/// [opened] at, from which it grows down, until it folds back to [top].
typedef _Anchor = ({
  String key,
  double top,
  double tall,
  double pointer,
  double? opened,
});

/// The card the pointer left as it peeked, folding toward the pointer
/// (threads.md, the rule under *threads/p9 B*; L170): its [key], whether it
/// folds to its top, [toTop], or to its foot, and where that [edge] stood
/// as the pointer left it, which it keeps; and where the rule had put each
/// card then, [stood], as the peek's push left them, of which those past
/// its other edge that stood against it, each within a gap of the next,
/// follow it in.
typedef _Folding = ({
  String key,
  bool toTop,
  double edge,
  Map<String, Rect> stood,
});

/// Where the card you clicked, the one whole, stood as the margin last laid
/// it out with none anchored under the pointer ([at]): its [key], where
/// the rule put it, [laid], the [level] its element stood at then, null for
/// one the page doesn't show, and the cards in their order, [keys]. While
/// its element and the cards stay as they were, it stays where it stood, as
/// one under the pointer does, and a card that grows around it, as an
/// answer comes, grows away from it, the cards counted at the heights,
/// [fit], they had as it was anchored, as the pointer's anchor counts them,
/// so that nothing under it moves for what grew above it (the owner, 2026-12-02: "What we don't
/// want is it pushing off of the screen a card that my mouse is on or I
/// have clicked"; L310).
///
/// Once it has opened, a glide's time after it became whole and laid as
/// tall twice running, its key is [stood]: an answer that grows it then,
/// the pointer on it or not, grows it down from its top, within the room
/// under it, its thread following its foot, rather than rising to fit, as
/// it does as it opens (L310).
class _Clicked {
  ({
    String key,
    Rect laid,
    double? level,
    List<String> keys,
    Map<String, double> fit,
  })?
  at;
  String? stood;

  /// The card whose opening glide's time has passed, and the one whole as
  /// the margin last laid it out, with how tall.
  String? _opened;
  ({String key, double tall})? _last;
  Timer? _opening;

  /// [key]'s card became whole, or none is; one whole from the start
  /// stands at once.
  void opened(String? key, Duration glide) {
    _opening?.cancel();
    stood = null;
    _opened = null;
    if (key == null) return;
    if (glide == Duration.zero) {
      stood = _opened = key;
      return;
    }
    _opening = Timer(glide, () => _opened = key);
  }

  /// The card whole, [key], was laid [tall]: once its glide's time has
  /// passed, it stands as it lays out as tall as it did last.
  void laid(String? key, double? tall) {
    final last = _last;
    if (key != null &&
        key == _opened &&
        last != null &&
        last.key == key &&
        last.tall == tall) {
      stood = key;
    }
    _last = key == null || tall == null ? null : (key: key, tall: tall);
  }

  void dispose() => _opening?.cancel();
}

class _MarginCardsState extends State<MarginCards>
    with TickerProviderStateMixin {
  /// How far each pile has stepped from the cards nearest the view, a
  /// card a click on its row, gliding there over Motion.short as the
  /// thread's wheel does (chat.md, *Fixes you asked for*, 2); and where the
  /// piles stand and which cards they hold, as the margin last laid them
  /// out (L113).
  late final _topPile = _PileStep(this);
  late final _footPile = _PileStep(this);
  final _piles = ValueNotifier<_Piles>(const _Piles());

  /// What the piles' rows draw, as the piles last told it and as they step:
  /// the rows rebuild only when it changes, not as a pile's cards do; as a
  /// click steps a pile, and as its glide ends, in the frame that hides or
  /// shows the cards they count ([_hides]).
  late final _rows = ValueNotifier<_PileRows>(_rowsNow());
  _PileRows _rowsNow() =>
      _rowsOf(_piles.value, _topPile.span.value, _footPile.span.value);
  void _toldRows() => _rows.value = _rowsNow();

  /// Whether [key]'s card stands in a pile out of sight, counted by its
  /// rows ([_Piles.hides]).
  bool _hides(String key) =>
      _piles.value.hides(key, _topPile.span.value, _footPile.span.value);

  @override
  void initState() {
    super.initState();
    _piles.addListener(_toldRows);
    _topPile.span.addListener(_toldRows);
    _footPile.span.addListener(_toldRows);
    // One whole as the margin comes stands whole from the start.
    _clicked.opened(widget.whole, Duration.zero);
  }

  /// The glide of every card to where the rule puts it, once what it goes
  /// by changes other than where the elements are: which card is anchored,
  /// which is open, and which cards there are and in what order, at
  /// Motion.medium, from the tops they stood at as it began (motion.md,
  /// *The rule*). Where the elements are, the cards follow at once.
  late final _moving = AnimationController(vsync: this, value: 1);
  Map<String, double> _movedFrom = const {};

  /// The card the pointer moved onto last, and the rest on it on its way,
  /// by the one rule of what a hover opens with the margin's own wait
  /// ([HoverRest]; A259); the one it rests on, peeking; the one drawn over
  /// the others, the last to peek, as it folds back too; and the one a
  /// click folded, which a rest doesn't peek again until the pointer leaves
  /// it (L170).
  String? _over;
  late final _rests = HoverRest<String>(wait: Motion.cardRest, onRest: _rested);
  String? _resting;
  String? _raised;
  String? _kept;

  /// The card anchored where it stands, and the heights the piles count by
  /// while one is: those the cards were drawn at as the pointer came onto
  /// the margin's cards, so that a peek moves no card into a pile's hidden
  /// part or out of it.
  _Anchor? _anchor;
  Map<String, double>? _fit;

  /// The card the pointer left last as it peeked, folding toward the
  /// pointer, until the pointer leaves the margin or comes back onto it.
  _Folding? _folding;

  /// Whether the pointer's next move anchors anew, the anchor let go since
  /// it last moved, by the wheel or as it came into the margin.
  var _fresh = true;

  /// Where each card was built, for the scroll its thread may have.
  final _built = <String, BuildContext>{};

  /// Where the rule puts each card, as the margin last laid them out,
  /// before any glide there.
  final _laid = <String, Rect>{};

  /// Where the card you clicked stood as the margin last laid it out, with
  /// none anchored under the pointer.
  final _clicked = _Clicked();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final motion = Motion.of(context);
    _topPile.glide.duration = motion.short;
    _footPile.glide.duration = motion.short;
    _moving.duration = motion.medium;
  }

  @override
  void didUpdateWidget(MarginCards oldWidget) {
    super.didUpdateWidget(oldWidget);
    final now = {for (final card in widget.cards) card.key};
    final was = [
      for (final card in oldWidget.cards)
        if (now.contains(card.key)) card.key,
    ];
    final kept = was.toSet();
    final staying = [
      for (final card in widget.cards)
        if (kept.contains(card.key)) card.key,
    ];
    if (_anchor case final anchor? when widget.whole != oldWidget.whole) {
      // Opened under the pointer, it stays where it stands as it opens,
      // growing down from there, for the page to come level with it; folded
      // again, it goes back where it stood as the pointer came on it, the
      // cards below closing up to it.
      final stood = widget.rects.value[anchor.key];
      _anchor = (
        key: anchor.key,
        top: anchor.top,
        tall: anchor.tall,
        pointer: anchor.pointer,
        opened: widget.whole == anchor.key ? stood?.top : null,
      );
    }
    // The card that showed whole folds, however it was let go, a click or
    // Escape: as one a click folds, it no longer peeks, nor does a rest
    // peek it until the pointer leaves it (rule 5).
    if (oldWidget.whole case final folded? when folded != widget.whole) {
      _foldPeek(folded);
    }
    if (widget.whole != oldWidget.whole) {
      _clicked.opened(widget.whole, _moving.duration ?? Duration.zero);
    }
    if (widget.whole case final opened? when opened != oldWidget.whole) {
      if (widget.onLevel != null &&
          !widget.pinned.contains(opened) &&
          widget.composer == null) {
        _levelOnceLaid(opened);
      }
    }
    if (listEquals(was, staying) &&
        oldWidget.whole == widget.whole &&
        (oldWidget.composer == null) == (widget.composer == null)) {
      return;
    }
    // Those that stay glide from where they stood; those that come stand
    // in their places at once.
    final stood = oldWidget.rects.value;
    _movedFrom = {
      for (final key in staying)
        if (stood[key] case final rect?) key: rect.top,
    };
    unawaited(_moving.forward(from: 0));
  }

  @override
  void dispose() {
    _rests.dispose();
    _levelling?.cancel();
    _clicked.dispose();
    _moving.dispose();
    _topPile.dispose();
    _footPile.dispose();
    _piles
      ..removeListener(_toldRows)
      ..dispose();
    _rows.dispose();
    super.dispose();
  }

  /// Every card glides from where it stands to where the rule puts it now.
  void _glide() {
    _movedFrom = {
      for (final MapEntry(:key, value: rect) in widget.rects.value.entries)
        key: rect.top,
    };
    unawaited(_moving.forward(from: 0));
  }

  /// The card drawn at [at], in the margin's points, the one drawn over the
  /// others first, a pile's only where its pile shows it; none between
  /// them.
  String? _cardAt(Offset at) {
    final rects = widget.rects.value;
    final piles = _piles.value;
    final keys = [
      for (final card in widget.cards) card.key,
      if (widget.composer != null) _composerKey,
    ];
    if (_raised case final raised? when keys.remove(raised)) keys.add(raised);
    for (final key in keys.reversed) {
      final rect = rects[key];
      if (rect == null || _hides(key)) continue;
      final room = piles.roomOf(key);
      final shown = room == null
          ? rect
          : rect.intersect(
              Rect.fromLTRB(rect.left, room.top, rect.right, room.bottom),
            );
      if (shown.contains(at)) return key;
    }
    return null;
  }

  /// The pointer moved in the margin, to [event]'s place: once it's onto
  /// another card, that card is anchored where it stands, the one that
  /// peeked folds, and a rest on the new one begins (rules 1, 2 and 4);
  /// off the cards, the one anchored stays so until the pointer is on
  /// another or leaves the margin.
  void _moved(PointerEvent event) {
    final at = event.localPosition;
    final over = _cardAt(at);
    if (over == _over && !_fresh) {
      // On the card it waits on, a move past the rest's slop begins the
      // wait again.
      if (over != null && _rests.waiting == over) {
        _rests.move(event.position, over);
      }
      return;
    }
    _fresh = false;
    if (over == _over) {
      _rests.cancel();
    } else {
      _rests.leave();
    }
    if (_kept != null && _kept != over) _kept = null;
    final rects = widget.rects.value;
    // The card it leaves peeking folds toward its edge nearest the pointer,
    // which stays, those past its other edge that stood against it
    // following it in (L170, L268); one it comes back onto is anchored
    // again instead.
    if (_over case final left? when left != over && left == _resting) {
      if (rects[left] case final rect?) {
        final toTop = (at.dy - rect.top).abs() <= (at.dy - rect.bottom).abs();
        _folding = (
          key: left,
          toTop: toTop,
          edge: toTop ? rect.top : rect.bottom,
          stood: Map.of(_laid),
        );
      }
    }
    if (over != null && over == _folding?.key) _folding = null;
    _over = over;
    _fit ??= {
      for (final MapEntry(:key, value: rect) in rects.entries) key: rect.height,
    };
    // Between cards, the one it left stays anchored, so that crossing a
    // gap moves nothing.
    if (over != null) {
      final rect = rects[over];
      _anchor = rect == null
          ? null
          : (
              key: over,
              top: rect.top,
              tall: rect.height,
              pointer: at.dy,
              opened: over == widget.whole ? rect.top : null,
            );
    }
    final peeked = _resting;
    if (peeked != null && peeked != over) {
      _resting = null;
      widget.resting?.value = null;
    }
    setState(() {});
    _glide();
    final card = widget.cards.where((each) => each.key == over).firstOrNull;
    if (card == null || !card.rests || over == _kept || over == _resting) {
      return;
    }
    _rests.move(event.position, over);
  }

  /// The pointer rested on [over]'s card: it peeks, while the pointer is
  /// still on it, no click folded it, and you don't write in it, where it
  /// stays as you write. While it peeks, every other card stands where it
  /// stood, pushed only by it: those a fold before left off their places
  /// glide back, as it grows toward its own first (threads.md, *Beside a
  /// page*: rests never drift the cards).
  void _rested(String over) {
    if (!mounted || _over != over || _kept == over || _writesIn(over)) return;
    setState(() {
      _resting = over;
      _raised = over;
      _folding = null;
    });
    _movedFrom = {
      for (final MapEntry(:key, value: rect) in widget.rects.value.entries)
        if (key != over) key: rect.top,
    };
    unawaited(_moving.forward(from: 0));
    widget.resting?.value = over;
  }

  /// The pointer leaves the margin: the card that peeked folds, nothing is
  /// anchored, and every card glides to its place.
  void _left(PointerExitEvent event) {
    _rests.leave();
    _over = null;
    _kept = null;
    _anchor = null;
    _folding = null;
    _fit = null;
    _fresh = true;
    if (_resting != null) {
      _resting = null;
      widget.resting?.value = null;
    }
    setState(() {});
    _glide();
  }

  /// A scroll over the margin went to [by]: a card's own, as its thread's,
  /// moves nothing else; any other is the page's, which its owner scrolls, and
  /// the anchor goes, every card following its element. The card that peeks
  /// keeps peeking, and the one under the pointer isn't rested on, until the
  /// pointer moves (rules 4 and 8).
  void _scrolled(ScrollTaker by) {
    if (by.context?.findAncestorStateOfType<_MarginCardsState>() == this) {
      return;
    }
    _letAnchorGo();
  }

  /// [key]'s card's thread as the scroll of its whole card, its head too,
  /// while it scrolls itself.
  ScrollTaker? _takerOf(String key) => switch (_threadScrollOf(key)) {
    final thread? => ScrollTaker.view(thread),
    null => null,
  };

  /// Once [key]'s card has grown whole where it opens, over Motion.medium,
  /// and stands still there, the page scrolls to bring its element level
  /// with it, the card staying where it stands: as it grows, it may rise to
  /// fit above the margin's foot, and the page comes level with where it
  /// ends.
  void _levelOnceLaid(String key) {
    Rect? was;
    void level(Duration _) {
      if (!mounted || widget.whole != key) return;
      final card = _laid[key];
      if (card == null) return;
      if (card != was) {
        was = card;
        WidgetsBinding.instance
          ..addPostFrameCallback(level)
          ..scheduleFrame();
        return;
      }
      final element = widget.elementOf(key);
      if (element == null) return;
      final by = element.top - card.top;
      if (by.abs() >= 1) widget.onLevel?.call(by);
    }

    void grown() => WidgetsBinding.instance
      ..addPostFrameCallback(level)
      ..scheduleFrame();
    _levelling?.cancel();
    final growing = Motion.of(context).medium;
    if (growing == Duration.zero) return grown();
    _levelling = Timer(growing, grown);
  }

  /// The wait for an opened card to grow whole before the page levels with
  /// it.
  Timer? _levelling;

  /// Whether the keyboard's focus is in [key]'s card, as in its box while
  /// you write there.
  bool _writesIn(String key) {
    final built = _built[key];
    final focused = FocusManager.instance.primaryFocus?.context;
    if (built == null || !built.mounted || focused == null) return false;
    if (identical(focused, built)) return true;
    var inside = false;
    focused.visitAncestorElements((element) {
      inside = identical(element, built);
      return !inside;
    });
    return inside;
  }

  void _letAnchorGo() {
    _rests.cancel();
    _fresh = true;
    if (_anchor == null) return;
    _anchor = null;
    _folding = null;
    // While a card peeks, the piles still count by the heights they stood
    // at, so that the wheel moves no card into one.
    if (_resting == null) _fit = null;
    setState(() {});
    _glide();
  }

  /// The scroll of [key]'s card's thread, the one its [FollowsFoot] holds,
  /// while it's taller than its room; none for a card whose thread fits,
  /// whatever else in it scrolls, as a long draft in its box; or for no
  /// card.
  ScrollableState? _threadScrollOf(String? key) {
    final built = key == null ? null : _built[key];
    if (built == null || !built.mounted) return null;
    ScrollableState? scroll;
    var found = false;
    void visit(Element element, {required bool inThread}) {
      if (found) return;
      final thread = inThread || element.widget is FollowsFoot;
      if (thread) {
        if (element case StatefulElement(
          :final ScrollableState state,
        ) when state.position.axis == Axis.vertical) {
          // The thread's own, the first that scrolls down it.
          found = true;
          final position = state.position;
          if (position.hasContentDimensions &&
              position.maxScrollExtent > position.minScrollExtent) {
            scroll = state;
          }
          return;
        }
      }
      element.visitChildren((child) => visit(child, inThread: thread));
    }

    (built as Element).visitChildren((child) => visit(child, inThread: false));
    return scroll;
  }

  /// A click on a pile's row steps it a card toward those it counts: [out],
  /// toward its far end, a card in from there and its nearest pushed out at
  /// its other end; or back, toward the view (margin/p1 A). The anchor goes,
  /// as it goes for the wheel: a step moves the cards, the one the pointer
  /// left among them.
  void _step(_PileStep pile, {required bool out, required int most}) {
    _letAnchorGo();
    final at = math.min(pile.to, most);
    final to = (at + (out ? 1 : -1)).clamp(0, most);
    if (to == at) return;
    pile.stepTo(to);
  }

  /// A click folded [card] ([MarginCards.foldCard]): it no longer peeks,
  /// nor does a rest peek it until the pointer leaves it, and, anchored
  /// under the pointer, it folds to its top.
  void _fold(MarginCard card) {
    if (_foldPeek(card.key)) setState(() {});
  }

  /// [key]'s card folds: it no longer peeks, nor does a rest peek it until
  /// the pointer leaves it; whether it peeked. Those it tells of the card
  /// rested on hear of it once the frame is drawn, as this may come while
  /// the margin builds.
  bool _foldPeek(String key) {
    if (_over == key) {
      _rests.cancel();
      _kept = key;
    }
    // Anchored under the pointer, it folds to its top, and those that stood
    // against its foot follow it in, as they do a card the pointer left as
    // it peeked (L170).
    if (_anchor?.key == key) {
      if (widget.rects.value[key] case final rect?) {
        _folding = (
          key: key,
          toTop: true,
          edge: rect.top,
          stood: Map.of(_laid),
        );
      }
    }
    if (_resting != key) return false;
    _resting = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _resting == null && widget.resting?.value == key) {
        widget.resting?.value = null;
      }
    });
    return true;
  }

  /// [card], cut to its pile's room while it stands in one, as the margin
  /// last laid it out: only whole cards show there, as the pile steps; and
  /// peeking, when it [MarginCard.rests], while the pointer rests on it.
  /// Every card has the same wrapping, in a pile or not, peeking or not, so
  /// that one coming into a pile or leaving it keeps what it holds, as the
  /// replies it marked as new.
  Widget _placed(MarginCard card) => ClipRect(
    clipper: _PileClip(
      card: card.key,
      cards: widget.rects,
      piles: _piles,
      steps: [_topPile.span, _footPile.span],
      hides: _hides,
    ),
    child: _CardFold(
      fold: () => _fold(card),
      child: Builder(
        builder: (context) {
          _built[card.key] = context;
          return card.build(card.rests && _resting == card.key);
        },
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final MarginCards(:cards, :composer) = widget;
    final keys = [
      for (final card in cards) card.key,
      if (composer != null) _composerKey,
    ];
    final live = {for (final card in cards) card.key};
    _built.removeWhere((key, _) => !live.contains(key));
    final children = [
      for (final card in cards)
        LayoutId(
          id: card.key,
          child: ScrollMark(
            taker: () => _takerOf(card.key),
            child: _placed(card),
          ),
        ),
      if (composer != null) LayoutId(id: _composerKey, child: composer.child),
    ];
    // The card rested on last is drawn over the others.
    final raised = children.indexWhere((child) => child.id == _raised);
    if (raised >= 0) children.add(children.removeAt(raised));
    return ClipRect(
      child: ScrollMark(
        taker: () => null,
        onScrolled: _scrolled,
        // Over the margin's whole ground, as the click around its cards is.
        // A rest begins only as the pointer moves: a card that moves under
        // it, as the margin comes or another card folds, isn't rested on.
        child: MouseRegion(
          onEnter: (_) => _fresh = true,
          onHover: _moved,
          onExit: _left,
          child: Stack(
            fit: StackFit.expand,
            children: [
              NoKeyStop(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: widget.onTapAround,
                ),
              ),
              if (keys.isEmpty) ?widget.empty,
              Offstage(
                offstage: widget.waits,
                child: ClipRect(
                  clipper: _UnderHead(widget.headFoot),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      CustomMultiChildLayout(
                        delegate: _MarginLayout(
                          top: widget.top,
                          elementOf: widget.elementOf,
                          levels: widget.levels,
                          relayout: widget.relayout,
                          keys: keys,
                          pinned: widget.pinned,
                          composerTop: composer?.top,
                          held: widget.held,
                          cards: widget.rects,
                          topPile: _topPile,
                          footPile: _footPile,
                          piles: _piles,
                          moving: _moving,
                          movedFrom: _movedFrom,
                          whole: widget.whole,
                          anchor: _anchor,
                          folding: _folding,
                          fit: _fit,
                          laid: _laid,
                          clicked: _clicked,
                        ),
                        children: children,
                      ),
                      // Each pile's rows at its ends, where the margin laid them,
                      // each a chevron toward the cards it counts.
                      _AfterLayout(
                        told: _rows,
                        builder: (context, rows) => Stack(
                          fit: StackFit.expand,
                          children: [
                            for (final (row, pile, up) in [
                              (rows.topFar, _topPile, true),
                              (rows.topNear, _topPile, false),
                              (rows.footNear, _footPile, true),
                              (rows.footFar, _footPile, false),
                            ])
                              if (row case (
                                :final row,
                                :final more,
                                :final most,
                                :final out,
                              ))
                                Positioned.fromRect(
                                  rect: row,
                                  child: _PileMore(
                                    count: more,
                                    up: up,
                                    onStep: () =>
                                        _step(pile, out: out, most: most),
                                  ),
                                ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The type of the words in a margin's card, yours and an agent's.
const noteWords = TextStyle(fontSize: 13, height: 1.5);

/// Your words in a margin's card (design page 9's thread, design page 11's
/// `.nt-y`): as you wrote them, with no bubble, [children] one under
/// another.
class YourNote extends StatelessWidget {
  const YourNote({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => DefaultTextStyle.merge(
    style: noteWords.copyWith(color: Palette.of(context).ink),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 6,
      children: children,
    ),
  );
}

/// An agent's words in a margin's card (design page 9's `.rep`, design page
/// 11's `.nt-a`): [chat]'s face, its name, or [name] when given, then
/// [detail], when given, and when, [at], over [child] beside it, a dot
/// before it while [unread]. Its message's Copy stands after its name,
/// when and [mark], which [stamp], its frame's key, keys.
class AgentNote extends HookConsumerWidget {
  const AgentNote({
    super.key,
    required this.chat,
    required this.at,
    required this.now,
    required this.child,
    this.unread = false,
    this.stamp,
    this.name,
    this.detail,
    this.avatar,
    this.mark,
    this.end,
  });

  /// The chat whose agent's face and name lead it, each read where it's
  /// drawn, so that its chat's news builds no note (A547).
  final ChatId? chat;

  /// The face that leads its words in [chat]'s place, as a person's from
  /// GitHub (review.md, *Threads inline*: "people from GitHub keep their
  /// own faces").
  final Widget? avatar;

  /// What stands after its name and when, as a GitHub comment's on GitHub
  /// (round 4's `.gh-on`).
  final Widget? mark;

  /// What stands at the end of its name's line, as your reply's Edit and
  /// Delete in GitHub's thread (page 88's `.gm .acts`): its line as tall as
  /// it, the face beside it in its middle.
  final Widget? end;

  final DateTime at;
  final DateTime now;
  final Widget child;
  final bool unread;
  final GlobalKey? stamp;

  /// What it names the agent by, as a unit's reviewer by its name in its
  /// team (S131); else its chat's.
  final String? name;

  /// What follows its name, as a finding's round, `round 2`.
  final String? detail;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final hours = Hours.of(context);
    final agent = useDrawn(ref, drawnOf(chat, (chat) => chat.agentName));
    final head = Text(
      [
        name ?? agent ?? 'its agent',
        ?detail,
        stampLabel(at, now, hours),
      ].join(' · '),
      style: TextStyle(fontSize: FontSizes.xs, color: palette.ink3),
    );
    final mark = this.mark;
    final end = this.end;
    // Its head's words, its mark after them: the end its message's Copy and
    // its other actions stand after, so they never cover any of them (the
    // owner, 2026-12-16; L431).
    final words = mark == null
        ? head
        : Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 6,
            children: [
              Flexible(child: head),
              mark,
            ],
          );
    final line = switch (stamp) {
      final stamp? => KeyedSubtree(key: stamp, child: words),
      null => words,
    };
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        Padding(
          // In the middle of its name's line, as tall as what ends it.
          padding: EdgeInsets.only(top: end == null ? 2 : 4),
          child: switch (avatar) {
            final avatar? => SizedBox.square(dimension: 16, child: avatar),
            null => NoteFace(chat: chat),
          },
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,
            children: [
              if (end == null)
                line
              else
                Row(
                  spacing: 8,
                  children: [
                    Expanded(
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: line,
                      ),
                    ),
                    end,
                  ],
                ),
              DefaultTextStyle.merge(
                style: noteWords.copyWith(color: palette.ink2),
                child: UnreadLead(unread: unread, child: child),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The face of chat [chat]'s agent, as it leads its words in a thread
/// ([AgentNote]) and stands in the line a thread folds to: 16 px, ringed by
/// the page, never moving. It reads its own chat; its room is empty while
/// the window has none.
class NoteFace extends HookConsumerWidget {
  const NoteFace({super.key, required this.chat});

  final ChatId? chat;

  static const _size = 16.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final face = useDrawn(
      ref,
      drawnOf(chat, (chat) => (seed: chat.avatarSeed, palette: chat.palette)),
    );
    return face == null
        ? const SizedBox.square(dimension: _size)
        : Avatar(
            seed: face.seed,
            colors: AvatarPalettes.of(face.palette),
            size: _size,
            ring: Palette.of(context).page,
          );
  }
}

/// A margin card's [child] as it changes, folding or opening: the new
/// cross-fading in over the old, at the top, as the card glides to its new
/// height; at once under reduced motion, as an AnimatedSize given no time
/// lays itself out again as it lays out. It is as wide as its room at once,
/// as where Expand gives its panel the window, so that its words never
/// slide across it (A353).
///
/// With [glidesOn], its height glides only as that changes, and is its child's
/// in every other frame ([GlideSize]): in a list that holds what you read or
/// write in a card still ([StillCards]), the card has to stand as tall as what
/// opens in it in that very frame. An AnimatedSize is told of a change by the
/// frame that draws it, and follows from the next one on.
class CardShift extends StatelessWidget {
  const CardShift({super.key, this.glidesOn, required this.child});

  final Object? glidesOn;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final motion = Motion.of(context);
    final content = AnimatedSwitcher(
      duration: motion.medium,
      switchInCurve: Motion.curve,
      switchOutCurve: Motion.reverseCurve,
      layoutBuilder: (current, previous) => Stack(
        alignment: Alignment.topLeft,
        children: [
          for (final each in previous)
            Positioned(left: 0, top: 0, right: 0, child: each),
          ?current,
        ],
      ),
      child: child,
    );
    return motion.medium == Duration.zero
        ? content
        : SizedBox(
            width: double.infinity,
            child: switch (glidesOn) {
              final glidesOn? => GlideSize(
                duration: motion.medium,
                alignment: Alignment.topCenter,
                glidesOn: glidesOn,
                child: content,
              ),
              null => AnimatedSize(
                duration: motion.medium,
                curve: Motion.curve,
                alignment: Alignment.topCenter,
                child: content,
              ),
            },
          );
  }
}

/// Back to a list of threads: a chat's from a thread given the whole
/// panel (design page 11's `.tbar .bk`), or a page's from a question in its
/// margin, on the desktop ‹ with its tip, Back to Threads, as a page's and a
/// decision's ‹ (navigation.md, *Doors, menus and keys*, rule 1); in the
/// phone's sheet, ‹ Threads in words (page 9's `.ps-nav .bk`).
class BackToThreads extends StatelessWidget {
  const BackToThreads({super.key, required this.onTap});

  final VoidCallback onTap;

  /// What it says, as its tip and to screen readers, on the desktop.
  static const label = 'Back to Threads';

  @override
  Widget build(BuildContext context) {
    if (FormFactor.of(context) == FormFactor.desktop) {
      return BackButtonGhost(label: label, onPressed: onTap);
    }
    final palette = Palette.of(context);
    return TouchTarget(
      child: Semantics(
        button: true,
        label: 'Back to the threads',
        onTap: onTap,
        excludeSemantics: true,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: Unselected(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTap,
              // Its chevron stands a little out, as page 9 draws it.
              child: Transform.translate(
                offset: const Offset(-4, 0),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 4,
                  children: [
                    Glyph(Glyphs.back, size: 13, color: palette.ink2),
                    Text(
                      'Threads',
                      style: TextStyle(
                        fontSize: FontSizes.s,
                        fontWeight: FontWeight.w500,
                        color: palette.ink2,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// [child], opening down in its place as it comes, what's below gliding
/// down, and folding away there once not [open], then [onGone] (motion.md,
/// *The rule*), as a new note's card in the margin does. One that doesn't
/// [grow] is there whole from the start, and only folds away, as a deleted
/// note's card does.
class Grow extends StatefulWidget {
  const Grow({
    super.key,
    required this.open,
    required this.onGone,
    required this.child,
    this.grows = true,
  });

  final bool open;
  final VoidCallback onGone;
  final Widget child;

  /// Whether it opens as it comes.
  final bool grows;

  @override
  State<Grow> createState() => _GrowState();
}

class _GrowState extends State<Grow> with SingleTickerProviderStateMixin {
  late final AnimationController _growth =
      AnimationController(vsync: this, value: widget.grows ? 0 : 1)
        ..addStatusListener((status) {
          if (status.isDismissed) _gone();
        });

  /// Tells its parent it is gone: at once as its fold ends, and once the
  /// frame is done when it ends as it builds, as a fold that takes no time
  /// does under reduced motion, so that what the parent changes comes after
  /// the build.
  void _gone() {
    final binding = SchedulerBinding.instance;
    if (binding.schedulerPhase != SchedulerPhase.persistentCallbacks) {
      widget.onGone();
      return;
    }
    binding.addPostFrameCallback((_) {
      if (mounted) widget.onGone();
    });
  }

  late final CurvedAnimation _growing = Motion.curved(_growth);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _growth.duration = Motion.of(context).medium;
    if (widget.open && _growth.status.isDismissed) unawaited(_growth.forward());
  }

  @override
  void didUpdateWidget(Grow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.open == oldWidget.open) return;
    if (widget.open) {
      unawaited(_growth.forward());
      return;
    }
    unawaited(_growth.reverse());
    // A reverse that takes no time doesn't report it ended.
    if (_growth.isDismissed) _gone();
  }

  @override
  void dispose() {
    _growing.dispose();
    _growth.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    ignoring: !widget.open,
    child: FadeTransition(
      opacity: _growing,
      child: FoldTransition(
        sizeFactor: _growing,
        alignment: Alignment.topLeft,
        child: widget.child,
      ),
    ),
  );
}

/// What a thread's card shows (threads.md): its line, its thread and its box
/// in half the room its place has, or in all of it.
enum ThreadCardLook { line, open, whole }

/// A thread's card in a margin, a page's note's and a chat's thread's
/// alike: the one card (threads.md, *One core*; A187), each place giving it
/// its parts. At its [look]'s line, [line]; open or whole, [body], a
/// [ThreadCardBody]. A click anywhere on it calls [onOpen], and anywhere on
/// it [focused], on the desktop, folds it ([onFold], then
/// [MarginCards.foldCard]), but on its box, a link or an icon
/// ([CardClicks]; patches/c6, rule 5); with no [onFold], as on the phone
/// where Back folds it, a click on it focused does nothing. Focused, it
/// stands out in its ring; [raised] alone, as the pointer rests on it, its
/// shadow rises over the others ([CardGround]). Going from one look to
/// another, it glides to its new height as what it shows cross-fades
/// ([CardShift]). Not [boxed], it's its [body] alone, with no ground and no
/// clicks of its own, as a thread stands on the phone's sheet (decisions.md:
/// "In a sheet, a thread or a new note sits on the sheet itself, with no
/// box of its own").
class MarginThreadCard extends HookWidget {
  const MarginThreadCard({
    super.key,
    required this.label,
    required this.look,
    required this.focused,
    this.open,
    this.raised = false,
    required this.onOpen,
    this.onFold,
    required this.line,
    required this.body,
    this.edge,
    this.darkens = false,
    this.boxed = true,
    this.glidesOn,
  });

  final bool boxed;

  /// What its height glides on as it changes, in a list that holds its cards
  /// still; null where it glides on any change ([CardShift.glidesOn]).
  final Object? glidesOn;

  /// Whether its line darkens under the pointer, as in a list a click opens
  /// its cards in ([CardGround.under]).
  final bool darkens;

  /// The colour its left side stands in, its kind's, as a review's threads
  /// wear theirs ([CardGround.edge]); none for none.
  final Color? edge;

  /// What a screen reader names it.
  final String label;

  final ThreadCardLook look;
  final bool focused;

  /// Whether a click on it folds it rather than opens it: while it's
  /// [focused] for null, or, in a list where several stand open, while it's
  /// one of them.
  final bool? open;

  final bool raised;
  final VoidCallback onOpen;
  final VoidCallback? onFold;
  final Widget line;

  /// Its thread, open or whole ([ThreadCardBody]): built only then.
  final Widget body;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final under = useState(false);
    final style = TextStyle(fontSize: FontSizes.s, color: palette.ink2);
    if (!boxed) {
      return Semantics(
        container: true,
        label: label,
        child: DefaultTextStyle.merge(
          style: style,
          child: KindEdge(edge: edge, child: body),
        ),
      );
    }
    final onFold = this.onFold;
    final folds = onFold != null && FormFactor.of(context) != FormFactor.phone;
    final fold = folds
        ? () {
            onFold();
            MarginCards.foldCard(context);
          }
        : null;
    final open = this.open ?? focused;
    final onTap = open ? fold : onOpen;
    // Open or whole, the one thread, which keeps its scroll from the one to
    // the other, so that what you clicked in it stays where it was.
    final shown = KeyedSubtree(
      key: ValueKey(look == ThreadCardLook.line),
      child: look == ThreadCardLook.line ? line : body,
    );
    return TouchTarget.heard(
      child: Semantics(
        label: label,
        button: onTap == null ? null : true,
        onTap: onTap,
        child: CardClicks(
          open: open,
          onOpen: onOpen,
          onUnder: darkens ? (over) => under.value = over : null,
          onFold: fold,
          child: DefaultTextStyle.merge(
            style: style,
            child: CardGround(
              focused: focused,
              raised: raised,
              under: darkens ? under.value : null,
              edge: edge,
              child: CardShift(glidesOn: glidesOn, child: shown),
            ),
          ),
        ),
      ),
    );
  }
}

/// A thread's card's thread, open or whole ([MarginThreadCard]), a page's
/// note's and a chat's thread's alike: [head] at its top, which stays there
/// as its thread scrolls, a click on it taking [onHead] when given
/// ([HeadClicks]; L170); then [above], as the line where its history will
/// stand while it's on its way, its [entries], each by its own key, and
/// [band]; then [box], folding in and out as it comes and goes, and [foot]
/// under it, all within [padding], as its page drew its card. Its entries scroll between its head and its box by the chat's
/// rules ([FollowsFoot]), opening at their foot and following what comes in
/// there, holding still while you read up, To the latest marking what came
/// that [calls] counts (threads.md, *One core*; L69; L171), and what you
/// send from its box, which [sends] counts, takes them there. Whole, it takes
/// the room the margin gives it, and a reply that comes grows it to hold
/// it, as your click opens it (the owner, 2026-12-02; L310).
/// Not [whole], it takes at most half the room the margin gives it, so that it
/// stands under its group's head rather than in a pile, its head and box in
/// sight (L171); in a list that scrolls, as a chat's Threads, it's as tall as
/// what it holds.
///
/// Each earlier message of it stands as a line, which a click opens where it
/// stands, the oldest under one row, the same in each of its looks and places
/// ([cardLinesOf]; threads.md, *A long thread, at a glance*; thread-lines/p1
/// A). What you opened is kept by what the thread is known by, [thread], and
/// while you're [inIt] nothing of it folds. What stands [before] its entries,
/// which is none of them, stands whole over them, as a review's lines as they
/// were and its draft for GitHub (review-threads/p1 A; page 141).
///
/// Under a review's lines ([CardInCode]; A708), where the
/// code scrolls, it's as tall as what it shows too, with no scroll, bar or To
/// the latest of its own: its head stays in sight as one taller than the
/// code's room passes ([HeadInSight]), and the code goes to what's new in it,
/// each block of it that [news] names. What stands [live] while
/// its agent works on a turn run in its thread stands under its last
/// entry, never folded or counted among them (the coordinator, A227); its
/// view tells [onAway] whether it stands away from its foot, where that
/// keeps its place. Its entries open at their foot, or with [opensAtFoot]
/// off at their top, as a new thread's card shows the message it starts
/// from (L288); an ask that waits to bring its newest reply into sight,
/// [toFoot], takes them to their foot, served through [onToFoot] (A236;
/// [FollowsFoot.toFoot]).
///
/// One of a thread's two on the phone's sheet ([CardCarried]) is as tall too, the
/// scroll that carries both following their foot, and its box no taller than that
/// scroll's view, which keeps it whole in sight while you write in it.
///
/// One that can be [folded] to its head, as your talk with the agent under a
/// GitHub thread's card, glides shut under it and open again, its head staying
/// where it is (thread-apart/p1 A).
class ThreadCardBody extends ConsumerWidget {
  const ThreadCardBody({
    super.key,
    required this.head,
    this.onHead,
    this.above,
    this.over,
    this.before = const [],
    required this.entries,
    this.live = const [],
    this.onAway,
    this.calls = const {},
    this.said = const {},
    this.sends,
    this.whole = true,
    this.thread,
    this.inIt = true,
    this.fromStart = true,
    this.band,
    this.box,
    this.foot,
    this.padding = threadPadding,
    this.opensAtFoot = true,
    this.toFoot,
    this.onToFoot,
    this.news = const {},
    this.folded,
  });

  final Widget head;
  final VoidCallback? onHead;

  /// What stands above its entries, at the top of what scrolls, such as
  /// the face where its older history will come ([useHistoryFace]).
  final Widget? above;

  /// What's drawn over what scrolls, filling it, such as that face as it
  /// leaves.
  final Widget? over;

  final List<Widget> before;
  final List<CardEntry> entries;

  /// What stands under its entries while its agent works on a turn run in
  /// its thread: the run over the line, folded into it, the line of what
  /// it does now, and your messages waiting under it.
  final List<Widget> live;

  final ValueChanged<bool>? onAway;
  final Set<Object> calls;

  /// Yours among its [entries], by their keys ([FollowsFoot.said]).
  final Set<Object> said;
  final BoxSends? sends;
  final bool whole;

  /// What its thread is known by, for what you open of it to stay open; null
  /// for one with nothing to open, as a new thread's.
  final Object? thread;

  /// Whether you're in it.
  final bool inIt;

  /// Whether its [entries] hold its first message, no older ones to come.
  final bool fromStart;

  final Widget? band;
  final Widget? box;
  final Widget? foot;

  /// How far in its parts stand from its sides, its top and its foot.
  final EdgeInsets padding;

  final bool opensAtFoot;
  final int? toFoot;
  final ValueChanged<int>? onToFoot;

  /// The blocks of it you haven't read, by their keys, which the code goes to
  /// as it opens under a review's lines.
  final Set<Key> news;

  /// Whether its head alone shows; null for one that never folds so.
  final bool? folded;

  /// A chat's thread's card's (page 11's `.tc`).
  static const threadPadding = EdgeInsets.fromLTRB(12, 10, 12, 12);

  /// A page's note's card's (page 9's `.card`).
  static const notePadding = EdgeInsets.symmetric(horizontal: 12, vertical: 9);

  /// A thread's on the phone's sheet itself.
  static const sheetPadding = EdgeInsets.fromLTRB(
    onSheetSide,
    onSheetTop,
    onSheetSide,
    0,
  );

  /// How far apart its parts stand (`.tc` and `.card`'s gap).
  static const gap = 8.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shown = [
      ...before,
      ...cardLinesOf(
        ref,
        entries,
        thread: thread,
        inIt: inIt,
        fromStart: fromStart,
      ),
    ];
    final box = this.box;
    final foot = this.foot;
    final EdgeInsets(:left, :top, :right, :bottom) = padding;
    // Under its last part, no more than its place gives: none on the
    // sheet, which has its own foot.
    final last = math.min(gap, bottom);
    // What can fold away under its head leaves the head its gap.
    final folded = this.folded;
    final under = folded == null ? 0.0 : gap;
    Widget folds(Widget shown) => folded == null
        ? shown
        : Fold(cutsOpen: false, child: folded ? null : shown);
    // In less room than its head and its box take, as on the phone's sheet
    // over the keyboard, its messages give way first, then its box, down to
    // a line, then its head (L122, L647).
    final heading = HeadClicks(
      onHead: onHead,
      child: Padding(
        padding: EdgeInsets.fromLTRB(left, top, right, under),
        child: head,
      ),
    );
    // It rests on its newest entry as the chat does, so that what comes at
    // its foot opens there (motion.md, *The thread*).
    final column = RestsOnFoot(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Where it stands, and goes, at once, as the face where a chat's
          // older history will come does: [over] draws it leaving (design
          // page 57, 3).
          if (above case final above?)
            Padding(
              padding: const EdgeInsets.only(bottom: gap),
              child: above,
            ),
          KeyList.whole(
            newest: true,
            child: GlideColumn(
              gap: gap,
              still: true,
              children: [...shown, ...live, ?band],
            ),
          ),
        ],
      ),
    );
    final around = EdgeInsets.fromLTRB(left, gap - under, right, gap);
    final code = CardInCode.maybeOf(context);
    final boxed = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // A peek's box waits for a click into its card, then opens in under
        // its thread (patches/c6, rule 2; L127). It takes the lines that
        // what stands round it leaves (L647).
        Flexible(
          child: Fold(
            fades: true,
            child: box == null
                ? null
                : Padding(
                    padding: EdgeInsets.fromLTRB(
                      left,
                      0,
                      right,
                      foot == null ? last : gap,
                    ),
                    child: DefaultTextStyle.merge(
                      style: TextStyle(color: Palette.of(context).ink),
                      child: BoxInRoom(child: box),
                    ),
                  ),
          ),
        ),
        if (foot != null)
          Padding(
            padding: EdgeInsets.fromLTRB(left, 0, right, last),
            child: foot,
          ),
        // Its foot's room, what the gap after its last part leaves of it.
        SizedBox(height: math.max(0, bottom - gap)),
      ],
    );
    final view = CardCarried.viewOf(context);
    final whole = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Over(
          over: over,
          child: Padding(padding: around, child: column),
        ),
        if (view == null)
          boxed
        else
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: view),
            child: boxed,
          ),
      ],
    );
    if (view != null) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [heading, folds(whole)],
      );
    }
    if (code != null) {
      return _FootAsked(
        asked: toFoot,
        onServed: onToFoot,
        child: HeadInSight(
          code: code,
          line: Palette.of(context).line,
          said: {for (final entry in entries) entry.key},
          news: news,
          head: RepaintBoundary(
            child: ColoredBox(
              color: Palette.of(context).page,
              child: HeadClicks(
                onHead: switch (onHead) {
                  final onHead? => () {
                    code.onFold();
                    onHead();
                  },
                  null => null,
                },
                child: Padding(
                  padding: EdgeInsets.fromLTRB(left, top, right, under),
                  child: head,
                ),
              ),
            ),
          ),
          rest: RepaintBoundary(child: folds(whole)),
        ),
      );
    }
    final body = GiveWay(
      fills: false,
      top: box == null ? heading : ThreadKeyboard(child: heading),
      body: folds(
        _Over(
          over: over,
          // The gap under its head never scrolls away: what's read above stops
          // there, not at the title's own foot.
          child: Padding(
            padding: EdgeInsets.only(top: around.top),
            child: FollowsFoot(
              entries: before.length + entries.length + live.length,
              calls: calls,
              said: said,
              sends: sends,
              opensAtFoot: opensAtFoot,
              toFoot: toFoot,
              onToFoot: onToFoot,
              onAway: onAway,
              padding: around.copyWith(top: 0),
              child: column,
            ),
          ),
        ),
      ),
      foot: folds(boxed),
    );
    // One tree in each of its looks, so that what you press in it as it opens
    // is still there, opening from where it stood.
    return ConstraintsTransformBox(
      alignment: Alignment.topLeft,
      constraintsTransform: this.whole
          ? ConstraintsTransformBox.unmodified
          : _inHalf,
      child: body,
    );
  }

  /// Half of the [room] it's given, at the most.
  static BoxConstraints _inHalf(BoxConstraints room) =>
      room.copyWith(maxHeight: math.max(room.minHeight, room.maxHeight / 2));
}

/// [child], a card under a review's lines, whose place the code goes to: an
/// ask that it bring its newest reply into sight, [asked], comes with that go
/// ([ThreadCardBody.toFoot]), so it's served as the card shows.
class _FootAsked extends HookWidget {
  const _FootAsked({
    required this.asked,
    required this.onServed,
    required this.child,
  });

  final int? asked;
  final ValueChanged<int>? onServed;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final asked = this.asked;
    useEffect(() {
      if (asked == null) return null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) onServed?.call(asked);
      });
      return null;
    }, [asked]);
    return child;
  }
}

/// [child], with [over] drawn over it, filling it, when there's one.
class _Over extends StatelessWidget {
  const _Over({required this.over, required this.child});

  final Widget? over;
  final Widget child;

  @override
  Widget build(BuildContext context) => switch (over) {
    final over? => Stack(
      fit: StackFit.passthrough,
      children: [
        child,
        Positioned.fill(child: over),
      ],
    ),
    null => child,
  };
}

/// A thread's card's head ([ThreadCardBody]), a page's note's and a chat's
/// thread's alike (page 9's `.card .on`, page 11's `.tc-h`): [lead], as a
/// thread's icon, then [title], then where it stands, [stands], as how many
/// replies and when, a dot before them while one is unread; then its
/// [actions], icons that take their own clicks, never its card's
/// ([OwnClick]), shown only rested on, clicked or tapped (shell.md, *An
/// item's actions are icons*). [apart], on the desktop, it's read apart
/// from its card, as the part of it a click folds by. Its [mark] stands at its
/// end, a part of the head that takes no click of its own, as what says that a
/// click there folds it. With a [choice], as Note and Comment, or a button that
/// opens another card [beside] it, that stands after its [actions], before those
/// [after] it, or on a row of its own ([ChoiceHead]); one whose choice comes and
/// goes has the rest where it stands with none.
class CardHead extends StatelessWidget {
  const CardHead({
    super.key,
    this.lead,
    required this.title,
    this.stands,
    this.actions = const [],
    this.mark,
    this.apart = true,
  }) : titleWhole = 0,
       choice = null,
       after = const [];

  const CardHead.beside({
    super.key,
    required this.title,
    required this.titleWhole,
    this.actions = const [],
    required this.choice,
    this.after = const [],
    this.apart = true,
  }) : lead = null,
       stands = null,
       mark = null;

  final Widget? lead;
  final Widget title;
  final Widget? stands;
  final List<Widget> actions;
  final Widget? mark;
  final bool apart;

  /// What its [title] keeps whole beside its [choice], and that choice,
  /// with the actions after it ([ChoiceHead]).
  final double titleWhole;
  final HeadChoice? choice;
  final List<Widget> after;

  /// How tall its line is (page 11's `.tc-h`), and as it stands with its
  /// words, taller with the phone's text.
  static const height = 20.0;
  static double heightIn(BuildContext context) => TextSize.box(context, height);

  /// How far in its [title] stands past its [lead].
  static const led = 21.0;

  @override
  Widget build(BuildContext context) => Unselected(
    child: Semantics(
      container: apart && FormFactor.of(context) != FormFactor.phone,
      explicitChildNodes: true,
      child: switch (choice) {
        final choice? => ChoiceHead(
          height: heightIn(context),
          title: title,
          titleWhole: titleWhole,
          actions: [for (final action in actions) OwnClick(child: action)],
          choice: choice,
          after: [for (final action in after) OwnClick(child: action)],
        ),
        // Where it stands goes under its title with the phone's text
        // larger, which leaves the title too little beside it (A497).
        null when stands != null && TextSize.larger(context) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _line(context),
            Padding(
              padding: EdgeInsetsDirectional.only(
                start: lead == null ? 0 : led,
              ),
              child: stands,
            ),
          ],
        ),
        null => _line(context, stands: stands),
      },
    ),
  );

  /// Its line: its [lead], its [title], then where it [stands] and its
  /// [actions].
  Widget _line(BuildContext context, {Widget? stands}) => SizedBox(
    height: heightIn(context),
    child: Row(
      spacing: 8,
      children: [
        ?lead,
        Expanded(
          child: Align(alignment: Alignment.centerLeft, child: title),
        ),
        ?stands,
        for (final action in [...actions, ...after]) OwnClick(child: action),
        ?mark,
      ],
    ),
  );
}

/// A choice in a card's head, as Note and Comment on a PR's review's new note's:
/// its [tabs], and how wide they stand whole and at their least, their
/// sides narrowed (look.md, *Tabs*).
typedef HeadChoice = ({Widget tabs, double whole, double least});

/// A card's head with a [choice] among its actions, a GitHub thread's and a
/// new note's alike (review.md, *Round 6*'s *A note's card*): its [title],
/// its [actions], the choice, and the actions [after] it at its end, as a view's
/// head stands with its switch ([GivingHead]). Short of room, its title
/// gives way down to what it keeps whole, [titleWhole] wide, then the
/// choice's tabs narrow their sides; where the choice can't stand beside
/// that, it takes a row of its own under the head, from the card's edge, as
/// a view's switch does (L482; L551), from its first frame. Its actions are
/// small icons.
class ChoiceHead extends StatelessWidget {
  const ChoiceHead({
    super.key,
    required this.title,
    required this.titleWhole,
    required this.actions,
    required this.choice,
    this.after = const [],
    this.spacing = 8,
    this.height,
  });

  final Widget title;
  final double titleWhole;
  final List<Widget> actions;
  final HeadChoice choice;
  final List<Widget> after;

  /// How far apart its parts stand.
  final double spacing;

  /// How tall its first row is; as tall as what it holds when null.
  final double? height;

  @override
  Widget build(BuildContext context) => WidthBuilder(
    builder: (context, width) {
      final action = spacing + IconButtonGhost.sideOf(small: true);
      final name = titleWhole + actions.length * action;
      final its = Align(
        alignment: AlignmentDirectional.centerStart,
        heightFactor: 1,
        child: title,
      );
      if (GivingHead.fits(
        width,
        name: name,
        beside: choice.least,
        end: after.length * action,
        spacing: spacing,
      )) {
        return SizedBox(
          height: height,
          child: GivingHead(
            spacing: spacing,
            name: (whole: name, least: name),
            heading: double.infinity,
            beside: (whole: choice.whole, least: choice.least),
            children: [
              Row(
                spacing: spacing,
                children: [
                  Expanded(child: its),
                  ...actions,
                ],
              ),
              choice.tabs,
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final action in after)
                    Padding(
                      padding: EdgeInsetsDirectional.only(start: spacing),
                      child: action,
                    ),
                ],
              ),
            ],
          ),
        );
      }
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: ThreadCardBody.gap,
        children: [
          SizedBox(
            height: height,
            child: Row(
              spacing: spacing,
              children: [
                Expanded(child: its),
                ...actions,
                ...after,
              ],
            ),
          ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: choice.tabs,
          ),
        ],
      );
    },
  );
}

/// A thread's Resolve (L117; threads.md), a page's note's and a chat's
/// thread's alike, on its card's head and over a thread given the whole
/// panel: an icon with its tip, its own as every icon button's (L270),
/// which resolves it as you ([onResolve]), [small] as an item's are on a
/// card. One on GitHub's thread says where it resolves it, [label] (A787).
class ResolveButton extends StatelessWidget {
  const ResolveButton({
    super.key,
    required this.onResolve,
    this.small = true,
    this.label = 'Resolve',
  });

  final VoidCallback onResolve;
  final String label;
  final bool small;

  @override
  Widget build(BuildContext context) => IconButtonGhost(
    glyph: Glyphs.check,
    label: label,
    small: small,
    onPressed: onResolve,
  );
}

/// A card's head, [child], whose click [onHead] takes, its pointer a hand,
/// as a part with its own click ([CardClicks]); as it is for none.
class HeadClicks extends StatelessWidget {
  const HeadClicks({super.key, required this.onHead, required this.child});

  final VoidCallback? onHead;
  final Widget child;

  @override
  Widget build(BuildContext context) => switch (onHead) {
    final onHead? => TouchTarget.heard(
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onHead,
          child: child,
        ),
      ),
    ),
    null => child,
  };
}

/// The replies a thread's card marks with a dot, one rule for a page's
/// note's and a chat's thread's (threads.md, *One core*; design page 9's
/// `.rep p .new`; A187): each of [unread], the replies you haven't read,
/// while it [shows] them whole, kept until it no longer does, though
/// reading them takes them out of [unread] meanwhile, or until a message of
/// yours comes after them: what's new to you is among [sinceYours], the
/// replies after your last message in it.
Set<String> useUnreadMarks({
  required bool shows,
  required Iterable<String> unread,
  required Iterable<String> sinceYours,
}) {
  final marked = useRef(const <String>{});
  if (!shows) {
    marked.value = const {};
  } else if (unread.isNotEmpty || marked.value.isNotEmpty) {
    marked.value = {
      ...marked.value,
      ...unread,
    }.intersection(sinceYours.toSet());
  }
  return marked.value;
}

/// A card's ground in the margin (page 9's `.card`): the page's, in its
/// line; focused, in the stronger line and raised (`.card.focus`), the one
/// fading into the other; [raised] alone, as a card rested on opens over
/// the others, its shadow rising, its line the page's (design page 14's
/// `.mc.fold:hover`; L116). In a list a click opens its cards in, whether
/// it's [under] the pointer: its line stands stronger at rest and darkens
/// there, no more (design page 108's `.tc3:hover`; small-r3/p1 A). In a
/// review, its left side stands in its
/// kind's colour, [edge], a note's pink or a comment's blue, so that a
/// thread of notes and GitHub's comments reads apart at a glance (review.md,
/// *Round 6*'s *A note's card*; page 93's `.nr` border-left).
class CardGround extends StatelessWidget {
  const CardGround({
    super.key,
    required this.focused,
    this.raised = false,
    this.under,
    this.edge,
    required this.child,
  });

  final bool focused;
  final bool raised;

  /// Null where the pointer changes nothing of its line.
  final bool? under;

  final Color? edge;
  final Widget child;

  /// How strong its line stands under the pointer.
  static const _underAlpha = .6;

  /// How wide its [edge] stands.
  static const edgeWidth = 2.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final under = this.under;
    return StateFade.two(
      on: focused,
      also: under ?? raised,
      builder: (context, t, also, child) => Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: palette.page,
          borderRadius: BorderRadius.circular(Radii.card),
          border: PixelBorder.allOf(
            context,
            color: under == null
                ? Color.lerp(palette.line, palette.line2, t)!
                : Color.lerp(
                    palette.line2,
                    palette.ink4.withValues(alpha: _underAlpha),
                    also,
                  )!,
          ),
          boxShadow: BoxShadow.lerpList(
            const [],
            palette.shadow2,
            under == null ? math.max(t, also) : t,
          ),
        ),
        foregroundDecoration: switch (edge) {
          final edge? => _EdgeDecoration(edge, Radii.card),
          null => null,
        },
        child: child,
      ),
      child: child,
    );
  }
}

/// What stands of a review's thread where no card holds it, as the phone's
/// sheet holds one, a new note too (review.md, *Round 6*'s *A note's card*;
/// the coordinator on A362: "The phone takes the same parts"): its left
/// side in its kind's colour, [edge], as a card's is ([CardGround.edge]);
/// none where it has none.
class KindEdge extends StatelessWidget {
  const KindEdge({super.key, required this.edge, required this.child});

  final Color? edge;
  final Widget child;

  @override
  Widget build(BuildContext context) => switch (edge) {
    final edge? => DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: _EdgeDecoration(edge, 0),
      child: child,
    ),
    null => child,
  };
}

/// A card's left side in [colour], over its line, within its corners of
/// [radius] ([CardGround.edge]).
class _EdgeDecoration extends Decoration {
  const _EdgeDecoration(this.colour, this.radius);

  final Color colour;
  final double radius;

  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) =>
      _EdgePainter(colour, radius);

  @override
  bool operator ==(Object other) =>
      other is _EdgeDecoration &&
      other.colour == colour &&
      other.radius == radius;

  @override
  int get hashCode => Object.hash(colour, radius);
}

class _EdgePainter extends BoxPainter {
  _EdgePainter(this.colour, this.radius);

  final Color colour;
  final double radius;

  @override
  void paint(Canvas canvas, Offset offset, ImageConfiguration configuration) {
    final size = configuration.size;
    if (size == null) return;
    final card = offset & size;
    canvas
      ..save()
      ..clipRRect(RRect.fromRectAndRadius(card, Radius.circular(radius)))
      ..drawRect(
        Rect.fromLTWH(card.left, card.top, CardGround.edgeWidth, card.height),
        Paint()..color = colour,
      )
      ..restore();
  }
}

/// One of the margin's piles as it was last laid out (margin/p1 A): its
/// room's [area], where its whole cards show, between its two rows, and the
/// [most] it can step, a card a step, from the cards nearest the view; its
/// row at its far end, [far], and the one at its near end, [near], for a
/// pile that can't show every card whole, null for one that can.
typedef _PileRoom = ({Rect area, int most, Rect? far, Rect? near});

/// A pile's row, where it stands and what it says, how far its pile steps,
/// and which way a click on it steps it: [out], a card toward the far end,
/// or back toward the view; none for a pile with no row.
typedef _PileRow = ({Rect row, int more, int most, bool out});
typedef _PileRows = ({
  _PileRow? topFar,
  _PileRow? topNear,
  _PileRow? footNear,
  _PileRow? footFar,
});

/// What the piles' rows draw, as [piles] were laid out, stepping over
/// [topSpan] and [footSpan]: both rows of a pile that can't show every card
/// whole, each with what it counts past the cards it shows ([_counted]), so
/// that a step brings one card in and counts the one it pushes out, and
/// every card shows or is counted, as it steps too. One that counts none
/// keeps its room and fades out ([_PileMore]) (page 89, rule 7).
_PileRows _rowsOf(_Piles piles, _Span topSpan, _Span footSpan) {
  _PileRow? rowOf(
    _PileRoom? room,
    _Span span,
    int count, {
    required bool far,
  }) => switch (room) {
    final room? => switch (far ? room.far : room.near) {
      final row? => (
        row: row,
        more: _counted(_within(span, room.most), room.most, count, far: far),
        most: room.most,
        out: far,
      ),
      null => null,
    },
    null => null,
  };
  return (
    topFar: rowOf(piles.top, topSpan, piles.inTop.length, far: true),
    topNear: rowOf(piles.top, topSpan, piles.inTop.length, far: false),
    footNear: rowOf(piles.foot, footSpan, piles.inFoot.length, far: false),
    footFar: rowOf(piles.foot, footSpan, piles.inFoot.length, far: true),
  );
}

/// How many of a pile's [count] cards, stepping [most] at most, its row
/// at its [far] end counts as it glides over [span], or its near end's:
/// the far row those past the window of its lowest step, and the near one
/// those before the window of its highest, a step pushed out at its other
/// end. A glide farther than its window holds, as a click more comes
/// before it ends, passes cards that no step it spans shows whole: each
/// is counted once, by the row at the end the glide puts it at.
int _counted(_Span span, int most, int count, {required bool far}) {
  final (:lo, :hi, :to) = span;
  final passed = math.max(0, hi - (lo + count - most));
  return far
      ? most - lo - (to == hi ? passed : 0)
      : hi - (to == hi ? 0 : passed);
}

/// [span] within a pile that steps [most] at most.
_Span _within(_Span span, int most) => (
  lo: math.min(span.lo, most),
  hi: math.min(span.hi, most),
  to: math.min(span.to, most),
);

/// The margin's two piles as it last laid them out (margin/p1 A): the
/// [top]'s and the [foot]'s rooms, null for a pile with no card, and the
/// cards each holds, by their keys, the nearest the view first, [inTop]
/// and [inFoot].
@immutable
class _Piles {
  const _Piles({
    this.top,
    this.foot,
    this.inTop = const [],
    this.inFoot = const [],
  });

  final _PileRoom? top;
  final _PileRoom? foot;
  final List<String> inTop;
  final List<String> inFoot;

  /// The room of the pile [card] stands in, while it can't show all its
  /// cards whole; null for none.
  Rect? roomOf(String card) => switch ((
    inTop.contains(card) ? top : null,
    inFoot.contains(card) ? foot : null,
  )) {
    (final room?, _) || (_, final room?) when room.far != null => room.area,
    _ => null,
  };

  /// Whether [card] stands in a pile out of sight, its rows counting it:
  /// past the cards its window shows at each step of [topSpan] or
  /// [footSpan], the one it stands at or those it glides over (decisions.md,
  /// *The margin's piles*: whole, never a sliver).
  bool hides(String card, _Span topSpan, _Span footSpan) {
    bool past(_PileRoom? room, List<String> nearest, _Span span) {
      final at = nearest.indexOf(card);
      if (room == null || room.far == null || at < 0) return false;
      final (:lo, :hi, to: _) = _within(span, room.most);
      return at < hi || at >= lo + nearest.length - room.most;
    }

    return past(top, inTop, topSpan) || past(foot, inFoot, footSpan);
  }

  @override
  bool operator ==(Object other) =>
      other is _Piles &&
      other.top == top &&
      other.foot == foot &&
      listEquals(other.inTop, inTop) &&
      listEquals(other.inFoot, inFoot);

  @override
  int get hashCode =>
      Object.hash(top, foot, Object.hashAll(inTop), Object.hashAll(inFoot));
}

/// A pile's measure as the margin lays it out (margin/p1 A): whether it has
/// [rows], for one that can't show every card whole; how far it can step,
/// [most], the cards it [shown] whole from the step it stands at, the
/// nearest first, and the [room] they take between its rows.
typedef _PileMeasure = ({bool rows, int most, List<String> shown, double room});

/// A pile's row at one of its ends (margin/p1 A), while the pile holds cards
/// out of sight past it: their [count], muted, after a chevron toward them,
/// [up] or down. A click steps the pile a card toward them, as a notch
/// does, one coming in from there and the card at its other end going out,
/// counted by the row there. Once every card past it shows, it fades out,
/// still saying the last it counted.
class _PileMore extends StatefulWidget {
  const _PileMore({
    required this.count,
    required this.up,
    required this.onStep,
  });

  final int count;
  final bool up;
  final VoidCallback onStep;

  @override
  State<_PileMore> createState() => _PileMoreState();
}

/// Builds from what a layout last [told], the frame after when it tells
/// during one: a layout's frame can't build what it tells (L113).
class _AfterLayout<T> extends StatefulWidget {
  const _AfterLayout({required this.told, required this.builder});

  final ValueListenable<T> told;
  final Widget Function(BuildContext context, T told) builder;

  @override
  State<_AfterLayout<T>> createState() => _AfterLayoutState<T>();
}

class _AfterLayoutState<T> extends State<_AfterLayout<T>> {
  var _due = false;

  @override
  void initState() {
    super.initState();
    widget.told.addListener(_heard);
  }

  @override
  void didUpdateWidget(_AfterLayout<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.told == widget.told) return;
    oldWidget.told.removeListener(_heard);
    widget.told.addListener(_heard);
  }

  @override
  void dispose() {
    widget.told.removeListener(_heard);
    super.dispose();
  }

  void _heard() {
    final binding = SchedulerBinding.instance;
    if (binding.schedulerPhase != SchedulerPhase.persistentCallbacks) {
      setState(() {});
      return;
    }
    if (_due) return;
    _due = true;
    binding.addPostFrameCallback((_) {
      _due = false;
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, widget.told.value);
}

class _PileMoreState extends State<_PileMore> {
  late var _said = widget.count;

  @override
  void didUpdateWidget(_PileMore oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.count > 0) _said = widget.count;
  }

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final chevron = Glyph(Glyphs.chevronDown, size: 12, color: palette.ink4);
    final on = widget.count > 0;
    return IgnorePointer(
      ignoring: !on,
      child: StateFade(
        on: on,
        builder: (context, t, child) => Opacity(opacity: t, child: child),
        child: TouchTarget.heard(
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            child: Unselected(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: widget.onStep,
                // Its words under the cards' own.
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 28),
                  child: Row(
                    children: [
                      if (widget.up)
                        RotatedBox(quarterTurns: 2, child: chevron)
                      else
                        chevron,
                      const SizedBox(width: 6),
                      Text(
                        '$_said more',
                        style: TextStyle(
                          fontSize: FontSizes.xs,
                          color: palette.ink3,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// How far a pile has stepped from the cards nearest the view (L113), the
/// cards its near row counts (margin/p1 A): [to], whole cards, where its
/// last notch takes it, and [at], where it stands as
/// it glides there with the motion's curve, which the margin lays it out
/// at.
class _PileStep {
  _PileStep(TickerProvider vsync) : glide = AnimationController(vsync: vsync) {
    glide
      ..addListener(
        () => at.value =
            _from + (to - _from) * Motion.curve.transform(glide.value),
      )
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          span.value = (lo: to, hi: to, to: to);
        }
      });
  }

  final AnimationController glide;
  final at = ValueNotifier<double>(0);
  var to = 0;
  var _from = 0.0;

  /// The steps it glides over, from the lowest to the highest, toward the
  /// one it was clicked to; one step at rest. Its cards in the windows of every step
  /// between show, and the others are counted, from the click to the
  /// glide's end, so that no card shows cut as it glides (decisions.md, *The
  /// margin's piles*: whole, never a sliver).
  final span = ValueNotifier<_Span>((lo: 0, hi: 0, to: 0));

  /// Glides to [step], from where it stands; at once under reduced motion.
  void stepTo(int step) {
    _from = at.value;
    to = step;
    if (glide.duration == null || glide.duration == Duration.zero) {
      at.value = step.toDouble();
      span.value = (lo: step, hi: step, to: step);
      return;
    }
    span.value = (
      lo: math.min(_from, step.toDouble()).floor(),
      hi: math.max(_from, step.toDouble()).ceil(),
      to: step,
    );
    unawaited(glide.forward(from: 0));
  }

  void dispose() {
    glide.dispose();
    at.dispose();
    span.dispose();
  }
}

/// The steps a pile glides over, from [lo] to [hi], toward [to], one of
/// them; one step at rest.
typedef _Span = ({int lo, int hi, int to});

/// Cuts what the margin draws at its head's foot, [foot] down it.
class _UnderHead extends CustomClipper<Rect> {
  const _UnderHead(this.foot);

  final double foot;

  @override
  Rect getClip(Size size) => Rect.fromLTRB(0, foot, size.width, size.height);

  // What it leaves, as what reads it without painting it sees it.
  @override
  Rect getApproximateClipRect(Size size) => getClip(size);

  @override
  bool shouldReclip(_UnderHead oldClipper) => oldClipper.foot != foot;
}

/// Cuts [card] to the room of the pile it stands in, as the margin last
/// laid them out in [piles] and told where each card went in [cards], and
/// away whole while it stands out of sight there ([hides]): none while it
/// stands in neither (L113).
class _PileClip extends CustomClipper<Rect> {
  _PileClip({
    required this.card,
    required this.cards,
    required this.piles,
    required this.steps,
    required this.hides,
  }) : super(reclip: Listenable.merge([cards, piles, ...steps]));

  final String card;
  final ValueListenable<Map<String, Rect>> cards;
  final ValueListenable<_Piles> piles;

  /// The piles' steps, and whether [card] stands out of sight in its pile
  /// as they go, when it isn't drawn at all.
  final List<Listenable> steps;
  final bool Function(String card) hides;

  /// How far past its sides a card's shadow may fall.
  static const _shadow = 24.0;

  @override
  Rect getClip(Size size) {
    final at = cards.value[card];
    final room = piles.value.roomOf(card);
    if (at == null || room == null) return Rect.largest;
    if (hides(card)) return Rect.zero;
    return Rect.fromLTRB(
      -_shadow,
      room.top - at.top,
      size.width + _shadow,
      room.bottom - at.top,
    );
  }

  // What it leaves, as what reads it without painting it sees it.
  @override
  Rect getApproximateClipRect(Size size) => getClip(size);

  @override
  bool shouldReclip(_PileClip oldClipper) =>
      oldClipper.card != card ||
      oldClipper.cards != cards ||
      oldClipper.piles != piles ||
      !listEquals(oldClipper.steps, steps);
}

/// Lays the margin's cards out by [keys], [top] down, in one column (A78;
/// margin/p1 A; patches/c6, rule 1): each whole, never thinner than it is.
/// Each card level with its element as [elementOf] has it, under the head
/// while its element still shows there, the new note's at [composerTop]:
/// in the order they stand, each pushed down past the one above, and up
/// from the foot where there's no room below. Those with no place beside
/// the page take the room those leave: at the top, the cards on states the
/// page doesn't show, those [pinned], farthest from the view, then those
/// whose elements went above it, one under another from the top; at the
/// foot, those whose elements are below it, or that still pass the
/// margin's end, one over another up from the foot. A pile forms only of
/// those that don't fit, showing those nearest the view, stepped [topPile]
/// and [footPile] a card a click on one of its two rows, each counting the
/// cards out of sight past its end. The card you write in and the
/// one [whole] never go into a pile's hidden part: they stand at the
/// margin's top or foot as the piles do. Those [held], folding away, keep
/// the top they stood at. [cards] told where each went, and [piles] where
/// the piles are.
///
/// With a card [anchor]ed, it stands where it was anchored, growing toward
/// the margin's centre, and the others go as near their places as it lets
/// them ([_anchored]); the piles count their whole cards by the heights
/// [fit] has, the cards' as the anchoring began.
class _MarginLayout extends MultiChildLayoutDelegate {
  _MarginLayout({
    required this.top,
    required this.elementOf,
    required this.levels,
    required Listenable? relayout,
    required this.keys,
    required this.pinned,
    required this.composerTop,
    required this.cards,
    required this.topPile,
    required this.footPile,
    required this.piles,
    required this.moving,
    required this.movedFrom,
    required this.anchor,
    required this.folding,
    required this.fit,
    required this.laid,
    required this.clicked,
    this.whole,
    this.held = const {},
  }) : super(
         relayout: Listenable.merge([
           relayout,
           topPile.at,
           footPile.at,
           moving,
         ]),
       );

  /// The glide to the places the rule gave the cards as what it goes by
  /// changed, from the tops [movedFrom] says they stood at as it began, by
  /// their keys.
  final Animation<double> moving;
  final Map<String, double> movedFrom;

  /// How far down the first card stands: under the head, as a page's
  /// margin has it.
  final double top;

  /// Where each card's element stands, in the margin's points, by the
  /// card's key; null for one not found, which stands farthest up.
  final Rect? Function(String key) elementOf;

  /// What [elementOf] reads, as a later layout compares it: the same
  /// reads the same.
  final Object levels;

  /// The card that shows whole, focused, by its key; null for none.
  final String? whole;

  /// The card anchored where it stands, and the heights the piles count
  /// their whole cards by meanwhile.
  final _Anchor? anchor;
  final Map<String, double>? fit;

  /// The card the pointer left as it peeked, folding toward the pointer,
  /// its edge nearest it staying, those past its other edge that stood
  /// against it following it in, with none of the glide ([_anchored];
  /// L170).
  final _Folding? folding;

  /// Where the rule puts each card, before any glide there, written as it
  /// lays out.
  final Map<String, Rect> laid;

  /// Where the card [whole] stood as it last laid out with no card
  /// [anchor]ed, written as it lays out.
  final _Clicked clicked;

  final List<String> keys;
  final Set<String> pinned;
  final double? composerTop;
  final ValueNotifier<Map<String, Rect>> cards;
  final _PileStep topPile;
  final _PileStep footPile;
  final ValueNotifier<_Piles> piles;

  /// The cards that fold away, each at the top it stood at, by its key.
  final Map<String, double> held;

  static const _side = marginSide;
  static const _gap = marginGap;
  double get _top => top;

  /// How tall a pile's row at its far edge stands, counting the cards out
  /// of sight past it.
  static const _moreRow = 24.0;

  @override
  void performLayout(Size size) {
    final foot = math.max(_top, size.height - _side);
    final width = math.max(0.0, size.width - 2 * _side);
    final constraints = BoxConstraints(
      minWidth: width,
      maxWidth: width,
      maxHeight: math.max(0, foot - _top),
    );
    final clickedAnchor = this.anchor == null ? _clickedAnchor() : null;
    final anchor = this.anchor ?? clickedAnchor;
    // The card that stood whole, anchored open, grows down from its top,
    // within the room under it, but never shorter than it stood (L310):
    // where the margin last laid it, which is above where it opened when
    // it rose to fit as it grew whole.
    final grows = switch ((anchor, this.laid[anchor?.key])) {
      ((:final key, opened: _?, tall: _, top: _, pointer: _), final stood?)
          when key == clicked.stood && stood.top >= _top =>
        (key: key, room: math.max(foot - stood.top, stood.height)),
      _ => null,
    };
    final sizes = {
      for (final key in keys)
        if (hasChild(key))
          key: layoutChild(
            key,
            key == grows?.key
                ? constraints.copyWith(
                    maxHeight: math.min(constraints.maxHeight, grows!.room),
                  )
                : constraints,
          ),
    };
    // Anchored, the cards count at the heights they had as it was anchored,
    // so that what grows above the anchor moves no card under it; the
    // anchored card at no more than it stands, so that those after it
    // follow it in as it folds, as they stand with it folded.
    final counted =
        fit ?? (clickedAnchor == null ? null : clicked.at?.fit) ?? const {};
    double fits(String key) => switch (counted[key]) {
      final was? when key == anchor?.key => math.min(was, sizes[key]!.height),
      final was? => was,
      null => sizes[key]!.height,
    };
    final settled = _settled(sizes, foot, size.width, fits, anchor?.key);
    final (:laid, :rows, :told, :atOnce, :order) = switch (anchor) {
      final anchor? => _anchored(sizes, foot, size.width, settled, anchor),
      null => (
        laid: settled.laid,
        rows: settled.rows,
        told: settled.told,
        atOnce: const <String>{},
        order: const <String>[],
      ),
    };
    // Each where it goes, or on its way there from where it stood as what
    // the rule goes by changed, but one folding away, which keeps its top,
    // and one folding toward the pointer with those following it in, which
    // go with it as it shrinks.
    final glide = moving.isCompleted
        ? null
        : Motion.curve.transform(moving.value);
    final tops = {
      for (final MapEntry(:key, value: rect) in laid.entries)
        key: switch (movedFrom[key]) {
          final from?
              when glide != null &&
                  !held.containsKey(key) &&
                  !atOnce.contains(key) =>
            lerpDouble(from, rect.top, glide)!,
          _ => rect.top,
        },
    };
    // On their way, the parts of the column stay clear of the card under
    // the pointer as it grows, each a gap from the next, as they stand
    // where they go.
    if (glide != null && anchor != null) {
      final at = order.indexOf(anchor.key);
      double topOf(String part) => tops[part] ?? rows[part]!.top;
      double tallOf(String part) => laid[part]?.height ?? rows[part]!.height;
      void place(String part, double top) {
        if (tops.containsKey(part)) tops[part] = top;
      }

      for (var i = at + 1; at >= 0 && i < order.length; i++) {
        final above = order[i - 1];
        place(
          order[i],
          math.max(topOf(order[i]), topOf(above) + tallOf(above) + _gap),
        );
      }
      for (var i = at - 1; i >= 0; i--) {
        final part = order[i];
        place(
          part,
          math.min(topOf(part), topOf(order[i + 1]) - _gap - tallOf(part)),
        );
      }
    }
    final drawn = <String, Rect>{};
    for (final MapEntry(:key, value: rect) in laid.entries) {
      final at = Offset(rect.left, tops[key]!);
      positionChild(key, at);
      drawn[key] = at & rect.size;
    }
    clicked.laid(whole, laid[whole]?.height);
    clicked.at = switch (whole) {
      final key? when this.anchor == null && laid[key] != null => (
        key: key,
        laid: laid[key]!,
        level: _levelOf(key),
        keys: keys,
        fit: switch ((clickedAnchor, clicked.at)) {
          (_?, final at?) => at.fit,
          _ => {
            for (final MapEntry(:key, value: size) in sizes.entries)
              key: size.height,
          },
        },
      ),
      _ => null,
    };
    // Read as the line paints and as the piles' cards are cut, after this
    // layout.
    if (!mapEquals(drawn, cards.value)) cards.value = drawn;
    if (told != piles.value) piles.value = told;
    // The piles' rows too, for a fold's chain to read them as it reads the
    // cards.
    this.laid
      ..clear()
      ..addAll(laid)
      ..addAll(rows);
  }

  /// The card you clicked, [whole], anchored where it stood as the margin
  /// last laid it out, opened there, so that it grows down from its top, as
  /// one opened under the pointer does: while its element stands where it
  /// stood and the cards are the same, in the same order; none else, as
  /// once the page scrolled, when it follows its element ([_Clicked]).
  _Anchor? _clickedAnchor() {
    final key = whole;
    final stood = clicked.at;
    if (key == null || stood == null || stood.key != key) return null;
    if (stood.level != _levelOf(key) || !listEquals(stood.keys, keys)) {
      return null;
    }
    final top = stood.laid.top;
    return (
      key: key,
      top: top,
      tall: stood.laid.height,
      pointer: top,
      opened: top,
    );
  }

  /// Where [key]'s element stands down the margin; null for one the page
  /// doesn't show, or not found.
  double? _levelOf(String key) =>
      pinned.contains(key) ? null : elementOf(key)?.top;

  /// The cards in their order and their piles, each as near its element as
  /// it can be, with none anchored: the places the rule gives them
  /// (margin/p1 A). The cards beside their elements stand at them; those
  /// with no place beside the page take the room they leave, the top's one
  /// under another from the top, down to the first card beside its element,
  /// the foot's one over another up from the foot, and a pile forms only of
  /// those that don't fit, its cards nearest the view showing. With no card
  /// beside its element, each pile takes up to half the margin, and one that
  /// needs less leaves the rest to the other. Every place goes by the
  /// heights [fit] gives, those the cards stood at as one was anchored, so
  /// that a peek moves no card into a pile or out of one, and no place; and
  /// the card [anchored] under the pointer, as it folds from taller than
  /// the margin, stays out of the piles, as the one open whole does.
  ({
    Map<String, Rect> laid,
    Map<String, Rect> rows,
    _Piles told,
    List<String> topShown,
    List<String> footShown,
  })
  _settled(
    Map<String, Size> sizes,
    double foot,
    double width,
    double Function(String key) fit,
    String? anchored,
  ) {
    final kept = {?whole, if (sizes.containsKey(_composerKey)) _composerKey};
    final stays = {...kept, ?anchored};
    final atTop = <(double, int, String)>[];
    final atFoot = <(double, int, String)>[];
    // Those between the piles stand in their elements' order, each at the
    // top it would take alone, which keeps one that must rise to fit, as a
    // long thread open by the foot, in that order too (rule 1).
    final level = <(double, int, String)>[];
    final levels = <String, double>{};
    // Where the one you write in stands in that order: those after it pile
    // under it even once their elements scrolled above the margin, and
    // those before it over it even once theirs went below (rule 9).
    (double, int, String)? keptAt;
    for (final (index, key) in keys.indexed) {
      if (!kept.contains(key) || !sizes.containsKey(key)) continue;
      if (held.containsKey(key)) continue;
      final top = key == _composerKey
          ? composerTop ?? _top
          : pinned.contains(key)
          ? null
          : elementOf(key)?.top;
      if (top != null) keptAt = (top, index, key);
      break;
    }
    bool afterKept((double, int, String) place) =>
        keptAt != null && _byPlace(place, keptAt) > 0;
    for (final (index, key) in keys.indexed) {
      if (!sizes.containsKey(key) || held.containsKey(key)) continue;
      if (key == _composerKey) {
        // Where you write stays in sight, at the top or the foot.
        final top = composerTop ?? _top;
        level.add((top, index, key));
        levels[key] = clampDouble(top, _top, foot - fit(key));
        continue;
      }
      final element = pinned.contains(key) ? null : elementOf(key);
      if (element == null) {
        // On a state the page doesn't show, or not found: farthest up.
        atTop.add((double.negativeInfinity, index, key));
      } else if (kept.contains(key)) {
        level.add((element.top, index, key));
        levels[key] = clampDouble(
          element.top,
          _top,
          math.max(_top, foot - fit(key)),
        );
      } else if (element.bottom <= _top) {
        final place = (element.top, index, key);
        (afterKept(place) ? atFoot : atTop).add(place);
      } else if (element.top >= foot) {
        final place = (element.top, index, key);
        (keptAt == null || afterKept(place) ? atFoot : atTop).add(place);
      } else {
        // Level with its element, under the head while it still shows there.
        level.add((element.top, index, key));
        levels[key] = math.max(element.top, _top);
      }
    }
    atTop.sort(_byPlace);
    atFoot.sort(_byPlace);
    level.sort(_byPlace);
    // The top's from the nearest to the farthest; the foot's from the
    // nearest to the farthest.
    var topNearest = [for (final (_, _, key) in atTop.reversed) key];
    var levelOnes = [for (final (_, _, key) in level) key];
    var footNearest = [for (final (_, _, key) in atFoot) key];

    // Where the cards beside their elements stand between [floor] and
    // [ceiling]: each at its place, pushed down past the one above, then up
    // from the ceiling where there's no room below.
    Map<String, double> between(double floor, double ceiling) {
      final tops = <String, double>{};
      var below = floor;
      for (final key in levelOnes) {
        final top = math.max(levels[key]!, below);
        tops[key] = top;
        below = top + fit(key) + _gap;
      }
      var above = ceiling;
      for (final key in levelOnes.reversed) {
        final top = math.min(tops[key]!, above - fit(key));
        tops[key] = top;
        above = top - _gap;
      }
      return tops;
    }

    late _PileMeasure topMeasure;
    late _PileMeasure footMeasure;
    late Map<String, double> tops;
    var floor = _top;
    var fits = true;
    while (true) {
      // The room the cards beside their elements leave each pile.
      final double topRoom;
      final double footRoom;
      if (levelOnes.isEmpty) {
        final both = topNearest.isNotEmpty && footNearest.isNotEmpty;
        final room = foot - _top - (both ? _gap : 0);
        final half = room / 2;
        final topNeeds = _heightOf(topNearest, fit);
        final footNeeds = _heightOf(footNearest, fit);
        (topRoom, footRoom) = topNeeds <= half
            ? (topNeeds, room - topNeeds)
            : footNeeds <= half
            ? (room - footNeeds, footNeeds)
            : (half, half);
      } else {
        final stand = between(_top, foot);
        final last = levelOnes.last;
        topRoom = stand[levelOnes.first]! - _gap - _top;
        footRoom = foot - stand[last]! - fit(last) - _gap;
      }
      topMeasure = _measure(topNearest, topPile, topRoom, fit);
      footMeasure = _measure(footNearest, footPile, footRoom, fit);
      floor = topNearest.isEmpty ? _top : _top + _taken(topMeasure) + _gap;
      final ceiling = footNearest.isEmpty
          ? foot
          : foot - _taken(footMeasure) - _gap;
      tops = between(floor, ceiling);
      // The lowest that still can't stand there goes into the foot's pile,
      // and, once none below what can't go into a pile's hidden part can,
      // the farthest above it into the top's.
      fits = levelOnes.isEmpty || tops[levelOnes.first]! >= floor - .5;
      if (fits) break;
      final firstKept = levelOnes.indexWhere(stays.contains);
      final going = levelOnes
          .skip(math.max(0, firstKept))
          .where((key) => !stays.contains(key))
          .lastOrNull;
      if (going != null) {
        levelOnes = [
          for (final key in levelOnes)
            if (key != going) key,
        ];
        footNearest = [going, ...footNearest];
        continue;
      }
      if (firstKept <= 0) break;
      final rising = levelOnes.first;
      levelOnes = levelOnes.sublist(1);
      topNearest = [rising, ...topNearest];
    }
    // What can't go into a pile's hidden part, when it can't stand between
    // the piles, stands in the margin as it would with none, and the piles
    // past it, so that nothing is drawn over it: the top's above it, the
    // foot's below it.
    var topFrom = _top;
    var footFrom = foot - _taken(footMeasure);
    if (!fits && levelOnes.isNotEmpty) {
      tops = between(_top, foot);
      for (final key in levelOnes) {
        tops[key] = math.max(_top, tops[key]!);
      }
      final first = tops[levelOnes.first]!;
      final last = tops[levelOnes.last]! + fit(levelOnes.last);
      topFrom = math.min(_top, first - _gap - _taken(topMeasure));
      footFrom = math.max(footFrom, last + _gap);
    }
    final laid = <String, Rect>{};
    final rows = <String, Rect>{};
    final topRoom = topNearest.isEmpty
        ? null
        : _layTop(
            topNearest,
            topMeasure,
            topFrom,
            width,
            sizes,
            laid,
            rows,
            fit,
          );
    for (final key in levelOnes) {
      final top = fits ? math.max(tops[key]!, floor) : tops[key]!;
      laid[key] = Offset(_side, top) & sizes[key]!;
    }
    final footRoom = footNearest.isEmpty
        ? null
        : _layFoot(
            footNearest,
            footMeasure,
            footFrom,
            width,
            sizes,
            laid,
            rows,
            fit,
          );
    _layHeld(sizes, laid);
    return (
      laid: laid,
      rows: rows,
      told: _Piles(
        top: topRoom,
        foot: footRoom,
        inTop: topNearest,
        inFoot: footNearest,
      ),
      topShown: topNearest.isEmpty ? const [] : topMeasure.shown,
      footShown: footNearest.isEmpty ? const [] : footMeasure.shown,
    );
  }

  /// The cards with one [anchor]ed where it stands (patches/c6, rules 1 to
  /// 3), from the places the rule gives them, [settled]: one column top
  /// down, each card that shows a part of it, a pile's too, and each pile's
  /// rows (margin/p1 A). The anchored card stays where it was anchored: as
  /// it grows, it grows first toward the place the rule gives it, until it
  /// covers that place, then toward the margin's centre with what's left,
  /// shared up and down as the pointer stood down the margin, mostly up
  /// near its foot and mostly down near its head, never past the margin's
  /// foot unless it stood past it, and never so far up that the parts over
  /// it, packed, would pass the margin's top under the tabs, unless it
  /// can't stand whole under them: then it stands over the margin's foot,
  /// never above its top, and pushes them past it, where the head's foot,
  /// [MarginCards.headFoot], cuts them (threads/p9 B); as it shrinks, it
  /// folds to its top. The others go as near their places as it lets
  /// them: those after it no higher than one gap under it, those before it
  /// no lower than one gap over it, so that nothing is drawn over another.
  ///
  /// But for the card [folding] toward the pointer, the one it left as it
  /// peeked (L170): it keeps its edge nearest the pointer, its top or its
  /// foot, and the parts past its other edge that stood against it, each
  /// within a gap of the next, follow it in, one gap apart, so that it
  /// leaves no gap and none is left far away; they go with it at once,
  /// [atOnce], as it shrinks. The first that stood further off, and every
  /// part past it, stays where it stands, so that none jumps (L268). A
  /// pile's cards out of sight stand past its shown ones, as far as the
  /// shown card at their end moved; its room is between its rows, as they
  /// stand. [order] is the column's, by the parts' keys.
  ({
    Map<String, Rect> laid,
    Map<String, Rect> rows,
    _Piles told,
    Set<String> atOnce,
    List<String> order,
  })
  _anchored(
    Map<String, Size> sizes,
    double foot,
    double width,
    ({
      Map<String, Rect> laid,
      Map<String, Rect> rows,
      _Piles told,
      List<String> topShown,
      List<String> footShown,
    })
    settled,
    _Anchor anchor,
  ) {
    final key = anchor.key;
    final (laid: places, rows: rowsAt, told: piled, :topShown, :footShown) =
        settled;
    final unmoved = (
      laid: places,
      rows: rowsAt,
      told: piled,
      atOnce: const <String>{},
      order: const <String>[],
    );
    if (!sizes.containsKey(key) || held.containsKey(key)) return unmoved;
    double tall(String part) => sizes[part]?.height ?? _moreRow;
    final inPiles = {...piled.inTop, ...piled.inFoot};

    // The column: each part's key, its place and how tall it is.
    final between = [
      for (final (index, each) in keys.indexed)
        if (sizes.containsKey(each) &&
            !held.containsKey(each) &&
            !inPiles.contains(each))
          if (places[each] case final place?) (place.top, index, each),
    ]..sort(_byPlace);
    final order = [
      if (rowsAt.containsKey(_topFar)) _topFar,
      ...topShown.reversed,
      if (rowsAt.containsKey(_topNear)) _topNear,
      for (final (_, _, each) in between) each,
      if (rowsAt.containsKey(_footNear)) _footNear,
      ...footShown,
      if (rowsAt.containsKey(_footFar)) _footFar,
    ];
    final column = [
      for (final part in order)
        (key: part, top: (places[part] ?? rowsAt[part])!.top, tall: tall(part)),
    ];
    final under = order.indexOf(key);
    if (under < 0) return unmoved;

    final itsTall = tall(key);
    final share = foot > _top
        ? clampDouble((anchor.pointer - _top) / (foot - _top), 0, 1)
        : 0.0;
    final grown = math.max(0.0, itsTall - anchor.tall);
    final end = math.max(foot, anchor.top + anchor.tall);
    // As high as the parts over it let it, packed under the margin's top,
    // while it stands whole there; else as high as it must to stand whole
    // over the margin's foot, never above its top, pushing them past it,
    // where the head's foot cuts them (threads/p9 B).
    var packed = _top;
    for (var i = 0; i < under; i++) {
      packed += column[i].tall + _gap;
    }
    packed = math.min(packed, math.max(_top, end - itsTall));
    // Its growth goes first toward the place the rule gives it, the one a
    // fold before left it off, until it covers it, then around the pointer
    // (threads.md, *Beside a page*: rests never drift the cards).
    final off = anchor.top - column[under].top;
    final toward = off > 0 ? math.min(grown, off) : 0.0;
    final away = off < 0 ? math.min(grown, -off) : 0.0;
    final up = toward + (grown - toward - away) * share;
    final itsTop = math.max(
      math.min(packed, anchor.top),
      math.min(
        anchor.opened ?? anchor.top - up,
        math.max(packed, end - itsTall),
      ),
    );
    // The card folding toward the pointer: where it stands in the column,
    // and the edge it keeps.
    final folding = this.folding;
    final folds = folding == null ? -1 : order.indexOf(folding.key);
    final toTop = folding?.toTop ?? true;
    final edge = folding?.edge ?? 0;
    // Those that follow it in, past its other edge: the chain that stood
    // against it as the peek's push left them, each part within a gap of
    // the next. The first that stood further off stays where it stands,
    // and so does every part past it (L170: no card jumps).
    final stood = folding?.stood ?? const <String, Rect>{};
    bool against(int above, int below) {
      final foot = stood[column[above].key]?.bottom;
      final top = stood[column[below].key]?.top;
      return foot != null && top != null && top - foot <= _gap + .5;
    }

    final chain = <int>{};
    if (folds >= 0) {
      if (toTop) {
        for (var i = folds + 1; i < column.length; i++) {
          if (!against(i - 1, i)) break;
          chain.add(i);
        }
      } else {
        for (var i = folds - 1; i >= 0; i--) {
          if (!against(i, i + 1)) break;
          chain.add(i);
        }
      }
    }
    bool follows(int i) => chain.contains(i);
    final tops = List<double>.filled(column.length, 0);
    double below(int i) {
      final pushed = tops[i - 1] + column[i - 1].tall + _gap;
      if (i == folds) {
        return math.max(toTop ? edge : edge - column[i].tall, pushed);
      }
      return follows(i) ? pushed : math.max(column[i].top, pushed);
    }

    double above(int i) {
      final pushed = tops[i + 1] - _gap - column[i].tall;
      if (i == folds) {
        return math.min(toTop ? edge : edge - column[i].tall, pushed);
      }
      return follows(i) ? pushed : math.min(column[i].top, pushed);
    }

    // The card left under a pointer that went between the cards stays
    // anchored, folding toward it all the same.
    tops[under] = under == folds ? (toTop ? edge : edge - itsTall) : itsTop;
    double kept(int i) => toTop ? edge : edge - column[i].tall;
    if (folds > under) {
      // Below the card under the pointer: those between them go toward
      // their places, but no lower than the edge it keeps lets them, and
      // it keeps that edge unless the card under the pointer reaches it.
      for (var i = under + 1; i < folds; i++) {
        tops[i] = below(i);
      }
      tops[folds] = math.max(
        kept(folds),
        tops[under] + column[under].tall + _gap,
      );
      for (var i = folds - 1; i > under; i--) {
        tops[i] = math.min(tops[i], tops[i + 1] - _gap - column[i].tall);
      }
      for (var i = under + 1; i < column.length; i++) {
        tops[i] = i <= folds
            ? math.max(tops[i], tops[i - 1] + column[i - 1].tall + _gap)
            : below(i);
      }
      for (var i = under - 1; i >= 0; i--) {
        tops[i] = above(i);
      }
    } else if (folds >= 0 && folds < under) {
      // Above it, as below, the other way.
      for (var i = under - 1; i > folds; i--) {
        tops[i] = above(i);
      }
      tops[folds] = math.min(
        kept(folds),
        tops[under] - _gap - column[folds].tall,
      );
      for (var i = folds + 1; i < under; i++) {
        tops[i] = math.max(tops[i], tops[i - 1] + column[i - 1].tall + _gap);
      }
      for (var i = under - 1; i >= 0; i--) {
        tops[i] = i >= folds
            ? math.min(tops[i], tops[i + 1] - _gap - column[i].tall)
            : above(i);
      }
      for (var i = under + 1; i < column.length; i++) {
        tops[i] = below(i);
      }
    } else {
      for (var i = under + 1; i < column.length; i++) {
        tops[i] = below(i);
      }
      for (var i = under - 1; i >= 0; i--) {
        tops[i] = above(i);
      }
    }
    // It, those following it, and those between it and the card under the
    // pointer, held to it, go at once.
    bool heldToIt(int i) =>
        folds >= 0 && i > math.min(folds, under) && i < math.max(folds, under);
    final atOnce = <String>{
      for (final (i, part) in column.indexed)
        if (i == folds || follows(i) || heldToIt(i)) part.key,
    };

    final laid = <String, Rect>{};
    final rows = <String, Rect>{};
    for (final (i, part) in column.indexed) {
      if (rowsAt.containsKey(part.key)) {
        rows[part.key] = Rect.fromLTWH(0, tops[i], width, _moreRow);
      } else {
        laid[part.key] = Offset(_side, tops[i]) & sizes[part.key]!;
      }
    }
    // A pile's cards out of sight stand past its shown ones, as far as the
    // shown card at their end moved.
    for (final (nearest, shown) in [
      (piled.inTop, topShown),
      (piled.inFoot, footShown),
    ]) {
      if (shown.isEmpty) continue;
      final first = nearest.indexOf(shown.first);
      for (final (i, each) in nearest.indexed) {
        if (laid.containsKey(each) || !places.containsKey(each)) continue;
        final end = i < first ? shown.first : shown.last;
        final by = laid[end]!.top - places[end]!.top;
        laid[each] = places[each]!.shift(Offset(0, by));
      }
    }
    _layHeld(sizes, laid);
    // Each pile's room between its rows, as they stand.
    _PileRoom? roomOf(_PileRoom? room, String far, String near, bool atTop) {
      if (room == null) return null;
      final farRow = rows[far];
      final nearRow = rows[near];
      if (farRow == null || nearRow == null) return room;
      return (
        area: atTop
            ? Rect.fromLTRB(0, farRow.bottom, width, nearRow.top)
            : Rect.fromLTRB(0, nearRow.bottom, width, farRow.top),
        most: room.most,
        far: farRow,
        near: nearRow,
      );
    }

    return (
      laid: laid,
      rows: rows,
      told: _Piles(
        top: roomOf(piled.top, _topFar, _topNear, true),
        foot: roomOf(piled.foot, _footFar, _footNear, false),
        inTop: piled.inTop,
        inFoot: piled.inFoot,
      ),
      atOnce: atOnce,
      order: order,
    );
  }

  /// The keys of the piles' rows among the column's parts: the top's at its
  /// far end and its near one, the foot's at its near end and its far one.
  static const _topFar = '\u0000top far';
  static const _topNear = '\u0000top near';
  static const _footNear = '\u0000foot near';
  static const _footFar = '\u0000foot far';

  /// The top's pile, [nearest] first, laid from [from]: its row at its far
  /// end, then its room, its nearest shown card's foot at the room's foot,
  /// the farther ones up the margin as the pile steps, then its row at its
  /// near end; its rows in [rows], while it can't show every card whole.
  /// Each card takes the room [room] gives it, at the top of that room.
  _PileRoom _layTop(
    List<String> nearest,
    _PileMeasure measure,
    double from,
    double width,
    Map<String, Size> sizes,
    Map<String, Rect> laid,
    Map<String, Rect> rows,
    double Function(String key) room,
  ) {
    final row = measure.rows ? _moreRow : 0.0;
    final areaTop = from + row;
    final areaFoot = areaTop + measure.room;
    final down = _column(nearest, room);
    final step = math.min(topPile.at.value, measure.most.toDouble());
    final offset = _offsetAt(down, nearest, step);
    for (final key in nearest) {
      final top = areaFoot - (down[key]! - offset) - room(key);
      laid[key] = Offset(_side, top) & sizes[key]!;
    }
    final far = measure.rows ? Rect.fromLTWH(0, from, width, row) : null;
    final near = measure.rows ? Rect.fromLTWH(0, areaFoot, width, row) : null;
    if (far != null && near != null) {
      rows[_topFar] = far;
      rows[_topNear] = near;
    }
    return (
      area: Rect.fromLTRB(0, areaTop, width, areaFoot),
      most: measure.most,
      far: far,
      near: near,
    );
  }

  /// The foot's pile, [nearest] first, laid from [from]: its row at its near
  /// end, then its room, its nearest shown card at the room's top, the
  /// farther ones down the margin as the pile steps, then its row at its
  /// far end; its rows in [rows], while it can't show every card whole.
  /// Each card takes the room [room] gives it, at the top of that room.
  _PileRoom _layFoot(
    List<String> nearest,
    _PileMeasure measure,
    double from,
    double width,
    Map<String, Size> sizes,
    Map<String, Rect> laid,
    Map<String, Rect> rows,
    double Function(String key) room,
  ) {
    final row = measure.rows ? _moreRow : 0.0;
    final areaTop = from + row;
    final areaFoot = areaTop + measure.room;
    final down = _column(nearest, room);
    final step = math.min(footPile.at.value, measure.most.toDouble());
    final offset = _offsetAt(down, nearest, step);
    for (final key in nearest) {
      laid[key] = Offset(_side, areaTop + down[key]! - offset) & sizes[key]!;
    }
    final near = measure.rows ? Rect.fromLTWH(0, from, width, row) : null;
    final far = measure.rows ? Rect.fromLTWH(0, areaFoot, width, row) : null;
    if (far != null && near != null) {
      rows[_footNear] = near;
      rows[_footFar] = far;
    }
    return (
      area: Rect.fromLTRB(0, areaTop, width, areaFoot),
      most: measure.most,
      far: far,
      near: near,
    );
  }

  /// A card that folds away holds the top it stood at.
  void _layHeld(Map<String, Size> sizes, Map<String, Rect> laid) {
    for (final MapEntry(:key, value: top) in held.entries) {
      if (!sizes.containsKey(key)) continue;
      laid[key] = Offset(_side, top) & sizes[key]!;
    }
  }

  /// How tall [nearest] stand one under another, as [fit] has them.
  static double _heightOf(
    List<String> nearest,
    double Function(String key) fit,
  ) => nearest.isEmpty
      ? 0
      : nearest.fold(0.0, (sum, key) => sum + fit(key)) +
            _gap * (nearest.length - 1);

  /// How much of the margin a pile takes: its rows and its room.
  static double _taken(_PileMeasure measure) =>
      (measure.rows ? 2 * _moreRow : 0) + measure.room;

  /// Where a pile of [nearest] stands in the [room] the other cards leave
  /// it, stepped as [pile] is: whole, with no rows, where it fits, or where
  /// its cards whole take no more than its rows and its room would, as one
  /// card alone does; else its two rows and a window of as many cards as
  /// the rest holds whole wherever it stands, at least one, from its step
  /// on, counted as [fit] has them. The window holds as many at every step,
  /// in a room as tall as its tallest, so that a step brings one card in
  /// and pushes one out, whatever their heights, and moves nothing past the
  /// pile (page 89, rule 7).
  static _PileMeasure _measure(
    List<String> nearest,
    _PileStep pile,
    double room,
    double Function(String key) fit,
  ) {
    final whole = _heightOf(nearest, fit);
    final inside = room - 2 * _moreRow;
    var holds = 1;
    while (holds < nearest.length &&
        _tallestOf(nearest, holds + 1, fit) <= inside + .5) {
      holds++;
    }
    final tallest = _tallestOf(nearest, holds, fit);
    if (whole <= math.max(room, 2 * _moreRow + tallest) + .5) {
      return (rows: false, most: 0, shown: nearest, room: whole);
    }
    final most = nearest.length - holds;
    final step = math.min(pile.to, most);
    return (
      rows: true,
      most: most,
      shown: nearest.sublist(step, step + holds),
      room: tallest,
    );
  }

  /// How tall the tallest run of [count] of [nearestFirst], one under
  /// another, stands, as [fit] has them.
  static double _tallestOf(
    List<String> nearestFirst,
    int count,
    double Function(String key) fit,
  ) {
    var tallest = 0.0;
    for (var from = 0; from + count <= nearestFirst.length; from++) {
      tallest = math.max(
        tallest,
        _heightOf(nearestFirst.sublist(from, from + count), fit),
      );
    }
    return tallest;
  }

  /// How far down each card stands in its pile's column, from its nearest
  /// card, which stands at the column's start.
  static Map<String, double> _column(
    List<String> nearestFirst,
    double Function(String key) tall,
  ) {
    final down = <String, double>{};
    var at = 0.0;
    for (final key in nearestFirst) {
      down[key] = at;
      at += tall(key) + _gap;
    }
    return down;
  }

  /// The column's offset for a step, gliding between whole steps.
  static double _offsetAt(
    Map<String, double> down,
    List<String> nearestFirst,
    double step,
  ) {
    if (nearestFirst.isEmpty) return 0;
    double whole(int at) =>
        down[nearestFirst[at.clamp(0, nearestFirst.length - 1)]]!;
    final below = step.floor();
    return whole(below) + (whole(below + 1) - whole(below)) * (step - below);
  }

  /// By where each stands, then by its place among the cards.
  static int _byPlace((double, int, String) a, (double, int, String) b) {
    final byLevel = a.$1.compareTo(b.$1);
    return byLevel != 0 ? byLevel : a.$2.compareTo(b.$2);
  }

  @override
  bool shouldRelayout(_MarginLayout oldDelegate) =>
      oldDelegate.top != top ||
      oldDelegate.levels != levels ||
      !listEquals(oldDelegate.keys, keys) ||
      !setEquals(oldDelegate.pinned, pinned) ||
      oldDelegate.composerTop != composerTop ||
      !mapEquals(oldDelegate.held, held) ||
      oldDelegate.cards != cards ||
      oldDelegate.topPile != topPile ||
      oldDelegate.footPile != footPile ||
      oldDelegate.piles != piles ||
      oldDelegate.whole != whole ||
      oldDelegate.anchor != anchor ||
      oldDelegate.folding != folding ||
      !identical(oldDelegate.fit, fit) ||
      oldDelegate.moving != moving ||
      !identical(oldDelegate.movedFrom, movedFrom);
}
