import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Whether Windows or a Mac asks for less motion, which Flutter's engines
/// there never say: Windows' Animation effects off, a Mac's Reduce motion on
/// (motion.md, *The rules*). The app's own runner reads it from the system
/// (`windows/runner/system_motion.cpp`, `macos/Runner/SystemMotion.swift`).
class SystemMotion {
  SystemMotion._();

  /// The channel into the runner: `reduced`, which asks, and which the runner
  /// tells as you change it.
  static const channel = MethodChannel('ruddr/motion');

  /// Whether the system asks for less, from what the runner first says and as
  /// it changes; null where Flutter's own engine says it.
  static Future<ValueListenable<bool>?> start() async {
    switch (defaultTargetPlatform) {
      case TargetPlatform.windows || TargetPlatform.macOS:
        final motion = SystemMotion._();
        channel.setMethodCallHandler(motion._heard);
        motion._reduced.value =
            await channel.invokeMethod<bool>('reduced') ?? false;
        return motion._reduced;
      case _:
        return null;
    }
  }

  final _reduced = ValueNotifier(false);

  Future<void> _heard(MethodCall call) async {
    if (call.method == 'reduced') _reduced.value = call.arguments as bool;
  }
}

/// The one place that says whether motion is reduced, over all the app shows:
/// `Motion.of` and Flutter's own widgets under it read it as
/// [MediaQueryData.disableAnimations], whichever way the system asks. Android
/// and Linux ask by that flag itself; an iPhone by its Reduce Motion, which
/// Flutter tells apart from it; Windows and a Mac by [system].
class ReducedMotion extends StatefulWidget {
  const ReducedMotion({super.key, this.system, required this.child});

  /// What [SystemMotion] reads; null where Flutter's own engine says it.
  final ValueListenable<bool>? system;

  final Widget child;

  @override
  State<ReducedMotion> createState() => _ReducedMotionState();
}

class _ReducedMotionState extends State<ReducedMotion>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.system?.addListener(_changed);
  }

  @override
  void didUpdateWidget(ReducedMotion oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(widget.system, oldWidget.system)) return;
    oldWidget.system?.removeListener(_changed);
    widget.system?.addListener(_changed);
  }

  @override
  void dispose() {
    widget.system?.removeListener(_changed);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // The MediaQuery above says nothing of an iPhone's Reduce Motion.
  @override
  void didChangeAccessibilityFeatures() => _changed();

  void _changed() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final features = View.of(context).platformDispatcher.accessibilityFeatures;
    return MediaQuery(
      data: media.copyWith(
        disableAnimations:
            media.disableAnimations ||
            features.reduceMotion ||
            (widget.system?.value ?? false),
      ),
      child: widget.child,
    );
  }
}
