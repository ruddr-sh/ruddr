import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import 'floating.dart';
import 'primary_key.dart';

/// How the app writes [key] wherever it names it, in a control's tip
/// ([Tip]), beside a menu's item, or where it acts (navigation.md, *Doors,
/// menus and keys*, rule 5): its modifiers in Ctrl, Shift, Alt order, then
/// its key, each joined by +, as Send's tip writes Ctrl+S; an arrow as its
/// arrow, Space and Esc in words. Where ⌘ is the primary key, on macOS
/// (A123), as macOS writes them: the modifiers' signs in its order, ⌃ ⌥ ⇧
/// ⌘, then the key, with nothing between, as ⌘S, ⇧⌘N and ⌥←.
String keyName(SingleActivator key) {
  final trigger = key.trigger;
  final name = switch (trigger) {
    LogicalKeyboardKey.arrowLeft => '←',
    LogicalKeyboardKey.arrowRight => '→',
    LogicalKeyboardKey.arrowUp => '↑',
    LogicalKeyboardKey.arrowDown => '↓',
    LogicalKeyboardKey.space => 'Space',
    LogicalKeyboardKey.escape => 'Esc',
    _ => trigger.keyLabel,
  };
  if (primaryIsCommand) {
    return [
      if (key.control) '⌃',
      if (key.alt) '⌥',
      if (key.shift) '⇧',
      if (key.meta) '⌘',
      name,
    ].join();
  }
  return [
    if (key.control) 'Ctrl',
    if (key.shift) 'Shift',
    if (key.alt) 'Alt',
    name,
  ].join('+');
}

/// A control's tip on the desktop: [tip], and after it the [keys] that do
/// what it does, fainter, on the ink, as the note button's names
/// Ctrl+Shift+N (design page 20's `.qtip`) and Send's names Ctrl+S (design
/// page 22's `.tipb .kc`), written by [keyName]; with no keys, the app's
/// plain tip. The phone shows none: it names no key, and a long press there
/// is a row's menu (navigation.md, *Doors, menus and keys*); but an icon
/// button's, [onPhone], which a long press on it shows there, plain, as
/// every icon has a tip (navigation.md, rule 1; L270). The phone is the
/// platform ([onPhoneProvider]), not the layout: a desktop window made
/// short or narrow takes the phone's layout, and its mouse still rests on
/// what it points at (A186).
class Tip extends ConsumerWidget {
  const Tip({
    super.key,
    required String this.tip,
    this.keys,
    this.excludeFromSemantics = false,
    this.above = false,
    this.onPhone = false,
    required this.child,
  }) : rich = null;

  /// A tip whose words keep their own styles, [rich], on the ink as a tip
  /// with keys is, as a page's title's tip names the chat that holds it in
  /// bold and its file as code (pages.md, *A page's bar names it once*);
  /// none on the phone.
  const Tip.rich(
    InlineSpan this.rich, {
    super.key,
    this.excludeFromSemantics = false,
    this.above = false,
    required this.child,
  }) : tip = null,
       keys = null,
       onPhone = false;

  /// Its words; null for a [rich] one.
  final String? tip;
  final InlineSpan? rich;
  final SingleActivator? keys;

  /// Whether a long press shows it on the phone too, as an icon button's.
  final bool onPhone;

  /// Whether screen readers leave it out, as where the control says it.
  final bool excludeFromSemantics;

  /// Whether it stands over the control where there's room, rather than
  /// under it, as a window's pace mark's stands over its bar (design page
  /// 24's `.ptip`).
  final bool above;

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tip = this.tip;
    if (ref.watch(onPhoneProvider)) {
      if (!onPhone || tip == null) return child;
      return Tooltip(
        message: tip,
        triggerMode: TooltipTriggerMode.longPress,
        excludeFromSemantics: excludeFromSemantics,
        preferBelow: above ? false : null,
        child: child,
      );
    }
    final keys = this.keys;
    if (keys == null && rich == null) {
      return Tooltip(
        message: tip,
        excludeFromSemantics: excludeFromSemantics,
        preferBelow: above ? false : null,
        child: child,
      );
    }
    final palette = Palette.of(context);
    return Tooltip(
      richMessage: TextSpan(
        children: [
          rich ?? TextSpan(text: tip),
          if (keys != null) ...[
            const WidgetSpan(child: SizedBox(width: 8)),
            TextSpan(
              text: keyName(keys),
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: palette.page.withValues(alpha: .66),
              ),
            ),
          ],
        ],
      ),
      textStyle: TextStyle(
        fontFamily: Fonts.ui,
        fontSize: 12,
        fontWeight: FontWeight.w500,
        height: 1,
        color: palette.page,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: ControlDecoration(
        color: palette.ink,
        boxShadow: palette.shadow2,
      ),
      excludeFromSemantics: excludeFromSemantics,
      preferBelow: above ? false : null,
      child: child,
    );
  }
}

/// What resting on a row's parts says on the desktop, said on the phone by
/// a tap on the row (design page 66's `#phone-tap`; machine.md,
/// *Providers*): [tip] over the row's end, the row as [builder] draws it
/// [shown] meanwhile, with its ground, until the next touch anywhere. A tap
/// on the same row while it shows hides it. It floats from the row as what
/// opens does ([Floating]), growing from its end and folding back there
/// over a change of state's time, the motion as it starts: reduced motion
/// shows and hides it at once, and one already moving as the setting turns
/// ends on its own (motion.md).
class TapTip extends HookWidget {
  const TapTip({super.key, required this.tip, required this.builder});

  final String tip;
  final Widget Function(BuildContext context, bool shown) builder;

  /// The room between it and its row.
  static const _gap = 8.0;

  @override
  Widget build(BuildContext context) {
    final motion = Motion.of(context);
    final portal = useMemoized(OverlayPortalController.new);
    final growth = useAnimationController(duration: motion.short);
    final growing = useMemoized(() => Motion.curved(growth), [growth]);
    useEffect(() => growing.dispose, [growing]);
    useEffect(() {
      void ended(AnimationStatus status) {
        if (status.isDismissed && portal.isShowing) portal.hide();
      }

      growth.addStatusListener(ended);
      return () => growth.removeStatusListener(ended);
    }, [growth]);
    final shown = useState(false);
    // Whether it showed as this touch came down, which hides it, so that
    // the tap it makes leaves it hidden.
    final wasShown = useRef(false);
    void show() {
      shown.value = true;
      portal.show();
      growth.duration = motion.short;
      unawaited(growth.forward());
    }

    void hide() {
      shown.value = false;
      growth.reverseDuration = motion.short;
      unawaited(growth.reverse());
      // A reverse that takes no time doesn't report it ended.
      if (growth.isDismissed && portal.isShowing) portal.hide();
    }

    void touched() {
      wasShown.value = shown.value;
      if (shown.value) hide();
    }

    return TapRegion(
      // Any touch hides it.
      onTapInside: (_) => touched(),
      onTapOutside: (_) => touched(),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          if (!wasShown.value) show();
        },
        child: Semantics(
          tooltip: tip,
          child: Floating(
            controller: portal,
            place: (_) => const FloatAbove(gap: _gap, toEnd: true),
            growth: growing,
            floating: (_) => IgnorePointer(child: _TipBox(tip)),
            child: builder(context, shown.value),
          ),
        ),
      ),
    );
  }
}

/// A tip as Flutter's [Tooltip] draws it where the app's theme leaves it
/// (design page 66's `.tp`): its words white on grey in the light theme,
/// black on white in the dark, at the platform's size.
class _TipBox extends StatelessWidget {
  const _TipBox(this.tip);

  final String tip;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final desktop = switch (theme.platform) {
      TargetPlatform.macOS ||
      TargetPlatform.linux ||
      TargetPlatform.windows => true,
      TargetPlatform.android ||
      TargetPlatform.fuchsia ||
      TargetPlatform.iOS => false,
    };
    final dark = theme.brightness == Brightness.dark;
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: desktop ? 24 : 32),
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: desktop ? 8 : 16,
          vertical: 4,
        ),
        decoration: BoxDecoration(
          color: dark
              ? Colors.white.withValues(alpha: .9)
              : Colors.grey[700]!.withValues(alpha: .9),
          borderRadius: const BorderRadius.all(
            Radius.circular(Radii.flutterTip),
          ),
        ),
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: Text(
            tip,
            style: theme.textTheme.bodyMedium!.copyWith(
              color: dark ? Colors.black : Colors.white,
              fontSize: desktop ? 12 : 14,
            ),
          ),
        ),
      ),
    );
  }
}
