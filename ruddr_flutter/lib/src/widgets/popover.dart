import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import 'glyph.dart';
import 'state_fade.dart';

/// What floats under the control that opened it, such as a chip's menu. It
/// grows from that control and folds back into it (motion.md), and a tap
/// elsewhere or Escape closes it. It leaves the focus where it was, so the
/// composer keeps it while a header chip's menu is open (the shell page,
/// new).
class Popover extends StatefulWidget {
  const Popover({
    super.key,
    required this.anchor,
    required this.panel,
    this.gap = 6,
    this.openOn,
  });

  /// The control, given what opens and closes the popover.
  final Widget Function(BuildContext context, VoidCallback toggle) anchor;

  /// What floats, given what closes it.
  final Widget Function(BuildContext context, VoidCallback close) panel;

  /// The room between the control and what floats under it.
  final double gap;

  /// What opens it when it changes, as something asks you what the control
  /// sets.
  final Object? openOn;

  @override
  State<Popover> createState() => _PopoverState();
}

class _PopoverState extends State<Popover> with SingleTickerProviderStateMixin {
  final _portal = OverlayPortalController();
  final _link = LayerLink();
  late final _growth = AnimationController(vsync: this)
    ..addStatusListener((status) {
      if (status.isDismissed) _hide();
    });
  late final _growing = Motion.curved(_growth);

  /// What had the focus when it opened, which has it back if the popover
  /// took it, as a field in it does.
  FocusNode? _returnTo;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _growth.duration = Motion.of(context).short;
  }

  @override
  void didUpdateWidget(Popover oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.openOn != oldWidget.openOn) {
      // It opens after the frame that asks, outside its build.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_open) _show();
      });
    }
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_escape);
    _growing.dispose();
    _growth.dispose();
    super.dispose();
  }

  bool get _open =>
      _portal.isShowing && _growth.status != AnimationStatus.reverse;

  void _toggle() => _open ? _close() : _show();

  void _show() {
    _returnTo = FocusManager.instance.primaryFocus;
    setState(_portal.show);
    _growth.forward();
    HardwareKeyboard.instance.addHandler(_escape);
  }

  void _close() {
    if (!_open) return;
    HardwareKeyboard.instance.removeHandler(_escape);
    final back = _returnTo;
    _returnTo = null;
    if (back != null &&
        back.context != null &&
        FocusManager.instance.primaryFocus != back) {
      back.requestFocus();
    }
    _growth.reverse();
    // A reverse that takes no time doesn't report it ended.
    if (_growth.isDismissed) _hide();
  }

  void _hide() {
    if (!_portal.isShowing) return;
    setState(_portal.hide);
  }

  /// Closes it on Escape, wherever the focus is.
  bool _escape(KeyEvent event) {
    if (event is! KeyDownEvent ||
        event.logicalKey != LogicalKeyboardKey.escape) {
      return false;
    }
    _close();
    return true;
  }

  @override
  Widget build(BuildContext context) {
    return CompositedTransformTarget(
      link: _link,
      child: OverlayPortal(
        controller: _portal,
        overlayChildBuilder: (context) => CompositedTransformFollower(
          link: _link,
          targetAnchor: Alignment.bottomLeft,
          offset: Offset(0, widget.gap),
          child: Align(
            alignment: Alignment.topLeft,
            child: TapRegion(
              groupId: this,
              onTapOutside: (_) => _close(),
              child: FadeTransition(
                opacity: _growing,
                child: ScaleTransition(
                  scale: _growing,
                  alignment: Alignment.topLeft,
                  child: widget.panel(context, _close),
                ),
              ),
            ),
          ),
        ),
        child: TapRegion(groupId: this, child: widget.anchor(context, _toggle)),
      ),
    );
  }
}

/// A menu's panel (app.css's `.menu`): the surface, outlined and floating.
class MenuPanel extends StatelessWidget {
  const MenuPanel({super.key, this.width, required this.children});

  /// Its width, or as wide as its widest item, from 216.
  final double? width;

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    Widget items = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    );
    if (width == null) items = IntrinsicWidth(child: items);
    return Container(
      width: width,
      constraints: const BoxConstraints(minWidth: 216),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(Radii.float),
        border: Border.all(color: palette.line),
        boxShadow: Shadows.float(Theme.of(context).brightness),
      ),
      child: DefaultTextStyle.merge(
        style: TextStyle(fontSize: FontSizes.s, color: palette.ink),
        child: items,
      ),
    );
  }
}

/// A menu's item (app.css's `.menu-i`): a check when it is the choice made,
/// its words, and what else it holds at its end.
class MenuItem extends StatefulWidget {
  const MenuItem({
    super.key,
    required this.label,
    this.chosen = false,
    this.onTap,
    this.trailing,
  });

  final String label;

  /// Whether it is the choice made: checked, on the accent's tint.
  final bool chosen;

  final VoidCallback? onTap;

  final Widget? trailing;

  @override
  State<MenuItem> createState() => _MenuItemState();
}

class _MenuItemState extends State<MenuItem> {
  var _hovered = false;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final tappable = widget.onTap != null;
    return MouseRegion(
      cursor: tappable ? SystemMouseCursors.click : MouseCursor.defer,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: StateFade(
          on: _hovered && tappable,
          builder: (context, t, row) => Container(
            height: 28,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              color: widget.chosen
                  ? palette.accentSoft
                  : palette.hoverRaised.withValues(
                      alpha: palette.hoverRaised.a * t,
                    ),
              borderRadius: BorderRadius.circular(Radii.control),
            ),
            child: row,
          ),
          child: Row(
            children: [
              SizedBox.square(
                dimension: 14,
                child: widget.chosen
                    ? Glyph(Glyphs.check, size: 14, color: palette.ink)
                    : null,
              ),
              const SizedBox(width: 8),
              Text(
                widget.label,
                style: TextStyle(
                  fontWeight: widget.chosen ? FontWeight.w500 : null,
                ),
              ),
              if (widget.trailing case final trailing?) ...[
                const Spacer(),
                trailing,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// The line between a menu's groups (app.css's `.menu hr`).
class MenuDivider extends StatelessWidget {
  const MenuDivider({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 1,
      margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
      color: Palette.of(context).line,
    );
  }
}
