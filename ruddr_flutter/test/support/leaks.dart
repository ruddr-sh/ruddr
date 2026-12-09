import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leak_tracker/leak_tracker.dart';

// What the leak tracker finds left behind by something the window did
// (A244): Flutter tells it each object it makes and disposes, as
// flutter_test's own leak testing does, for the objects made while it ran.

/// The leaks the leak tracker finds among the objects made while [during]
/// ran: each one not disposed once the window has gone, which disposes all
/// it holds.
Future<Leaks> leaksOf(
  WidgetTester tester,
  Future<void> Function() during,
) async {
  void tell(ObjectEvent event) =>
      LeakTracking.dispatchObjectEvent(event.toMap());
  LeakTracking.phase = const PhaseSettings.ignored();
  LeakTracking.start(config: LeakTrackingConfig.passive());
  FlutterMemoryAllocations.instance.addListener(tell);
  try {
    LeakTracking.phase = const PhaseSettings(name: 'during');
    await during();
    LeakTracking.phase = const PhaseSettings.ignored();
    await tester.pumpWidget(const SizedBox.shrink());
    LeakTracking.declareNotDisposedObjectsAsLeaks();
    return (await tester.runAsync(LeakTracking.collectLeaks))!;
  } finally {
    FlutterMemoryAllocations.instance.removeListener(tell);
    LeakTracking.stop();
  }
}
