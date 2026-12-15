import 'package:flutter/widgets.dart';

import '../theme/motion.dart';

/// A small change of state, such as a hover or a choice, which takes 160 ms
/// (motion.md). It eases how far the state is on, from 0 to 1, and leaves the
/// colours to the theme: a theme that changes meanwhile is followed at once,
/// instead of being chased. While a finger holds it part of the way, [at],
/// it follows at once, and eases to [on] from there once let go.
///
/// It is one element, which eases in its own state: each of a row's
/// controls holds one, and builds it again with each build of the row.
class StateFade extends StatefulWidget {
  const StateFade({
    super.key,
    required this.on,
    required Widget Function(BuildContext context, double t, Widget? child)
    builder,
    this.child,
    this.at,
  }) : _one = builder,
       _two = null,
       also = null;

  /// Two states that change apart, as a control's choice and its hover, in
  /// the one element: [on] and [also], each eased over its own time, [also]
  /// by the second value its builder takes.
  const StateFade.two({
    super.key,
    required this.on,
    required bool this.also,
    required Widget Function(
      BuildContext context,
      double t,
      double also,
      Widget? child,
    )
    builder,
    this.child,
  }) : _one = null,
       _two = builder,
       at = null;

  final bool on;

  /// How far on a finger holds it, from 0 to 1; null while none does.
  final double? at;

  /// The second state of [StateFade.two]; null for a fade of one.
  final bool? also;

  /// Builds what the state shows, [on] by its `t` from 0 to 1, around
  /// [child].
  final Widget Function(BuildContext context, double t, Widget? child)? _one;

  /// Builds what the two states show, [on] by its `t` and [also] by its
  /// own, around [child].
  final Widget Function(
    BuildContext context,
    double t,
    double also,
    Widget? child,
  )?
  _two;

  /// What the state doesn't change, built once.
  final Widget? child;

  @override
  State<StateFade> createState() => _StateFadeState();
}

class _StateFadeState extends State<StateFade> with TickerProviderStateMixin {
  late final _Fade _on;
  _Fade? _also;

  double get _onEnd => widget.at ?? (widget.on ? 1 : 0);

  @override
  void initState() {
    super.initState();
    _on = _Fade(_onEnd);
    if (widget.also case final also?) _also = _Fade(also ? 1 : 0);
  }

  @override
  void didUpdateWidget(StateFade oldWidget) {
    super.didUpdateWidget(oldWidget);
    _ease(_on, _onEnd, held: widget.at != null);
    if (widget.also case final also?) {
      _ease(_also ??= _Fade(also ? 1 : 0), also ? 1 : 0, held: false);
    }
  }

  /// Eases [fade] to [end] from where it stands, unless it heads there
  /// already: over a small change of state's time, or at once while a
  /// finger [held] it.
  void _ease(_Fade fade, double end, {required bool held}) {
    if (end == fade.end) return;
    fade.ease(end, held ? Duration.zero : Motion.of(context).short, this);
  }

  void _moved() => setState(() {});

  @override
  void dispose() {
    _on.dispose();
    _also?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => switch (widget._two) {
    final two? => two(context, _on.t, _also!.t, widget.child),
    null => widget._one!(context, _on.t, widget.child),
  };
}

/// How far one state of a [StateFade] is on: eased on the one curve from
/// where it stood when its state last changed, its clock made with its
/// first change.
class _Fade {
  _Fade(double t) : _tween = Tween(begin: t, end: t);

  final Tween<double> _tween;
  AnimationController? _clock;
  CurvedAnimation? _eased;

  /// Where it heads.
  double get end => _tween.end!;

  /// Where it stands.
  double get t => switch (_eased) {
    final eased? => _tween.evaluate(eased),
    null => end,
  };

  /// Eases from where it stands to [end] over [time], [state] building
  /// again at each step.
  void ease(double end, Duration time, _StateFadeState state) {
    final clock = _clock ??= AnimationController(vsync: state)
      ..addListener(state._moved);
    final eased = _eased ??= CurvedAnimation(
      parent: clock,
      curve: Motion.curve,
    );
    _tween
      ..begin = _tween.evaluate(eased)
      ..end = end;
    clock
      ..duration = time
      ..value = 0
      ..forward();
  }

  void dispose() {
    _eased?.dispose();
    _clock?.dispose();
  }
}
