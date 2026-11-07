import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import 'glyph.dart';
import 'state_fade.dart';
import 'touch_target.dart';

/// What floats under the control that opened it, such as a chip's menu. It
/// grows from that control and folds back into it (motion.md), and a tap
/// elsewhere or Escape closes it. It leaves the focus where it was, so the
/// composer keeps it while a header chip's menu is open (the shell page,
/// new).
///
/// On the phone it is a sheet instead, which rises from the screen's foot
/// over the scrim, standing on the keyboard when one is up, and goes back
/// down as it closes: on a tap outside it, a swipe down, which it follows,
/// Back or Escape. One that needs more room than it has stops 72 px under
/// the system's bar, where the control that opened it stays in sight.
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

  /// Whether [context] is in a popover's sheet, as on the phone, whose panel
  /// spans the screen and stands on its foot.
  static bool inSheet(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_Sheet>() != null;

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

  /// Where the phone's sheet is: below the screen's foot, risen, or on its
  /// way between.
  late final _rising = _growth.drive(
    Tween(begin: const Offset(0, 1), end: Offset.zero),
  );

  /// The phone's sheet, whose height a swipe moves it by.
  final _sheet = GlobalKey();

  /// What had the focus when it opened, which has it back if the popover
  /// took it, as a field in it does.
  FocusNode? _returnTo;

  /// Whether it shows as the phone's sheet.
  var _asSheet = false;

  var _motion = Motion.full;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _motion = Motion.of(context);
    _growth.duration = _motion.short;
    _asSheet = FormFactor.of(context) == FormFactor.phone;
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
    if (_asSheet) {
      _rise();
    } else {
      _growth.forward();
    }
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
    if (_asSheet) {
      // From where a swipe left it. While it goes, a tap and Back reach
      // what is under it.
      _growth.animateBack(0, duration: _motion.medium, curve: Motion.curve);
      setState(() {});
    } else {
      _growth.reverse();
    }
    // A reverse that takes no time doesn't report it ended.
    if (_growth.isDismissed) _hide();
  }

  /// Raises the sheet to its place, from wherever it is.
  void _rise() =>
      _growth.animateTo(1, duration: _motion.medium, curve: Motion.curve);

  /// How far below its place a swipe of [by] takes the sheet, as a share
  /// of its height.
  double? _swiped(double by) {
    final height = _sheet.currentContext?.size?.height;
    if (height == null || height == 0) return null;
    return by / height;
  }

  /// The sheet follows a swipe down, and closes when it gets to the foot.
  void _swipe(DragUpdateDetails details) {
    if (!_open) return;
    final share = _swiped(details.primaryDelta!);
    if (share == null) return;
    final to = _growth.value - share;
    if (to <= 0) {
      _close();
    } else {
      _growth.value = to;
    }
  }

  /// Let go, the sheet closes when it was flung down or swiped past its
  /// half, and settles back otherwise.
  void _let(DragEndDetails details) {
    if (!_open) return;
    if (details.velocity.pixelsPerSecond.dy > _fling || _growth.value < .5) {
      _close();
    } else {
      _rise();
    }
  }

  /// How fast a swipe down closes the sheet however far it went, in logical
  /// px a second: Material's bottom sheet's.
  static const _fling = 700.0;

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
        overlayChildBuilder: (context) => _asSheet
            ? _buildSheet(context)
            : CompositedTransformFollower(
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

  /// The scrim a sheet that needs more room than it has leaves above it,
  /// under the system's bar: Material's gap, which keeps the control that
  /// opened it in sight, where a tap closes it.
  static const _gap = 72.0;

  /// The phone's sheet over the scrim, at the screen's foot.
  Widget _buildSheet(BuildContext context) {
    final scrim = Palette.of(context).scrim;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    return PopScope(
      // Back closes it before it goes back.
      canPop: !_open,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: IgnorePointer(
        ignoring: !_open,
        // Screen readers find the sheet right after the chip that opened
        // it, so the scrim, which hides what is drawn before it, hides only
        // what is in here: hiding the chip hid the sheet too.
        child: Semantics(
          container: true,
          // The screen it spans, under a window's title bar when one stands
          // above the screen.
          child: LayoutBuilder(
            builder: (context, screen) {
              // The room above the keyboard and under the system's bar, less
              // the gap, which a panel taller than it scrolls in, as
              // MenuPanel does.
              final room = math.max(
                0.0,
                screen.maxHeight -
                    keyboard -
                    MediaQuery.paddingOf(context).top -
                    _gap,
              );
              return Stack(
                children: [
                  AnimatedModalBarrier(
                    color: _growth.drive(
                      ColorTween(begin: scrim.withValues(alpha: 0), end: scrim),
                    ),
                    onDismiss: _close,
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: keyboard,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(maxHeight: room),
                      child: SlideTransition(
                        position: _rising,
                        child: GestureDetector(
                          onVerticalDragUpdate: _swipe,
                          onVerticalDragEnd: _let,
                          child: _Sheet(
                            child: KeyedSubtree(
                              key: _sheet,
                              child: widget.panel(context, _close),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Marks a popover's panel as the phone's sheet.
class _Sheet extends InheritedWidget {
  const _Sheet({required super.child});

  @override
  bool updateShouldNotify(_Sheet oldWidget) => false;
}

/// A menu's panel (app.css's `.menu`): the surface, outlined and floating.
/// In the phone's sheet it spans the screen, which gives it its width, with
/// its top corners rounded, and its items scroll when they need more room
/// than the sheet has.
class MenuPanel extends StatelessWidget {
  const MenuPanel({super.key, this.width, required this.children});

  /// Its width, or as wide as its widest item, from 216.
  final double? width;

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final sheet = Popover.inSheet(context);
    Widget items = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    );
    if (width == null) items = IntrinsicWidth(child: items);
    // Not the screen's own scroll, whose controller would move it too, as a
    // tap on the status bar does on iOS.
    if (sheet) items = SingleChildScrollView(primary: false, child: items);
    return Container(
      width: width,
      constraints: const BoxConstraints(minWidth: 216),
      // In the phone's sheet, its ground runs under the system's bar at the
      // screen's foot.
      padding: sheet
          ? EdgeInsets.fromLTRB(
              4,
              4,
              4,
              4 + MediaQuery.paddingOf(context).bottom,
            )
          : const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: sheet
            ? const BorderRadius.vertical(top: Radius.circular(Radii.float))
            : BorderRadius.circular(Radii.float),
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
    return TouchTarget(
      active: tappable,
      child: MouseRegion(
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
