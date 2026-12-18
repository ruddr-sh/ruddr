import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';

import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/sizes.dart';
import '../theme/tokens.dart';
import '../widgets/fold.dart';
import '../widgets/glide_size.dart';
import '../widgets/still_bars.dart';

/// A card in a chat's thread whose record comes on its own (chat-open/p1 A;
/// chat.md, *It opens on its items, and each card's record comes on its
/// own*): while its record is [coming], and [child], the card, isn't here
/// yet, it stands as still bars where its lines will be ([CardBars]); as
/// [child] comes, it fills in place, its lines fading in over the bars as
/// they fade out, its height gliding from theirs to its own, what's under
/// it staying where it is as the thread rests on its foot (loading.md,
/// *Motion*; motion.md). Neither coming nor here, as once its record is
/// gone, it draws nothing, its bars folding away. A card whose record was
/// here from the first draws [child] alone, as it always did. The State
/// panel's blocks come the same way, over [bars] of their own.
class CardComes extends HookWidget {
  const CardComes({
    super.key,
    required this.coming,
    this.leaves = false,
    this.bars = const CardBars(),
    this.child,
  });

  /// Whether its record is on its way.
  final bool coming;

  /// Whether its record, as it came, took it out of the thread, as a page's
  /// question's does, which folds it away: it goes as it stood, its bars
  /// still bars, with no motion of its own under the thread's.
  final bool leaves;

  /// What stands until [child] comes.
  final Widget bars;

  /// The card, once its record is here; null until then.
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final child = this.child;
    // Whether it stood as bars, the only way it fills in or folds away, and
    // whether the card took their place since.
    final stood = useRef(false);
    final filled = useRef(false);
    if (child == null && coming) stood.value = true;
    if (!stood.value) return child ?? const SizedBox.shrink();
    if (child != null && !leaves) filled.value = true;
    final shown = switch (child) {
      final card? when filled.value => KeyedSubtree(
        key: const ValueKey('card'),
        child: card,
      ),
      null when !coming => null,
      _ => KeyedSubtree(key: const ValueKey('bars'), child: bars),
    };
    return Fold(
      // Filled in, it draws past its edges as a card here from the first
      // does, as its ring is.
      cutsOpen: false,
      child: shown == null
          ? null
          // It glides as the card takes the bars' place alone: what the card
          // moves in itself later, its own pieces glide.
          : CardSwap(glidesOn: shown.key, child: shown),
    );
  }
}

/// A card's frame while its record is on its way (loading.md, *Motion*):
/// its ground at a card's width, still bars where its head, its question
/// and its foot will be.
class CardBars extends StatelessWidget {
  const CardBars({super.key});

  /// A bar's row, about a card's line with its room.
  static const _row = 30.0;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topLeft,
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: Sizes.of(context).cardWidth),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Palette.of(context).surface,
          borderRadius: BorderRadius.circular(Radii.card),
        ),
        child: const Padding(
          padding: EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: StillBars(count: 3, rowHeight: _row),
        ),
      ),
    ),
  );
}

/// [child], which cross-fades into another as its key changes: the one that
/// comes takes its height at once, gliding there, as the one that goes
/// fades over it (motion.md, *Cards*). A card's foot ([CardFoot]), and a
/// card that fills in where its bars stood ([CardComes]).
class CardSwap extends StatelessWidget {
  const CardSwap({super.key, this.glidesOn, required this.child});

  /// What its height glides on ([GlideSize.glidesOn]); null glides every
  /// change of it.
  final Object? glidesOn;

  final Widget child;

  @override
  Widget build(BuildContext context) => GlideSize(
    alignment: Alignment.topLeft,
    glidesOn: glidesOn,
    child: AnimatedSwitcher(
      duration: Motion.of(context).medium,
      switchInCurve: Motion.curve,
      switchOutCurve: Motion.reverseCurve,
      layoutBuilder: (current, previous) => Stack(
        alignment: Alignment.topLeft,
        clipBehavior: Clip.none,
        children: [
          for (final each in previous)
            Positioned(left: 0, top: 0, right: 0, child: each),
          ?current,
        ],
      ),
      child: child,
    ),
  );
}
