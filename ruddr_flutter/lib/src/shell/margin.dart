import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart' show SchedulerBinding, SchedulerPhase;
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';

import '../model/chat.dart';
import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/fold.dart';
import '../widgets/glyph.dart';
import '../widgets/avatar.dart';
import '../widgets/beam.dart';
import '../widgets/state_fade.dart';
import '../widgets/touch_target.dart';
import '../widgets/unread_dot.dart';
import '../widgets/wheel_glide.dart';
import '../widgets/whole_pixels.dart';
import 'decision_view.dart' show BackButtonGhost;
import 'time.dart';
import '../widgets/unselected.dart';

// A margin of cards (design page 9's `.margin`, design page 11's lane B;
// L57, L113, L116): a page's threads and questions beside it, and a chat's
// threads in its panel, one margin with one rule (AGENTS.md, Code; the
// owner, 2026-11-12: "They must share the same core and be reused, not
// reimplemented"). Each card stands level with what it's about, pushed
// down past the one above; those that don't fit stand in a pile at the
// margin's top or foot. While the pointer is in the margin, the card under
// it never moves (threads/p9 B; A110): a card it rests on for 150 ms opens
// whole where it stands, the cards below sliding down and, once it meets
// the margin's foot, those above sliding up; the card it leaves folds
// toward its edge nearest the pointer, the cards past its other edge
// following it in, so that none is left far away and none jumps (L170);
// and only once the pointer leaves do the cards settle into their order
// and their piles.

/// How far in from a margin's sides its cards stand (page 9's `.card`), and
/// apart.
const marginSide = 14.0;
const marginGap = 8.0;

/// What a margin's new card is known by among its cards, and its foot.
const _composerKey = 'composer';
const _footKey = 'foot';

/// One card of a [MarginCards]: what it is known by, how it builds, given
/// whether the pointer rests on it, and whether resting on it opens it, as
/// a thread's or a question's does. One that doesn't, such as a card folding
/// away or a group's head, is wrapped as the others are, so that one turning
/// from one to the other keeps what it holds.
@immutable
class MarginCard {
  const MarginCard(this.key, this.build, {this.rests = true});

  final String key;
  final Widget Function(bool resting) build;
  final bool rests;
}

/// A margin's cards (design page 9, *At rest*; design page 14, v9's step 3
/// and v10's rule 3; A78; design page 11's lane B): [cards], in their order,
/// each level with its element where [elementOf] says, pushed down past the
/// one above rather than over it, and up from the foot's pile where there's
/// no room below, those [pinned] and those whose element isn't found at the
/// margin's top, [top] down; a pile at the top and at the foot, each showing
/// the whole cards a third of the margin holds, a notch or a click on its
/// row stepping it a card; and a new card, [composer], at its top. While
/// the pointer is in the margin, its cards hold where they stand, and the
/// one under it never moves (threads/p9 B; A110): resting on a card that
/// [MarginCard.rests] for [Motion.cardRest] opens it, as its builder says,
/// raised over the others, where it stands, the cards below sliding down
/// and, once it meets the margin's foot, those above sliding up; the one
/// the pointer leaves folds toward its edge nearest the pointer, and the
/// one a click on its head folds ([foldCard]) to its top, the cards past
/// the other edge following it in, so that it leaves no gap (L170); a card
/// that grows pushes those beside it at once, so that none is drawn over
/// another. Once the pointer leaves, they glide into their order and their
/// piles.
/// The card [whole] and the one you write in never go into a pile's hidden
/// part; those [held], folding away, keep the top they stood at. [rects]
/// tells where each card went, as the margin last laid them out, and
/// [resting] the card the pointer rests on, by its key, null for none. A
/// click on the margin around them calls [onTapAround]; with no card, it
/// shows [empty]; and [foot], given half its height, stands at its foot,
/// the cards and their piles above it, so that it covers none (L127).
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
    this.foot,
    this.resting,
  });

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
  final Widget Function(double maxHeight)? foot;
  final ValueNotifier<String?>? resting;

  /// Folds the card [context] stands in, as a click on its head does
  /// (threads.md, *A thread opens whole in its card*; L170): resting on it
  /// no longer opens it, nor will until the pointer leaves it, and it folds
  /// to its top, where the pointer is, the cards below following its foot
  /// up as it shrinks, so that the next is right under it.
  static void foldCard(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_CardFold>()?.fold();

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

/// A margin card's head that a click folds its card by (threads.md, *A
/// thread opens whole in its card*; L170): a click on [child] outside the
/// parts that take their own ([OwnClick]), as a title that renames and its
/// icons, calls [onFold], and a pointer down there [onDown] first, before
/// the card hears it. With no [onFold], a click on it does nothing of its
/// own.
class FoldingHead extends HookWidget {
  const FoldingHead({
    super.key,
    required this.onFold,
    required this.onDown,
    required this.child,
  });

  final VoidCallback? onFold;
  final VoidCallback onDown;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // Whether the pointer went down on a part with its own clicks, as the
    // part tells first, and whether the last one did.
    final own = useRef(false);
    final ownDown = useRef(false);
    final onFold = this.onFold;
    // The same wrapping with no [onFold], so that what [child] holds stays.
    return _OwnClicks(
      mark: () => own.value = true,
      child: Listener(
        onPointerDown: (_) {
          ownDown.value = own.value;
          own.value = false;
          if (onFold != null && !ownDown.value) onDown();
        },
        child: MouseRegion(
          cursor: onFold == null ? MouseCursor.defer : SystemMouseCursors.click,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onFold == null
                ? null
                : () {
                    if (!ownDown.value) onFold();
                  },
            child: child,
          ),
        ),
      ),
    );
  }
}

/// A part of a [FoldingHead] that takes its own clicks, [child]: a click
/// on it never folds the card.
class OwnClick extends StatelessWidget {
  const OwnClick({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (_) =>
        context.getInheritedWidgetOfExactType<_OwnClicks>()?.mark(),
    child: child,
  );
}

/// What a [FoldingHead]'s parts with their own clicks tell it by.
class _OwnClicks extends InheritedWidget {
  const _OwnClicks({required this.mark, required super.child});

  final VoidCallback mark;

  @override
  bool updateShouldNotify(_OwnClicks oldWidget) => false;
}

class _MarginCardsState extends State<MarginCards>
    with TickerProviderStateMixin {
  /// How far each pile has stepped from the cards nearest the view, a
  /// card a notch over it, gliding there over Motion.short as the thread's
  /// wheel does (chat.md, *Fixes you asked for*, 2); and where the piles
  /// stand and which cards they hold, as the margin last laid them out
  /// (L113).
  late final _topPile = _PileStep(this);
  late final _footPile = _PileStep(this);
  final _piles = ValueNotifier<_Piles>(const _Piles());

  /// The glide of the cards to their new places once their order changes,
  /// as a thread's card that settles goes to Settled, at Motion.medium,
  /// from the tops they stood at as it began (motion.md, *The rule*).
  late final _moving = AnimationController(vsync: this, value: 1);
  Map<String, double> _movedFrom = const {};

  /// What the cards hold to while the pointer is in the margin, and
  /// whether it is (threads/p9 B; A110): there, a change of their order
  /// waits for it to leave, and they glide into it then.
  final _hold = _Hold();
  var _holding = false;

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
    if (_holding) return;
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
    if (listEquals(was, staying)) return;
    // Those that stay glide from where they stood; those that come stand
    // in their places at once.
    final stood = oldWidget.rects.value;
    _movedFrom = {
      for (final key in staying)
        if (stood[key] case final rect?) key: rect.top,
    };
    unawaited(_moving.forward(from: 0));
  }

  /// The pointer comes into the margin, or moves in it: the cards hold
  /// where they stand, a glide stopping where it is.
  void _pointerIn(PointerEvent event) {
    _hold.pointer = event.localPosition;
    if (_holding) return;
    _hold.folding = null;
    _moving.stop();
    setState(() => _holding = true);
  }

  /// The pointer leaves the margin: the cards glide from where they held
  /// into their order and their piles.
  void _pointerOut(PointerExitEvent event) {
    _hold
      ..pointer = null
      ..fit = null
      ..rooms = {}
      ..folding = null;
    _kept = null;
    if (!_holding) return;
    setState(() {
      _holding = false;
      _movedFrom = {
        for (final MapEntry(:key, value: rect) in widget.rects.value.entries)
          key: rect.top,
      };
    });
    unawaited(_moving.forward(from: 0));
  }

  @override
  void dispose() {
    _rest?.cancel();
    _moving.dispose();
    _topPile.dispose();
    _footPile.dispose();
    _piles.dispose();
    super.dispose();
  }

  /// A notch over a pile steps it a card, farther from the view as the
  /// wheel turns away from it (up over the top's, down over the foot's) and
  /// back as it turns toward it, before anything under it hears it: what
  /// is under the pointer, as a card's own scroll, hears it first, and once
  /// the pile can't step that way, it is the margin's own (L95). Over the
  /// card the pointer rests on, open, it steps its pile too: scrolling
  /// moves the pointer over the cards, and it rests on the card that comes
  /// under it (A110).
  void _wheel(PointerSignalEvent event) {
    if (event is! PointerScrollEvent || event.scrollDelta.dy == 0) return;
    final piles = _piles.value;
    final down = event.scrollDelta.dy > 0;
    bool over(_PileRoom room) =>
        room.area.contains(event.localPosition) ||
        (room.row?.contains(event.localPosition) ?? false);
    final (pile, most, away) = switch (piles) {
      _Piles(top: final top?) when over(top) => (_topPile, top.most, !down),
      _Piles(foot: final foot?) when over(foot) => (_footPile, foot.most, down),
      _ => (null, 0, false),
    };
    if (pile == null) return;
    final to = _stepOf(pile, most, away: away);
    if (to == null) return;
    GestureBinding.instance.pointerSignalResolver.register(event, (_) {
      if (mounted) pile.stepTo(to);
    });
  }

  /// The step [pile] takes a card [away] from the view or back toward it,
  /// [most] at the farthest; null when it can't go that way.
  int? _stepOf(_PileStep pile, int most, {required bool away}) {
    final at = math.min(pile.to, most);
    final to = (at + (away ? 1 : -1)).clamp(0, most);
    return to == at ? null : to;
  }

  /// A click on a pile's row steps it a card toward those it counts, as a
  /// notch does.
  void _stepAway(_PileStep pile, int most) {
    if (_stepOf(pile, most, away: true) case final to?) pile.stepTo(to);
  }

  /// The card the pointer is on, by its key, as its rest runs; the one it
  /// rests on, open; and the one drawn over the others: the last rested
  /// on, as it folds back too.
  String? _over;
  Timer? _rest;
  String? _resting;
  String? _raised;

  /// The card a click on its head folded, which the pointer's rest on it
  /// doesn't open again until the pointer leaves it (L170).
  String? _kept;

  /// The pointer comes onto [card]: once it has rested there
  /// [Motion.cardRest], the card opens, so that passing over cards opens
  /// none (threads/p9 B).
  void _onto(MarginCard card) {
    _rest?.cancel();
    _over = card.key;
    _rest = Timer(Motion.cardRest, () {
      if (!mounted || _over != card.key || _kept == card.key) return;
      setState(() {
        _resting = card.key;
        _raised = card.key;
      });
      widget.resting?.value = card.key;
    });
  }

  /// The pointer leaves [card], at [at] in its own points: its rest stops,
  /// and once open, it folds toward the edge nearest [at], those past its
  /// other edge following it in (L170).
  void _off(MarginCard card, Offset at) {
    if (_over == card.key) {
      _rest?.cancel();
      _over = null;
    }
    if (_kept == card.key) _kept = null;
    if (_resting != card.key) return;
    if (widget.rects.value[card.key] case final rect?) {
      _hold.folding = (
        key: card.key,
        toTop: at.dy <= rect.height - at.dy,
        foot: rect.bottom,
      );
    }
    setState(() => _resting = null);
    widget.resting?.value = null;
  }

  /// A click on [card]'s head folds it ([MarginCards.foldCard]): it stops
  /// resting, stays folded under the pointer until it leaves, and folds to
  /// its top, where the pointer is, the cards below following it up.
  void _fold(MarginCard card) {
    _rest?.cancel();
    _kept = card.key;
    if (widget.rects.value[card.key] case final rect?) {
      _hold.folding = (key: card.key, toTop: true, foot: rect.bottom);
    }
    if (_resting != card.key) return;
    setState(() => _resting = null);
    widget.resting?.value = null;
  }

  /// [card], cut to its pile's room while it stands in one, as the margin
  /// last laid it out: only whole cards show there, as the pile steps; and
  /// opening, when it [MarginCard.rests], while the pointer rests on it.
  /// Every card has the same wrapping, in a pile or not, resting or not, so
  /// that one coming into a pile or leaving it keeps what it holds, as the
  /// replies it marked as new.
  Widget _placed(MarginCard card) => ClipRect(
    clipper: _PileClip(card: card.key, cards: widget.rects, piles: _piles),
    child: MouseRegion(
      onEnter: card.rests ? (_) => _onto(card) : null,
      onExit: card.rests ? (event) => _off(card, event.localPosition) : null,
      child: _CardFold(
        fold: () => _fold(card),
        child: card.build(card.rests && _resting == card.key),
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
    final children = [
      for (final card in cards) LayoutId(id: card.key, child: _placed(card)),
      if (composer != null) LayoutId(id: _composerKey, child: composer.child),
    ];
    // The card rested on last is drawn over the others.
    final raised = children.indexWhere((child) => child.id == _raised);
    if (raised >= 0) children.add(children.removeAt(raised));
    return ClipRect(
      child: LayoutBuilder(
        builder: (context, room) => Listener(
          onPointerSignal: (event) {
            _hold.pointer = event.localPosition;
            _wheel(event);
          },
          onPointerDown: (event) => _hold.pointer = event.localPosition,
          onPointerMove: (event) => _hold.pointer = event.localPosition,
          // Over the margin's whole ground, as the click around its cards
          // is.
          child: MouseRegion(
            onEnter: _pointerIn,
            onHover: _pointerIn,
            onExit: _pointerOut,
            child: Stack(
              fit: StackFit.expand,
              children: [
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: widget.onTapAround,
                ),
                if (keys.isEmpty) ?widget.empty,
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
                    hold: _hold,
                    holding: _holding,
                  ),
                  children: [
                    ...children,
                    // Over the cards, as the margin lays them out above it.
                    if (widget.foot case final foot?)
                      LayoutId(id: _footKey, child: foot(room.maxHeight / 2)),
                  ],
                ),
                // Each pile's row at its far edge, where the margin laid it.
                _AfterLayout(
                  told: _piles,
                  builder: (context, piles) => Stack(
                    fit: StackFit.expand,
                    children: [
                      if (piles.top case (
                        :final row?,
                        :final more,
                        :final most,
                        area: _,
                      ))
                        Positioned.fromRect(
                          rect: row,
                          child: _PileMore(
                            count: more,
                            up: true,
                            onStep: () => _stepAway(_topPile, most),
                          ),
                        ),
                      if (piles.foot case (
                        :final row?,
                        :final more,
                        :final most,
                        area: _,
                      ))
                        Positioned.fromRect(
                          rect: row,
                          child: _PileMore(
                            count: more,
                            up: false,
                            onStep: () => _stepAway(_footPile, most),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Your words in a margin's card (design page 9's thread, design page 11's
/// `.nt-y`): as you wrote them, with no bubble, [children] one under
/// another.
class YourNote extends StatelessWidget {
  const YourNote({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => DefaultTextStyle.merge(
    style: TextStyle(fontSize: 13, height: 1.5, color: Palette.of(context).ink),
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
/// before it while [unread]. Its message's Copy stands after its name and
/// when, which [stamp], its frame's key, keys.
class AgentNote extends StatelessWidget {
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
  });

  final Chat? chat;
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
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final chat = this.chat;
    final head = Text(
      [
        name ?? chat?.memberName ?? 'coordinator',
        ?detail,
        stampLabel(at, now),
      ].join(' · '),
      style: TextStyle(fontSize: FontSizes.xs, color: palette.ink3),
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: chat == null
              ? const SizedBox.square(dimension: 16)
              : Avatar(
                  seed: chat.avatarSeed,
                  colors: AvatarPalettes.of(chat.palette),
                  size: 16,
                  ring: palette.page,
                ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,
            children: [
              switch (stamp) {
                final stamp? => KeyedSubtree(key: stamp, child: head),
                null => head,
              },
              DefaultTextStyle.merge(
                style: TextStyle(
                  fontSize: 13,
                  height: 1.5,
                  color: palette.ink2,
                ),
                child: UnreadLead(unread: unread, child: child),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// A margin card's [child] as it changes, folding or opening: the new
/// cross-fading in over the old, at the top, as the card glides to its new
/// height; at once under reduced motion, as an AnimatedSize given no time
/// lays itself out again as it lays out.
class CardShift extends StatelessWidget {
  const CardShift({super.key, required this.child});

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
        : AnimatedSize(
            duration: motion.medium,
            curve: Motion.curve,
            alignment: Alignment.topCenter,
            child: content,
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

/// A margin's foot while it has resolved threads (A78): Resolved and how
/// many, [count], as a list's foot has it ([ResolvedRow]), folded until a
/// click opens [cards] under it as the foot rises, scrolling past
/// [maxHeight].
class ResolvedFoot extends HookWidget {
  const ResolvedFoot({
    super.key,
    required this.count,
    required this.maxHeight,
    required this.cards,
  });

  final int count;
  final double maxHeight;
  final List<Widget> cards;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final open = useState(false);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.surface,
        border: PixelBorder.of(context, top: BorderSide(color: palette.line)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: ResolvedRow(
              count: count,
              open: open.value,
              onTap: () => open.value = !open.value,
            ),
          ),
          Fold(
            child: open.value
                ? ConstrainedBox(
                    constraints: BoxConstraints(maxHeight: maxHeight),
                    child: GlideScrollView(
                      padding: const EdgeInsets.fromLTRB(
                        marginSide,
                        0,
                        marginSide,
                        marginSide,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: marginGap,
                        children: cards,
                      ),
                    ),
                  )
                : null,
          ),
        ],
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

/// The list's foot (design page 9's `.dl-f`): Resolved and how many, folded
/// until a click opens them under it.
class ResolvedRow extends StatelessWidget {
  const ResolvedRow({
    super.key,
    required this.count,
    required this.open,
    required this.onTap,
  });

  final int count;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return TouchTarget(
      child: Semantics(
        button: true,
        expanded: open,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: Unselected(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 10,
                ),
                child: Row(
                  spacing: 8,
                  children: [
                    AnimatedRotation(
                      turns: open ? .25 : 0,
                      duration: Motion.of(context).short,
                      curve: Motion.curve,
                      child: Glyph(
                        Glyphs.chevronRight,
                        size: 13,
                        color: palette.ink4,
                      ),
                    ),
                    Text(
                      'Resolved · $count',
                      style: TextStyle(
                        fontSize: FontSizes.s,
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
    );
  }
}

/// A card's ground in the margin (page 9's `.card`): the page's, in its
/// line; focused, in the stronger line and raised (`.card.focus`), the one
/// fading into the other; [raised] alone, as a card rested on opens over
/// the others, its shadow rising, its line the page's (design page 14's
/// `.mc.fold:hover`; L116).
class CardGround extends StatelessWidget {
  const CardGround({
    super.key,
    required this.focused,
    this.raised = false,
    required this.child,
  });

  final bool focused;
  final bool raised;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return StateFade(
      on: focused,
      builder: (context, t, child) => StateFade(
        on: raised,
        builder: (context, up, child) => Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: palette.page,
            borderRadius: BorderRadius.circular(Radii.card),
            border: PixelBorder.allOf(
              context,
              color: Color.lerp(palette.line, palette.line2, t)!,
            ),
            boxShadow: BoxShadow.lerpList(
              const [],
              palette.shadow2,
              math.max(t, up),
            ),
          ),
          child: child,
        ),
        child: child,
      ),
      child: child,
    );
  }
}

/// One of the margin's piles as it was last laid out (L113): its room's
/// [area], where its whole cards show, and the [most] it can step, a card
/// a step, from the cards nearest the view; the [row] at its far edge, for
/// a pile that can't show every card whole, null for one that can, and how
/// many cards it holds out of sight past it, [more].
typedef _PileRoom = ({Rect area, int most, Rect? row, int more});

/// The margin's two piles as it last laid them out (L113): the [top]'s and
/// the [foot]'s rooms, null for a pile with no card, and the cards each
/// holds, by their keys, the nearest the view first, [inTop] and [inFoot].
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

  /// The room of the pile [card] stands in; null for none.
  Rect? roomOf(String card) => inTop.contains(card)
      ? top?.area
      : inFoot.contains(card)
      ? foot?.area
      : null;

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

/// What a margin's cards hold to while the pointer is in it (threads/p9 B;
/// A110): the [pointer], where it stands in the margin, null once it
/// leaves; each card's height as the hold began, [fit], which its pile's
/// whole cards are counted by, so that a pile holds what it showed, null
/// until the hold begins; the room each card in a pile has taken in it
/// meanwhile, [rooms], the most it was tall, which a card that shrinks
/// keeps as a gap; and, as the margin last laid them out, what each card's
/// place followed, its element or where you write, and the margin's size
/// and ends, [bounds]: once either changes, as the page scrolls, the cards
/// follow at once, and hold again from there. The card folding last as
/// the pointer left it or a click on its head folded it, [folding], folds
/// toward the edge nearest the pointer, its top or, with [_Folding.toTop]
/// false, its foot at [_Folding.foot], and the cards past its other edge
/// follow it in, so that it leaves no gap (L170).
class _Hold {
  Offset? pointer;
  Map<String, double>? fit;
  Map<String, double> rooms = {};
  Map<String, Object?> levels = const {};
  (Size, double, double)? bounds;
  _Folding? folding;
}

/// A card folding toward the pointer ([_Hold.folding]): its [key], whether
/// it folds to its top, and where its foot stood as it began, which it
/// keeps when it folds to its foot.
typedef _Folding = ({String key, bool toTop, double foot});

/// A pile's measure as the margin lays it out (L113): the [row] at its far
/// edge, how far it can step, [most], the step it stands at, the cards it
/// [shown] whole from there, and the [room] they take.
typedef _PileMeasure = ({
  double row,
  int most,
  int step,
  List<String> shown,
  double room,
});

/// A pile's row at its far edge (L113), while the pile holds cards out of
/// sight past it: their [count], muted, after a chevron toward them, [up]
/// over the top's pile and down under the foot's. A click steps the pile a
/// card toward them, as a notch does. Once every card past it shows, it
/// fades out, still saying the last it counted.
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
    );
  }
}

/// How far a pile has stepped from the cards nearest the view (L113): [to],
/// whole cards, where its last notch takes it, and [at], where it stands as
/// it glides there with the motion's curve, which the margin lays it out
/// at.
class _PileStep {
  _PileStep(TickerProvider vsync) : glide = AnimationController(vsync: vsync) {
    glide.addListener(
      () =>
          at.value = _from + (to - _from) * Motion.curve.transform(glide.value),
    );
  }

  final AnimationController glide;
  final at = ValueNotifier<double>(0);
  var to = 0;
  var _from = 0.0;

  /// Glides to [step], from where it stands; at once under reduced motion.
  void stepTo(int step) {
    _from = at.value;
    to = step;
    if (glide.duration == null || glide.duration == Duration.zero) {
      at.value = step.toDouble();
      return;
    }
    unawaited(glide.forward(from: 0));
  }

  void dispose() {
    glide.dispose();
    at.dispose();
  }
}

/// Cuts [card] to the room of the pile it stands in, as the margin last
/// laid them out in [piles] and told where each card went in [cards]: none
/// while it stands in neither (L113).
class _PileClip extends CustomClipper<Rect> {
  _PileClip({required this.card, required this.cards, required this.piles})
    : super(reclip: Listenable.merge([cards, piles]));

  final String card;
  final ValueListenable<Map<String, Rect>> cards;
  final ValueListenable<_Piles> piles;

  /// How far past its sides a card's shadow may fall.
  static const _shadow = 24.0;

  @override
  Rect getClip(Size size) {
    final at = cards.value[card];
    final room = piles.value.roomOf(card);
    if (at == null || room == null) return Rect.largest;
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
      oldClipper.piles != piles;
}

/// Lays the margin's cards out by [keys], [top] down (A78; L113): each
/// whole, never thinner than it is, in three parts. At the top, a pile: the
/// cards on states the page doesn't show, those [pinned], farthest from the
/// view, then those whose elements went above it; at the foot, a pile of
/// those whose elements are below it, nearest the view first. Each pile
/// shows as many whole cards as a third of the margin holds, nearest the
/// view, stepped [topPile] and [footPile] from them a card a notch. Between
/// them, each other card level with its element as [elementOf] has it,
/// under the head while its element still shows there, the new note's at
/// [composerTop]: in the order they stand, each pushed down past the one
/// above, and up from the foot's pile where there's no room below; one that
/// still passes the margin's end stands in the foot's pile. The card you
/// write in and the one [whole] never go into a pile's hidden part: they
/// stand at the margin's top or foot as the piles do. Those [held], folding
/// away, keep the top they stood at. [cards] told where each went, and
/// [piles] where the piles are.
///
/// While [holding], the pointer in the margin, they hold where they stood
/// instead ([_held]; threads/p9 B; A110), until a scroll moves them.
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
    required this.hold,
    required this.holding,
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

  /// The glide to the places a change of the cards' order gave them, from
  /// the tops [movedFrom] says they stood at as it began, by their keys.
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

  /// What the cards hold to while the pointer is in the margin, and
  /// whether it is.
  final _Hold hold;
  final bool holding;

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
    // The margin's foot at its foot, the cards and their piles above it
    // (L127).
    var footTall = 0.0;
    if (hasChild(_footKey)) {
      footTall = layoutChild(
        _footKey,
        BoxConstraints(
          minWidth: size.width,
          maxWidth: size.width,
          maxHeight: size.height,
        ),
      ).height;
      positionChild(_footKey, Offset(0, size.height - footTall));
    }
    final foot = math.max(_top, size.height - footTall - _side);
    final width = math.max(0.0, size.width - 2 * _side);
    final constraints = BoxConstraints(
      minWidth: width,
      maxWidth: width,
      maxHeight: math.max(0, foot - _top),
    );
    final sizes = {
      for (final key in keys)
        if (hasChild(key)) key: layoutChild(key, constraints),
    };
    // What each card's place follows: where you write, or its element where
    // the page shows it.
    final follows = <String, Object?>{
      for (final key in sizes.keys)
        key: key == _composerKey
            ? composerTop
            : pinned.contains(key)
            ? null
            : elementOf(key),
    };
    final bounds = (size, _top, foot);
    var holds = false;
    if (holding) {
      final moved =
          hold.bounds != bounds ||
          follows.entries.any(
            (each) =>
                hold.levels.containsKey(each.key) &&
                hold.levels[each.key] != each.value,
          );
      // As the hold begins, the piles count by the heights their cards
      // were drawn at; once a scroll moves the cards, by those they follow
      // it at.
      hold.fit = moved
          ? {
              for (final MapEntry(:key, value: size) in sizes.entries)
                key: size.height,
            }
          : hold.fit ??
                {
                  for (final MapEntry(:key, value: size) in sizes.entries)
                    key: cards.value[key]?.height ?? size.height,
                };
      if (moved) hold.rooms = {};
      holds = !moved;
    }
    hold
      ..levels = follows
      ..bounds = bounds;
    final settled = _settled(sizes, foot, size.width);
    final (:laid, :told) = holds
        ? _held(sizes, foot, size.width, settled.laid)
        : settled;
    // Each where it goes, or on its way there from where it stood as the
    // cards' order changed or the pointer left, but one folding away, which
    // keeps its top; at once while the pointer is in the margin.
    final glide = holding || moving.isCompleted
        ? null
        : Motion.curve.transform(moving.value);
    final drawn = <String, Rect>{};
    for (final MapEntry(:key, value: rect) in laid.entries) {
      final from = movedFrom[key];
      final top = glide == null || from == null || held.containsKey(key)
          ? rect.top
          : lerpDouble(from, rect.top, glide)!;
      final at = Offset(rect.left, top);
      positionChild(key, at);
      drawn[key] = at & rect.size;
    }
    // Read as the line paints and as the piles' cards are cut, after this
    // layout.
    if (!mapEquals(drawn, cards.value)) cards.value = drawn;
    if (told != piles.value) piles.value = told;
  }

  /// The cards in their order and their piles, as the margin lays them out
  /// once the pointer leaves it.
  ({Map<String, Rect> laid, _Piles told}) _settled(
    Map<String, Size> sizes,
    double foot,
    double width,
  ) {
    double tall(String key) => sizes[key]!.height;
    // A pile holds as many whole cards as a third of the margin does, but
    // for one that can't go into its hidden part, which it holds whole.
    final third = (foot - _top) / 3;

    final kept = {?whole, if (sizes.containsKey(_composerKey)) _composerKey};
    final atTop = <(double, int, String)>[];
    final atFoot = <(double, int, String)>[];
    final level = <(double, int, String)>[];
    for (final (index, key) in keys.indexed) {
      if (!sizes.containsKey(key) || held.containsKey(key)) continue;
      if (key == _composerKey) {
        // Where you write stays in sight, at the top or the foot.
        final top = composerTop ?? _top;
        level.add((clampDouble(top, _top, foot - tall(key)), index, key));
        continue;
      }
      final element = pinned.contains(key) ? null : elementOf(key);
      if (element == null) {
        // On a state the page doesn't show, or not found: farthest up.
        atTop.add((double.negativeInfinity, index, key));
      } else if (kept.contains(key)) {
        level.add((
          clampDouble(element.top, _top, math.max(_top, foot - tall(key))),
          index,
          key,
        ));
      } else if (element.bottom <= _top) {
        atTop.add((element.top, index, key));
      } else if (element.top >= foot) {
        atFoot.add((element.top, index, key));
      } else {
        // Level with its element, under the head while it still shows there.
        level.add((math.max(element.top, _top), index, key));
      }
    }
    atTop.sort(_byPlace);
    atFoot.sort(_byPlace);
    level.sort(_byPlace);
    // The top's from the nearest to the farthest; the foot's from the
    // nearest to the farthest.
    var topNearest = [for (final (_, _, key) in atTop.reversed) key];
    final levels = {for (final (top, _, key) in level) key: top};

    late _PileMeasure topMeasure;
    late double floor0;
    void measureTop() {
      topMeasure = _measure(topNearest, topPile, third, tall, tall);
      floor0 = topNearest.isEmpty
          ? _top
          : _top + topMeasure.row + topMeasure.room + _gap;
    }

    measureTop();
    // The cards between the piles, down from the top's, up from the foot's;
    // the lowest that still can't stand there goes into the foot's pile,
    // and, once none below what can't go into a pile's hidden part can,
    // the farthest above it into the top's.
    var levelOnes = [for (final (_, _, key) in level) key];
    var footNearest = [for (final (_, _, key) in atFoot) key];
    late Map<String, double> tops;
    late _PileMeasure footMeasure;
    var fits = true;
    while (true) {
      footMeasure = _measure(footNearest, footPile, third, tall, tall);
      final ceiling0 = footNearest.isEmpty
          ? foot
          : foot - footMeasure.row - footMeasure.room - _gap;
      tops = {};
      var floor = floor0;
      for (final key in levelOnes) {
        final top = math.max(levels[key]!, floor);
        tops[key] = top;
        floor = top + tall(key) + _gap;
      }
      var ceiling = ceiling0;
      for (final key in levelOnes.reversed) {
        final top = math.min(tops[key]!, ceiling - tall(key));
        tops[key] = top;
        ceiling = top - _gap;
      }
      fits = levelOnes.isEmpty || tops[levelOnes.first]! >= floor0 - .5;
      if (fits) break;
      final firstKept = levelOnes.indexWhere(kept.contains);
      final going = levelOnes
          .skip(math.max(0, firstKept))
          .where((key) => !kept.contains(key))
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
      measureTop();
    }
    // What can't go into a pile's hidden part, when it can't stand between
    // the piles, stands in the margin as it would with none, and the piles
    // past it, so that nothing is drawn over it: the top's above it, the
    // foot's below it.
    var topFrom = _top;
    var footFrom = foot - footMeasure.row - footMeasure.room;
    if (!fits && levelOnes.isNotEmpty) {
      var floor = _top;
      for (final key in levelOnes) {
        final top = math.max(levels[key]!, floor);
        tops[key] = top;
        floor = top + tall(key) + _gap;
      }
      var ceiling = foot;
      for (final key in levelOnes.reversed) {
        final top = math.max(_top, math.min(tops[key]!, ceiling - tall(key)));
        tops[key] = top;
        ceiling = top - _gap;
      }
      final first = tops[levelOnes.first]!;
      final last = tops[levelOnes.last]! + tall(levelOnes.last);
      topFrom = math.min(_top, first - _gap - topMeasure.room - topMeasure.row);
      footFrom = math.max(footFrom, last + _gap);
    }
    final laid = <String, Rect>{};
    final topRoom = topNearest.isEmpty
        ? null
        : _layTop(topNearest, topMeasure, topFrom, width, sizes, laid, tall);
    for (final key in levelOnes) {
      final top = fits ? math.max(tops[key]!, floor0) : tops[key]!;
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
            tall,
          );
    _layHeld(sizes, laid);
    return (
      laid: laid,
      told: _Piles(
        top: topRoom,
        foot: footRoom,
        inTop: topNearest,
        inFoot: footNearest,
      ),
    );
  }

  /// The cards as they hold while the pointer is in the margin (threads/p9
  /// B; A110): each where it stood, the piles as they stood, holding the
  /// cards they held, and a card new to the margin where [settled] lays it,
  /// one column top down, a pile a part of it. The one under the pointer,
  /// a pile's card too, keeps its place: as it grows, it opens down, and up
  /// only from the margin's foot, so that it stays under the pointer and
  /// inside the margin; those below it are pushed down, past it, and those
  /// above it up, its pile's with it. With none under the pointer, a card
  /// that grows pushes those below it. The one that folds last, as the
  /// pointer left it or a click on its head folded it, folds toward the
  /// edge nearest the pointer, which stays, and the cards past its other
  /// edge follow it in, so that it leaves no gap (L170). Another that
  /// shrinks leaves its room as a gap, in a pile too, so that nothing moves
  /// under the pointer; and nothing is drawn over another.
  ({Map<String, Rect> laid, _Piles told}) _held(
    Map<String, Size> sizes,
    double foot,
    double width,
    Map<String, Rect> settled,
  ) {
    double tall(String key) => sizes[key]!.height;
    final counted = hold.fit ?? const {};
    double fit(String key) => counted[key] ?? tall(key);
    final third = (foot - _top) / 3;
    final stood = cards.value;
    final stoodPiles = piles.value;
    bool stays(String key) => sizes.containsKey(key) && !held.containsKey(key);
    final topNearest = [
      for (final key in stoodPiles.inTop)
        if (stays(key)) key,
    ];
    final footNearest = [
      for (final key in stoodPiles.inFoot)
        if (stays(key)) key,
    ];
    final piled = {...topNearest, ...footNearest};
    // Each piled card takes the most room it was tall in the hold, at the
    // top of it: one that shrinks leaves the rest as a gap, so that nothing
    // in its pile moves under the pointer, as between the piles.
    // But for the one folding toward the pointer, which gives its room up
    // as it shrinks (L170).
    for (final key in piled) {
      hold.rooms[key] = key == hold.folding?.key
          ? tall(key)
          : math.max(hold.rooms[key] ?? fit(key), tall(key));
    }
    double room(String key) => hold.rooms[key] ?? tall(key);
    final topMeasure = _measure(topNearest, topPile, third, fit, room);
    final footMeasure = _measure(footNearest, footPile, third, fit, room);

    // The column: each part's top as it stood, how tall it is now, and
    // where it was drawn; null for a card, the pile's, for a pile.
    final column = <({String? key, double top, double tall, Rect? was})>[];
    final topAt = stoodPiles.top != null && topNearest.isNotEmpty
        ? column.length
        : null;
    if (stoodPiles.top case final room? when topAt != null) {
      final from = room.row?.top ?? room.area.top;
      column.add((
        key: null,
        top: from,
        tall: topMeasure.row + topMeasure.room,
        was: Rect.fromLTRB(0, from, width, room.area.bottom),
      ));
    }
    final between = [
      for (final (index, key) in keys.indexed)
        if (stays(key) && !piled.contains(key))
          if (stood[key]?.top ?? settled[key]?.top case final top?)
            (top, index, key),
    ]..sort(_byPlace);
    for (final (top, _, key) in between) {
      column.add((key: key, top: top, tall: tall(key), was: stood[key]));
    }
    final footAt = stoodPiles.foot != null && footNearest.isNotEmpty
        ? column.length
        : null;
    if (stoodPiles.foot case final room? when footAt != null) {
      column.add((
        key: null,
        top: room.area.top,
        tall: footMeasure.room + footMeasure.row,
        was: Rect.fromLTRB(
          0,
          room.area.top,
          width,
          room.row?.bottom ?? room.area.bottom,
        ),
      ));
    }

    final y = hold.pointer?.dy;
    final under = y == null
        ? -1
        : column.indexWhere(
            (part) =>
                part.was != null && part.was!.top <= y && y < part.was!.bottom,
          );
    // The card folding toward the pointer (L170): to its top, it keeps its
    // top and those below follow its foot up; to its foot, it keeps its
    // foot and those above follow its top down. No room is left as a gap.
    final tops = List<double>.filled(column.length, 0);
    final folding = hold.folding;
    final folds = folding == null
        ? -1
        : column.indexWhere((part) => part.key == folding.key);
    final toTop = folding?.toTop ?? true;
    // Whether the part at [i] follows the folding card in, on its far side:
    // a card, or a pile with the cards it shows (L170).
    bool follows(int i) => folds >= 0 && (toTop ? i > folds : i < folds);
    double below(int i) {
      final pushed = tops[i - 1] + column[i - 1].tall + _gap;
      if (i == folds && !toTop) {
        return math.max(folding!.foot - column[i].tall, pushed);
      }
      return follows(i) ? pushed : math.max(column[i].top, pushed);
    }

    double above(int i) {
      final pushed = tops[i + 1] - _gap - column[i].tall;
      if (i == folds && !toTop) {
        return math.min(folding!.foot - column[i].tall, pushed);
      }
      return follows(i) ? pushed : math.min(column[i].top, pushed);
    }

    if (under < 0 && folds >= 0) {
      // With none under the pointer, from the folding card's edge that
      // stays.
      tops[folds] = toTop
          ? column[folds].top
          : folding!.foot - column[folds].tall;
      for (var i = folds + 1; i < column.length; i++) {
        tops[i] = below(i);
      }
      for (var i = folds - 1; i >= 0; i--) {
        tops[i] = above(i);
      }
    } else if (under >= 0) {
      final it = column[under];
      // The card under the pointer, a pile's own when it stands in one: how
      // far down its part it stands now, how tall it is, and where it
      // stood. Over a pile's row or between its cards, the pile's part.
      var inner = 0.0;
      var itsTall = it.tall;
      var was = it.was!;
      final pile = under == topAt
          ? topNearest
          : under == footAt
          ? footNearest
          : const <String>[];
      final card = pile.where((key) {
        final at = stood[key];
        return at != null && at.top <= y! && y < at.bottom;
      }).firstOrNull;
      if (card != null) {
        final inPart = <String, Rect>{};
        if (under == topAt) {
          _layTop(topNearest, topMeasure, 0, width, sizes, inPart, room);
        } else {
          _layFoot(footNearest, footMeasure, 0, width, sizes, inPart, room);
        }
        inner = inPart[card]!.top;
        itsTall = tall(card);
        was = stood[card]!;
      }
      // It keeps the top it stood at, opening down as it grows, and never
      // passes the margin's foot, unless it already stood past it: past
      // there, it opens up. A card taller than the margin stands at its
      // top.
      final end = math.max(foot, was.bottom);
      final itsTop = was.top + itsTall > end
          ? math.max(_top, end - itsTall)
          : was.top;
      tops[under] = itsTop - inner;
      for (var i = under + 1; i < column.length; i++) {
        tops[i] = below(i);
      }
      for (var i = under - 1; i >= 0; i--) {
        tops[i] = above(i);
      }
    } else {
      for (var i = 0; i < column.length; i++) {
        tops[i] = i == 0
            ? column[i].top
            : math.max(column[i].top, tops[i - 1] + column[i - 1].tall + _gap);
      }
    }

    final laid = <String, Rect>{};
    _PileRoom? topRoom;
    _PileRoom? footRoom;
    for (final (i, part) in column.indexed) {
      switch (part.key) {
        case final key?:
          laid[key] = Offset(_side, tops[i]) & sizes[key]!;
        case null when i == topAt:
          topRoom = _layTop(
            topNearest,
            topMeasure,
            tops[i],
            width,
            sizes,
            laid,
            room,
          );
        case null:
          footRoom = _layFoot(
            footNearest,
            footMeasure,
            tops[i],
            width,
            sizes,
            laid,
            room,
          );
      }
    }
    _layHeld(sizes, laid);
    return (
      laid: laid,
      told: _Piles(
        top: topRoom,
        foot: footRoom,
        inTop: topNearest,
        inFoot: footNearest,
      ),
    );
  }

  /// The top's pile, [nearest] first, laid from its row at [from]: its
  /// room under it, its nearest shown card's foot at the room's foot, the
  /// farther ones up the margin, under its row, as the pile steps. Each
  /// card takes the room [room] gives it, at the top of that room.
  _PileRoom _layTop(
    List<String> nearest,
    _PileMeasure measure,
    double from,
    double width,
    Map<String, Size> sizes,
    Map<String, Rect> laid,
    double Function(String key) room,
  ) {
    final down = _column(nearest, room);
    final step = math.min(topPile.at.value, measure.most.toDouble());
    final offset = _offsetAt(down, nearest, step);
    final roomFoot = from + measure.row + measure.room;
    for (final key in nearest) {
      final top = roomFoot - (down[key]! - offset) - room(key);
      laid[key] = Offset(_side, top) & sizes[key]!;
    }
    return (
      area: Rect.fromLTWH(0, from + measure.row, width, measure.room),
      most: measure.most,
      row: measure.row == 0 ? null : Rect.fromLTWH(0, from, width, measure.row),
      more: nearest.length - measure.step - measure.shown.length,
    );
  }

  /// The foot's pile, [nearest] first, laid from its room's top at [from]:
  /// its nearest shown card at the room's top, the farther ones down the
  /// margin, as the pile steps, and its row under the room. Each card takes
  /// the room [room] gives it, at the top of that room.
  _PileRoom _layFoot(
    List<String> nearest,
    _PileMeasure measure,
    double from,
    double width,
    Map<String, Size> sizes,
    Map<String, Rect> laid,
    double Function(String key) room,
  ) {
    final down = _column(nearest, room);
    final step = math.min(footPile.at.value, measure.most.toDouble());
    final offset = _offsetAt(down, nearest, step);
    for (final key in nearest) {
      laid[key] = Offset(_side, from + down[key]! - offset) & sizes[key]!;
    }
    return (
      area: Rect.fromLTWH(0, from, width, measure.room),
      most: measure.most,
      row: measure.row == 0
          ? null
          : Rect.fromLTWH(0, from + measure.room, width, measure.row),
      more: nearest.length - measure.step - measure.shown.length,
    );
  }

  /// A card that folds away holds the top it stood at.
  void _layHeld(Map<String, Size> sizes, Map<String, Rect> laid) {
    for (final MapEntry(:key, value: top) in held.entries) {
      if (!sizes.containsKey(key)) continue;
      laid[key] = Offset(_side, top) & sizes[key]!;
    }
  }

  /// Where a pile of [nearest] stands in a [third] of the margin, stepped
  /// as [pile] is: its whole cards counted as [fit] has them, the room they
  /// take as [tall] does.
  static _PileMeasure _measure(
    List<String> nearest,
    _PileStep pile,
    double third,
    double Function(String key) fit,
    double Function(String key) tall,
  ) {
    // Its row at its far edge, when the third can't show every card whole.
    final row = _window(nearest, 0, third, fit).length < nearest.length
        ? _moreRow
        : 0.0;
    final most = _mostOf(nearest, third - row, fit);
    final step = math.min(pile.to, most);
    final shown = _window(nearest, step, third - row, fit);
    final room = shown.isEmpty
        ? 0.0
        : shown.fold(0.0, (sum, key) => sum + tall(key)) +
              _gap * (shown.length - 1);
    return (row: row, most: most, step: step, shown: shown, room: room);
  }

  /// A pile's cards, the nearest first, from [step] on: as many whole as
  /// [room] holds, at least one.
  static List<String> _window(
    List<String> nearestFirst,
    int step,
    double room,
    double Function(String key) fit,
  ) {
    final shown = <String>[];
    var taken = 0.0;
    for (final key in nearestFirst.skip(step)) {
      final next = taken + (shown.isEmpty ? 0 : _gap) + fit(key);
      if (shown.isNotEmpty && next > room) break;
      shown.add(key);
      taken = next;
    }
    return shown;
  }

  /// How far a pile can step in [room]: until its farthest card shows.
  static int _mostOf(
    List<String> nearestFirst,
    double room,
    double Function(String key) fit,
  ) {
    for (var step = 0; step < nearestFirst.length; step++) {
      final shown = _window(nearestFirst, step, room, fit);
      if (shown.isEmpty || shown.last == nearestFirst.last) return step;
    }
    return 0;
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
      oldDelegate.hold != hold ||
      oldDelegate.holding != holding ||
      oldDelegate.moving != moving ||
      !identical(oldDelegate.movedFrom, movedFrom);
}
