import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hooks/flutter_hooks.dart';

import '../theme/palette.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/control.dart';
import '../widgets/glyph.dart';
import '../widgets/reported.dart';
import '../widgets/view_swap.dart';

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
    this.onCopied,
  }) : glyph = null,
       onPressed = null,
       pressed = null,
       also = null,
       word = 'Copy';

  /// A message's action [label], drawn as Copy is with [glyph] still in
  /// its place, and its [label] as the phone's chip's word, which a press
  /// does through [onPressed].
  const CopyButton.action({
    super.key,
    required GlyphData this.glyph,
    required this.label,
    required VoidCallback this.onPressed,
    this.also,
    this.shown = true,
    this.chip = false,
    this.ghost = false,
    this.group,
    this.onHover,
    this.pressed,
    this.ground,
    this.groundPast = 0,
  }) : text = '',
       large = false,
       onCopied = null,
       word = label;

  /// What it copies.
  final String text;

  /// For [CopyButton.action], its glyph, what a press does and the
  /// chip's word; Copy's own otherwise.
  final GlyphData? glyph;
  final VoidCallback? onPressed;
  final String word;

  /// What a click on an action does with a key held, in its tip ([Tip.also]).
  final String? also;

  /// For an action that turns something on and off, as a code block's Wrap,
  /// whether it's on: it stands on the raised ground then, its glyph in ink, as
  /// a toggle pressed does ([IconButtonGhost.pressed]). Null for one that's no
  /// toggle.
  final bool? pressed;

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

  /// What follows once it copied, as a note's sheet goes (A657).
  final VoidCallback? onCopied;

  @override
  State<CopyButton> createState() => _CopyButtonState();
}

class _CopyButtonState extends State<CopyButton> {
  /// Whether it shows its check, for a moment once it has copied.
  var _copied = false;

  /// What brings the copy glyph back once the moment is over.
  Timer? _back;

  @override
  void dispose() {
    _back?.cancel();
    super.dispose();
  }

  /// Copies, and says so once the clipboard holds it: one that couldn't take
  /// it leaves everything as it was.
  Future<void> _copy() async {
    if (widget.onPressed case final press?) return press();
    try {
      await Clipboard.setData(ClipboardData(text: widget.text));
    } on PlatformException catch (error, stack) {
      reportError(error, stack, 'while copying');
      return;
    }
    if (!mounted) return;
    setState(() => _copied = true);
    _back?.cancel();
    _back = Timer(copiedFor, () => setState(() => _copied = false));
    widget.onCopied?.call();
  }

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final glyphSize = widget.large ? 16.0 : 14.0;
    final side = widget.large ? 28.0 : 24.0;
    // An action's own glyph, still; Copy's, its check crossing in once it
    // copied, and back once the moment is over.
    Widget glyphs(ControlLook look, Color? color) => look.crossed<GlyphData>(
      (glyph) => Glyph(glyph, size: glyphSize, color: color),
    );
    // How far it stands on its raised ground: under the pointer, or pressed.
    double lit(ControlLook look) =>
        widget.pressed == null ? look.hover : look.lit;
    // A control's, by its height: the chip's 24, else its side.
    final corners = BorderRadius.circular(
      Radii.control(widget.chip ? 24 : side),
    );
    final ground = widget.chip ? null : widget.ground;
    final group = widget.group;
    return Control(
      onTap: _copy,
      onHover: widget.onHover,
      shown: widget.shown,
      // Built while it shows and fades (A318): hidden, it is its node alone,
      // where it stands.
      rest: SizedBox.square(dimension: side),
      on: widget.pressed ?? false,
      toggled: widget.pressed,
      face: widget.glyph ?? (_copied ? Glyphs.check : Glyphs.copy),
      label: widget.label,
      tip: widget.label,
      also: widget.also,
      tipOnPhone: !widget.chip,
      // Its words are no part of what you select around it.
      words: widget.chip ? ControlWords.apart : ControlWords.join,
      around: ground == null && group == null
          ? null
          : (face) {
              // Its ground, under its hover's tint, reaching past it to the
              // edge, which is part of it: a click or a mouse's drag that
              // starts there is Copy's.
              if (ground != null) {
                final past = widget.groundPast;
                face = DecoratedBox(
                  decoration: BoxDecoration(
                    color: ground,
                    borderRadius: past > 0
                        ? BorderRadius.horizontal(left: corners.topLeft)
                        : corners,
                  ),
                  child: Padding(
                    padding: EdgeInsets.only(right: past),
                    child: face,
                  ),
                );
              }
              if (group != null) {
                face = TapRegion(groupId: group, child: face);
              }
              return face;
            },
      builder: (context, look, _) => widget.chip
          // `.btn.sm`, which takes the accent's tint when hovered.
          ? ConstrainedBox(
              constraints: BoxConstraints.tightFor(
                height: TextSize.box(context, 24, height: 1),
              ),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Color.lerp(
                    palette.hoverRaised,
                    palette.accentSoft,
                    look.hover,
                  ),
                  borderRadius: corners,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 9),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      glyphs(look, palette.ink),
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
                ),
              ),
            )
          : SizedBox.square(
              dimension: side,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: palette.hoverRaised.withValues(
                    alpha: palette.hoverRaised.a * lit(look),
                  ),
                  borderRadius: corners,
                ),
                child: Center(
                  child: glyphs(
                    look,
                    widget.ghost
                        ? palette.ink2
                        : Color.lerp(palette.ink3, palette.ink, lit(look)),
                  ),
                ),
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

/// A button whose [label] says that it copies [command], for you to run in a
/// terminal, with Copy's own check for a moment once it did ([copiedFor];
/// A510): gold, unless it takes another [look].
class CopiesCommand extends HookWidget {
  const CopiesCommand(
    this.command, {
    super.key,
    required this.label,
    this.look = ButtonLook.primary,
    this.small = false,
  });

  final String command;
  final String label;
  final ButtonLook look;
  final bool small;

  /// How wide a small one stands with [label].
  static double smallWidthOf(BuildContext context, String label) =>
      Button.widthOf(context, label, small: true, glyph: Glyphs.copy);

  @override
  Widget build(BuildContext context) {
    final copied = useState(0);
    useEffect(() {
      if (copied.value == 0) return null;
      return Timer(copiedFor, () => copied.value = 0).cancel;
    }, [copied.value]);
    final glyph = copied.value > 0 ? Glyphs.check : Glyphs.copy;
    final palette = Palette.of(context);
    return Button(
      label: label,
      face: SwapInPlace(
        child: Glyph(
          glyph,
          key: ValueKey(glyph),
          size: 14,
          color: look == ButtonLook.primary ? palette.onAccent : palette.ink,
        ),
      ),
      look: look,
      small: small,
      onPressed: () {
        Clipboard.setData(ClipboardData(text: command)).ignore();
        copied.value++;
      },
    );
  }
}
