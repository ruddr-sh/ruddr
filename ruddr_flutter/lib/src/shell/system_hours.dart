import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'time.dart' show Hours;

/// How the system the app runs on writes the time of day, as you set it there,
/// 2:31 PM or 14:31 ([Hours]), followed as you change it with Ruddr open.
///
/// Flutter's engine says it as the app starts, and tells a change on Linux
/// alone: on Windows it reads the setting with the theme's and the text's
/// size, and there the long time's, where the clock by the taskbar shows the
/// short one; on a Mac with the theme; on a phone with what turns with the
/// screen. So the app's own runner reads it on those, and tells each change
/// (`windows/runner/system_hours.cpp`, `SystemHours.swift`, `SystemHours.kt`).
class SystemHours {
  SystemHours._() {
    _dispatcher.onPlatformConfigurationChanged = _fromFlutter;
  }

  /// The channel into the runner: `twentyFour`, which asks, and which the
  /// runner tells as you change it.
  static const channel = MethodChannel('ruddr/hours');

  static SystemHours? _started;

  /// The system's, for words made where nothing is drawn, as why a call was
  /// refused; what's drawn takes [Hours.of].
  static Hours get now => Hours.where(
    twentyFour:
        _started?._twentyFour.value ?? _dispatcher.alwaysUse24HourFormat,
  );

  static PlatformDispatcher get _dispatcher =>
      WidgetsBinding.instance.platformDispatcher;

  /// Whether the system writes 14:31, from what it first says and as it
  /// changes.
  static Future<ValueListenable<bool>> start() async {
    final hours = _started = SystemHours._();
    if (defaultTargetPlatform != TargetPlatform.linux) {
      channel.setMethodCallHandler(hours._heard);
      try {
        final said = await channel.invokeMethod<bool>('twentyFour');
        if (said != null) hours._tell(said);
      } on MissingPluginException {
        // A runner with no such channel leaves it to Flutter's engine.
      }
    }
    return hours._twentyFour;
  }

  final _twentyFour = ValueNotifier(_dispatcher.alwaysUse24HourFormat);

  /// Whether the runner said it, which then says every change of it too.
  var _byRunner = false;

  void _tell(bool twentyFour) {
    _byRunner = true;
    _twentyFour.value = twentyFour;
  }

  Future<void> _heard(MethodCall call) async {
    if (call.method == 'twentyFour') _tell(call.arguments as bool);
  }

  // Flutter keeps what it draws by the hours it first had: nothing in it
  // listens to this one.
  void _fromFlutter() {
    if (!_byRunner) _twentyFour.value = _dispatcher.alwaysUse24HourFormat;
  }
}

/// The system's hours over all the app shows ([Hours.of]), as [system] says
/// them and drawn again as it changes ([SystemHours]).
class FollowsHours extends StatelessWidget {
  const FollowsHours({super.key, required this.system, required this.child});

  final ValueListenable<bool> system;

  final Widget child;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: system,
    builder: (context, twentyFour, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: twentyFour),
      child: child!,
    ),
    child: child,
  );
}
