import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/asleep.dart';

import 'app.dart' show deliver;
import 'motion.dart' show motionLimit;
import 'unreached_head.dart' show serverGoes;

// Studio-PC goes to sleep (A669; design page 139, #phone): its own word
// reaches the phone, then its server is out of reach.

/// What the phone calls the computer that sleeps.
const studioName = 'Studio-PC';

/// Studio-PC, or the computer called [name], tells the phone that it goes to
/// sleep at [at], and is gone, the next try [after] a wait; what that moves
/// comes to rest.
Future<void> studioSleeps(
  WidgetTester tester,
  FakeBackend backend, {
  required DateTime at,
  String name = studioName,
  Duration after = const Duration(seconds: 9),
}) async {
  backend.reach.sleeps(ComputerAsleep(since: at, name: name));
  await serverGoes(tester, backend, after: after);
}

/// Studio-PC's word that it went to sleep at [at] comes late, by a push, its
/// server gone before it; what that moves comes to rest.
Future<void> studioSleptPushed(
  WidgetTester tester,
  FakeBackend backend, {
  required DateTime at,
}) async {
  backend.reach.sleeps(ComputerAsleep(since: at, name: studioName));
  await deliver(tester);
  await tester.pump(motionLimit);
  await tester.pump();
}
