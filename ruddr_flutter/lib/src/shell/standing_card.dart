import 'dart:async';

import 'package:flutter/widgets.dart';

import '../theme/motion.dart';
import '../widgets/escape_order.dart';
import '../widgets/floating.dart';
import '../widgets/held_here.dart';
import '../widgets/lent_keys.dart';
import '../widgets/pointer_gate.dart';
import 'on_show.dart';

/// Whether a [StandingCard] is open, and what opens and closes it, from
/// outside a build.
class CardStands extends ChangeNotifier {
  bool get open => _open;
  var _open = false;

  /// Where the button it opened from stood in what holds the card, for one
  /// whose button goes, as a row's that only a hover shows; null for one that
  /// follows its button ([StandingCard.from]).
  Rect? get at => _at;
  Rect? _at;

  /// The button it opened from, where that isn't its view's own
  /// ([StandingCard.from]), as one further in; null once it stands under that
  /// one ([goesHome]).
  RenderBox? get from => _from;
  RenderBox? _from;

  /// How many times it opened: each grows from its button again.
  int get openings => _openings;
  var _openings = 0;

  /// Opens it, [at] where its button stood or [from] another button than its
  /// view's own, if either is given: again from there while it's open, as from
  /// another row.
  void show({Rect? at, RenderBox? from}) {
    _open = true;
    _at = at;
    _from = from;
    _openings++;
    notifyListeners();
  }

  /// Takes it, still open, to its view's own button, as what holds the one it
  /// opened from leaves the view.
  void goesHome() {
    if (!_open || _from == null) return;
    _from = null;
    notifyListeners();
  }

  void close() {
    if (!_open) return;
    _open = false;
    notifyListeners();
  }

  /// Opens it from the button pressed, [from] where that isn't its view's own;
  /// or closes it, where it opened from that one.
  void toggle({RenderBox? from}) =>
      _open && identical(from, _from) ? close() : show(from: from);
}

/// [child] with a [card] over it that grows from the button that opens it and
/// folds back into it, as a popover does (motion.md, *Sheets, menus and
/// popovers*), and stands there while you use what's beside it (review.md,
/// *Post review, from its button*): a click elsewhere never closes it, only
/// what [stands] is told: its button again, its own ×, or Escape.
///
/// It isn't a popover. That floats over the whole window, closes on a click
/// elsewhere and goes with its button. This is a part of [child]'s view, so it
/// moves, is covered and leaves as that does, and stays as its button goes: it
/// stands under the one [from] gives, following it, or where that last stood;
/// under another it opened from ([CardStands.from]), until it glides from there
/// to that one ([CardStands.goesHome]); or, by [CardStands.at], where a row's
/// button was. It keeps [margin] inside the view, and opens over its button
/// where there's more room, short of what it [needs] under it, as from a low
/// row.
///
/// It has the keys as it opens, Tab going through it while they're there, and
/// gives them back as it closes ([LentKeys]). It holds what you began in it
/// ([HeldHere]).
class StandingCard extends StatefulWidget {
  const StandingCard({
    super.key,
    required this.stands,
    this.from,
    required this.card,
    required this.child,
  });

  final CardStands stands;
  final RenderBox? Function()? from;

  /// The card, given what closes it.
  final Widget Function(BuildContext context, VoidCallback close) card;
  final Widget child;

  /// The room under its button, and to the view's edges (design page 145).
  static const gap = 7.0;
  static const margin = 12.0;
  static const needs = 420.0;

  @override
  State<StandingCard> createState() => _StandingCardState();
}

class _StandingCardState extends State<StandingCard>
    with TickerProviderStateMixin {
  late final _growth = AnimationController(vsync: this)
    ..addStatusListener((status) {
      if (status.isDismissed && mounted) setState(() {});
    });
  late final _growing = Motion.curved(_growth);

  /// How far it is on its way from the button it opened from to its view's own,
  /// and where it set off, as what it would stand under there; null for none.
  late final _travel = AnimationController(vsync: this, value: 1)
    ..addStatusListener((status) {
      if (status.isCompleted && mounted) setState(() => _off = null);
    });
  late final _travelling = Motion.curved(_travel);
  Rect? _off;

  /// It takes clicks and keys until its close's first frame, as a popover does.
  final _takes = PointerGate();

  /// Has the focus while any part of the card does, and what in it takes the
  /// keys as it opens.
  final _within = FocusNode(
    debugLabel: 'A card that stands',
    canRequestFocus: false,
    skipTraversal: true,
  );
  final _keys = FocusNode(
    debugLabel: 'A card as it opens',
    skipTraversal: true,
  );
  late final _lent = LentKeys(within: () => _within, tab: TabStays.whileThere);

  /// The opening it shows; 0 for none; the other button it stands by; and the
  /// side of its button it took.
  var _shown = 0;
  RenderBox? _by;
  var _side = FloatSide();
  VoidCallback? _leaves;

  @override
  void initState() {
    super.initState();
    widget.stands.addListener(_told);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final motion = Motion.of(context);
    _growth.duration = motion.short;
    _travel.duration = motion.long;
  }

  @override
  void didUpdateWidget(StandingCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.stands == oldWidget.stands) return;
    oldWidget.stands.removeListener(_told);
    widget.stands.addListener(_told);
  }

  @override
  void dispose() {
    widget.stands.removeListener(_told);
    _leaves?.call();
    _lent.leave();
    _growing.dispose();
    _growth.dispose();
    _travelling.dispose();
    _travel.dispose();
    _takes.dispose();
    // What has the focus in the card lets go of it through these, which go
    // once it has.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _keys.dispose();
      _within.dispose();
    });
    super.dispose();
  }

  void _told() {
    if (!mounted) return;
    if (!widget.stands.open) {
      if (_shown != 0) _fold();
    } else if (_shown != widget.stands.openings) {
      _show();
    } else if (_by != null && widget.stands.from == null) {
      _goHome();
    }
  }

  /// Goes from where it stands to under its view's own button, on one glide.
  void _goHome() {
    final card = _within.context?.findRenderObject();
    final view = context.findRenderObject();
    _by = null;
    _side = FloatSide();
    if (card is RenderBox && card.hasSize && view is RenderBox) {
      final stood = MatrixUtils.transformRect(
        card.getTransformTo(view),
        Offset.zero & card.size,
      );
      _off = stood.topRight - const Offset(0, StandingCard.gap) & Size.zero;
      unawaited(_travel.forward(from: 0));
      // One that takes no time is there already.
      if (_travel.isCompleted) _off = null;
    }
    setState(() {});
  }

  void _show() {
    final again = _shown != 0;
    _shown = widget.stands.openings;
    _by = widget.stands.from;
    _side = FloatSide();
    _travel.value = 1;
    _off = null;
    _takes.open = true;
    _within.descendantsAreFocusable = true;
    if (!again) {
      _lent.borrow();
      _joins();
    }
    setState(() {});
    again ? _growth.forward(from: 0) : _growth.forward();
    // Once it's built.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _shown != 0 && !_within.hasFocus) _keys.requestFocus();
    });
  }

  void _fold() {
    _shown = 0;
    _takes.open = false;
    _within.descendantsAreFocusable = false;
    _leaves?.call();
    _leaves = null;
    _lent.giveBack();
    _growth.reverse();
    // A reverse that takes no time doesn't report it ended.
    if (_growth.isDismissed) setState(() {});
  }

  void _joins() {
    final escapes = EscapeOrder.join(() {
      if (!mounted || _shown == 0 || !OnShow.now(context)) return false;
      widget.stands.close();
      return true;
    });
    final held = HeldHere.join(() => _shown != 0);
    _leaves = () {
      escapes();
      held();
    };
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.passthrough,
    children: [
      widget.child,
      if (_shown != 0 || !_growth.isDismissed)
        Positioned.fill(child: _floating(context)),
    ],
  );

  /// Where its view's own button stands in the view, while it's there.
  Rect? _home() {
    final view = context.findRenderObject();
    return switch (widget.from?.call()) {
      final home? when home.attached && home.hasSize && view is RenderBox =>
        MatrixUtils.transformRect(
          home.getTransformTo(view),
          Offset.zero & home.size,
        ),
      _ => null,
    };
  }

  Widget _floating(BuildContext context) {
    final place = FloatBelow(
      gap: StandingCard.gap,
      toEnd: true,
      orAbove: true,
      needs: StandingCard.needs,
      side: _side,
    );
    final card = Focus(
      focusNode: _within,
      includeSemantics: false,
      child: Focus(
        focusNode: _keys,
        includeSemantics: false,
        child: _takes.guard(
          SelectionContainer.disabled(
            child: widget.card(context, widget.stands.close),
          ),
        ),
      ),
    );
    return AnimatedBuilder(
      animation: _travelling,
      builder: (context, card) => switch ((_off, _home(), widget.stands.at)) {
        // On its way, under a point that goes from where it stood to the
        // button.
        (final off?, final home?, _) => FloatingAt(
          anchor: Rect.lerp(off, home, _travelling.value)!,
          place: const FloatBelow(gap: StandingCard.gap, toEnd: true),
          margin: StandingCard.margin,
          growth: _growing,
          child: card!,
        ),
        (_, _, final at?) => FloatingAt(
          anchor: at,
          place: place,
          margin: StandingCard.margin,
          growth: _growing,
          child: card!,
        ),
        _ => FloatingAt.control(
          target: _by ?? widget.from?.call(),
          place: place,
          margin: StandingCard.margin,
          growth: _growing,
          child: card!,
        ),
      },
      child: card,
    );
  }
}
