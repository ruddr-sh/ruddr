import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:ruddr_flutter/src/shell/clock_icon.dart';
import 'package:ruddr_flutter/src/shell/goes_on_closed.dart';
import 'package:ruddr_flutter/src/shell/reopen.dart' show NotStarted;

import 'app.dart' show FakeFrame;

// Ruddr with its window closed, as a test holds it (platform.md, *With its
// window closed*; A546): a window that closes as the runner closes it, the
// system's icon by the clock, and its notification.

/// A desktop's window that closes as the app's runner closes it: hidden, where
/// Ruddr goes on, and otherwise ending it.
class ClosingFrame extends FakeFrame {
  ClosingFrame({bool closed = false}) : super(focused: !closed) {
    this.closed.value = closed;
  }

  @override
  void close() {
    if (!goesOn) return super.close();
    focused.value = false;
    closed.value = true;
  }

  @override
  Future<void> bringForward() async {
    closed.value = false;
    focused.value = true;
  }

  /// Whether you open it just before Ruddr next asks whether it's closed.
  bool opensMeanwhile = false;

  @override
  Future<bool> closedNow() async {
    if (opensMeanwhile) await bringForward();
    opensMeanwhile = false;
    return super.closedNow();
  }
}

/// The desktop's icons by its clock, Ruddr's among them while it's there.
class FakeClockIcon implements ClockIcon {
  FakeClockIcon({bool shows = true, this.takes = true})
    : shows = ValueNotifier(shows);

  @override
  final ValueNotifier<bool> shows;

  /// Whether it takes an icon it's given.
  final bool takes;

  /// What the second row of its menu reads; null while the icon isn't there.
  String? row;

  @override
  Future<bool> put({required String pause}) async {
    if (!takes || !shows.value) return false;
    row = pause;
    return true;
  }

  @override
  Future<void> take() async => row = null;

  final _picked = StreamController<ClockPick>.broadcast();

  @override
  Stream<ClockPick> get picked => _picked.stream;

  /// You pick [pick] in its menu, or click it for [ClockPick.open].
  void pick(ClockPick pick) => _picked.add(pick);
}

/// The notifications that say Ruddr goes on, and that a new version didn't
/// start.
class FakeClosedNote implements ClosedNote {
  /// How many times it was shown.
  var times = 0;

  /// Whether it's there.
  var there = false;

  @override
  Future<void> showClosed() async {
    times++;
    there = true;
  }

  @override
  Future<void> takeClosedDown() async => there = false;

  /// What each that says a new version didn't start says over its line, while
  /// it's there; and how many showed.
  final notStarted = <String>[];
  var notStartedTimes = 0;

  @override
  Future<void> showNotStarted(String? version) async {
    notStartedTimes++;
    notStarted.add(NotStarted.title(version));
  }

  @override
  Future<void> takeNotStartedDown() async => notStarted.clear();

  final _picked = StreamController<ClockPick>.broadcast();

  @override
  Stream<ClockPick> get closedPicked => _picked.stream;

  /// You pick [pick] on either.
  void pick(ClockPick pick) => _picked.add(pick);
}

/// This device's word that the notification was shown, [told] already or not.
class FakeClosedTold implements ClosedToldFile {
  FakeClosedTold({this.told = false});

  bool told;

  @override
  Never get file => throw UnimplementedError();

  @override
  Future<bool> read() async => told;

  @override
  Future<void> write() async => told = true;
}

/// The app with [icon] by the clock, [note] to say so, and [told] kept on this
/// device.
List<Override> byTheClock(
  FakeClockIcon icon, {
  FakeClosedNote? note,
  FakeClosedTold? told,
}) => [
  clockIconProvider.overrideWithValue(icon),
  closedNoteProvider.overrideWithValue(note),
  closedToldFileProvider.overrideWithValue(told ?? FakeClosedTold(told: true)),
];
