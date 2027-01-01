import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

import '../theme/motion.dart';
import 'first_click.dart';
import 'key_stops.dart' show KeyPressed, KeysWithin;
import 'menu_keys.dart' show MenuEntry;
import 'shown_fade.dart';
import 'state_fade.dart';
import 'tip.dart';
import 'touch_target.dart';
import 'unselected.dart';

/// What you press, a button, an icon or a list's row, built as one piece
/// (A322, A335): its touch room ([TouchTarget]), its [tip], what it says to
/// screen readers ([says]), its tap, secondary tap and long press, and the
/// hover's ground and its other state, [on], each eased in and out over a
/// small change of state's time (motion.md) for [builder] to draw its face
/// by. Tab comes on it, where Enter and Space do what a click does, and it
/// looks there as it does under the pointer ([KeyStops]). A mouse's drag that starts on it selects nothing ([Unselected]), and
/// the words on it stand apart from a selection around it, or join it, as
/// its [words] say.
///
/// It is one element, which builds its face again at each step of its
/// hover's, [on]'s and [face]'s fades that its face draws by, but not of
/// one its face doesn't read ([ControlLook]), which takes its end at once,
/// nor of its showing's, a fade around it ([ShownFade]) that its face
/// doesn't draw: each of a row's controls holds one, and builds it again
/// with each build of the row.
class Control extends StatefulWidget {
  const Control({
    super.key,
    this.builder,
    this.child,
    this.onTap,
    this.onSecondaryTap,
    this.onLongPress,
    this.onPress,
    this.firstClickOnly = false,
    this.onHover,
    this.hoversByKeys = false,
    this.onMove,
    this.restsOnMove = false,
    this.on = false,
    this.face,
    this.shown,
    this.rest,
    this.says = ControlSays.button,
    this.label,
    this.value,
    this.selected,
    this.toggled,
    this.expanded,
    this.tip,
    this.keys,
    this.also,
    this.tipOnPhone = false,
    this.words = ControlWords.join,
    this.opaque = false,
    this.touches = true,
    this.least = minTouch,
    this.reach = EdgeInsets.zero,
    this.near,
    this.around,
  });

  /// Draws its face by how far each of its states stands ([ControlLook]),
  /// around [child]. Without it, [child] is its face, which draws itself, as
  /// a list's button's does by what [onHover] tells it, and it eases none of
  /// its states.
  final Widget Function(BuildContext context, ControlLook look, Widget? child)?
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

  /// Whether it takes a click only as its first, never a double click's
  /// second ([FirstClickOnly]), as one that stops, deletes or sends something
  /// at once, and that your own click can bring under the pointer.
  final bool firstClickOnly;

  /// Told when the pointer comes over it, and when it leaves.
  final ValueChanged<bool>? onHover;

  /// Whether the keyboard on it, or on what it holds, is a hover to [onHover]
  /// too, as in a list's row that shows its buttons by it ([KeysWithin]).
  final bool hoversByKeys;

  /// Told where the pointer is on the page as it comes over it and as it
  /// moves there, as a chat's row waits for it to rest.
  final ValueChanged<Offset>? onMove;

  /// Whether a rest on it begins only as the pointer moves over it, never
  /// as it comes under a still pointer, as a list's row does while its list
  /// scrolls under it (threads.md; the owner, 2026-12-16; L431): it lights
  /// and tells [onHover] and [onMove] at the pointer's first move there,
  /// and stays as it is when it leaves unlit. Off, as a button's, its hover
  /// begins as it comes under the pointer, still or not.
  ///
  /// It's also what tells a list's row from a button where a screen reader
  /// hears it by its label ([ControlSays.label]): a row is heard with what
  /// stands round it, as its menu. One that has a menu and leaves this off
  /// is heard as a button is, without it.
  final bool restsOnMove;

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

  /// What screen readers find of it: a button, by default.
  final ControlSays says;

  /// What it does, for screen readers, where its words don't say it.
  final String? label;

  /// What screen readers hear as its value, as a count.
  final String? value;

  /// For screen readers, whether it is the one chosen, and whether what it
  /// folds is open, as a list's rows say; null for one that says neither.
  final bool? selected;
  final bool? toggled;
  final bool? expanded;

  /// Its tip, through the app's one [Tip], with the [keys] that do what it
  /// does, on hover on the desktop, and on a long press on the phone as
  /// [tipOnPhone]. Screen readers hear it unless it is its [label].
  final String? tip;
  final SingleActivator? keys;

  /// What a click on it does with a key held, in its tip ([Tip.also]).
  final String? also;
  final bool tipOnPhone;

  /// What a selection around it makes of the words on its face.
  final ControlWords words;

  /// Whether it takes the pointer anywhere in its box, as a row does,
  /// though its face draws nothing there; else only where its face draws.
  final bool opaque;

  /// Whether it takes a touch beyond what it draws on the phone
  /// ([TouchTarget.active]): one that does nothing now, as a new chat's row
  /// while it's open, takes none.
  final bool touches;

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

/// What screen readers find of a [Control].
enum ControlSays {
  /// A button, with its [Control.label] and [Control.value], and whether it
  /// can be pressed, around what its face says, as a button's.
  button,

  /// A button that says its [Control.label] and [Control.value] alone,
  /// none of what its face says, as a list's row that names what it opens.
  label,

  /// What its face says, with a button role while it takes a tap. A row
  /// that only shows words keeps them readable on their own.
  words,
}

/// What a selection around a [Control] makes of the words on its face.
enum ControlWords {
  /// They stand apart, as a button's label: it leaves them out.
  apart,

  /// They join it, as an item's row's, whose words are what you read: a
  /// drag from around the control takes them in, though one that starts on
  /// it selects nothing.
  join,
}

/// How far each of a [Control]'s states stands, from 0 to 1, as it eases
/// them, for its face to be drawn by. It reads them as they stand, and
/// marks each one its face reads as one it draws by: a state the face
/// doesn't read, as a selected row's hover, takes its end at once, with no
/// step to show and nothing built again for it.
class ControlLook {
  const ControlLook._(this._control);

  final _ControlState _control;

  /// How far its hover's ground has come in.
  double get hover => _control._drawnBy(_control._hover);

  /// How far [Control.on] has come in.
  double get on => _control._drawnBy(_control._on);

  /// How far it stands hovered or [Control.on], as one state: a row's
  /// ground, which either lights.
  double get lit => _control._drawnBy(_control._lit);

  /// Its [Control.face] as [draw] draws it. While another crosses into it,
  /// over a small change of state's time, the one before fades out under
  /// it (motion.md); at rest, it alone is built.
  Widget crossed<F>(Widget Function(F face) draw) {
    final control = _control;
    final face = draw(control.widget.face as F);
    if (control._drawnBy(control._cross) == 1) return face;
    final cross = control._cross.animation;
    return Stack(
      alignment: Alignment.center,
      children: [
        FadeTransition(
          opacity: ReverseAnimation(cross),
          child: draw(control._from as F),
        ),
        FadeTransition(opacity: cross, child: face),
      ],
    );
  }
}

class _ControlState extends State<Control>
    with TickerProviderStateMixin
    implements KeyPressed {
  late final EasedState _hover;
  late final EasedState _on;
  late final EasedState _lit;

  /// How far its face has crossed from [_from].
  late final EasedState _cross;
  Object? _from;

  var _hovered = false;

  /// Whether the keyboard is on it, or on what it holds.
  var _keyed = false;

  @override
  VoidCallback? get keyPress => widget.onTap;

  @override
  bool get keyIsRow => widget.hoversByKeys && widget.onTap == null;

  @override
  bool get keyChosen => widget.selected ?? false;

  @override
  bool get keyHidden => !(widget.shown ?? true);

  @override
  bool get keyPasses => widget.shown != null;

  @override
  void keysWithin({required bool within}) {
    if (!mounted || within == _keyed) return;
    _keyed = within;
    _easeLook();
    if (widget.hoversByKeys) _tellHover();
  }

  void _tellHover() =>
      widget.onHover?.call(_hovered || widget.hoversByKeys && _keyed);

  /// The states its face read as it was last built, which it draws by.
  final _drawn = <EasedState>{};

  bool get _enabled => widget.onTap != null;

  /// Whether it looks as under the pointer: the pointer on it, or a keyboard,
  /// its own or its menu's, whose item it is ([MenuEntry]).
  bool get _hoverLook =>
      MenuEntry.litOf(context, hovered: _hovered || _keyed) && _enabled;

  bool get _lights => _hoverLook || widget.on;

  @override
  void initState() {
    super.initState();
    _hover = _eased(0);
    _on = _eased(widget.on ? 1 : 0);
    _lit = _eased(widget.on ? 1 : 0);
    _cross = _eased(1);
  }

  EasedState _eased(double t) => EasedState(t, vsync: this, moved: _moved);

  void _moved() => setState(() {});

  /// Where [state] stands, marked as one its face draws by.
  double _drawnBy(EasedState state) {
    _drawn.add(state);
    return state.t;
  }

  /// Eases [state] on or off, unless it heads there already: over a small
  /// change of state's time where its face draws by it, else at once.
  void _ease(EasedState state, bool on) {
    final end = on ? 1.0 : 0.0;
    if (end == state.end) return;
    if (_drawn.contains(state)) {
      state.ease(end, Motion.of(context).short);
    } else {
      state.stand(end);
    }
  }

  /// Eases its hover, [Control.on] and its being lit to where they stand,
  /// for a [Control.builder] to draw its face by; one with none draws none.
  void _easeLook() {
    if (widget.builder == null) return;
    _ease(_hover, _hoverLook);
    _ease(_on, widget.on);
    _ease(_lit, _lights);
  }

  void _hovers(bool over) {
    _hovered = over;
    _easeLook();
    _tellHover();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _easeLook();
  }

  @override
  void didUpdateWidget(Control oldWidget) {
    super.didUpdateWidget(oldWidget);
    _easeLook();
    if (widget.face != oldWidget.face) {
      // Back to the face it crosses from, it turns where it stands; to
      // another, it starts again.
      final back = widget.face == _from;
      if (_drawn.contains(_cross)) {
        _cross.ease(1, Motion.of(context).short, from: back ? 1 - _cross.t : 0);
      } else {
        _cross.stand(1);
      }
      _from = oldWidget.face;
    }
  }

  @override
  void dispose() {
    _hover.dispose();
    _on.dispose();
    _lit.dispose();
    _cross.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = _enabled;
    final shown = widget.shown;
    // What its face reads as it builds now is what it draws by.
    _drawn.clear();
    Widget face = switch (widget.builder) {
      final builder? => builder(context, ControlLook._(this), widget.child),
      null => widget.child ?? const SizedBox.shrink(),
    };
    // A state its face no longer reads stands at its end now, its ease
    // under way or not, as a row's hover once its selected ground takes its
    // place: nothing steps on, and nothing builds again for it.
    for (final state in [_hover, _on, _lit, _cross]) {
      if (!_drawn.contains(state)) state.stand(state.end);
    }
    if (widget.words == ControlWords.apart) {
      face = SelectionContainer.disabled(child: face);
    }
    if (widget.around case final around?) face = around(face);
    face = MenuEntry.apart(context, face);
    final focused = MenuEntry.focusedOf(context);
    final settings = MediaQuery.maybeGestureSettingsOf(context);
    final move = widget.onMove;
    final restsOnMove = widget.restsOnMove;
    Widget control = MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : MouseCursor.defer,
      onEnter: restsOnMove
          ? null
          : (event) {
              _hovers(true);
              move?.call(event.position);
            },
      onHover: restsOnMove
          ? (event) {
              if (!_hovered) _hovers(true);
              move?.call(event.position);
            }
          : move == null
          ? null
          : (event) => move(event.position),
      onExit: (_) {
        if (_hovered || !restsOnMove) _hovers(false);
      },
      child: RawGestureDetector(
        behavior: widget.opaque ? HitTestBehavior.opaque : null,
        excludeFromSemantics: widget.says == ControlSays.words,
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
        also: widget.also,
        onPhone: widget.tipOnPhone,
        excludeFromSemantics: tip == widget.label,
        child: control,
      ),
      null => control,
    };
    control = switch ((shown, widget.says)) {
      // What screen readers find of one that shows and hides, shown or not,
      // the one node as it comes to show and goes, its touch room's, which
      // their focus stays on; its fade and its tip within it, built while it
      // shows and fades as [Control.rest] says.
      (final shown?, _) => Semantics(
        button: true,
        label: widget.label ?? widget.tip,
        value: widget.value,
        selected: widget.selected,
        toggled: widget.toggled,
        expanded: widget.expanded,
        onTap: widget.onTap,
        onLongPress: widget.onLongPress,
        child: ShownFade(
          shown: shown,
          rest: widget.rest,
          around: (faded) => tipped(ExcludeSemantics(child: faded)),
          child: control,
        ),
      ),
      (null, ControlSays.button) => tipped(
        Semantics(
          button: true,
          enabled: enabled,
          label: widget.label,
          value: widget.value,
          focused: focused,
          selected: widget.selected,
          toggled: widget.toggled,
          expanded: widget.expanded,
          child: control,
        ),
      ),
      (null, ControlSays.label) => tipped(
        Semantics(
          button: true,
          label: widget.label,
          value: widget.value,
          focused: focused,
          selected: widget.selected,
          toggled: widget.toggled,
          expanded: widget.expanded,
          onTap: widget.onTap,
          onLongPress: widget.onLongPress,
          excludeSemantics: true,
          child: control,
        ),
      ),
      (null, ControlSays.words) => tipped(
        Semantics(
          button: enabled ? true : null,
          label: widget.label,
          value: widget.value,
          focused: focused,
          selected: widget.selected,
          toggled: widget.toggled,
          expanded: widget.expanded,
          onTap: widget.onTap,
          onLongPress: widget.onLongPress,
          child: control,
        ),
      ),
    };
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
    if (widget.firstClickOnly) control = FirstClickOnly(child: control);
    return TouchTarget(
      active: widget.touches && (shown ?? true),
      least: widget.least,
      reach: widget.reach,
      near: widget.near,
      // A button is heard by itself wherever it stands, one heard by its
      // label alone too, as a decision's pin. A list's row takes what's said
      // of it from outside, as its menu; and one that shows and goes is one
      // node, shown or not.
      apart:
          shown != null ||
          switch (widget.says) {
            ControlSays.button => true,
            ControlSays.label => !widget.restsOnMove,
            ControlSays.words => false,
          },
      child: control,
    );
  }
}
