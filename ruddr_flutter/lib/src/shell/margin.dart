import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart' show SchedulerBinding, SchedulerPhase;
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';

import '../model/chat.dart';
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
import 'time.dart';
import '../widgets/unselected.dart';

// A margin of cards (design page 9's `.margin`, design page 11's lane B;
// L57, L113, L116): a page's threads and questions beside it, and a chat's
// threads in its panel, one margin with one rule (AGENTS.md, Code; the
// owner, 2026-11-12: "They must share the same core and be reused, not
// reimplemented"). Each card stands level with what it's about, pushed
// down past the one above; those that don't fit stand in a pile at the
// margin's top or foot; a card you rest on opens whole in place, the ones
// below gliding down, those above only once there's no room below, then
// over the foot's pile.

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
/// row stepping it a card; and a new card, [composer], at its top. Resting
/// on a card that [MarginCard.rests] opens it, as its builder says, raised
/// over the others, the cards below gliding down as it opens (L113, L116).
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

  @override
  State<MarginCards> createState() => _MarginCardsState();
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

  @override
  void dispose() {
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
  /// the pile can't step that way, it is the margin's own (L95).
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

  /// The card the pointer rests on, by its key, and the one drawn over the
  /// others: the last rested on, as it folds back too.
  String? _resting;
  String? _raised;

  /// How tall the card rested on stood as the rest began, as the margin
  /// last laid it out.
  double? _restFrom;

  /// Where the card rested on stood as the pointer came onto it, its top
  /// and its foot, each time it does: it opens down from there, and covers
  /// it, so that it stays under the pointer.
  double? _restTop;
  double? _restFoot;

  /// [card], cut to its pile's room while it stands in one, as the margin
  /// last laid it out: only whole cards show there, as the pile steps; and
  /// opening, when it [MarginCard.rests], while the pointer rests on it.
  /// Every card has the same wrapping, in a pile or not, resting or not, so
  /// that one coming into a pile or leaving it keeps what it holds, as the
  /// replies it marked as new.
  Widget _placed(MarginCard card) => ClipRect(
    clipper: _PileClip(card: card.key, cards: widget.rects, piles: _piles),
    child: MouseRegion(
      onEnter: card.rests
          ? (_) => setState(() {
              final stands = widget.rects.value[card.key];
              // Back on the one folding back, it keeps the height it began
              // at.
              if (_raised != card.key) _restFrom = stands?.height;
              // Where it stands now, as a scroll since may have moved it.
              _restTop = stands?.top;
              _restFoot = stands?.bottom;
              _resting = card.key;
              _raised = card.key;
              widget.resting?.value = card.key;
            })
          : null,
      onExit: card.rests
          ? (_) {
              if (_resting != card.key) return;
              setState(() => _resting = null);
              widget.resting?.value = null;
            }
          : null,
      child: card.build(card.rests && _resting == card.key),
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
          onPointerSignal: _wheel,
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
                  rested: switch ((_raised, _restFrom)) {
                    (final key?, final height?) => (
                      key: key,
                      height: height,
                      resting: key == _resting,
                      top: _restTop,
                      foot: _restFoot,
                    ),
                    _ => null,
                  },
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
/// 11's `.nt-a`): [chat]'s face, its name and when, [at], over [child]
/// beside it, a dot before it while [unread]. Its message's Copy floats
/// after its name and when, which [stamp], its frame's, follows.
class AgentNote extends StatelessWidget {
  const AgentNote({
    super.key,
    required this.chat,
    required this.at,
    required this.now,
    required this.child,
    this.unread = false,
    this.stamp,
  });

  final Chat? chat;
  final DateTime at;
  final DateTime now;
  final Widget child;
  final bool unread;
  final LayerLink? stamp;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final chat = this.chat;
    final head = Text(
      '${chat?.memberName ?? 'coordinator'} · ${stampLabel(at, now)}',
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
                final stamp? => CompositedTransformTarget(
                  link: stamp,
                  child: head,
                ),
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

/// ‹ Threads, back to a list of threads: a page's in the sheet (page 9's
/// `.ps-nav .bk`), or a chat's from a thread given the whole panel
/// (design page 11's `.tbar .bk`).
class BackToThreads extends StatelessWidget {
  const BackToThreads({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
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
/// the [foot]'s rooms, null for a pile with no card, and the pile each card
/// stands in, by its key, [inTop] or [inFoot].
@immutable
class _Piles {
  const _Piles({
    this.top,
    this.foot,
    this.inTop = const {},
    this.inFoot = const {},
  });

  final _PileRoom? top;
  final _PileRoom? foot;
  final Set<String> inTop;
  final Set<String> inFoot;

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
      setEquals(other.inTop, inTop) &&
      setEquals(other.inFoot, inFoot);

  @override
  int get hashCode => Object.hash(
    top,
    foot,
    Object.hashAllUnordered(inTop),
    Object.hashAllUnordered(inFoot),
  );
}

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
/// [composerTop]: in the order they stand,
/// each pushed down past the one above, and up from the foot's pile where
/// there's no room below, as a card rested on opens; one that still
/// passes the margin's end stands in the foot's pile, but for the one
/// [rested] on, which keeps its place under the pointer. The card you write
/// in and the one [whole] never go into a pile's hidden part: they stand
/// at the margin's top or foot as the piles do. Those [held], folding away,
/// keep the top they stood at. [cards] told where each went, and [piles]
/// where the piles are.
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
    this.whole,
    this.rested,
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

  /// The card rested on last, by its key, and how tall it stood as the rest
  /// began, [resting] while the pointer still rests on it. Its pile shows
  /// the cards it showed then, as it opens and as it folds back, the room
  /// growing with it, and while rested on it doesn't go into the foot's
  /// pile: it keeps its place under the pointer (L116).
  /// While rested on, it opens down from [top], where it stood as the
  /// pointer came onto it, goes up only once there's no room below, and
  /// still covers down to [foot], so that it stays under the pointer.
  final ({String key, double height, bool resting, double? top, double? foot})?
  rested;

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
    double tall(String key) => sizes[key]!.height;
    // How tall a card counts as a pile takes its cards: the one rested on
    // as it stood as the rest began.
    double fit(String key) => switch (rested) {
      (key: final at, :final height, resting: _, top: _, foot: _)
          when at == key =>
        math.min(height, tall(key)),
      _ => tall(key),
    };
    final restingOn = rested?.resting ?? false ? rested?.key : null;
    // Where the foot of the card rested on stood as the pointer came onto
    // it.
    final restedFoot = switch (rested) {
      (key: _, height: _, resting: true, top: _, foot: final foot?) => foot,
      _ => null,
    };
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
    int byPlace((double, int, String) a, (double, int, String) b) {
      final byLevel = a.$1.compareTo(b.$1);
      return byLevel != 0 ? byLevel : a.$2.compareTo(b.$2);
    }

    atTop.sort(byPlace);
    atFoot.sort(byPlace);
    level.sort(byPlace);
    // The top's from the farthest to the nearest; the foot's from the
    // nearest to the farthest.
    final topKeys = [for (final (_, _, key) in atTop) key];
    final footKeys = [for (final (_, _, key) in atFoot) key];
    final levelKeys = [for (final (_, _, key) in level) key];
    final levels = {for (final (top, _, key) in level) key: top};
    // The card rested on opens down from where it stood as the pointer came,
    // in a margin whose cards stack as in one level with each other's too
    // (L116; the coordinator's A84 round 2), above its level too, where the
    // card rested on before had pushed it up: it stays under the pointer
    // as that one folds back, and pushes it down (L127).
    if (rested case (
      :final key,
      top: final top?,
      resting: true,
      height: _,
      foot: _,
    ) when levels.containsKey(key)) {
      levels[key] = top;
    }

    // A pile's cards, the nearest first, from [step] on: as many whole as
    // [room] holds, at least one.
    List<String> window(List<String> nearestFirst, int step, double room) {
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

    // How far a pile can step in [room]: until its farthest card shows.
    int mostOf(List<String> nearestFirst, double room) {
      for (var step = 0; step < nearestFirst.length; step++) {
        final shown = window(nearestFirst, step, room);
        if (shown.isEmpty || shown.last == nearestFirst.last) return step;
      }
      return 0;
    }

    // The row a pile gives its far edge, from its third, when the third
    // can't show every card whole: none for one that can.
    double rowOf(List<String> nearestFirst) =>
        window(nearestFirst, 0, third).length < nearestFirst.length
        ? _moreRow
        : 0;

    double heightOf(List<String> shown) => shown.isEmpty
        ? 0
        : shown.fold(0.0, (sum, key) => sum + tall(key)) +
              _gap * (shown.length - 1);

    // How far down each card stands in its pile's column, from its nearest
    // card, which stands at the column's start.
    Map<String, double> column(List<String> nearestFirst) {
      final down = <String, double>{};
      var at = 0.0;
      for (final key in nearestFirst) {
        down[key] = at;
        at += tall(key) + _gap;
      }
      return down;
    }

    // The column's offset for a step, gliding between whole steps.
    double offsetAt(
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

    // The top's pile as [topKeys] stand, and where the cards under it
    // start: a card above one rested on can join it ([rising] below).
    var topNearest = const <String>[];
    var topRow = 0.0;
    var topMost = 0;
    var topStep = 0;
    var topShown = const <String>[];
    var topRoom = 0.0;
    var floor0 = _top;
    void pileTop() {
      topNearest = topKeys.reversed.toList();
      topRow = rowOf(topNearest);
      topMost = mostOf(topNearest, third - topRow);
      topStep = math.min(topPile.to, topMost);
      topShown = window(topNearest, topStep, third - topRow);
      topRoom = heightOf(topShown);
      floor0 = topKeys.isEmpty ? _top : _top + topRow + topRoom + _gap;
    }

    pileTop();

    // The cards between the piles, down from the top's, up from the foot's;
    // the lowest that still can't stand there goes into the foot's pile.
    var levelOnes = levelKeys;
    var footNearest = footKeys;
    late Map<String, double> tops;
    late List<String> footShown;
    late double footRoom;
    late double footRow;
    late int footMost;
    late int footStep;
    while (true) {
      footRow = rowOf(footNearest);
      footMost = mostOf(footNearest, third - footRow);
      footStep = math.min(footPile.to, footMost);
      footShown = window(footNearest, footStep, third - footRow);
      footRoom = heightOf(footShown);
      final ceiling0 = footNearest.isEmpty
          ? foot
          : foot - footRow - footRoom - _gap;
      tops = {};
      var floor = floor0;
      for (final key in levelOnes) {
        // The card rested on keeps its place under the pointer, those above
        // it going up rather than pushing it down (L127).
        final top = key == restingOn
            ? math.max(levels[key]!, floor0)
            : math.max(levels[key]!, floor);
        tops[key] = top;
        floor = top + tall(key) + _gap;
      }
      var ceiling = ceiling0;
      for (final key in levelOnes.reversed) {
        var top = math.min(tops[key]!, ceiling - tall(key));
        // The card rested on still covers where it stood, so it stays
        // under the pointer: past the room, it goes on down over the
        // foot's pile (L116).
        if (key == restingOn && restedFoot != null) {
          top = math.max(top, restedFoot - tall(key));
        }
        tops[key] = top;
        ceiling = top - _gap;
      }
      final fits = levelOnes.isEmpty || tops[levelOnes.first]! >= floor0 - .5;
      // Those below the card rested on alone, which keeps its place.
      final movable = [
        for (final key in levelOnes.reversed.takeWhile(
          (key) => key != restingOn,
        ))
          if (!kept.contains(key)) key,
      ];
      // Those above the card rested on, which go up into the top's pile,
      // the farthest first, once none below it can make room, so that it
      // shows down to its box (the coordinator's A84 round 2; p4 A).
      final rising = [
        for (final key in levelOnes.takeWhile((key) => key != restingOn))
          if (!kept.contains(key)) key,
      ];
      if (!fits &&
          movable.isEmpty &&
          levelOnes.contains(restingOn) &&
          rising.isNotEmpty) {
        final going = rising.first;
        levelOnes = [
          for (final key in levelOnes)
            if (key != going) key,
        ];
        topKeys.add(going);
        pileTop();
        continue;
      }
      if (!fits && movable.isEmpty && levelOnes.contains(restingOn)) {
        // With no more room above it, the rest of its opening goes down
        // over the foot's pile, raised over it.
        final over = floor0 - tops[levelOnes.first]!;
        for (final key in levelOnes) {
          tops[key] = tops[key]! + over;
          if (key == restingOn) break;
        }
      }
      if (fits || movable.isEmpty) break;
      // Down from the lowest that can go.
      final going = movable.first;
      levelOnes = [
        for (final key in levelOnes)
          if (key != going) key,
      ];
      footNearest = [going, ...footNearest];
    }
    final laid = <String, Rect>{};
    if (topKeys.isNotEmpty) {
      // Its nearest shown card's foot at the room's foot; the farther ones
      // up the margin, under its row, as the pile steps.
      final down = column(topNearest);
      final step = math.min(topPile.at.value, topMost.toDouble());
      final offset = offsetAt(down, topNearest, step);
      final roomFoot = _top + topRow + topRoom;
      for (final key in topNearest) {
        final top = roomFoot - (down[key]! - offset) - tall(key);
        laid[key] = Offset(_side, top) & sizes[key]!;
      }
    }
    for (final key in levelOnes) {
      final top = math.max(tops[key]!, floor0);
      laid[key] = Offset(_side, top) & sizes[key]!;
    }
    if (footNearest.isNotEmpty) {
      // Its nearest shown card's top at the room's top; the farther ones
      // down the margin, as the pile steps.
      final down = column(footNearest);
      final step = math.min(footPile.at.value, footMost.toDouble());
      final offset = offsetAt(down, footNearest, step);
      final roomTop = foot - footRow - footRoom;
      for (final key in footNearest) {
        final top = roomTop + down[key]! - offset;
        laid[key] = Offset(_side, top) & sizes[key]!;
      }
    }
    // A card that folds away holds the top it stood at.
    for (final MapEntry(:key, value: top) in held.entries) {
      if (!sizes.containsKey(key)) continue;
      laid[key] = Offset(_side, top) & sizes[key]!;
    }
    final told = _Piles(
      top: topKeys.isEmpty
          ? null
          : (
              area: Rect.fromLTWH(0, _top + topRow, size.width, topRoom),
              most: topMost,
              row: topRow == 0
                  ? null
                  : Rect.fromLTWH(0, _top, size.width, topRow),
              more: topNearest.length - topStep - topShown.length,
            ),
      foot: footNearest.isEmpty
          ? null
          : (
              area: Rect.fromLTWH(
                0,
                foot - footRow - footRoom,
                size.width,
                footRoom,
              ),
              most: footMost,
              row: footRow == 0
                  ? null
                  : Rect.fromLTWH(0, foot - footRow, size.width, footRow),
              more: footNearest.length - footStep - footShown.length,
            ),
      inTop: topKeys.toSet(),
      inFoot: footNearest.toSet(),
    );
    // Each where it goes, or on its way there from where it stood as the
    // cards' order changed, but one folding away, which keeps its top.
    final glide = moving.isCompleted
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
      oldDelegate.rested != rested ||
      oldDelegate.moving != moving ||
      !identical(oldDelegate.movedFrom, movedFrom);
}
