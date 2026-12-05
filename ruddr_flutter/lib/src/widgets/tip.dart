import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../theme/form_factor.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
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
