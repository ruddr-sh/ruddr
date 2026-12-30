import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../widgets/glide_width.dart';
import '../widgets/glyph.dart';
import '../widgets/out_of_sight.dart';
import '../widgets/state_fade.dart';
import '../widgets/touch_target.dart';
import '../widgets/zoom.dart';
import 'needs_you.dart';
import 'reopen.dart';
import 'side_panel.dart' show PanelWidths;
import 'window_frame.dart';
import '../widgets/tip.dart';

/// The app's mark, its dot live: amber while Needs you holds anything, and
/// the colour of its r again once Needs you is empty, changing as a colour
/// does (brand.md).
class LiveMark extends ConsumerWidget {
  const LiveMark({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => WaitingMark(
    waits: ref.watch(
      chatsProvider.select(
        (chats) => needsOf(chats.value ?? const <Chat>[]).isNotEmpty,
      ),
    ),
  );
}

/// The app's mark at [size], its dot amber while something [waits] on you
/// and the colour of its r otherwise, changing as a colour does (brand.md):
/// the title bar's, for Needs you ([LiveMark]), and the R's at the status
/// bar's right end, for your plan (payments.md, *Your plan, in the app*).
class WaitingMark extends StatelessWidget {
  const WaitingMark({super.key, required this.waits, this.size = 16});

  final bool waits;
  final double size;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return StateFade(
      on: waits,
      builder: (context, t, _) => Glyph(
        Glyphs.mark,
        size: size,
        color: palette.ink,
        ground: palette.page,
        accent: Color.lerp(palette.page, palette.accent, t),
      ),
    );
  }
}

/// The window's buttons where the app draws them, on Windows and Linux; a Mac
/// has macOS's own ([WindowFrame.lights]). Minimize, Maximize and Close, at
/// Windows' own size: each 46 by 32 of the window's pixels, as Windows draws
/// its caption buttons, never grown by the desktop's zoom, at the top of the
/// row they end. They answer the pointer as Windows' own do: Minimize and
/// Maximize on the page's hover ground for what they stand on, Close on
/// Windows' red with its glyph in white, and each darker while pressed, with
/// Windows' tips. While the window is maximized, Maximize is Restore down, with
/// Windows' glyph for it.
class WindowButtons extends StatelessWidget {
  const WindowButtons({super.key, required this.frame});

  final WindowFrame frame;

  /// How big the three are together, in the window's own pixels.
  static const size = Size(3 * _WindowButton.width, _WindowButton.height);

  /// How wide the three are in [context]'s points, under the desktop's zoom.
  static double widthOf(BuildContext context) =>
      size.width / Zoom.factorOf(context);

  /// Windows' own Close under the pointer.
  static const _closeGround = Color(0xFFC42B1C);
  static const _closeGlyph = Color(0xFFFFFFFF);

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    // Over the window's body, they stand on the chat's header row, on the
    // page, until the side panel's head or Threads' lane's, on the surface,
    // comes under them;
    // the title bar is on the surface.
    final surface =
        WindowCorner._maybeOf(context)?.surface ?? kAlwaysCompleteAnimation;
    // Undoing the desktop's zoom, what's under it is drawn in the window's
    // own pixels.
    return Unzoomed(
      child: WindowFrameRegion(
        child: SizedBox.fromSize(
          size: size,
          child: AnimatedBuilder(
            animation: surface,
            builder: (context, _) {
              final hover = Color.lerp(
                palette.hover,
                palette.hoverRaised,
                surface.value,
              )!;
              return Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _WindowButton(
                    Glyphs.minimize,
                    tip: 'Minimise',
                    ground: hover,
                    onTap: frame.minimize,
                  ),
                  ValueListenableBuilder(
                    valueListenable: frame.maximized,
                    builder: (context, maximized, _) => _WindowButton(
                      maximized ? Glyphs.restore : Glyphs.maximize,
                      tip: maximized ? 'Restore down' : 'Maximise',
                      ground: hover,
                      onTap: frame.toggleMaximized,
                    ),
                  ),
                  _WindowButton(
                    Glyphs.close,
                    tip: 'Close',
                    ground: _closeGround,
                    glyph: _closeGlyph,
                    onTap: frame.close,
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

/// A part of the window's own frame, [child]: its buttons, as its bar is
/// ([WindowDrag]). The system's own take nobody's keys, so a press here isn't
/// one outside what you type in, which would put it down: minimized as you
/// write, the window comes back to the same box and cursor (A552). It's in
/// the boxes' own region, [TextFieldTapRegion]'s; a box in another is kept by
/// [FrameKeepsKeys], and what holds your keys and is no box, as a terminal,
/// takes a press outside it by [elsewhere].
class WindowFrameRegion extends SingleChildRenderObjectWidget {
  const WindowFrameRegion({super.key, required super.child});

  /// Whether [press] is on the window's own frame.
  static bool _took(PointerDownEvent press) {
    final under = HitTestResult();
    WidgetsBinding.instance.hitTestInView(under, press.position, press.viewId);
    return under.path.any((entry) => entry.target is _RenderFrameRegion);
  }

  /// What a [TapRegion] does with a press outside it, [then], but for one on
  /// the window's own frame.
  static TapRegionCallback elsewhere(VoidCallback then) => (press) {
    if (!_took(press)) then();
  };

  @override
  RenderTapRegion createRenderObject(BuildContext context) =>
      _RenderFrameRegion(registry: TapRegionRegistry.maybeOf(context));

  @override
  void updateRenderObject(BuildContext context, RenderTapRegion renderObject) =>
      renderObject.registry = TapRegionRegistry.maybeOf(context);
}

class _RenderFrameRegion extends RenderTapRegion {
  _RenderFrameRegion({super.registry}) : super(groupId: EditableText);
}

/// Keeps your keys in each box of [child], whatever region it's in, as you
/// press the window's own frame ([WindowFrameRegion]). A press anywhere else
/// outside a box does what it does in Flutter.
class FrameKeepsKeys extends StatelessWidget {
  const FrameKeepsKeys({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Actions(
    actions: {EditableTextTapOutsideIntent: _PressOutside()},
    child: child,
  );
}

class _PressOutside extends Action<EditableTextTapOutsideIntent> {
  @override
  Object? invoke(EditableTextTapOutsideIntent intent) =>
      WindowFrameRegion._took(intent.pointerDownEvent)
      ? null
      : callingAction?.invoke(intent);
}

class _WindowButton extends StatefulWidget {
  const _WindowButton(
    this.data, {
    required this.tip,
    required this.ground,
    this.glyph,
    required this.onTap,
  });

  /// Windows' caption button's size, in the window's own pixels.
  static const width = 46.0;
  static const height = 32.0;

  final GlyphData data;

  /// What Windows' own button's tip says.
  final String tip;

  /// Its ground under the pointer.
  final Color ground;

  /// Its glyph's colour under the pointer, when it changes there.
  final Color? glyph;

  final VoidCallback onTap;

  @override
  State<_WindowButton> createState() => _WindowButtonState();
}

class _WindowButtonState extends State<_WindowButton> {
  var _hovered = false;
  var _pressed = false;

  /// How much of black a press mixes into the ground.
  static const _darker = .12;

  void _pressing(bool pressed) => setState(() => _pressed = pressed);

  @override
  Widget build(BuildContext context) {
    final rest = Palette.of(context).ink2;
    final ground = widget.ground;
    final pressed = Color.alphaBlend(
      const Color(0xFF000000).withValues(alpha: _darker),
      ground,
    );
    return Tip(
      tip: widget.tip,
      excludeFromSemantics: true,
      child: TouchTarget.heard(
        child: Semantics(
          button: true,
          label: widget.tip,
          child: MouseRegion(
            onEnter: (_) => setState(() => _hovered = true),
            onExit: (_) => setState(() => _hovered = false),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (_) => _pressing(true),
              onTapUp: (_) => _pressing(false),
              onTapCancel: () => _pressing(false),
              onTap: widget.onTap,
              // A touch lights it as the pointer does.
              child: StateFade(
                on: _hovered || _pressed,
                builder: (context, lit, _) => StateFade(
                  on: _pressed,
                  builder: (context, press, _) {
                    final under = Color.lerp(ground, pressed, press)!;
                    return SizedBox(
                      width: _WindowButton.width,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          ColoredBox(
                            color: under.withValues(alpha: under.a * lit),
                          ),
                          // A glyph that changes cross-fades (motion.md).
                          Center(
                            child: AnimatedSwitcher(
                              duration: Motion.of(context).short,
                              switchInCurve: Motion.curve,
                              switchOutCurve: Motion.reverseCurve,
                              child: Glyph(
                                widget.data,
                                key: ValueKey(widget.data),
                                color: Color.lerp(
                                  rest,
                                  widget.glyph ?? rest,
                                  lit,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A row of the window's bar, [child]: wherever nothing in it takes the
/// pointer itself, as a button, a link or a field does, dragging moves the
/// window, and a double click maximizes or restores it, or does what the
/// Mac's setting says ([WindowFrame.doubleClickHead]). A press there leaves
/// your keys and your cursor where they are, as in the system's own apps
/// (A552; [WindowFrameRegion]). A window with no frame of its own, as on a
/// phone, has no bar, and [child] is a row like any other.
class WindowDrag extends ConsumerWidget {
  const WindowDrag({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final frame = ref.watch(windowFrameProvider);
    if (frame == null) return child;
    return _WindowDrag(
      frame: frame,
      settings: MediaQuery.maybeGestureSettingsOf(context),
      child: child,
    );
  }
}

class _WindowDrag extends SingleChildRenderObjectWidget {
  const _WindowDrag({
    required this.frame,
    required this.settings,
    required super.child,
  });

  final WindowFrame frame;
  final DeviceGestureSettings? settings;

  @override
  _RenderWindowDrag createRenderObject(BuildContext context) =>
      _RenderWindowDrag(
        frame,
        settings,
        registry: TapRegionRegistry.maybeOf(context),
      );

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderWindowDrag renderObject,
  ) {
    renderObject
      ..frame = frame
      ..settings = settings
      ..registry = TapRegionRegistry.maybeOf(context);
  }
}

/// Takes a pointer only where nothing under it listens for one, so a press
/// on a button or a link is theirs at once, never held for a double click.
/// One it takes is the window's own ([WindowFrameRegion]), which takes
/// nobody's keys; one it leaves is outside what you type in, as anywhere.
class _RenderWindowDrag extends _RenderFrameRegion {
  _RenderWindowDrag(
    this.frame,
    DeviceGestureSettings? settings, {
    super.registry,
  }) {
    this.settings = settings;
  }

  WindowFrame frame;

  late final _drag = PanGestureRecognizer(debugOwner: this)
    ..onStart = (_) => frame.startDragging();
  late final _doubleClick = DoubleTapGestureRecognizer(debugOwner: this)
    ..onDoubleTap = () => unawaited(frame.doubleClickHead());

  set settings(DeviceGestureSettings? settings) {
    _drag.gestureSettings = settings;
    _doubleClick.gestureSettings = settings;
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (!size.contains(position)) return false;
    final before = result.path.length;
    hitTestChildren(result, position: position);
    final taken = result.path
        .skip(before)
        .any((entry) => entry.target is RenderPointerListener);
    if (!taken) result.add(BoxHitTestEntry(this, position));
    return true;
  }

  @override
  void handleEvent(PointerEvent event, BoxHitTestEntry entry) {
    if (event is! PointerDownEvent) return;
    _drag.addPointer(event);
    _doubleClick.addPointer(event);
  }

  @override
  void dispose() {
    _drag.dispose();
    _doubleClick.dispose();
    super.dispose();
  }
}

/// The window's corner over the body's top right on a desktop's window
/// ([WindowBody]), over the end of the row under it: Reopen, once another
/// build is installed, opening in as [reopen] runs, [reopenWidth] wide,
/// centred on the row as the row's own controls are, then the window's
/// buttons, at the row's top, but on a Mac, whose own stand at its start.
class CornerButtons extends StatelessWidget {
  const CornerButtons({
    super.key,
    required this.frame,
    required this.reopen,
    required this.reopenWidth,
  });

  final WindowFrame frame;
  final Animation<double> reopen;
  final double reopenWidth;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      AnimatedBuilder(
        animation: reopen,
        builder: (context, button) => reopen.value == 0
            ? const SizedBox.shrink()
            : SizedBox(
                width: reopenWidth * reopen.value,
                // It opens in place, coming out from under the edge of what
                // it has opened, as what's before it in the row glides
                // aside.
                child: ClipRect(
                  child: OverflowBox(
                    minWidth: reopenWidth,
                    maxWidth: reopenWidth,
                    alignment: Alignment.centerRight,
                    child: button,
                  ),
                ),
              ),
        // Over the row's line, as the row's own controls stand.
        child: Padding(
          padding: EdgeInsets.only(bottom: const BorderSide().width),
          child: const Center(child: ReopenButton()),
        ),
      ),
      if (frame.lights == null) WindowButtons(frame: frame),
    ],
  );
}

/// Where the window's corner stands over the window's body, which gives it
/// on a desktop's window ([WindowBody]): at its top right, over the end of
/// the chat area's header row, or of the side panel's once it is [open]
/// there.
class WindowCorner extends InheritedWidget {
  const WindowCorner({
    super.key,
    required this.drawn,
    this.past = const [],
    this.surface = kAlwaysDismissedAnimation,
    required this.overhang,
    required this.reopen,
    required this.reopenWidth,
    required super.child,
  });

  /// Whether the window's buttons stand in it, drawn by the app; a Mac's own
  /// stand at the window's start.
  final bool drawn;

  /// What stands beside the head, between its end and the window's: the side
  /// panel and Threads' lane past the chat's, and the panel past the lane's.
  final List<PastEnd> past;

  /// How far a side has come in under the corner.
  final Animation<double> surface;

  /// How far the end of the side the head is in stands past the window's, as
  /// it slides in or out.
  final ValueListenable<double> overhang;

  /// How far Reopen has opened before the window's buttons.
  final Animation<double> reopen;

  /// How wide Reopen is, open.
  final double reopenWidth;

  /// How wide the corner is now in [context]'s points: the window's buttons,
  /// and as much of Reopen as has opened.
  double widthOf(BuildContext context) =>
      (drawn ? WindowButtons.widthOf(context) : 0) + reopenWidth * reopen.value;

  /// How much of the corner a head takes at its end now, in [context]'s
  /// points: what's left of it past what stands beside the head.
  double _endOf(BuildContext context) =>
      math.max(0, widthOf(context) - _pastWidth);

  double get _pastWidth => past.fold(
    0,
    (all, side) => all + side.width * side.open.value * (1 - side.grown.value),
  );

  /// What moves [_endOf].
  Listenable get _moves => Listenable.merge([
    reopen,
    for (final side in past) ...[side.open, side.grown],
  ]);

  static WindowCorner? _maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<WindowCorner>();

  @override
  bool updateShouldNotify(WindowCorner oldWidget) =>
      oldWidget.drawn != drawn ||
      !listEquals(oldWidget.past, past) ||
      oldWidget.surface != surface ||
      oldWidget.overhang != overhang ||
      oldWidget.reopen != reopen ||
      oldWidget.reopenWidth != reopenWidth;
}

/// A side beside a head, between its end and the window's ([WindowCorner]):
/// how far it has [open]ed of its [width], and how far the head's own side has
/// [grown] over it, given the window.
typedef PastEnd = ({
  Animation<double> open,
  double width,
  Animation<double> grown,
});

/// A header row of the chat area, [children] in a [CutRow], then the room
/// the window's buttons take at its end, which a window too narrow for all
/// of them before it cuts them short at.
class WindowRow extends StatelessWidget {
  const WindowRow({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(child: CutRow(children: children)),
      const _ButtonsRoom(),
    ],
  );
}

/// The room at the end of a header row of the chat area that the window's
/// corner takes over it: all of its, or, as the side panel or Threads' lane
/// opens beside the chat, what is left of its past their edge, so that what
/// ends the row stays where it is until that edge comes to it, and then goes
/// with it. As Reopen opens in, what ends the row glides aside. None without
/// the window's buttons. The room is the view's on show: one out of sight, kept
/// or on its way out, keeps the room it stood with, so that its head stands as
/// it stood (A280).
class _ButtonsRoom extends StatefulWidget {
  const _ButtonsRoom();

  @override
  State<_ButtonsRoom> createState() => _ButtonsRoomState();
}

class _ButtonsRoomState extends State<_ButtonsRoom> {
  /// How wide it stood as its view last showed.
  double? _stood;

  @override
  Widget build(BuildContext context) {
    final corner = WindowCorner._maybeOf(context);
    if (corner == null) return const SizedBox.shrink();
    if (OutOfSight.holdsOf(context)) {
      if (_stood case final stood?) return SizedBox(width: stood);
    }
    return AnimatedBuilder(
      animation: corner._moves,
      builder: (context, _) => SizedBox(width: _stood = corner._endOf(context)),
    );
  }
}

/// How far into a head at the window's top left a Mac's own lights reach
/// now, in [context]'s points ([WindowFrame.lights]): 0 without them,
/// gliding as macOS takes them away for full screen and brings them back
/// (motion.md).
Animation<double> _useLights(BuildContext context, WidgetRef ref) =>
    useGlideWidth(
      useValueListenable(ref.watch(windowFrameProvider)?.lights ?? _noLights) /
          Zoom.factorOf(context),
      duration: Motion.of(context).medium,
    );

final _noLights = ValueNotifier(0.0);

/// The room a Mac's own lights take at the start of a head that stands at
/// the window's top left, as what follows them glides ([_useLights]). None
/// on Windows, on Linux and in full screen.
class LightsRoom extends HookConsumerWidget {
  const LightsRoom({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lights = _useLights(context, ref);
    return AnimatedBuilder(
      animation: lights,
      builder: (context, _) => SizedBox(width: lights.value),
    );
  }
}

/// The side panel's header row, [child], ending in the room the window's
/// corner takes, and starting, once the panel has the whole window, after
/// the room a Mac's own lights take. As Expand grows it from its place, it
/// starts at the panel's edge until that comes to them, and stays there. As
/// the panel slides in or out, its end past the window's, [child] shows
/// only where the window's buttons don't stand, so that what it holds comes
/// out from under them, never through them. Threads' lane's, before the panel,
/// ends in what's left of the corner past that. In no window of a desktop's,
/// [child] alone.
class PanelRow extends HookConsumerWidget {
  const PanelRow({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lights = _useLights(context, ref);
    final corner = WindowCorner._maybeOf(context);
    if (corner == null) return child;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: ClipRect(
            clipper: _ClearOf(corner.overhang),
            child: CustomSingleChildLayout(
              delegate: _PastLights(
                lights: lights,
                whole: context
                    .dependOnInheritedWidgetOfExactType<PanelWidths>()
                    ?.whole,
                corner: () =>
                    math.max(corner.widthOf(context), corner._pastWidth),
              ),
              child: child,
            ),
          ),
        ),
        AnimatedBuilder(
          animation: corner._moves,
          builder: (context, _) => SizedBox(width: corner._endOf(context)),
        ),
      ],
    );
  }
}

/// A panel's header row before the window's corner, or before what stands past
/// it, which takes [corner] of the window, past as much of [lights] as reaches
/// into it: a panel ends at the window's end, so it starts as far from the
/// window's start as it's narrower than [whole], the window's body as it last
/// laid out. The panel lays out at each frame Expand moves it, which reads that
/// anew.
class _PastLights extends SingleChildLayoutDelegate {
  _PastLights({required this.lights, required this.whole, required this.corner})
    : super(relayout: lights);

  final Animation<double> lights;
  final ValueListenable<double>? whole;
  final double Function() corner;

  double _startIn(double width) {
    final whole = this.whole;
    if (whole == null) return 0;
    final before = whole.value - (width + corner());
    return math.max(0, lights.value - math.max(0, before));
  }

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints.tightFor(
        width: math.max(
          0,
          constraints.maxWidth - _startIn(constraints.maxWidth),
        ),
        height: constraints.maxHeight,
      );

  @override
  Offset getPositionForChild(Size size, Size childSize) =>
      Offset(_startIn(size.width), 0);

  @override
  bool shouldRelayout(_PastLights oldDelegate) =>
      oldDelegate.lights != lights || oldDelegate.whole != whole;
}

/// The part of a box the window's buttons don't stand over, while its end
/// is [overhang] past the window's.
class _ClearOf extends CustomClipper<Rect> {
  _ClearOf(this.overhang) : super(reclip: overhang);

  final ValueListenable<double> overhang;

  @override
  Rect getClip(Size size) => Rect.fromLTRB(
    0,
    0,
    (size.width - overhang.value).clamp(0, size.width),
    size.height,
  );

  @override
  bool shouldReclip(_ClearOf oldClipper) => oldClipper.overhang != overhang;
}

/// A [Row] of a header row the window's buttons end: in a window too
/// narrow for all of [children] before them, what doesn't fit is cut at its
/// end, as the children keep their sizes, rather than overflowing it. As
/// wide as it's given, or, with [mainAxisSize] min, as its children.
class CutRow extends Flex {
  const CutRow({
    super.key,
    super.spacing,
    super.mainAxisSize,
    required super.children,
  }) : super(direction: Axis.horizontal);

  @override
  RenderFlex createRenderObject(BuildContext context) => _RenderCutRow(
    direction: direction,
    mainAxisAlignment: mainAxisAlignment,
    mainAxisSize: mainAxisSize,
    crossAxisAlignment: crossAxisAlignment,
    textDirection: getEffectiveTextDirection(context),
    verticalDirection: verticalDirection,
    textBaseline: textBaseline,
    spacing: spacing,
  );
}

class _RenderCutRow extends RenderFlex {
  _RenderCutRow({
    super.direction,
    super.mainAxisAlignment,
    super.mainAxisSize,
    super.crossAxisAlignment,
    super.textDirection,
    super.verticalDirection,
    super.textBaseline,
    super.spacing,
  });

  /// Whether a child stands past its ends.
  var _cut = false;

  final _clip = LayerHandle<ClipRectLayer>();

  @override
  void performLayout() {
    super.performLayout();
    var start = 0.0;
    var end = size.width;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      final at = (child.parentData! as FlexParentData).offset.dx;
      start = math.min(start, at);
      end = math.max(end, at + child.size.width);
    }
    _cut =
        start < -precisionErrorTolerance ||
        end > size.width + precisionErrorTolerance;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (!_cut) {
      _clip.layer = null;
      super.paint(context, offset);
      return;
    }
    _clip.layer = context.pushClipRect(
      needsCompositing,
      offset,
      Offset.zero & size,
      defaultPaint,
      oldLayer: _clip.layer,
    );
  }

  @override
  void dispose() {
    _clip.layer = null;
    super.dispose();
  }
}
