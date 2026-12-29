import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../backend/phone_ways.dart';

/// What the runner tells each change of the phone's network through
/// (A435): MainActivity's on Android, and the iOS runner's
/// (`ios/Runner/NetworkChanges.swift`).
const networkChannel = EventChannel('ruddr/network');

/// Each time the phone may be nearer its PC than it was (A435;
/// anywhere.md, *What it is*), for its ways in to ask ([PhoneWays.hear]):
/// - its network changed, as the runner tells it: from mobile data to a
///   Wi-Fi, from one Wi-Fi to another, or the tailnet coming up; or it came
///   back, as after a lift (A566);
/// - the app came to the front, which hears nothing while iOS or Android
///   holds it still behind.
///
/// It tells nothing else, and asks nothing itself: at rest it costs
/// nothing.
Stream<void> phoneMoves() => Stream.multi((listener) {
  final network = networkChannel.receiveBroadcastStream().listen(
    (_) => listener.add(null),
    // A build with no such channel, as a test's, tells no change.
    onError: (Object _) {},
  );
  final front = AppLifecycleListener(onShow: () => listener.add(null));
  listener.onCancel = () {
    front.dispose();
    return network.cancel();
  };
});
