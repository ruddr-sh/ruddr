import 'package:flutter/material.dart';

import 'still.dart';

/// Every duration the app moves for, and its one curve
/// (`docs/features/motion.md`).
///
/// No widget writes a duration or a curve of its own: each reads
/// [Motion.of], so the system's reduced motion reaches every transition.
@immutable
class Motion {
  const Motion._(this._instant);

  /// Motion as motion.md sets it.
  static const full = Motion._(false);

  /// Reduced motion: every transition reaches its end at once.
  static const instant = Motion._(true);

  /// The motion of [context]: [instant] while the system asks for less
  /// (Windows' Animation effects off, a Mac's or an iPhone's Reduce motion on,
  /// Android's Remove animations on), as `ReducedMotion` says over the app,
  /// [full] otherwise.
  ///
  /// [instant] too in what's brought up to date out of sight ([Still]).
  static Motion of(BuildContext context) =>
      Still.of(context) || MediaQuery.disableAnimationsOf(context)
      ? instant
      : full;

  /// The one curve, easing out: app.css's `--ease`, `cubic-bezier(.2, 0, 0, 1)`.
  static const Curve curve = Easing.standard;

  /// The one curve for what runs backward, such as a fold or a fade out, so it
  /// eases out too.
  static const Curve reverseCurve = FlippedCurve(curve);

  /// [parent] on the one curve both ways. Its owner disposes it.
  static CurvedAnimation curved(Animation<double> parent) {
    return CurvedAnimation(
      parent: parent,
      curve: curve,
      reverseCurve: reverseCurve,
    );
  }

  final bool _instant;

  /// The quickest change of state, where motion.md's durations start.
  Duration get quick => _of(120);

  /// The least a chat's fade takes once what its building took is taken off it
  /// (motion.md, *Opening a chat*; A692), so that it never pops.
  Duration get leastFade => _of(60);

  /// A small change of state: a hover, a fill, a colour.
  Duration get short => _of(160);

  /// The step between [short] and [long].
  Duration get medium => _of(220);

  /// A scrollbar's thumb or line going where it belongs, once what it
  /// measures was taller or shorter than estimated (scroll.md, *Motion*).
  Duration get correction => _of(240);

  /// What travels across the window.
  Duration get long => _of(280);

  /// A working agent's avatar rising, then falling as long again (app.css's
  /// `av-bob`). With the composer's caret and [turn], the loops motion.md
  /// allows.
  Duration get bob => _of(1400);

  /// One round of a working agent's glance aside and back (app.css's
  /// `av-look`).
  Duration get look => _of(6000);

  /// One round of an icon that asked for work, which turns until the work
  /// is done, at a steady rate (motion.md, *Nothing else moves*), as This
  /// PC's ↻ while the disk is measured (page 66's `turn`) and the sign-in's
  /// mark while your browser signs you in (design page 79's `.si-spin`).
  /// None under reduced motion, where it doesn't turn.
  Duration get turn => _of(900);

  /// One round of the light that goes over the bar of what's read step by
  /// step, as a review's (design page 138's `p8-sweep`). None under reduced
  /// motion, where none goes.
  Duration get sweep => _of(1600);

  /// The loops' curve, app.css's `ease-in-out`: a loop has no end to ease
  /// out to.
  static const Curve loopCurve = Curves.easeInOut;

  /// How long a loop stands between its steps: 20 to the second, not at
  /// every frame, as a browser moves such a loop's layer without drawing it
  /// again (avatars.md, *Light on the GPU*).
  static const loopStep = Duration(milliseconds: 50);

  /// How far a landing glides once it has jumped from far (motion.md, *The
  /// review*: landing far down the page jumps, then glides over the last
  /// 120 px), as the way to a thread's latest does too.
  static const landingGlide = 120.0;

  /// How long the pointer rests on what a hover opens before it shows,
  /// everywhere (`HoverRest`; A259; the owner, 2026-12-07: "Hover is
  /// showing too fast, everywhere"): a chat row's card, a review's blame
  /// and a name's definition, Reopen's list and the rest. A wait, not a
  /// motion, so under reduced motion too, long enough that passing over
  /// shows none.
  static const hoverDelay = Duration(milliseconds: 500);

  /// How long the pointer rests on a margin's card before it opens whole
  /// (threads.md, *Answered is its line*; threads/p9 B), by the one rule of
  /// what a hover opens with a wait of its own (`HoverRest`): a wait, not a
  /// motion, so under reduced motion too, so that passing over cards opens
  /// none.
  static const cardRest = Duration(milliseconds: 150);

  /// How long Pause all and Resume all are held before they pull (shell.md,
  /// *A handbrake, not a button*): a second, under reduced motion too, as
  /// the hold is no motion but what makes them hard to pull by accident.
  /// And how long a page's question's ring and line hold in an option's
  /// state, between their fades in and out (asks/p1 n3).
  static const holdFor = Duration(seconds: 1);

  /// How long the hold's fill takes as it measures [holdFor]: all of it, or
  /// none under reduced motion, which fills it at once.
  Duration get hold => _instant ? Duration.zero : holdFor;

  /// The hold's fill's curve, the one place the curve gives way (motion.md,
  /// *Pause all and Resume all*): linear, because the fill measures the
  /// hold.
  static const Curve holdCurve = Curves.linear;

  Duration _of(int milliseconds) {
    return _instant ? Duration.zero : Duration(milliseconds: milliseconds);
  }
}
