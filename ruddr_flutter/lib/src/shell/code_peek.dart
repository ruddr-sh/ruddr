import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../model/highlight.dart';
import '../theme/motion.dart';
import 'review_code.dart';

// A definition's peek, as a pane of code holds it (A102; lifted from the
// review's pane for Files' code, A118): asked for on a name, by Ctrl+click
// or F12, it grows open under the name's line and folds back there as it
// closes (motion.md, *The review*), the code gliding to show it whole.

/// A definition's peek under the line that names it, by that line's row
/// ([under]), what it reads, and what it was asked over ([at]), which the
/// pane reads to keep it or let it go as the code changes under it.
typedef CodePeekHeld<A> = ({Object under, CodePeekRead read, A at});

/// A definition's peek as [ReviewCode] draws it, [grown] of the way.
typedef CodePeekDrawn = ({Object under, CodePeekRead read, double grown});

/// A pane of code's definition's peek: the one held, growing open as it
/// comes and folding back as it goes, the name the pointer rests on, which
/// F12 takes to its definition, and the asks, so that a reply that comes
/// after a later ask, or after Close, opens none.
mixin CodePeeks<W extends StatefulWidget, A> on State<W>, TickerProvider {
  /// The peek held, while one is.
  CodePeekHeld<A>? peekHeld;

  /// How far it has grown open.
  late final AnimationController peekIn = AnimationController(vsync: this)
    ..addListener(_peekMoved);
  late final CurvedAnimation _peekInCurved = Motion.curved(peekIn);

  /// How many times a peek was asked for or closed.
  int _peekAsks = 0;

  /// The name the pointer rests on in the code, which F12 takes to its
  /// definition.
  ({CodeLine row, CodeToken name})? restName;

  void _peekMoved() => setState(() {});

  /// Paces it as [context]'s motion says, from its dependencies.
  void pacePeek() => peekIn.duration = Motion.of(context).medium;

  /// Lets its animation go, as the pane goes.
  void disposePeek() {
    _peekInCurved.dispose();
    peekIn.dispose();
  }

  /// The peek read ahead, by what it was read for, as Ctrl+hover showed its
  /// name as a link (A129).
  ({Object key, Future<({CodePeekRead read, A at})?> read})? _ahead;

  /// Reads the peek for [key], a name on its line, ahead with [read], as
  /// Ctrl+hover shows it as a link, so that the click on it opens it at
  /// once ([askPeek]); one read ahead already for it is kept, while it
  /// hasn't failed.
  void readPeekAhead(
    Object key,
    Future<({CodePeekRead read, A at})?> Function() read,
  ) {
    if (_ahead?.key == key) return;
    final reading = read();
    _ahead = (key: key, read: reading);
    // A read that fails is let go, so that the next asks again.
    reading.then<void>(
      (_) {},
      onError: (Object _) {
        if (identical(_ahead?.read, reading)) _ahead = null;
      },
    );
  }

  /// Asks for the peek under the row [under]: what was read ahead for
  /// [key], else what [read] reads, given whether this ask is still the
  /// last, the pane still there, as it does too once what was read ahead
  /// failed; none, or an error, opens none. It grows open from under the
  /// line, and [onShown] runs once it's laid out, as the code glides to it.
  Future<void> askPeek(
    Object under,
    Future<({CodePeekRead read, A at})?> Function(bool Function() asked) read, {
    required VoidCallback onShown,
    Object? key,
  }) async {
    final ask = ++_peekAsks;
    bool asked() => mounted && ask == _peekAsks;
    Future<({CodePeekRead read, A at})?> readAgainOnFailure(
      Future<({CodePeekRead read, A at})?> ahead,
    ) async {
      try {
        return await ahead;
      } catch (_) {
        return asked() ? read(asked) : null;
      }
    }

    try {
      final ahead = _ahead;
      final shown = await (key != null && ahead?.key == key
          ? readAgainOnFailure(ahead!.read)
          : read(asked));
      if (shown == null || !asked()) return;
      setState(() => peekHeld = (under: under, read: shown.read, at: shown.at));
      unawaited(peekIn.forward(from: 0));
      WidgetsBinding.instance.addPostFrameCallback((_) => onShown());
    } catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'ruddr',
          context: ErrorDescription("while opening a name's definition"),
        ),
      );
    }
  }

  /// Folds the peek back under its line, then takes it away, unless
  /// another was asked for meanwhile; a definition still on its way opens
  /// none.
  void closePeek() {
    final closing = ++_peekAsks;
    if (peekHeld == null) return;
    peekIn.reverse().whenCompleteOrCancel(() {
      if (mounted && closing == _peekAsks) setState(() => peekHeld = null);
    });
  }

  /// Takes the peek away at once, after this frame, as the code no longer
  /// shows what it was asked over; one on its way opens none.
  void dropPeek() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || peekHeld == null) return;
      _peekAsks++;
      peekIn.value = 0;
      setState(() => peekHeld = null);
    });
  }

  /// Whether Escape closes the peek: one standing, not already closing,
  /// that [rows] draw.
  bool peekCloses(List<CodeRow> rows) =>
      peekHeld != null &&
      peekIn.status != AnimationStatus.reverse &&
      rows.any((row) => row is CodePeek);

  /// [held] as the code draws it now, as far as it has grown.
  CodePeekDrawn? peekGrowing(CodePeekHeld<A>? held) => held == null
      ? null
      : (under: held.under, read: held.read, grown: _peekInCurved.value);

  /// [held] as the code rests once it has grown, where a glide aims; none
  /// while it closes.
  CodePeekDrawn? peekSettled(CodePeekHeld<A>? held) =>
      held == null || peekIn.status == AnimationStatus.reverse
      ? null
      : (under: held.under, read: held.read, grown: 1);

  /// Glides [scroll] so that the peek stands whole in sight in [settled],
  /// laid at [offsets], its line staying in sight above it, as it grows
  /// open.
  void revealPeek(
    List<CodeRow> settled,
    List<double> offsets,
    ScrollController scroll,
  ) {
    final held = peekHeld;
    if (!mounted || held == null || !scroll.hasClients) return;
    final at = settled.indexWhere(
      (row) => row is CodePeek && row.under == held.under,
    );
    if (at < 1 || at >= offsets.length) return;
    final position = scroll.position;
    final line = offsets[at - 1];
    final foot = offsets[at] + settled[at].height;
    final seen = position.pixels + position.viewportDimension;
    if (foot <= seen) return;
    final double to = math.min(
      foot - position.viewportDimension + codeLineHeight,
      line - codeLineHeight,
    );
    if (to <= position.pixels) return;
    final glide = Motion.of(context).medium;
    if (glide == Duration.zero) return scroll.jumpTo(to);
    unawaited(scroll.animateTo(to, duration: glide, curve: Motion.curve));
  }

  /// F12 opens the definition of the name the pointer rests on, as
  /// Ctrl+click on it does, through [open]: whether [event] was it.
  bool peekKey(
    KeyEvent event,
    void Function(CodeLine row, CodeToken name) open,
  ) {
    if (event is! KeyDownEvent || event.logicalKey != LogicalKeyboardKey.f12) {
      return false;
    }
    final rest = restName;
    if (rest == null) return false;
    open(rest.row, rest.name);
    return true;
  }
}
