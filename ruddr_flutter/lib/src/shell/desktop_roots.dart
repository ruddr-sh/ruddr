import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

import '../demo/demo_backend.dart';
import '../demo/demo_root.dart';
import '../demo/demo_world.dart' show DemoWorld;
import '../phone/pair_with_pc.dart' show leaveDemoProvider, tryDemoProvider;
import '../theme/motion.dart';
import 'chat_area.dart' show viewRise;
import 'decisions_state.dart' show SidePanel, startPanelsProvider;
import 'open_chat.dart' show startChatProvider;
import 'side_widths.dart';
import 'window_frame.dart';

/// The desktop's two roots over [child], the app, one at a time, each with
/// a container of its own (A402; startup.md, *The first minutes*): the
/// window's, on its server, and the demo's, which Try a demo opens from a
/// first start's stops, over a fresh [DemoBackend], as the phone's is
/// (phone.md, *A demo*; A391).
///
/// The window's container outlives its view while the demo shows, so that
/// what goes on there, its server's setup or an agent's install, goes on,
/// and Leave brings the window back at its stop as it stands then. The
/// demo rises in from below, fading in over the window's last frame; Leave
/// brings the window down from above, fading in over the demo's last frame,
/// and ends the demo. The last frame stands whole under the root that
/// comes until it has: each frame is the two cross-faded, and the window
/// stays opaque throughout, as nothing else draws under them.
///
/// The demo opens on Release notes, its decision beside it, so that somebody
/// new sees at once what an agent asks and how it's answered (A490;
/// opens-on/p1 A; page 121, *Try a demo*), whatever the window has open.
///
/// The demo's root reaches nothing outside the window: it takes none of
/// what the window's [overrides] give, its server, the device's files,
/// its notifications, WSL, Startup apps or the Wi-Fi's forward, but
/// [demoOverrides] and the window, [frame], which it moves, minimizes,
/// maximizes and closes as the window's does, keeping nothing of it; and
/// while it shows, [frame] keeps neither where the window stands nor its
/// widths ([WindowFrame.keeps]).
class DesktopRoots extends StatefulWidget {
  const DesktopRoots({
    super.key,
    required this.overrides,
    this.alike = const [],
    this.frame,
    this.demo = DemoBackend.new,
    required this.child,
  });

  /// What the window's root takes: its backend, what the device is and
  /// what the launch read.
  final List<Override> overrides;

  /// What both roots take, as a test's clock: none in the app.
  final List<Override> alike;

  /// The window around both.
  final WindowFrame? frame;

  /// Makes the demo's backend, fresh for each demo.
  final DemoBackend Function() demo;

  final Widget child;

  @override
  State<DesktopRoots> createState() => _DesktopRootsState();
}

class _DesktopRootsState extends State<DesktopRoots>
    with SingleTickerProviderStateMixin {
  /// The window's root's container, which outlives its view.
  late final ProviderContainer _window;

  /// The view that shows, whose last frame stands for it as it goes.
  final _shown = GlobalKey();

  /// From 0 as a root comes to 1 once it has.
  late final _swap = AnimationController(vsync: this, value: 1)
    ..addStatusListener((status) {
      if (status.isCompleted) _wentAway();
    });
  late final _moving = Motion.curved(_swap);

  /// The demo that shows.
  DemoBackend? _demo;

  /// The last frame of the root that went, under the other as it comes.
  ui.Image? _went;

  /// Whether the window's root came back, down from above.
  var _back = false;

  @override
  void initState() {
    super.initState();
    _window = ProviderContainer(
      overrides: [
        ...widget.alike,
        ...widget.overrides,
        windowFrameProvider.overrideWithValue(widget.frame),
        tryDemoProvider.overrideWithValue(_tryDemo),
      ],
    );
  }

  /// Try a demo: the demo, in a root of its own, the window keeping
  /// nothing from now on. Tapped again as the demo comes, it does nothing.
  void _tryDemo() {
    if (_demo != null) return;
    widget.frame?.keeps = false;
    _swapTo(() {
      _demo = widget.demo();
      _back = false;
    });
  }

  /// Leave, on the demo's band: the window's root again, and the demo
  /// ends, the window keeping again.
  void _leave() {
    final demo = _demo;
    if (demo == null) return;
    demo.end();
    widget.frame?.keeps = true;
    _swapTo(() {
      _demo = null;
      _back = true;
    });
  }

  /// Shows the root [change] picks in place of the one that shows, whose
  /// last frame stands under the other as it comes.
  void _swapTo(VoidCallback change) {
    final motion = Motion.of(context);
    final went = motion.medium == Duration.zero ? null : _lastFrame();
    setState(() {
      change();
      _went?.dispose();
      _went = went;
    });
    _swap
      ..duration = motion.medium
      ..forward(from: 0);
  }

  /// The last frame the view that shows drew; none before it drew one.
  ui.Image? _lastFrame() {
    final boundary = _shown.currentContext?.findRenderObject();
    if (boundary is! RenderRepaintBoundary) return null;
    return boundary.toImageSync(pixelRatio: View.of(context).devicePixelRatio);
  }

  /// The root that comes has, and the last frame of the one that went goes.
  void _wentAway() {
    if (_went == null || !mounted) return;
    setState(() {
      _went?.dispose();
      _went = null;
    });
  }

  @override
  void dispose() {
    _demo?.end();
    _went?.dispose();
    _moving.dispose();
    _swap.dispose();
    _window.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final demo = _demo;
    final went = _went;
    final frame = widget.frame;
    return Stack(
      alignment: Alignment.topLeft,
      fit: StackFit.expand,
      children: [
        // The one that goes stands whole under the one that comes, which
        // fades in over it: faded too, the two would let the window's own
        // ground, which none paints, show through (A402's round 2).
        if (went != null)
          RawImage(key: const ValueKey(#went), image: went, fit: BoxFit.fill),
        // The demo rises in from below, and the window comes back down from
        // above.
        _Comes(
          key: const ValueKey(#shown),
          animation: _moving,
          rise: _back ? -viewRise : viewRise,
          child: RepaintBoundary(
            key: _shown,
            child: switch (demo) {
              null => UncontrolledProviderScope(
                container: _window,
                child: widget.child,
              ),
              final demo => ProviderScope(
                key: ObjectKey(demo),
                overrides: [
                  ...widget.alike,
                  ...demoOverrides(demo),
                  startChatProvider.overrideWithValue(DemoWorld.releaseNotesId),
                  startPanelsProvider.overrideWithValue(const {
                    DemoWorld.releaseNotesId: SidePanel(
                      decision: DemoWorld.releaseNotesLayoutId,
                    ),
                  }),
                  windowFrameProvider.overrideWithValue(
                    frame == null ? null : _DemoFrame(frame),
                  ),
                  leaveDemoProvider.overrideWithValue(_leave),
                ],
                child: widget.child,
              ),
            },
          ),
        ),
      ],
    );
  }
}

/// [child], the root that comes, as [animation] runs from 0 to 1: fading
/// in, moved by [rise] of its height at its start, from below for a
/// positive one, from above for a negative.
class _Comes extends AnimatedWidget {
  const _Comes({
    super.key,
    required Animation<double> animation,
    required this.rise,
    required this.child,
  }) : super(listenable: animation);

  final double rise;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final moved = (listenable as Animation<double>).value;
    return FractionalTranslation(
      translation: Offset(0, rise * (1 - moved)),
      child: Opacity(opacity: moved.clamp(0, 1), child: child),
    );
  }
}

/// The window, for the demo's root (A402): it moves, minimizes, maximizes
/// and closes as [window] does, but keeps nothing of it, its rail and
/// panel starting at the drawn widths, none it's given kept.
class _DemoFrame implements WindowFrame {
  _DemoFrame(this.window);

  final WindowFrame window;

  @override
  void startDragging() => window.startDragging();

  @override
  void minimize() => window.minimize();

  @override
  Future<void> toggleMaximized() => window.toggleMaximized();

  @override
  Future<void> doubleClickHead() => window.doubleClickHead();

  @override
  ValueListenable<double>? get lights => window.lights;

  @override
  ValueListenable<bool> get maximized => window.maximized;

  @override
  ValueListenable<bool> get focused => window.focused;

  @override
  Future<void> bringForward() => window.bringForward();

  @override
  void close() => window.close();

  @override
  void quit() => window.quit();

  // Nothing calls you from the demo.
  @override
  set goesOn(bool goesOn) {}

  @override
  ValueListenable<bool> get closed => window.closed;

  @override
  Future<bool> closedNow() => window.closedNow();

  @override
  SideWidths get sideWidths => const SideWidths();

  @override
  void keepSideWidths(SideWidths widths) {}

  @override
  bool get keeps => false;

  @override
  set keeps(bool keeps) {}
}
