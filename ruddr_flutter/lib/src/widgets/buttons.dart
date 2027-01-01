import 'package:flutter/material.dart';

import '../theme/palette.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import 'control.dart';
import 'count_pill.dart';
import 'glyph.dart';
import 'tip.dart';
import 'touch_target.dart' show minTouch;
import 'turning.dart';
import 'whole_pixels.dart' show PixelBorder;

/// An icon alone in ink with round ends, a circle, its [glyph] in the
/// page's colour (the chat page's `.btn.primary.send`): what you do on your
/// own time, as Send is and the review's compact Mark and go to the next
/// (p4 A; A155), gold staying for what waits on you. On hover the page
/// mixes in 14% of the page's ground. [size] is its width and height: 28
/// px with the small icon, or larger with the regular one, or smaller with
/// a smaller icon. Its touch on the phone takes [least] across and down at
/// the least, reaching [reach] past it; a click on the desktop takes it
/// [near] past its circle.
class InkIconButton extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Control(
      onTap: onPressed,
      onSecondaryTap: onSecondaryTap,
      onLongPress: onLongPress,
      label: label,
      least: least,
      reach: reach,
      near: near,
      // Turning off fades it over the change of state's time.
      on: onPressed == null,
      builder: (context, look, icon) => Opacity(
        opacity: 1 - .55 * look.on,
        child: SizedBox.square(
          dimension: size,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Color.lerp(palette.ink, palette.page, .14 * look.hover),
              shape: BoxShape.circle,
            ),
            child: Center(child: icon),
          ),
        ),
      ),
      child: Glyph(
        glyph,
        size: size > 28
            ? 16
            : size < 28
            ? 12
            : 14,
        color: palette.page,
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
/// soft ground, a toggle [pressed] on the raised ground. With nothing to do
/// it is drawn faded (`.btn.off`). Another
/// [glyph] cross-fades in as it turns, as a model's eye does in Providers
/// (motion.md: a small change of state). While the work it asked for runs,
/// its icon turns ([turning]). Every one has its tip
/// (navigation.md, rule 1; L270), through the app's one [Tip]: its [label],
/// or the [tip] given, with the [keys] that do what it does, on hover on the
/// desktop and on a long press on the phone.
class IconButtonGhost extends StatelessWidget {
  const IconButtonGhost({
    super.key,
    required this.glyph,
    required this.label,
    this.tip,
    this.keys,
    this.also,
    this.small = true,
    this.least = false,
    this.side,
    this.color,
    this.on = false,
    this.pressed,
    this.turning = false,
    this.shown,
    this.firstClickOnly = false,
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

  /// What a click on it does with a key held, in its tip there ([Tip.also]).
  final String? also;

  /// Whether it is `.btn.sm.icon` with a small icon (`.ico.s`): 24 px with a
  /// 14 px icon, instead of 28 px with a 16 px one.
  final bool small;

  /// Whether it is a tab's ✕ (design page 19's `.tab .x`), discreet: 16 px
  /// with a 10 px icon in the fourth ink, whatever [small] says (L322).
  final bool least;

  /// How wide and tall it is where its line holds no other, as beside a
  /// column's name, its icon [_iconShare] of it; null for its own.
  final double? side;
  static const _iconShare = .6;

  /// How wide and tall it is, [least], else [small] or not.
  static double sideOf({required bool small, bool least = false}) =>
      least ? 16 : (small ? 24 : 28);

  /// Its icon's ink: the second, the fourth when [least], unless given.
  final Color? color;

  /// Whether what it holds is on, as a chat's pin to its subscription (the
  /// limits page's `.pinb.on`): the accent's soft ground under it, and its
  /// icon in ink.
  final bool on;

  /// Whether it's a toggle pressed, as a code view's Wrap while its lines
  /// wrap and Whole file while the file shows whole (page 93's `.wf`, rule
  /// 24): on the raised ground, its icon in ink; never the accent's,
  /// which is for what needs you, as it presses or lets go. Null for a
  /// button that's no toggle.
  final bool? pressed;

  /// Whether the work it asked for runs, as This PC's ↻ while the disk is
  /// measured: its icon turns until it's done ([Turning]; motion.md,
  /// *Nothing else moves*).
  final bool turning;

  /// For one that shows and hides, as a Collaborators row's ✕ as the
  /// pointer rests on its row, whether it shows ([Control.shown]): null for
  /// one that always shows.
  final bool? shown;

  /// Whether it takes a click only as its first ([Control.firstClickOnly]).
  final bool firstClickOnly;

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final enabled = onPressed != null;
    final side = this.side ?? sideOf(small: small, least: least);
    return Control(
      onTap: onPressed,
      firstClickOnly: firstClickOnly,
      shown: shown,
      label: label,
      tip: tip ?? label,
      keys: keys,
      also: also,
      tipOnPhone: true,
      // Turning on or off takes its ground and its ink over the change of
      // state's time, as a hover does (motion.md).
      on: on || (pressed ?? false),
      toggled: pressed,
      face: glyph,
      builder: (context, look, _) => Opacity(
        // Whether it has anything to do is known with the first list, and
        // shows at once, as that list does.
        opacity: enabled ? 1 : .45,
        child: SizedBox.square(
          dimension: side,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Color.lerp(
                palette.hoverRaised.withValues(
                  alpha: palette.hoverRaised.a * look.hover,
                ),
                // A toggle's ground, whether it's pressed or fading as
                // it lets go.
                pressed == null ? palette.accentSoft : palette.hoverRaised,
                look.on,
              ),
              // A control, by its side (look.md, *Buttons*).
              borderRadius: BorderRadius.circular(
                Radii.control(this.side ?? sideOf(small: small)),
              ),
            ),
            child: Center(
              child: Turning(
                turning: turning,
                child: look.crossed<GlyphData>(
                  (glyph) => Glyph(
                    glyph,
                    size: this.side != null
                        ? side * _iconShare
                        : least
                        ? 10
                        : small
                        ? 14
                        : 16,
                    color: Color.lerp(
                      color ?? (least ? palette.ink4 : palette.ink2),
                      palette.ink,
                      look.on,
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

  /// On the page's ground, within a line: Start on an issue, and the chat
  /// that works on it in its place (design page 106's `.sbtn`).
  edged,

  /// As [plain], in the negative's ink: what can't be undone.
  danger,

  /// As [ghost], in the negative's ink: what takes something away with an
  /// Undo, as a routine's Delete (design page 117's `.rto`; A477).
  ghostDanger,

  /// On the negative, as [primary] is on the accent: a sheet's last word
  /// on what can't be undone, as Delete's (design page 17's `.neg-btn`).
  negative,
}

/// A button with its words, and an icon before them when it has one, or
/// after them as [after] (app.css's `.btn`, small as `.btn.sm`, and as
/// wide as its place as `.btn.wide`). With nothing to do it is drawn faded
/// (`.btn.off`).
class Button extends StatelessWidget {
  const Button({
    super.key,
    required this.label,
    this.glyph,
    this.face,
    this.after,
    this.look = ButtonLook.plain,
    this.small = false,
    this.wide = false,
    this.across = false,
    this.tall = false,
    this.large = false,
    this.keys,
    this.detail,
    this.count,
    this.fill = 0,
    this.cuts = false,
    this.floats = false,
    this.onPress,
    this.firstClickOnly = false,
    this.onPressed,
  });

  final String label;
  final GlyphData? glyph;

  /// A chat's face before its words, in its [glyph]'s place.
  final Widget? face;

  /// Whether its words end in … where its place, which must have a width, is
  /// narrower than they are, as many options' do under a decision's box. A
  /// [wide] or a [large] one's always do.
  final bool cuts;

  /// Whether it floats over what scrolls under it, as Post review over a
  /// phone's list: it stands on the page's ground, so that it looks as it does
  /// on the page, faded too, and nothing under it shows through (review.md,
  /// *Post review*).
  final bool floats;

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

  /// Whether it takes a click only as its first ([Control.firstClickOnly]).
  final bool firstClickOnly;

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
  /// as its place, 42 px tall, its words larger, in its middle, shrinking
  /// within it where they don't fit.
  final bool wide;

  /// Whether it is as wide as its place, its words in its middle, at its
  /// own height, as the R's offer's Start 7 days free (design page 110's
  /// `.of-card .btn`; A438).
  final bool across;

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

  /// A [wide] one's height.
  static const wideHeight = 42.0;

  /// A [large] one's height, and the room between its parts.
  static const largeHeight = 52.0;
  static const _largeGap = 10.0;

  /// The icon before its words, and the room after it.
  static const _glyphSize = 14.0;
  static const _glyphGap = 6.0;

  /// The icon [after] its words, and the room before it.
  static const _afterSize = 14.0;
  static const _afterGap = 4.0;

  /// How wide a button of [label], with [glyph] before it and an icon
  /// [after] it when given, is drawn under [context], small as [small]: the
  /// room a row keeps for one that stands over it, or beside its other parts.
  static double widthOf(
    BuildContext context,
    String label, {
    bool small = false,
    GlyphData? glyph,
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
          (glyph == null ? 0 : _glyphSize + _glyphGap) +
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
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final enabled = onPressed != null;
    final (ground, hover, ink) = switch (look) {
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
      ButtonLook.edged => (palette.page, palette.hoverRaised, palette.ink),
      ButtonLook.danger => (
        palette.hoverRaised,
        palette.accentSoft,
        palette.negative,
      ),
      ButtonLook.ghostDanger => (
        palette.hoverRaised.withValues(alpha: 0),
        palette.hoverRaised,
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
    final grounded = switch (look) {
      ButtonLook.primary || ButtonLook.ink || ButtonLook.negative => true,
      _ => false,
    };
    final fill = this.fill.clamp(0.0, 1.0);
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

    final fontSize = wide || large
        ? FontSizes.l
        : tall
        ? 14.0
        : Button._labelStyle(small).fontSize!;
    // As tall as its words need, where the phone's text is larger (A496).
    final height = TextSize.box(
      context,
      large
          ? Button.largeHeight
          : wide
          ? Button.wideHeight
          : tall
          ? 40
          : small
          ? Button.smallHeight
          : Button.height,
      fontSize: fontSize,
      height: 1,
    );
    final after = this.after;
    // One as wide as its place, and one with an icon after its words, end
    // them in … where they don't fit.
    final cuts = this.cuts || wide || large || after != null;
    final words = Text(
      label,
      maxLines: cuts ? 1 : null,
      overflow: cuts ? TextOverflow.ellipsis : null,
      style: Button._labelStyle(small).copyWith(color: ink, fontSize: fontSize),
    );
    final count = this.count;
    // With the phone's text larger, all it says shrinks to fit where its
    // place is too narrow for it, as a wide one's words do.
    final shrinks = !wide && (large || !cuts) && TextSize.larger(context);
    return Control(
      onTap: onPressed,
      onPress: onPress,
      firstClickOnly: firstClickOnly,
      value: count?.toString(),
      // Its words are no part of a selection around it, such as the
      // thread's.
      words: ControlWords.apart,
      builder: (context, fade, said) {
        final row = shrinks
            ? FittedBox(fit: BoxFit.scaleDown, child: said)
            : said;
        // Every look's corners its height's (look.md, *Corners*).
        final corners = BorderRadius.circular(Radii.control(height));
        final drawn = Opacity(
          opacity: enabled ? 1 : .45,
          child: ConstrainedBox(
            constraints: BoxConstraints.tightFor(
              width: wide || large || across ? double.infinity : null,
              height: height,
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: fill > 0 ? null : Color.lerp(ground, hover, fade.hover),
                gradient: fill > 0 ? filled(fade.hover) : null,
                border: look == ButtonLook.edged
                    ? PixelBorder.allOf(context, color: palette.line2)
                    : null,
                borderRadius: corners,
              ),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: tall || large
                      ? 18
                      : Button._padding(small, look: look),
                ),
                child: wide || large || across ? Center(child: row) : row,
              ),
            ),
          ),
        );
        return floats
            ? DecoratedBox(
                decoration: BoxDecoration(
                  color: palette.page,
                  borderRadius: corners,
                ),
                child: drawn,
              )
            : drawn;
      },
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (face case final face?) ...[
            face,
            const SizedBox(width: 6),
          ] else if (glyph case final glyph?) ...[
            Glyph(glyph, size: large ? 18 : Button._glyphSize, color: ink),
            SizedBox(width: large ? Button._largeGap : Button._glyphGap),
          ],
          // A wide one's words shrink within it where they don't fit, as on
          // a narrow phone with its largest text, never cut (L513).
          if (wide)
            Flexible(
              child: FittedBox(fit: BoxFit.scaleDown, child: words),
            )
          else if (cuts)
            Flexible(child: words)
          else
            words,
          if (after != null) ...[
            const SizedBox(width: Button._afterGap),
            Glyph(after, size: Button._afterSize, color: ink),
          ],
          if (detail case final detail?) ...[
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
                  color: look == ButtonLook.ink
                      ? Color.lerp(palette.ink, palette.page, .26)
                      : palette.hoverRaised,
                  borderRadius: BorderRadius.circular(Radii.round),
                ),
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  height: 1,
                  color: look == ButtonLook.ink ? palette.page : palette.ink2,
                ),
              ),
            ),
          ],
          if (keys case final keys?) ...[
            const SizedBox(width: 8),
            KeyWords(
              keys,
              style: Button._labelStyle(
                small,
              ).copyWith(color: ink.withValues(alpha: ink.a * .62)),
            ),
          ],
        ],
      ),
    );
  }
}

/// The buttons at a sheet's or a panel's foot, side by side at its end, or
/// at its two ends when [apart], 8 px between them. Where they don't fit on
/// one line, as on a narrow phone with large text, they stand one under
/// another at its end, in their order, each whole (A496).
class FootButtons extends StatelessWidget {
  const FootButtons({super.key, this.apart = false, required this.children});

  /// Whether the first stands at the foot's start and the last at its end.
  final bool apart;

  final List<Widget> children;

  /// The room between them, either way.
  static const _gap = 8.0;

  @override
  Widget build(BuildContext context) => OverflowBar(
    alignment: apart ? MainAxisAlignment.spaceBetween : MainAxisAlignment.end,
    spacing: _gap,
    overflowSpacing: _gap,
    overflowAlignment: OverflowBarAlignment.end,
    children: children,
  );
}
