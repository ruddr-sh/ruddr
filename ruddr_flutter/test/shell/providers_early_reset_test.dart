import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/backend/wire.dart' show usageWindowOf;
import 'package:ruddr_flutter/src/model/chat.dart' show AgentKind;
import 'package:ruddr_flutter/src/model/machine.dart';
import 'package:ruddr_flutter/src/shell/machine_state.dart';
import 'package:ruddr_flutter/src/shell/time.dart' show Hours;

import '../support/machine_fixtures.dart';

void main() {
  group(
    'Given Main on Ultra with 12% left and Second on Max out until six hours after the reading,',
    () {
      final at = DateTime.utc(2026, 12, 26, 18, 57);
      final mainEnd = DateTime.utc(2026, 12, 28, 11);
      final secondEnd = DateTime.utc(2026, 12, 27, 0, 57);
      late Map<String, dynamic> mainReading;
      late Subscription second;

      setUp(() {
        mainReading = wire.UsageWindow(
          vendor: wire.AgentKind.claude,
          kind: wire.UsageWindowKind.week,
          usedPercent: 88,
          minutes: WindowLength.week,
          readAt: at,
          resetsAt: mainEnd,
        ).toJson();
        second = Subscription(
          vendor: AgentKind.claude,
          name: 'Second',
          id: 1,
          plan: SubscriptionPlan.max,
          weekOutUntil: secondEnd,
          windows: [
            UsageWindow(
              vendor: AgentKind.claude,
              kind: UsageWindowKind.week,
              usedPercent: 100,
              minutes: WindowLength.week,
              resetsAt: secondEnd,
              readAt: at,
            ),
          ],
        );
      });

      CombinedWindow combinedWeek(UsageWindow main) => combinedOf(
        PlansDrawn.machineWith([
          Subscription(
            vendor: AgentKind.claude,
            name: 'Main',
            login: true,
            plan: SubscriptionPlan.ultra,
            windows: [main],
          ),
          second,
        ]),
        FakeAgents.claude,
      ).singleWhere((window) => window.kind == UsageWindowKind.week);

      test(
        'when an older server sends the reading without a restart time, '
        'then both weeks project from the scheduled start and still show 12% and 8% left.',
        () {
          final main = usageWindowOf(wire.UsageWindow.fromJson(mainReading))!;
          final combined = combinedWeek(main);

          expect(leftOf(main).shown, 12);
          expect(paceOf(main, at), closeTo(.23839, .00001));
          expect(roomOf(main, at), closeTo(.43565, .00001));
          expect(
            runOutOf(
              main,
              at,
            )!.difference(DateTime.utc(2026, 12, 27, 12, 23)).inSeconds,
            inInclusiveRange(0, 59),
          );
          expect(combined.left.shown, 8);
          expect(combined.paceAt(at), closeTo(.02986, .00001));
          expect(
            combined.paceTipAt(at, Hours.twentyFour),
            'At this pace it lasts past its reset, with room for 2.9× this pace',
          );
        },
      );

      test(
        'when the server sends the same figures with Main restarted on December 24 at 11:05, '
        'then both weeks project from that restart and still show 12% and 8% left.',
        () {
          final main = usageWindowOf(
            wire.UsageWindow.fromJson({
              ...mainReading,
              'restartedAt': '2026-12-24T11:05:00.000Z',
            }),
          )!;
          final combined = combinedWeek(main);

          expect(leftOf(main).shown, 12);
          expect(paceOf(main, at), closeTo(.41755, .00001));
          expect(roomOf(main, at), closeTo(.19022, .00001));
          expect(
            runOutOf(
              main,
              at,
            )!.difference(DateTime.utc(2026, 12, 27, 2, 34)).inSeconds,
            inInclusiveRange(0, 59),
          );
          expect(combined.left.shown, 8);
          expect(combined.paceAt(at), closeTo(.06466, .00001));
          expect(
            combined.paceTipAt(at, Hours.twentyFour),
            'At this pace it lasts past its reset, with room for 1.3× this pace',
          );
        },
      );
    },
  );
}
