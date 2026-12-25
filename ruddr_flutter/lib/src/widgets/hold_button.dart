import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';

import '../theme/form_factor.dart';
import '../theme/motion.dart';
import 'buttons.dart';
import 'glyph.dart';
import 'tip.dart';

/// A handbrake, not a button (shell.md; the shell page's `.btn.hold`): a
/// [Button] that does what it does only once held for [Motion.holdFor], by
/// the pointer or a touch, filling under its words as it is held, linearly
/// (motion.md, *Pause all and Resume all*), and at once under reduced
/// motion. Let go early, it does nothing, its fill goes, and its words say
/// [hint] for [hintFor]; a plain click says it too. With an [onTap], a click,
/// as a press let go early is, does that instead, and nothing is said, as
/// Pause all's asks first (handbrake/p2 C). On the desktop its tip says
/// [tip].
class HoldButton extends HookWidget {
  const HoldButton({
    super.key,
    required this.label,
    required this.hint,
    required this.tip,
    required this.onHeld,
    this.onTap,
    this.glyph,
    this.look = ButtonLook.plain,
    this.small = false,
    this.tall = false,
    this.large = false,
    this.detail,
  });

  final String label;

  /// What its words say once let go early, as `Hold to pause`.
  final String hint;

  /// What its tip says it does, as `Hold for a second to pause every agent`.
  final String tip;

  /// What it does once held long enough.
  final VoidCallback onHeld;

  /// What a click does, a screen reader's too; null for one that only a hold
  /// does anything of, whose click says [hint].
  final VoidCallback? onTap;

  final GlyphData? glyph;
  final ButtonLook look;
  final bool small;
  final bool tall;
  final bool large;

  /// What it says after its words, muted, as `· 18 chats`.
  final String? detail;

  /// How long its words say [hint] once let go early.
  static const hintFor = Duration(milliseconds: 1600);

  @override
  Widget build(BuildContext context) {
    final motion = Motion.of(context);
    final filling = useAnimationController(duration: motion.hold);
    filling.duration = motion.hold;
    final fill = Motion.holdCurve.transform(useAnimation(filling));
    final holding = useState(false);
    final hinting = useState(false);
    final pull = useRef<Timer?>(null);
    final hinted = useRef<Timer?>(null);
    // Whether the press that lifts did what a hold does, and so is no click.
    final held = useRef(false);
    useEffect(
      () => () {
        pull.value?.cancel();
        hinted.value?.cancel();
      },
      const [],
    );

    void start() {
      if (holding.value) return;
      hinted.value?.cancel();
      hinting.value = false;
      held.value = false;
      holding.value = true;
      unawaited(filling.forward(from: 0));
      pull.value = Timer(Motion.holdFor, () {
        if (!context.mounted) return;
        holding.value = false;
        filling.value = 0;
        held.value = true;
        onHeld();
      });
    }

    void letGo() {
      // The click this press may make is told before the next event.
      if (held.value) scheduleMicrotask(() => held.value = false);
      if (!holding.value) return;
      pull.value?.cancel();
      holding.value = false;
      filling.value = 0;
      if (onTap != null) return;
      hinting.value = true;
      hinted.value?.cancel();
      hinted.value = Timer(hintFor, () {
        if (context.mounted) hinting.value = false;
      });
    }

    final button = Button(
      label: hinting.value ? hint : label,
      glyph: glyph,
      look: look,
      small: small,
      tall: tall,
      large: large,
      detail: detail,
      fill: holding.value ? fill : 0,
      // Held anywhere it takes a touch, its touch room on the phone too.
      onPress: (down) => down ? start() : letGo(),
      // Without a click of its own, one does nothing but say how.
      onPressed: () {
        if (!held.value) onTap?.call();
      },
    );
    return FormFactor.of(context) == FormFactor.phone
        ? button
        : Tip(tip: tip, child: button);
  }
}
