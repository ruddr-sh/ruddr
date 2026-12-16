import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/glyph.dart';
import '../widgets/shown_fade.dart';
import '../widgets/state_fade.dart';
import '../widgets/tip.dart';
import '../widgets/touch_target.dart';
import '../widgets/unselected.dart';

/// How long Copy shows its check once it has copied: a moment (chat.md,
/// *Hover and copy*). Reduced motion keeps it whole: it is how long the check
/// stays, not a motion.
const copiedFor = Duration(milliseconds: 1500);

/// Copy, which puts [text] on the clipboard and shows a check for a moment
/// ([copiedFor]), the two glyphs cross-fading (motion.md). It is the chat
/// page's `.cpy`, its glyph alone in ink-3, and in ink on the raised ground
/// under the pointer; as a [chip], `.btn.sm.cpy-chip`, its glyph and its
/// word on the raised ground, as the phone shows it beside a message's time;
/// or, as a [ghost], `.btn.sm.icon.ghost`, its glyph in ink-2 on the raised
/// ground under the pointer, as an item's actions are (shell.md). It fades in
/// while [shown] and out while not, taking no taps then, and is built only
/// while it shows or fades (A318); screen readers find it either way, by its
/// [label], and take its press. [CopyButton.action] is another of a
/// message's actions drawn as Copy is, as Reply in thread (threads.md).
class CopyButton extends StatefulWidget {
  const CopyButton({
    super.key,
    required this.text,
    required this.label,
    this.shown = true,
    this.chip = false,
    this.ghost = false,
    this.group,
    this.onHover,
    this.ground,
    this.groundPast = 0,
    this.large = false,
  }) : glyph = null,
       onPressed = null,
       word = 'Copy';

  /// A message's action [label], drawn as Copy is with [glyph] still in
  /// its place, and its [label] as the phone's chip's word, which a press
  /// does through [onPressed].
  const CopyButton.action({
    super.key,
    required GlyphData this.glyph,
    required this.label,
    required VoidCallback this.onPressed,
    this.shown = true,
    this.chip = false,
    this.ghost = false,
    this.group,
    this.onHover,
  }) : text = '',
       ground = null,
       groundPast = 0,
       large = false,
       word = label;

  /// What it copies.
  final String text;

  /// For [CopyButton.action], its glyph, what a press does and the
  /// chip's word; Copy's own otherwise.
  final GlyphData? glyph;
  final VoidCallback? onPressed;
  final String word;

  /// What it does, which screen readers say of it (the page's `aria-label`),
  /// and its tip, as every icon's (navigation.md, *Doors, menus and keys*,
  /// rule 1), a long press showing it on the phone too but on the chip,
  /// whose word says it (L270; A250). Its check says what it did.
  final String label;

  final bool shown;

  /// Whether it is the phone's chip, with its word, instead of its glyph
  /// alone.
  final bool chip;

  /// Whether its glyph keeps ink-2 under the pointer, as a ghost icon
  /// button's does, instead of going from ink-3 to ink.
  final bool ghost;

  /// The [TapRegion.groupId] of what it copies, so that a tap on it, or near
  /// it on the phone, is no tap outside that.
  final Object? group;

  /// Told when the pointer comes over it, and when it leaves.
  final ValueChanged<bool>? onHover;

  /// What it stands on, under its hover's tint, where what it floats over
  /// would run through its glyph, such as a code block's long line; none
  /// unless given.
  final Color? ground;

  /// How far its [ground] reaches past its right side, square there: out to
  /// the edge of what it floats over, so that nothing of that shows between
  /// them.
  final double groundPast;

  /// Whether it is `.btn.icon.ghost` at its full size, 28 px with a 16 px
  /// glyph, as an icon button beside it that isn't small, such as a flag's
  /// actions at its foot on the phone (A130); `.btn.sm` otherwise.
  final bool large;

  @override
  State<CopyButton> createState() => _CopyButtonState();
}

class _CopyButtonState extends State<CopyButton>
    with SingleTickerProviderStateMixin {
  late final _check = AnimationController(vsync: this);
  late final _checked = Motion.curved(_check);
  late final _unchecked = ReverseAnimation(_checked);

  /// What brings the copy glyph back once the moment is over.
  Timer? _back;

  var _hovered = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Reduced motion reaches a swap that starts after it.
    _check.duration = Motion.of(context).short;
  }

  @override
  void dispose() {
    _back?.cancel();
    _checked.dispose();
    _check.dispose();
    super.dispose();
  }

  void _copy() {
    if (widget.onPressed case final press?) return press();
    unawaited(Clipboard.setData(ClipboardData(text: widget.text)));
    unawaited(_check.forward());
    _back?.cancel();
    _back = Timer(copiedFor, () => unawaited(_check.reverse()));
  }

  void _hover(bool over) {
    setState(() => _hovered = over);
    widget.onHover?.call(over);
  }

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final glyphSize = widget.large ? 16.0 : 14.0;
    final side = widget.large ? 28.0 : 24.0;
    Widget glyphs(Color? color) => switch (widget.glyph) {
      // An action's own glyph, still.
      final glyph? => Glyph(glyph, size: glyphSize, color: color),
      // Copy's, its check cross-fading in once it copied.
      null => Stack(
        alignment: Alignment.center,
        children: [
          FadeTransition(
            opacity: _unchecked,
            child: Glyph(Glyphs.copy, size: glyphSize, color: color),
          ),
          FadeTransition(
            opacity: _checked,
            child: Glyph(Glyphs.check, size: glyphSize, color: color),
          ),
        ],
      ),
    };
    // A control's, by its height: the chip's 24, else its side.
    final corners = BorderRadius.circular(
      Radii.control(widget.chip ? 24 : side),
    );
    Widget button = MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => _hover(true),
      onExit: (_) => _hover(false),
      child: GestureDetector(
        onTap: _copy,
        child: StateFade(
          on: _hovered,
          builder: (context, t, _) => widget.chip
              // `.btn.sm`, which takes the accent's tint when hovered.
              ? Container(
                  height: 24,
                  padding: const EdgeInsets.symmetric(horizontal: 9),
                  decoration: BoxDecoration(
                    color: Color.lerp(
                      palette.hoverRaised,
                      palette.accentSoft,
                      t,
                    ),
                    borderRadius: corners,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      glyphs(palette.ink),
                      const SizedBox(width: 6),
                      Text(
                        widget.word,
                        style: TextStyle(
                          fontSize: FontSizes.s,
                          fontWeight: FontWeight.w500,
                          height: 1,
                          color: palette.ink,
                        ),
                      ),
                    ],
                  ),
                )
              : Container(
                  width: side,
                  height: side,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: palette.hoverRaised.withValues(
                      alpha: palette.hoverRaised.a * t,
                    ),
                    borderRadius: corners,
                  ),
                  child: glyphs(
                    widget.ghost
                        ? palette.ink2
                        : Color.lerp(palette.ink3, palette.ink, t),
                  ),
                ),
        ),
      ),
    );
    // Its ground, under its hover's tint, reaching past it to the edge.
    if (widget.ground case final ground? when !widget.chip) {
      final past = widget.groundPast;
      button = DecoratedBox(
        decoration: BoxDecoration(
          color: ground,
          borderRadius: past > 0
              ? BorderRadius.horizontal(left: corners.topLeft)
              : corners,
        ),
        child: Padding(
          padding: EdgeInsets.only(right: past),
          child: button,
        ),
      );
    }
    if (widget.group case final group?) {
      button = TapRegion(groupId: group, child: button);
    }
    return TouchTarget(
      active: widget.shown,
      // What screen readers find of it, shown or not, the one node as it
      // comes to show and goes, which their focus stays on.
      child: Semantics(
        container: true,
        button: true,
        label: widget.label,
        onTap: _copy,
        // Built while it shows and fades (A318): hidden, it is that node
        // alone, where it stands.
        child: ShownFade(
          shown: widget.shown,
          rest: SizedBox.square(dimension: side),
          // Its tip inside its touch room, which a touch beside it reaches,
          // as its press is.
          around: (faded) => Tip(
            tip: widget.label,
            onPhone: !widget.chip,
            excludeFromSemantics: true,
            // Its words are no part of what you select around it.
            child: ExcludeSemantics(child: Unselected(child: faded)),
          ),
          child: button,
        ),
      ),
    );
  }
}

/// Whether the message around it shows its Copy, hovered on the desktop or
/// tapped on the phone, which its code blocks' own Copy shows with (the chat
/// page draws them in its hover state alone).
class CopyShown extends InheritedWidget {
  const CopyShown({super.key, required this.shown, required super.child});

  final bool shown;

  /// Whether the message around [context] shows its Copy: not at all outside
  /// one.
  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CopyShown>()?.shown ?? false;

  @override
  bool updateShouldNotify(CopyShown oldWidget) => shown != oldWidget.shown;
}
