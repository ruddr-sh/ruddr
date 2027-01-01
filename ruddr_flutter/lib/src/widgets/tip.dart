import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import 'floating.dart';
import 'key_layout.dart';
import 'primary_key.dart';
import 'sign_key.dart';
import 'touch_target.dart';

/// How the app writes [key] wherever it names it, in a control's tip
/// ([Tip]), beside a menu's item, or where it acts (navigation.md, *Doors,
/// menus and keys*, rule 5): its modifiers in Ctrl, Shift, Alt order, then
/// its key, each joined by +, as Send's tip writes Ctrl+S; an arrow as its
/// arrow, Space and Esc in words. Where ⌘ is the primary key, on macOS
/// (A123), as macOS writes them: the modifiers' signs in its order, ⌃ ⌥ ⇧
/// ⌘, then the key, with nothing between, as ⌘S, ⇧⌘N and ⌥←. A sign's
/// ([SignKey]) is named by the key that does it on the keyboard you type on
/// now, as Ctrl+Shift+7 for Ctrl+/ on a German one ([KeyLayout.now]; L637),
/// so what shows it follows that, as [KeyWords] does.
String keyName(SingleActivator key) {
  final trigger = key.trigger;
  final (:cap, :shift) = key is SignKey
      ? key.on(KeyLayout.now.value)
      : (cap: trigger.keyLabel, shift: key.shift);
  final name = switch (trigger) {
    LogicalKeyboardKey.arrowLeft => '←',
    LogicalKeyboardKey.arrowRight => '→',
    LogicalKeyboardKey.arrowUp => '↑',
    LogicalKeyboardKey.arrowDown => '↓',
    LogicalKeyboardKey.space => 'Space',
    LogicalKeyboardKey.escape => 'Esc',
    _ => cap,
  };
  if (primaryIsCommand) {
    return [
      if (key.control) '⌃',
      if (key.alt) '⌥',
      if (shift) '⇧',
      if (key.meta) '⌘',
      name,
    ].join();
  }
  return [
    if (key.control) 'Ctrl',
    if (shift) 'Shift',
    if (key.alt) 'Alt',
    name,
  ].join('+');
}

/// [keys] as the app writes them ([keyName]), in [style], in the keyboard's
/// new words as you turn to another layout.
class KeyWords extends StatelessWidget {
  const KeyWords(this.keys, {super.key, this.style});

  final SingleActivator keys;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: KeyLayout.now,
    builder: (context, _, _) => Text(keyName(keys), style: style),
  );
}

/// A control's tip on the desktop: [tip], and after it the [keys] that do
/// what it does, fainter, on the ink, as Send's names Ctrl+S (design page
/// 22's `.tipb .kc`), written by [keyName], or, in their place, what a click
/// on it does [also], as a door's with Shift held; with neither, its words
/// alone on the same ink, with a control's corner for its height (look.md,
/// *Corners*; L358). Every tip in the app is one. The phone shows none: it
/// names no key, and a long press there is a row's menu (navigation.md,
/// *Doors, menus and keys*); but an icon button's, [onPhone], which a long
/// press on it shows there, as every icon has a tip (navigation.md, rule 1;
/// L270), or one that does nothing else, [onPhoneTap], which a tap shows
/// there, as a release's mark says its words (A186). The phone is the
/// platform ([onPhoneProvider]), not the layout: a desktop window made
/// short or narrow takes the phone's layout, and its mouse still rests on
/// what it points at (A186).
///
/// It is one light element around [child], which carries its words for
/// screen readers, on the phone too, whether or not it shows there, unless
/// [excludeFromSemantics]: they're heard with the one control it stands
/// round ([SaysMoreOfControl]; A629). It tells its window's
/// [TipLayer] as the pointer comes over it and leaves, and of a long press
/// or, as [onPhoneTap], a tap: the layer shows it, one tip at a time
/// (A336). Its box takes the pointer anywhere in it, and of two nested,
/// the pointer over both is the inner one's.
class Tip extends SingleChildRenderObjectWidget {
  const Tip({
    super.key,
    required String this.tip,
    this.keys,
    this.also,
    this.excludeFromSemantics = false,
    this.above = false,
    this.onPhone = false,
    this.onPhoneTap = false,
    this.clears = false,
    this.widest,
    this.onTapped,
    required Widget super.child,
  }) : rich = null,
       padding = tipPadding;

  /// A tip whose words keep their own styles, [rich], on the ink as a tip
  /// with keys is, as a page's title's tip names the chat that holds it in
  /// bold and its file as code (pages.md, *A page's bar names it once*);
  /// none on the phone.
  const Tip.rich(
    InlineSpan this.rich, {
    super.key,
    this.excludeFromSemantics = false,
    this.above = false,
    this.widest,
    this.padding = tipPadding,
    required Widget super.child,
  }) : tip = null,
       keys = null,
       also = null,
       onPhone = false,
       onPhoneTap = false,
       clears = false,
       onTapped = null;

  /// Its words; null for a [rich] one.
  final String? tip;
  final InlineSpan? rich;
  final SingleActivator? keys;

  /// What a click on its control does with a key held, as
  /// "Shift+click: at a glance", where it has no [keys].
  final String? also;

  /// Whether a long press shows it on the phone too, as an icon button's.
  final bool onPhone;

  /// Whether a tap shows it on the phone, as on what has nothing else to
  /// do on a tap, such as a release's mark, or [onTapped] alone.
  final bool onPhoneTap;

  /// What a tap that shows it ([onPhoneTap]) does too, as asking for a server
  /// again; none for one that only shows it.
  final VoidCallback? onTapped;

  /// Whether screen readers leave it out, as where the control says it.
  final bool excludeFromSemantics;

  /// Whether it stands over the control where there's room, rather than
  /// under it, as a window's pace mark's stands over its bar (design page
  /// 24's `.ptip`).
  final bool above;

  /// Whether it stands clear of the whole of its control, under its foot, where that
  /// can be taller than a button, as the squares of a job's runs (A814): from its
  /// middle, it would stand over them.
  final bool clears;

  /// The widest it goes, its words wrapping inside, as a path's tip does; as
  /// wide as its words when null.
  final double? widest;

  /// The room around its words: [tipPadding] but where a [rich] one's last
  /// line holds room of its own under it.
  final EdgeInsets padding;

  /// Its words, then on the desktop its [keys], or [also], as it shows them, in
  /// [palette]'s colours; with none, as screen readers read them.
  InlineSpan words({required bool phone, Palette? palette}) {
    final more = phone
        ? null
        : switch (keys) {
            final keys? => keyName(keys),
            null => also,
          };
    if (more == null && rich == null) return TextSpan(text: tip);
    return TextSpan(
      children: [
        rich ?? TextSpan(text: tip),
        if (more != null) ...[
          const WidgetSpan(child: SizedBox(width: 8)),
          TextSpan(
            text: more,
            style: palette == null
                ? null
                : TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: palette.page.withValues(alpha: .66),
                  ),
          ),
        ],
      ],
    );
  }

  @override
  RenderObject createRenderObject(BuildContext context) {
    final scope = _TipScope.maybeOf(context);
    return _RenderTip(
      this,
      scope?.layer,
      scope?.phone ?? false,
      scope?.layout ?? KeyLayout.unread,
      TooltipVisibility.of(context),
      Directionality.maybeOf(context),
    );
  }

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    final scope = _TipScope.maybeOf(context);
    (renderObject as _RenderTip)
      ..tip = this
      ..tipLayer = scope?.layer
      ..phone = scope?.phone ?? false
      ..keyboard = scope?.layout ?? KeyLayout.unread
      ..visible = TooltipVisibility.of(context)
      ..textDirection = Directionality.maybeOf(context);
  }
}

/// How long a long press's tip stays once the press lifts, and a tap's
/// once it shows, and how long one the pointer left waits before it goes:
/// Flutter's tooltip's, which each tip took before the layer (A336).
const _touchDelay = Duration(milliseconds: 1500);
const _dismissDelay = Duration(milliseconds: 100);

/// How far under its control's middle a tip stands, or over it where it's
/// [Tip.above] or there's no room under it, as Flutter's tooltip stood.
const _tipOffset = 24.0;

/// How far past its control one that [Tip.clears] it stands (design page 163's).
const _tipGap = 5.0;

/// The window's one place a tip shows, over everything in it (A336): it
/// shows the tip its [Tip]s tell it of, one at a time, at once as the
/// pointer comes onto one, and fades it out a moment after the pointer
/// leaves both it and its tip, or at once on a press anywhere. One that
/// comes under a still pointer, as it opens, moves or takes another's
/// place, shows once the pointer moves on it (L653). A long
/// press's tip stays until a moment after the press lifts, and a tap's
/// for a moment. Its timing is that of Flutter's tooltip, which each tip
/// built before it; its fades are a small change of state's, in and out,
/// and instant under reduced motion (motion.md).
class TipLayer extends ConsumerStatefulWidget {
  const TipLayer({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<TipLayer> createState() => _TipLayerState();
}

class _TipLayerState extends ConsumerState<TipLayer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _fade;
  late final CurvedAnimation _shown;

  /// The tip it shows, or is about to.
  _RenderTip? _target;

  /// What hides or shows it after a delay.
  Timer? _timer;

  /// The mice over its tip's control, or over its tip, which keep it.
  final _hovering = <int>{};

  /// The control each mouse is over that it hasn't moved on yet, by its
  /// kind and device. Flutter says a mouse is over a control both as the
  /// mouse comes onto it and as a frame brings it under the mouse, in the
  /// same words; the mouse's own event follows the first alone, so that is
  /// what shows the tip ([_pointed]; L653).
  final _unmoved = <(PointerDeviceKind, int), _RenderTip>{};

  /// Whether its tip is up, from the frame it starts to fade in until it
  /// has faded out.
  var _up = false;

  @override
  void initState() {
    super.initState();
    _fade = AnimationController(vsync: this)..addStatusListener(_faded);
    _shown = Motion.curved(_fade);
    // Told after what a press lands on, so that a press on another
    // control hides the tip.
    GestureBinding.instance.pointerRouter.addGlobalRoute(_pointed);
    KeyLayout.now.addListener(_rebuild);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // In over a small change of state's time, and out over the quickest,
    // as its tip went out faster than it came: none under reduced motion.
    final motion = Motion.of(context);
    _fade
      ..duration = motion.short
      ..reverseDuration = motion.quick;
  }

  @override
  void dispose() {
    KeyLayout.now.removeListener(_rebuild);
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_pointed);
    _timer?.cancel();
    _shown.dispose();
    _fade.dispose();
    super.dispose();
  }

  void _faded(AnimationStatus status) {
    final up = !status.isDismissed;
    if (up == _up) return;
    _up = up;
    _rebuild();
    if (up) {
      unawaited(SemanticsService.tooltip(_target?.says ?? ''));
    }
  }

  /// Builds it again, after this frame's build where one runs.
  void _rebuild() {
    if (SchedulerBinding.instance.schedulerPhase !=
        SchedulerPhase.persistentCallbacks) {
      return setState(() {});
    }
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
  }

  /// Shows [tip], at once, in place of the one it shows, and with
  /// [touchDelay], hides it once that has passed.
  void _show(_RenderTip tip, {Duration? touchDelay}) {
    _timer?.cancel();
    _timer = null;
    if (tip != _target) {
      // Another's tip goes at once, and this one fades in.
      _target = tip;
      if (!_fade.isDismissed) _fade.value = 0;
      _rebuild();
    }
    unawaited(_fade.forward());
    if (touchDelay != null) _timer = Timer(touchDelay, _hide);
  }

  /// Fades the tip out, after [delay].
  void _dismiss({Duration delay = Duration.zero}) {
    _timer?.cancel();
    _timer = null;
    if (!_fade.isForwardOrCompleted) return;
    if (delay > Duration.zero) {
      _timer = Timer(delay, _hide);
    } else {
      _hide();
    }
  }

  void _hide() {
    _timer = null;
    unawaited(_fade.reverse());
  }

  /// A mouse that comes into the window or moves shows the tip of what it
  /// is over, once; a press that isn't one of its tip's own long press or
  /// tap hides it. The engine sends no hover that stays in its place,
  /// though a pressed mouse's move may.
  void _pointed(PointerEvent event) {
    if (event is PointerAddedEvent ||
        event is PointerHoverEvent ||
        event is PointerMoveEvent && event.delta != Offset.zero) {
      final tip = _unmoved.remove((event.kind, event.device));
      if (tip != null) _rested(tip, event.device);
      return;
    }
    if (event is! PointerDownEvent) return;
    // What it presses keeps its tip hidden until it comes onto it again.
    _unmoved.remove((event.kind, event.device));
    if (_target?._triggers(event.pointer) ?? false) return;
    if (_timer == null && _fade.isDismissed) return;
    _pressedAway();
  }

  void _pressedAway() {
    _dismiss();
    _hovering.clear();
  }

  /// A mouse is over [tip]'s control, whichever of the two came: its tip
  /// waits for the mouse to move.
  void _entered(_RenderTip tip, PointerEnterEvent event) =>
      _unmoved[(event.kind, event.device)] = tip;

  /// The mouse [device] rests on [tip]'s control, or on its tip.
  void _rested(_RenderTip tip, int device) {
    if (tip != _target) _hovering.clear();
    _hovering.add(device);
    _show(tip);
  }

  void _exited(_RenderTip tip, PointerExitEvent event) {
    final mouse = (event.kind, event.device);
    if (_unmoved[mouse] == tip) _unmoved.remove(mouse);
    if (tip != _target || _hovering.isEmpty) return;
    _hovering.remove(event.device);
    if (_hovering.isEmpty) _dismiss(delay: _dismissDelay);
  }

  void _longPressed(_RenderTip tip) {
    if (_fade.isDismissed || tip != _target) {
      unawaited(Feedback.forLongPress(context));
    }
    _show(tip);
  }

  void _pressLifted(_RenderTip tip) {
    if (tip != _target || _hovering.isNotEmpty) return;
    _dismiss(delay: _touchDelay);
  }

  void _tapped(_RenderTip tip) {
    if (_fade.isDismissed || tip != _target) {
      unawaited(Feedback.forTap(context));
    }
    _show(tip, touchDelay: _hovering.isEmpty ? _touchDelay : null);
  }

  void _called(_RenderTip tip) {
    if (tip == _target) _pressedAway();
  }

  /// [tip] shows no more: it went, or says nothing now.
  void _lost(_RenderTip tip) {
    _unmoved.removeWhere((_, unmoved) => unmoved == tip);
    if (tip != _target) return;
    _timer?.cancel();
    _timer = null;
    _hovering.clear();
    _target = null;
    _fade.stop();
    _rebuild();
    // Its fade's end, once nothing builds.
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (mounted && _target == null) _fade.value = 0;
    });
  }

  /// [tip]'s words changed while it shows: they show from the next frame,
  /// as its control may change them as another's layout runs, which nothing
  /// out of that may follow in its frame.
  void _changed(_RenderTip tip) {
    if (tip == _target && _up) _rebuild();
  }

  @override
  Widget build(BuildContext context) {
    final phone = ref.watch(onPhoneProvider);
    final target = _target;
    final shown = _up && target != null;
    return _TipScope(
      layer: this,
      phone: phone,
      layout: KeyLayout.now.value,
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          widget.child,
          if (shown) _shownTip(target, phone: phone),
        ],
      ),
    );
  }

  Widget _shownTip(_RenderTip target, {required bool phone}) {
    final tip = target.tip;
    final plain =
        (phone || tip.keys == null && tip.also == null) && tip.rich == null;
    return ShownTip(
      target: target,
      above: tip.above,
      clears: tip.clears,
      foot: MediaQuery.maybeViewInsetsOf(context)?.bottom ?? 0,
      child: IgnorePointer(
        // One with keys or styles of its own keeps while the pointer is on
        // it, as Flutter's did.
        ignoring: plain,
        child: MouseRegion(
          // Its tip comes under a mouse that already showed it.
          onEnter: (event) => _rested(target, event.device),
          onExit: (event) => _exited(target, event),
          child: FadeTransition(
            opacity: _shown,
            child: TipBox(
              tip.words(phone: phone, palette: Palette.of(context)),
              padding: tip.padding,
              widest: tip.widest,
            ),
          ),
        ),
      ),
    );
  }
}

/// Where a window's [Tip]s find its [TipLayer], whether it is the phone's,
/// and the keyboard's layout, which names their keys.
class _TipScope extends InheritedWidget {
  const _TipScope({
    required this.layer,
    required this.phone,
    required this.layout,
    required super.child,
  });

  final _TipLayerState layer;
  final bool phone;
  final KeyLayout layout;

  static _TipScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_TipScope>();

  @override
  bool updateShouldNotify(_TipScope oldWidget) =>
      layer != oldWidget.layer ||
      phone != oldWidget.phone ||
      layout != oldWidget.layout;
}

/// A [Tip]'s box: it takes the pointer anywhere in it, tells its layer as
/// the pointer comes and goes, and of its long press or tap, and carries
/// its words for screen readers.
class _RenderTip extends RenderProxyBox with SaysMoreOfControl {
  _RenderTip(
    this._tip,
    this._tipLayer,
    this._phone,
    this._keyboard,
    this._visible,
    this._textDirection,
  );

  Tip get tip => _tip;
  Tip _tip;
  set tip(Tip value) {
    if (identical(value, _tip)) return;
    final was = _tip;
    _tip = value;
    if (value.tip != was.tip ||
        value.rich != was.rich ||
        value.keys != was.keys ||
        value.also != was.also ||
        value.excludeFromSemantics != was.excludeFromSemantics ||
        value.onPhone != was.onPhone ||
        value.onPhoneTap != was.onPhoneTap) {
      _settled();
      _tipLayer?._changed(this);
    }
  }

  /// The layer of its window, which shows its tip.
  _TipLayerState? _tipLayer;
  set tipLayer(_TipLayerState? value) {
    if (value == _tipLayer) return;
    _tipLayer?._lost(this);
    _tipLayer = value;
  }

  bool _phone;
  set phone(bool value) {
    if (value == _phone) return;
    _phone = value;
    _settled();
  }

  /// The keyboard's layout, which names its keys, for screen readers.
  KeyLayout _keyboard;
  set keyboard(KeyLayout value) {
    if (value == _keyboard) return;
    _keyboard = value;
    if (tip.keys != null) saysAnew();
  }

  bool _visible;
  set visible(bool value) {
    if (value == _visible) return;
    _visible = value;
    _settled();
  }

  /// Which way its words read, for screen readers.
  TextDirection? _textDirection;
  set textDirection(TextDirection? value) {
    if (value == _textDirection) return;
    _textDirection = value;
    saysAnew();
  }

  /// Whether it shows a tip at all: the phone's are only [Tip.onPhone]'s
  /// and [Tip.onPhoneTap]'s, and plain ones.
  bool get _active =>
      _worded &&
      (!_phone || (tip.onPhone || tip.onPhoneTap) && tip.tip != null);

  /// Whether it has a tip, shown here or not.
  bool get _worded =>
      _visible && (tip.tip ?? tip.rich!.toPlainText()).isNotEmpty;

  /// What screen readers read of it, whether or not it shows here.
  String? get says => _worded && !tip.excludeFromSemantics
      ? tip.words(phone: _phone).toPlainText()
      : null;

  @override
  ({String words, TextDirection? direction})? get more => switch (says) {
    final says? => (words: says, direction: _textDirection),
    null => null,
  };

  /// After what it shows or says changed.
  void _settled() {
    saysAnew();
    if (!_active) _tipLayer?._lost(this);
  }

  late final _hover = _TipHover(this);
  LongPressGestureRecognizer? _longPress;
  TapGestureRecognizer? _tap;

  /// What its long press or tap takes, a touch's or a pen's: a mouse's
  /// rests on it instead.
  static const _touches = {
    PointerDeviceKind.invertedStylus,
    PointerDeviceKind.stylus,
    PointerDeviceKind.touch,
    PointerDeviceKind.unknown,
    PointerDeviceKind.trackpad,
  };

  /// Whether [pointer] is the one its long press or tap follows.
  bool _triggers(int pointer) =>
      _longPress?.primaryPointer == pointer || _tap?.primaryPointer == pointer;

  // Of nested tips, the innermost the pointer is over takes its hover, as
  // Flutter's tooltip's did: these mark it through one hit test.
  static var _outermost = true;
  static var _foundInnermost = false;

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (!_active || _tipLayer == null) {
      return super.hitTest(result, position: position);
    }
    final outermost = _outermost;
    _outermost = false;
    var hit = false;
    if (size.contains(position)) {
      hitTestChildren(result, position: position);
      if (!_foundInnermost) {
        _foundInnermost = true;
        result.add(HitTestEntry(_hover));
      }
      result.add(BoxHitTestEntry(this, position));
      hit = true;
    }
    if (outermost) {
      _outermost = true;
      _foundInnermost = false;
    }
    return hit;
  }

  @override
  void handleEvent(PointerEvent event, BoxHitTestEntry entry) {
    final layer = _tipLayer;
    if (event is! PointerDownEvent || layer == null || !_active) return;
    if (_phone && tip.onPhoneTap) {
      final tap = _tap ??= TapGestureRecognizer(
        debugOwner: this,
        supportedDevices: _touches,
      );
      tap.onTap = () {
        layer._tapped(this);
        tip.onTapped?.call();
      };
      tap.onTapCancel = () => layer._called(this);
      tap.addPointer(event);
    } else {
      final press = _longPress ??= LongPressGestureRecognizer(
        debugOwner: this,
        supportedDevices: _touches,
      );
      press.onLongPress = () => layer._longPressed(this);
      press.onLongPressUp = () => layer._pressLifted(this);
      press.onLongPressCancel = () => layer._called(this);
      press.addPointer(event);
    }
  }

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    if (saidByControl) return;
    if (says case final says?) {
      config
        ..tooltip = says
        ..textDirection = _textDirection;
    }
  }

  @override
  void detach() {
    _tipLayer?._lost(this);
    super.detach();
  }

  @override
  void dispose() {
    _longPress
      ?..onLongPressCancel = null
      ..dispose();
    _tap
      ?..onTapCancel = null
      ..dispose();
    super.dispose();
  }
}

/// What the mouse rests on of a [Tip], the innermost of those it is over.
class _TipHover extends MouseTrackerAnnotation implements HitTestTarget {
  _TipHover(this.tip);

  final _RenderTip tip;

  @override
  PointerEnterEventListener get onEnter =>
      (event) => tip._tipLayer?._entered(tip, event);

  @override
  PointerExitEventListener get onExit =>
      (event) => tip._tipLayer?._exited(tip, event);

  @override
  bool get validForMouseTracker => tip.attached;

  @override
  void handleEvent(PointerEvent event, HitTestEntry entry) {}
}

/// The tip a [TipLayer] shows, [child], of [target], a [Tip]'s box: it
/// stands under [target]'s middle, or over it as [above] or where there's
/// no room under it, inside the window and over [foot], the keyboard's
/// top, as Flutter's tooltip stood; placed as it paints, so that it stands
/// where its control was drawn, and again at each frame that comes while
/// it shows, so that it follows a control that moves under it, as a row
/// scrolled under a resting pointer: as Flutter's own placer follows its
/// anchor (`OverlayPortal.overlayChildLayoutBuilder`), it asks for no
/// frame of its own.
class ShownTip extends SingleChildRenderObjectWidget {
  const ShownTip({
    super.key,
    required this.target,
    required this.above,
    this.clears = false,
    required this.foot,
    required super.child,
  });

  final RenderBox target;
  final bool above;

  /// Whether it stands past the whole of [target], as [Tip.clears] has it.
  final bool clears;
  final double foot;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderTipPlace(target, above, clears, foot);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderTipPlace)
      ..target = target
      ..above = above
      ..clears = clears
      ..foot = foot;
  }
}

class _RenderTipPlace extends RenderProxyBox {
  _RenderTipPlace(this._target, this._above, this._clears, this._foot);

  /// Painted again on its own, at each frame that comes, so that what it
  /// stands over isn't.
  @override
  bool get isRepaintBoundary => true;

  /// Paints it again in the next frame that comes, which it asks for none
  /// of, reading where its control stands then; null while none is asked.
  int? _next;

  void _again(Duration _) {
    _next = null;
    markNeedsPaint();
  }

  @override
  void detach() {
    if (_next case final next?) {
      SchedulerBinding.instance.cancelFrameCallbackWithId(next);
      _next = null;
    }
    super.detach();
  }

  RenderBox _target;
  set target(RenderBox value) {
    if (value == _target) return;
    _target = value;
    markNeedsPaint();
  }

  bool _above;
  set above(bool value) {
    if (value == _above) return;
    _above = value;
    markNeedsPaint();
  }

  bool _clears;
  set clears(bool value) {
    if (value == _clears) return;
    _clears = value;
    markNeedsPaint();
  }

  double _foot;
  set foot(double value) {
    if (value == _foot) return;
    _foot = value;
    markNeedsLayout();
  }

  /// Where its tip stands, as it was last painted; null while it stands
  /// nowhere.
  Offset? _at;

  Size get _room => Size(size.width, math.max(0, size.height - _foot));

  @override
  void performLayout() {
    size = constraints.biggest;
    child?.layout(BoxConstraints.loose(_room), parentUsesSize: true);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    final target = _target;
    _at = null;
    _next ??= SchedulerBinding.instance.scheduleFrameCallback(
      _again,
      scheduleNewFrame: false,
    );
    if (child == null || !target.attached || !target.hasSize) return;
    final transform = target.getTransformTo(this);
    if (transform.determinant() == 0) return;
    final stands = MatrixUtils.transformRect(
      transform,
      Offset.zero & target.size,
    );
    final at = positionDependentBox(
      size: _room,
      childSize: child.size,
      target: stands.center,
      verticalOffset: _clears ? stands.height / 2 + _tipGap : _tipOffset,
      preferBelow: !_above,
    );
    _at = at;
    context.paintChild(child, offset + at);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final child = this.child;
    final at = _at;
    if (child == null || at == null) return false;
    return result.addWithPaintOffset(
      offset: at,
      position: position,
      hitTest: (result, transformed) =>
          child.hitTest(result, position: transformed),
    );
  }

  @override
  bool hitTestSelf(Offset position) => false;

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final at = _at;
    if (at != null) transform.translateByDouble(at.dx, at.dy, 0, 1);
  }
}

/// A tip as [Tip] draws it (design page 20's `.qtip`; L358): its [words]
/// on the ink, with a control's corner for its height, no wider than
/// [widest].
class TipBox extends StatelessWidget {
  const TipBox(this.words, {super.key, this.padding = tipPadding, this.widest});

  final InlineSpan words;
  final EdgeInsets padding;
  final double? widest;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final style = tipWords(palette);
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: widest ?? double.infinity),
      child: DefaultTextStyle(
        style: style,
        child: DecoratedBox(
          decoration: tipGround(palette),
          child: Padding(
            padding: padding,
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: Text.rich(words, style: style),
            ),
          ),
        ),
      ),
    );
  }
}

/// The room around a tip's words (design page 20's `.qtip`).
const tipPadding = EdgeInsets.symmetric(horizontal: 10, vertical: 7);

/// A tip's words, the page's colour on the ink (design page 20's `.qtip`).
TextStyle tipWords(Palette palette) => TextStyle(
  fontFamily: Fonts.ui,
  fontSize: 12,
  fontWeight: FontWeight.w500,
  height: 1,
  color: palette.page,
);

/// A tip's ground: the ink, with a control's corner for its height
/// (look.md, *Corners*), and the shadow of what floats.
Decoration tipGround(Palette palette) =>
    ControlDecoration(color: palette.ink, boxShadow: palette.shadow2);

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
        excludeFromSemantics: true,
        behavior: HitTestBehavior.opaque,
        onTap: () {
          if (!wasShown.value) show();
        },
        child: TouchTarget.heard(
          child: Semantics(
            button: true,
            tooltip: tip,
            onTap: () => shown.value ? hide() : show(),
            child: Floating(
              controller: portal,
              place: (_) => const FloatAbove(gap: _gap, toEnd: true),
              growth: growing,
              floating: (_) =>
                  IgnorePointer(child: TipBox(TextSpan(text: tip))),
              child: builder(context, shown.value),
            ),
          ),
        ),
      ),
    );
  }
}
