import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

import '../theme/motion.dart';
import 'shown_fade.dart';
import 'state_fade.dart';
import 'tip.dart';
import 'touch_target.dart';
import 'unselected.dart';

/// What you press, a button or an icon, built as one piece (A322): its
/// touch room ([TouchTarget]), its [tip], what it says to screen readers,
/// its tap, secondary tap and long press, and the hover's ground and its
/// other state, [on], each eased in and out over a small change of state's
/// time (motion.md) for [builder] to draw its face by. A mouse's drag that
/// starts on it selects nothing ([Unselected]), and the words on it, as
/// [words], are no part of a selection around it.
///
/// It is one element, which builds its face again at each step of its
/// hover's, [on]'s and [face]'s fades, but not of its showing's, a fade
/// around it ([ShownFade]) that its face doesn't draw: each of a row's
/// controls holds one, and builds it again with each build of the row.
class Control extends StatefulWidget {
  const Control({
    super.key,
    required this.builder,
    this.child,
    this.onTap,
    this.onSecondaryTap,
    this.onLongPress,
    this.onPress,
    this.onHover,
    this.on = false,
    this.face,
    this.shown,
    this.rest,
    this.label,
    this.value,
    this.tip,
    this.keys,
    this.tipOnPhone = false,
    this.words = false,
    this.least = minTouch,
    this.reach = EdgeInsets.zero,
    this.near,
    this.around,
  });

  /// Draws its face by how far each of its states stands ([ControlLook]),
  /// around [child].
  final Widget Function(BuildContext context, ControlLook look, Widget? child)
  builder;

  /// What its states don't change, built once.
  final Widget? child;

  /// What a click or a tap on it does; while it's null, it does nothing,
  /// takes no hover, and says so to screen readers.
  final VoidCallback? onTap;
  final VoidCallback? onSecondaryTap;
  final VoidCallback? onLongPress;

  /// What a press does as it lands, with true, and as it lifts or is called
  /// off, with false, as a hold counts it: anywhere it takes a touch, its
  /// touch room on the phone included.
  final ValueChanged<bool>? onPress;

  /// Told when the pointer comes over it, and when it leaves.
  final ValueChanged<bool>? onHover;

  /// Its other state, as a choice that's on, eased as its hover is.
  final bool on;

  /// What its face shows, as its glyph: another crosses into it, the one
  /// before fading out under it ([ControlLook.crossed]).
  final Object? face;

  /// For one that shows and hides, as a message's Copy, whether it shows:
  /// it fades in and out with it, and takes no pointer while hidden. Screen
  /// readers find it either way, as one node with its [label] and its tap.
  /// Null for one that always shows.
  final bool? shown;

  /// For one that [shown] hides, what stands in its place once it has faded
  /// out, as a message's Copy's room beside it: its face, its tip and what
  /// takes its pointer are built from the frame it starts to show until it
  /// has faded out, and cost nothing to build the rest of the time (A318).
  /// With none, they're built hidden too.
  final Widget? rest;

  /// What it does, for screen readers, where its words don't say it.
  final String? label;

  /// What screen readers hear as its value, as a count.
  final String? value;

  /// Its tip, through the app's one [Tip], with the [keys] that do what it
  /// does, on hover on the desktop, and on a long press on the phone as
  /// [tipOnPhone]. Screen readers hear it unless it is its [label].
  final String? tip;
  final SingleActivator? keys;
  final bool tipOnPhone;

  /// Whether its face holds words, which a selection around it leaves out.
  final bool words;

  /// Its touch room: [TouchTarget.least], [TouchTarget.reach] and
  /// [TouchTarget.near].
  final double least;
  final EdgeInsets reach;
  final double? near;

  /// What stands around its face as part of it, inside what takes its
  /// pointer, its touch room and its fade as it shows, as Copy's ground
  /// reaching past it to the edge of what it floats over: a hover, a click
  /// or a drag that starts there is the control's.
  final Widget Function(Widget face)? around;

  @override
  State<Control> createState() => _ControlState();
}

/// How far each of a [Control]'s states stands, from 0 to 1, as it eases
/// them, for its face to be drawn by.
class ControlLook {
  const ControlLook._({
    required this.hover,
    required this.on,
    required this._face,
    required this._from,
    required this._cross,
  });

  /// How far its hover's ground has come in.
  final double hover;

  /// How far [Control.on] has come in.
  final double on;

  final Object? _face;
  final Object? _from;

  /// How far its face has crossed from [_from], while it crosses.
  final Animation<double>? _cross;

  /// Its [Control.face] as [draw] draws it. While another crosses into it,
  /// over a small change of state's time, the one before fades out under
  /// it (motion.md); at rest, it alone is built.
  Widget crossed<F>(Widget Function(F face) draw) {
    final face = draw(_face as F);
    final cross = _cross;
    if (cross == null) return face;
    return Stack(
      alignment: Alignment.center,
      children: [
        FadeTransition(
          opacity: ReverseAnimation(cross),
          child: draw(_from as F),
        ),
        FadeTransition(opacity: cross, child: face),
      ],
    );
  }
}

class _ControlState extends State<Control> with TickerProviderStateMixin {
  late final EasedState _hover;
  late final EasedState _on;

  /// How far its face has crossed from [_from].
  late final EasedState _cross;
  Object? _from;

  var _hovered = false;

  bool get _enabled => widget.onTap != null;

  @override
  void initState() {
    super.initState();
    _hover = _eased(0);
    _on = _eased(widget.on ? 1 : 0);
    _cross = _eased(1);
  }

  EasedState _eased(double t) => EasedState(t, vsync: this, moved: _moved);

  void _moved() => setState(() {});

  /// Eases [state] on or off, unless it heads there already.
  void _ease(EasedState state, bool on) {
    final end = on ? 1.0 : 0.0;
    if (end != state.end) state.ease(end, Motion.of(context).short);
  }

  void _hovers(bool over) {
    _hovered = over;
    _ease(_hover, over && _enabled);
    widget.onHover?.call(over);
  }

  @override
  void didUpdateWidget(Control oldWidget) {
    super.didUpdateWidget(oldWidget);
    _ease(_hover, _hovered && _enabled);
    _ease(_on, widget.on);
    if (widget.face != oldWidget.face) {
      // Back to the face it crosses from, it turns where it stands; to
      // another, it starts again.
      final back = widget.face == _from;
      _cross.ease(1, Motion.of(context).short, from: back ? 1 - _cross.t : 0);
      _from = oldWidget.face;
    }
  }

  @override
  void dispose() {
    _hover.dispose();
    _on.dispose();
    _cross.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = _enabled;
    final shown = widget.shown;
    final look = ControlLook._(
      hover: _hover.t,
      on: _on.t,
      face: widget.face,
      from: _from,
      cross: _cross.t < 1 ? _cross.animation : null,
    );
    Widget face = widget.builder(context, look, widget.child);
    if (widget.words) face = SelectionContainer.disabled(child: face);
    if (widget.around case final around?) face = around(face);
    final settings = MediaQuery.maybeGestureSettingsOf(context);
    Widget control = MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : MouseCursor.defer,
      onEnter: (_) => _hovers(true),
      onExit: (_) => _hovers(false),
      child: RawGestureDetector(
        gestures: {
          if (widget.onTap != null || widget.onSecondaryTap != null)
            TapGestureRecognizer:
                GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
                  () => TapGestureRecognizer(debugOwner: this),
                  (tap) => tap
                    ..onTap = widget.onTap
                    ..onSecondaryTap = widget.onSecondaryTap
                    ..gestureSettings = settings,
                ),
          if (widget.onLongPress != null)
            LongPressGestureRecognizer:
                GestureRecognizerFactoryWithHandlers<
                  LongPressGestureRecognizer
                >(
                  () => LongPressGestureRecognizer(debugOwner: this),
                  (press) => press
                    ..onLongPress = widget.onLongPress
                    ..gestureSettings = settings,
                ),
          ...unselectedDrag(context),
        },
        child: face,
      ),
    );
    // Its tip, around what takes its pointer and what it says.
    Widget tipped(Widget control) => switch (widget.tip) {
      final tip? => Tip(
        tip: tip,
        keys: widget.keys,
        onPhone: widget.tipOnPhone,
        excludeFromSemantics: tip == widget.label,
        child: control,
      ),
      null => control,
    };
    control = shown == null
        ? tipped(
            Semantics(
              button: true,
              enabled: enabled,
              label: widget.label,
              value: widget.value,
              child: control,
            ),
          )
        // What screen readers find of it, shown or not, the one node as it
        // comes to show and goes, which their focus stays on; its fade and
        // its tip within it, built while it shows and fades as [rest] says.
        : Semantics(
            container: true,
            button: true,
            label: widget.label,
            onTap: widget.onTap,
            child: ShownFade(
              shown: shown,
              rest: widget.rest,
              around: (faded) => tipped(ExcludeSemantics(child: faded)),
              child: control,
            ),
          );
    if (widget.onPress case final press?) {
      control = Listener(
        onPointerDown: (event) {
          if (event.buttons == kPrimaryButton) press(true);
        },
        onPointerUp: (_) => press(false),
        onPointerCancel: (_) => press(false),
        child: control,
      );
    }
    return TouchTarget(
      active: shown ?? true,
      least: widget.least,
      reach: widget.reach,
      near: widget.near,
      child: control,
    );
  }
}
