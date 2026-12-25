import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// Ruddr's icon by the clock, where it waits with its window closed
// (platform.md, *With its window closed*; A546): in the taskbar's corner on
// Windows, and in the desktop's bar on Linux, by whatever that desktop shows
// such icons with (linux_clock_icon.dart).

/// What you pick by the clock, in the icon's menu, or in the notification
/// that says it's there.
enum ClockPick {
  /// Open Ruddr, which a click on the icon, or on the notification, does too.
  open,

  /// The menu's second row: Pause all, Resume all, or how far either is.
  pause,

  /// Quit Ruddr.
  quit,
}

/// The icon by the clock, as the system shows it.
abstract interface class ClockIcon {
  /// The menu's first and last rows, whose second changes ([put]).
  static const open = 'Open Ruddr';
  static const quit = 'Quit Ruddr';

  /// Whether this desktop shows such icons, as it changes.
  ValueListenable<bool> get shows;

  /// Puts it there, the menu's second row reading [pause], or has the row read
  /// that from now on; false where the desktop took none.
  Future<bool> put({required String pause});

  /// Takes it away.
  Future<void> take();

  /// What you pick, as you do.
  Stream<ClockPick> get picked;
}

/// The icon by the clock, which `main` sets on Windows and on Linux: none on a
/// Mac, whose Dock keeps Ruddr, on the phone, nor for the demo.
final clockIconProvider = Provider<ClockIcon?>((ref) => null);

/// Windows' icon, which the app's own runner shows
/// (`windows/runner/clock_icon.h`).
///
/// tray_manager, of window_manager's own authors, couldn't serve. Its last that
/// stands on nothing else, 0.5.3, is linked on Linux to a library Ruddr then
/// wouldn't start without, and on Windows no key opens its menu. Each since
/// stands on their nativeapi, a layer of its own over every system's windows,
/// keyboard, clipboard and secrets. Flutter has none itself.
final class WindowsClockIcon implements ClockIcon {
  WindowsClockIcon() {
    channel.setMethodCallHandler((call) async {
      if (call.method != 'picked') return;
      final pick = ClockPick.values.asNameMap()[call.arguments];
      if (pick != null) _picked.add(pick);
    });
  }

  /// The channel into the runner: `put`, with the menu's rows, and `take`; and
  /// from it `picked`, with a [ClockPick]'s name.
  static const channel = MethodChannel('ruddr/clock');

  // Every Windows shows one.
  @override
  final ValueListenable<bool> shows = ValueNotifier(true);

  final _picked = StreamController<ClockPick>.broadcast();

  @override
  Stream<ClockPick> get picked => _picked.stream;

  // One Windows' taskbar can't take now, as it starts again, stands there once
  // it can: the runner puts it back.
  @override
  Future<bool> put({required String pause}) async {
    await channel.invokeMethod<void>('put', {
      ClockPick.open.name: ClockIcon.open,
      ClockPick.pause.name: pause,
      ClockPick.quit.name: ClockIcon.quit,
    });
    return true;
  }

  @override
  Future<void> take() => channel.invokeMethod<void>('take');
}
