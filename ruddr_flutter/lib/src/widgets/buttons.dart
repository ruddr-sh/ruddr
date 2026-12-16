import 'package:flutter/gestures.dart' show kPrimaryButton;
import 'package:flutter/material.dart';

import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import 'count_pill.dart';
import 'glyph.dart';
import 'state_fade.dart';
import 'tip.dart';
import 'touch_target.dart';
import 'turning.dart';
import 'unselected.dart';

/// An icon alone in ink with round ends, a circle, its [glyph] in the
/// page's colour (the chat page's `.btn.primary.send`): what you do on your
/// own time, as Send is and the review's compact Mark and go to the next
/// (p4 A; A155), gold staying for what waits on you. On hover the page
/// mixes in 14% of the page's ground. [size] is its width and height: 28
/// px with the small icon, or larger with the regular one, or smaller with
/// a smaller icon. Its touch on the phone takes [least] across and down at
/// the least, reaching [reach] past it; a click on the desktop takes it
/// [near] past its circle.
class InkIconButton extends StatefulWidget {
  const InkIconButton({
    super.key,
    required this.glyph,
    required this.label,
    required this.onPressed,
    this.onSecondaryTap,
    this.onLongPress,
    this.size = 28,
    this.least = minTouch,
    this.reach = EdgeInsets.zero,
    this.near,
  });

  final GlyphData glyph;

  /// What it does, for screen readers.
  final String label;

  /// What a click on it does; while it's null, it fades over the change of
  /// state's time (motion.md), as an off button does, and does nothing.
  final VoidCallback? onPressed;
  final VoidCallback? onSecondaryTap;
  final VoidCallback? onLongPress;
  final double size;
  final double least;
  final EdgeInsets reach;
  final double? near;

  @override
  State<InkIconButton> createState() => _InkIconButtonState();
}

class _InkIconButtonState extends State<InkIconButton> {
  var _hovered = false;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final size = widget.size;
    final enabled = widget.onPressed != null;
    return TouchTarget(
      least: widget.least,
      reach: widget.reach,
      near: widget.near,
      child: Semantics(
        button: true,
        enabled: enabled,
        label: widget.label,
        child: MouseRegion(
          cursor: enabled ? SystemMouseCursors.click : MouseCursor.defer,
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() => _hovered = false),
          child: GestureDetector(
            onTap: widget.onPressed,
            onSecondaryTap: widget.onSecondaryTap,
            onLongPress: widget.onLongPress,
            child: StateFade(
              on: !enabled,
              builder: (context, off, button) =>
                  Opacity(opacity: 1 - .55 * off, child: button),
              child: StateFade(
                on: _hovered && enabled,
                builder: (context, t, glyph) => Container(
                  width: size,
                  height: size,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Color.lerp(palette.ink, palette.page, .14 * t),
                    shape: BoxShape.circle,
                  ),
                  child: glyph,
                ),
                child: Glyph(
                  widget.glyph,
                  size: size > 28
                      ? 16
                      : size < 28
                      ? 12
                      : 14,
                  color: palette.page,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// What screen readers find of an [IconButtonGhost] that is hidden and
/// isn't built, as a waiting note's Edit and Delete at rest (A318): its
/// [label], a button they can press, where it stands at its side, with
/// nothing drawn.
class IconButtonAtRest extends StatelessWidget {
  const IconButtonAtRest({
    super.key,
    required this.label,
    this.onPressed,
    this.small = true,
  });

  final String label;
  final VoidCallback? onPressed;

  /// [IconButtonGhost.small].
  final bool small;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    enabled: onPressed != null,
    label: label,
    onTap: onPressed,
    child: SizedBox.square(dimension: IconButtonGhost.sideOf(small: small)),
  );
}

/// A button that is its icon alone, on no ground until hovered (app.css's
/// `.btn.icon.ghost`, small as `.btn.sm.icon.ghost`), [on] on the accent's
/// soft ground. With nothing to do it is drawn faded (`.btn.off`). Another
/// [glyph] cross-fades in as it turns, as a model's eye does in Providers
/// (motion.md: a small change of state). While the work it asked for runs,
/// its icon turns ([turning]). Every one has its tip
/// (navigation.md, rule 1; L270), through the app's one [Tip]: its [label],
/// or the [tip] given, with the [keys] that do what it does, on hover on the
/// desktop and on a long press on the phone.
class IconButtonGhost extends StatefulWidget {
  const IconButtonGhost({
    super.key,
    required this.glyph,
    required this.label,
    this.tip,
    this.keys,
    this.small = true,
    this.least = false,
    this.color,
    this.on = false,
    this.turning = false,
    this.onPressed,
  });

  final GlyphData glyph;

  /// What it does, for screen readers (the page's `aria-label`), and its
  /// tip unless [tip] says more.
  final String label;

  /// Its tip, where it says more than its [label], as Open in VS Code's
  /// line.
  final String? tip;

  /// The keys that do what it does, named in its tip on the desktop.
  final SingleActivator? keys;

  /// Whether it is `.btn.sm.icon` with a small icon (`.ico.s`): 24 px with a
  /// 14 px icon, instead of 28 px with a 16 px one.
  final bool small;

  /// Whether it is a tab's ✕ (design page 19's `.tab .x`), discreet: 16 px
  /// with a 10 px icon in the fourth ink, whatever [small] says (L322).
  final bool least;

  /// How wide and tall it is, [least], else [small] or not.
  static double sideOf({required bool small, bool least = false}) =>
      least ? 16 : (small ? 24 : 28);

  /// Its icon's ink: the second, the fourth when [least], unless given.
  final Color? color;

  /// Whether what it holds is on, as a chat's pin to its subscription (the
  /// limits page's `.pinb.on`): the accent's soft ground under it, and its
  /// icon in ink.
  final bool on;

  /// Whether the work it asked for runs, as This PC's ↻ while the disk is
  /// measured: its icon turns until it's done ([Turning]; motion.md,
  /// *Nothing else moves*).
  final bool turning;

  final VoidCallback? onPressed;

  @override
  State<IconButtonGhost> createState() => _IconButtonGhostState();
}

class _IconButtonGhostState extends State<IconButtonGhost> {
  var _hovered = false;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final enabled = widget.onPressed != null;
    final tip = widget.tip ?? widget.label;
    // Its tip inside its touch room, which a touch beside it reaches, as
    // its press is.
    return TouchTarget(
      child: Tip(
        tip: tip,
        keys: widget.keys,
        onPhone: true,
        // Its label says it to screen readers already.
        excludeFromSemantics: tip == widget.label,
        child: Semantics(
          button: true,
          enabled: enabled,
          label: widget.label,
          child: MouseRegion(
            cursor: enabled ? SystemMouseCursors.click : MouseCursor.defer,
            onEnter: (_) => setState(() => _hovered = true),
            onExit: (_) => setState(() => _hovered = false),
            child: GestureDetector(
              onTap: widget.onPressed,
              // Whether it has anything to do is known with the first list, and
              // shows at once, as that list does.
              child: Opacity(
                opacity: enabled ? 1 : .45,
                // Turning on or off takes its ground and its ink over the
                // change of state's time, as a hover does (motion.md).
                child: StateFade.two(
                  on: widget.on,
                  also: _hovered && enabled,
                  builder: (context, on, t, _) => Container(
                    width: IconButtonGhost.sideOf(
                      small: widget.small,
                      least: widget.least,
                    ),
                    height: IconButtonGhost.sideOf(
                      small: widget.small,
                      least: widget.least,
                    ),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Color.lerp(
                        palette.hoverRaised.withValues(
                          alpha: palette.hoverRaised.a * t,
                        ),
                        palette.accentSoft,
                        on,
                      ),
                      // A control, by its side (look.md, *Buttons*).
                      borderRadius: BorderRadius.circular(
                        Radii.control(
                          IconButtonGhost.sideOf(small: widget.small),
                        ),
                      ),
                    ),
                    child: Turning(
                      turning: widget.turning,
                      child: AnimatedSwitcher(
                        duration: Motion.of(context).short,
                        switchInCurve: Motion.curve,
                        switchOutCurve: Motion.reverseCurve,
                        child: Glyph(
                          widget.glyph,
                          key: ValueKey(widget.glyph),
                          size: widget.least
                              ? 10
                              : widget.small
                              ? 14
                              : 16,
                          color: Color.lerp(
                            widget.color ??
                                (widget.least ? palette.ink4 : palette.ink2),
                            palette.ink,
                            on,
                          ),
                        ),
                      ),
                    ),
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

/// How a [Button] is drawn: app.css's `.btn`, `.btn.primary`, `.btn.ink`,
/// `.btn.ghost` and `.btn.danger`.
///
/// A place's first action takes [ink] or [primary] by what it does (shell.md,
/// *What you do on your own time is ink*): [ink] for what you do on your own
/// time, which nothing waits on, as Send, Post or Save; the accent, [primary],
/// for what answers what waits on you, as Allow, a decision's answer and a
/// check's Done, Resume after a stop, a card's Open and Reopen.
enum ButtonLook {
  /// On the raised ground, which takes the accent's tint when hovered.
  plain,

  /// On the accent: what answers what waits on you.
  primary,

  /// On the ink, its words in the page's ground, as the composer's Send
  /// (app.css's `.btn.ink`): what you do on your own time. Its corners are
  /// its size's, as every other look's (look.md, *Buttons*).
  ink,

  /// On no ground until hovered, muted.
  ghost,

  /// As [plain], in the negative's ink: what can't be undone.
  danger,

  /// On the negative, as [primary] is on the accent: a sheet's last word
  /// on what can't be undone, as Delete's (design page 17's `.neg-btn`).
  negative,
}

/// A button with its words, and an icon before them when it has one, or
/// after them as [after] (app.css's `.btn`, small as `.btn.sm`, and as
/// wide as its place as `.btn.wide`). With nothing to do it is drawn faded
/// (`.btn.off`).
class Button extends StatefulWidget {
  const Button({
    super.key,
    required this.label,
    this.glyph,
    this.after,
    this.look = ButtonLook.plain,
    this.small = false,
    this.wide = false,
    this.tall = false,
    this.large = false,
    this.keys,
    this.detail,
    this.count,
    this.fill = 0,
    this.onPress,
    this.onPressed,
  });

  final String label;
  final GlyphData? glyph;

  /// An icon after its words, as the › of what opens a step deeper, as a
  /// unit's item in its sheet (page 47's `.iall`; A225). Its words end in
  /// … where its place, which must have a width, is narrower than they are.
  final GlyphData? after;
  final ButtonLook look;

  /// How many it acts on, on a pill after its words, as Post review counts
  /// what it sends (review.md, round 4's `.btn .cn`): an ink one's on the
  /// ink's ground with a quarter of the page mixed in, any other's on the
  /// raised ground. Screen readers hear it as its value.
  final int? count;

  /// What a press does as it lands, with true, and as it lifts or is
  /// called off, with false, as a hold counts it: anywhere the button takes
  /// a touch, its touch room on the phone included.
  final ValueChanged<bool>? onPress;

  /// How much of it a hold has filled, from its start, under its words
  /// (app.css's `.btn.hold::before`): a primary or an ink one in its words'
  /// ink at 22%, any other in the negative's at 30%.
  final double fill;

  /// The keys that press it, named after its words in their ink, fainter,
  /// as the note dialog's Keep names Ctrl+Enter (design page 20's `.keep`).
  final SingleActivator? keys;

  /// Whether it is `.btn.sm`: 24 px tall instead of 28.
  final bool small;

  /// Whether it is `.btn.wide`, as the phone's decision's Choose: as wide
  /// as its place, 42 px tall, its words larger, in its middle.
  final bool wide;

  /// Whether it stands at a phone sheet's foot, as What's new's Close
  /// (design page 13's `.psheet .sheet-f .btn`): 40 px tall, with 18 px on
  /// each side of its words, which are 14 px.
  final bool tall;

  /// Whether it is the hold at a phone sheet's foot, as the machine's
  /// Pause all (design page 21's `.hold`; L129): as wide as its place,
  /// 52 px tall, its words 15 px and its icon 18, in its middle.
  final bool large;

  /// What it says after its words, muted, as `· 18 chats` (design page
  /// 21's `.hold small`).
  final String? detail;

  final VoidCallback? onPressed;

  /// A plain one's height, neither small, tall, wide nor large.
  static const height = 28.0;

  /// A [small] one's height.
  static const smallHeight = 24.0;

  /// A [large] one's height, and the room between its parts.
  static const largeHeight = 52.0;
  static const _largeGap = 10.0;

  /// The icon [after] its words, and the room before it.
  static const _afterSize = 14.0;
  static const _afterGap = 4.0;

  /// How wide a button of [label], with no icon before it and one [after]
  /// it when given, is drawn under [context], small as [small]: the room a
  /// row keeps for one that stands over it, or beside its other parts.
  static double widthOf(
    BuildContext context,
    String label, {
    bool small = false,
    GlyphData? after,
  }) {
    var style = DefaultTextStyle.of(context).style.merge(_labelStyle(small));
    if (MediaQuery.boldTextOf(context)) {
      style = style.merge(const TextStyle(fontWeight: FontWeight.bold));
    }
    final painter = TextPainter(
      text: TextSpan(text: label, style: style),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    try {
      return painter.width +
          2 * _padding(small) +
          (after == null ? 0 : _afterGap + _afterSize);
    } finally {
      painter.dispose();
    }
  }

  /// The room on each side of its words: an ink one's a little more
  /// (app.css's `.btn.ink`), but small.
  static double _padding(bool small, {ButtonLook look = ButtonLook.plain}) =>
      small
      ? 9
      : look == ButtonLook.ink
      ? 14
      : 12;

  /// How its words are set, but for their ink.
  static TextStyle _labelStyle(bool small) => TextStyle(
    fontSize: small ? FontSizes.s : FontSizes.m,
    fontWeight: FontWeight.w500,
    height: 1,
  );

  @override
  State<Button> createState() => _ButtonState();
}

class _ButtonState extends State<Button> {
  var _hovered = false;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final enabled = widget.onPressed != null;
    final (ground, hover, ink) = switch (widget.look) {
      ButtonLook.plain => (
        palette.hoverRaised,
        palette.accentSoft,
        palette.ink,
      ),
      // app.css mixes in 12% of the ink on hover.
      ButtonLook.primary => (
        palette.accent,
        Color.lerp(palette.accent, palette.ink, .12)!,
        palette.onAccent,
      ),
      // As Send's: the page mixes in 14% of the page's ground on hover.
      ButtonLook.ink => (
        palette.ink,
        Color.lerp(palette.ink, palette.page, .14)!,
        palette.page,
      ),
      ButtonLook.ghost => (
        palette.hoverRaised.withValues(alpha: 0),
        palette.hoverRaised,
        palette.ink2,
      ),
      ButtonLook.danger => (
        palette.hoverRaised,
        palette.accentSoft,
        palette.negative,
      ),
      ButtonLook.negative => (
        palette.negative,
        Color.lerp(palette.negative, palette.ink, .12)!,
        palette.onNegative,
      ),
    };
    // What stands on a ground of its own, the accent's, the ink's or the
    // negative's, takes the tint of its words for its hold, its detail and
    // its keys.
    final grounded = switch (widget.look) {
      ButtonLook.primary || ButtonLook.ink || ButtonLook.negative => true,
      _ => false,
    };
    final fill = widget.fill.clamp(0.0, 1.0);
    // Its ground, [t] of the way to its hover's, with the hold's fill over
    // its first [fill] of it.
    LinearGradient filled(double t) {
      final base = Color.lerp(ground, hover, t)!;
      final over = Color.alphaBlend(
        grounded
            ? ink.withValues(alpha: ink.a * .22)
            : palette.negative.withValues(alpha: .30),
        base,
      );
      return LinearGradient(
        colors: [over, over, base, base],
        stops: [0, fill, fill, 1],
      );
    }

    final wide = widget.wide;
    final large = widget.large;
    final height = large
        ? Button.largeHeight
        : wide
        ? 42.0
        : widget.tall
        ? 40.0
        : widget.small
        ? Button.smallHeight
        : Button.height;
    final onPress = widget.onPress;
    final after = widget.after;
    // A large one, as wide as its place, and one with an icon after its
    // words, end them in … where they don't fit.
    final cuts = large || after != null;
    final words = Text(
      widget.label,
      maxLines: cuts ? 1 : null,
      overflow: cuts ? TextOverflow.ellipsis : null,
      style: Button._labelStyle(widget.small).copyWith(
        color: ink,
        fontSize: wide || large
            ? FontSizes.l
            : widget.tall
            ? 14
            : null,
      ),
    );
    final count = widget.count;
    final face = Semantics(
      button: true,
      enabled: enabled,
      value: count?.toString(),
      child: MouseRegion(
        cursor: enabled ? SystemMouseCursors.click : MouseCursor.defer,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: widget.onPressed,
          child: Opacity(
            opacity: enabled ? 1 : .45,
            child: StateFade(
              on: _hovered && enabled,
              builder: (context, t, row) => Container(
                width: wide || large ? double.infinity : null,
                height: height,
                padding: EdgeInsets.symmetric(
                  horizontal: widget.tall || large
                      ? 18
                      : Button._padding(widget.small, look: widget.look),
                ),
                alignment: wide || large ? Alignment.center : null,
                decoration: BoxDecoration(
                  color: fill > 0 ? null : Color.lerp(ground, hover, t),
                  gradient: fill > 0 ? filled(t) : null,
                  // Every look's corners its height's (look.md, *Corners*).
                  borderRadius: BorderRadius.circular(Radii.control(height)),
                ),
                child: row,
              ),
              // Its words are no part of a selection around it, such as
              // the thread's.
              child: Unselected(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (widget.glyph case final glyph?) ...[
                      Glyph(glyph, size: large ? 18 : 14, color: ink),
                      SizedBox(width: large ? Button._largeGap : 6),
                    ],
                    if (cuts) Flexible(child: words) else words,
                    if (after != null) ...[
                      const SizedBox(width: Button._afterGap),
                      Glyph(after, size: Button._afterSize, color: ink),
                    ],
                    if (widget.detail case final detail?) ...[
                      SizedBox(width: large ? Button._largeGap : 6),
                      Text(
                        detail,
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: large ? 13 : FontSizes.s,
                          fontWeight: FontWeight.w400,
                          height: 1,
                          color: grounded
                              ? ink.withValues(alpha: ink.a * .62)
                              : palette.ink3,
                        ),
                      ),
                    ],
                    if (count != null) ...[
                      const SizedBox(width: 6),
                      ExcludeSemantics(
                        child: CountPill(
                          count,
                          across: 18,
                          side: 5,
                          decoration: BoxDecoration(
                            color: widget.look == ButtonLook.ink
                                ? Color.lerp(palette.ink, palette.page, .26)
                                : palette.hoverRaised,
                            borderRadius: BorderRadius.circular(Radii.round),
                          ),
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            height: 1,
                            color: widget.look == ButtonLook.ink
                                ? palette.page
                                : palette.ink2,
                          ),
                        ),
                      ),
                    ],
                    if (widget.keys case final keys?) ...[
                      const SizedBox(width: 8),
                      Text(
                        keyName(keys),
                        style: Button._labelStyle(
                          widget.small,
                        ).copyWith(color: ink.withValues(alpha: ink.a * .62)),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return TouchTarget(
      // Inside its touch room, which a touch near it reaches on the phone.
      child: onPress == null
          ? face
          : Listener(
              onPointerDown: (event) {
                if (event.buttons == kPrimaryButton) onPress(true);
              },
              onPointerUp: (_) => onPress(false),
              onPointerCancel: (_) => onPress(false),
              child: face,
            ),
    );
  }
}
