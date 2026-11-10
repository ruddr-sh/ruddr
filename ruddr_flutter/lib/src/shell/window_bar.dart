import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../theme/palette.dart';
import '../widgets/glyph.dart';
import '../widgets/state_fade.dart';
import 'needs_you.dart';
import 'window_frame.dart';

/// The app's mark, its dot live: amber while Needs you holds anything, and
/// the colour of its r again once Needs you is empty, changing as a colour
/// does (brand.md).
class LiveMark extends ConsumerWidget {
  const LiveMark({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final waits = ref.watch(
      chatsProvider.select(
        (chats) => needsOf(chats.value ?? const <Chat>[]).isNotEmpty,
      ),
    );
    return StateFade(
      on: waits,
      builder: (context, t, _) => Glyph(
        Glyphs.mark,
        color: palette.ink,
        ground: palette.page,
        accent: Color.lerp(palette.page, palette.accent, t),
      ),
    );
  }
}

/// The window's buttons, Minimize, Maximize and Close, each 46 px wide as
/// on Windows and as tall as the row they end.
class WindowButtons extends StatelessWidget {
  const WindowButtons({super.key, required this.frame});

  final WindowFrame frame;

  /// How wide the three are.
  static const width = 3 * _WindowButton.width;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      _WindowButton(Glyphs.minimize, onTap: frame.minimize),
      _WindowButton(Glyphs.maximize, onTap: frame.toggleMaximized),
      _WindowButton(Glyphs.close, onTap: frame.close),
    ],
  );
}

class _WindowButton extends StatelessWidget {
  const _WindowButton(this.glyph, {required this.onTap});

  static const width = 46.0;

  final GlyphData glyph;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(
        width: width,
        child: Center(child: Glyph(glyph, color: Palette.of(context).ink2)),
      ),
    );
  }
}

/// A row of the window's bar, [child]: wherever nothing in it takes the
/// pointer itself, as a button, a link or a field does, dragging moves the
/// window, and a double click maximizes or restores it. A window with no
/// frame of its own, as on a phone, has no bar, and [child] is a row like
/// any other.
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
      _RenderWindowDrag(frame, settings);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderWindowDrag renderObject,
  ) {
    renderObject
      ..frame = frame
      ..settings = settings;
  }
}

/// Takes a pointer only where nothing under it listens for one, so a press
/// on a button or a link is theirs at once, never held for a double click.
class _RenderWindowDrag extends RenderProxyBox {
  _RenderWindowDrag(this.frame, DeviceGestureSettings? settings) {
    this.settings = settings;
  }

  WindowFrame frame;

  late final _drag = PanGestureRecognizer(debugOwner: this)
    ..onStart = (_) => frame.startDragging();
  late final _doubleClick = DoubleTapGestureRecognizer(debugOwner: this)
    ..onDoubleTap = () => unawaited(frame.toggleMaximized());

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

/// Where the window's buttons stand over the window's body, which gives it
/// on a desktop's window ([WindowBody]): at its top right, over the end of
/// the chat area's header row, or of the side panel's once it is [open]
/// there.
class WindowCorner extends InheritedWidget {
  const WindowCorner({
    super.key,
    required this.open,
    required this.beside,
    required this.panelWidth,
    required this.overhang,
    required super.child,
  });

  /// How far the side panel has opened.
  final Animation<double> open;

  /// Whether the panel sits beside the chat, narrowing it as it opens,
  /// rather than in its place.
  final bool beside;

  /// How wide the panel is beside the chat.
  final double panelWidth;

  /// How far the side panel's end stands past the window's, as it slides in
  /// or out.
  final ValueListenable<double> overhang;

  static WindowCorner? _maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<WindowCorner>();

  @override
  bool updateShouldNotify(WindowCorner oldWidget) =>
      oldWidget.open != open ||
      oldWidget.beside != beside ||
      oldWidget.panelWidth != panelWidth ||
      oldWidget.overhang != overhang;
}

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
/// buttons take over it: all of theirs, or, as the side panel opens beside
/// the chat, what is left of theirs past the panel's edge, so that what
/// ends the row stays where it is until the panel's edge comes to it, and
/// then goes with it. None without the window's buttons.
class _ButtonsRoom extends StatelessWidget {
  const _ButtonsRoom();

  @override
  Widget build(BuildContext context) {
    final corner = WindowCorner._maybeOf(context);
    if (corner == null) return const SizedBox.shrink();
    if (!corner.beside) return const SizedBox(width: WindowButtons.width);
    return AnimatedBuilder(
      animation: corner.open,
      builder: (context, _) => SizedBox(
        width: math.max(
          0,
          WindowButtons.width - corner.panelWidth * corner.open.value,
        ),
      ),
    );
  }
}

/// The side panel's header row, [child], ending in the room the window's
/// buttons take. As the panel slides in or out, its end past the window's,
/// [child] shows only where they don't stand, so that what it holds comes
/// out from under them, never through them. Without the window's buttons,
/// [child] alone.
class PanelRowEnd extends StatelessWidget {
  const PanelRowEnd({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final corner = WindowCorner._maybeOf(context);
    if (corner == null) return child;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: ClipRect(clipper: _ClearOf(corner.overhang), child: child),
        ),
        const SizedBox(width: WindowButtons.width),
      ],
    );
  }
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
/// end, as the children keep their sizes, rather than overflowing it.
class CutRow extends Flex {
  const CutRow({super.key, super.spacing, required super.children})
    : super(direction: Axis.horizontal);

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
