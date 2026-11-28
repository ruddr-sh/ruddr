import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/plan_questions.dart';
import 'package:ruddr_server/src/machine/usage_reading.dart';
import 'package:test/test.dart';

/// What a subscription's readings say of its plan (S222; subscriptions.md,
/// A subscription's plan): its week's left rising by more than a point with
/// the same reset, or its 5 hours going or appearing, in a reading newer
/// than the one before it, is a change of allowance, and the plan its
/// figures point to is picked, as fivefold from Pro is Max.
void main() {
  final weekEnds = DateTime.utc(2026, 11, 29, 4);

  /// A reading at [at] of its week [week]% used, ending at [weekEnd], and
  /// its 5 hours [hours]% used until [hoursEnd] when given.
  UsageReading reading(
    DateTime at, {
    required double week,
    DateTime? weekEnd,
    double? hours,
    DateTime? hoursEnd,
  }) => UsageReading(at, [
    if (hours != null)
      UsageWindow(
        vendor: AgentKind.claude,
        kind: UsageWindowKind.fiveHours,
        usedPercent: hours,
        resetsAt: hoursEnd,
        minutes: UsageReading.fiveHours,
        readAt: at,
      ),
    UsageWindow(
      vendor: AgentKind.claude,
      kind: UsageWindowKind.week,
      usedPercent: week,
      resetsAt: weekEnd ?? weekEnds,
      minutes: UsageReading.week,
      readAt: at,
    ),
  ]);

  final nine = DateTime.utc(2026, 11, 27, 9);
  final tenPast = DateTime.utc(2026, 11, 27, 9, 10);

  test(
    'Given Second on Pro, its week 60% used at 09:00, '
    'when it reads its week 12% used at 09:10 with the same reset, '
    'then its allowance changed, and Max is picked.',
    () {
      final change = planChangeOf(
        reading(nine, week: 60),
        reading(tenPast, week: 12),
        SubscriptionPlan.pro,
      );

      expect(change?.pick, SubscriptionPlan.max);
    },
  );

  test(
    'Given Second on Max, its week 40% used at 09:00, '
    'when it reads its week 20% used at 09:10 with the same reset, '
    'then its allowance changed, and Ultra is picked.',
    () {
      final change = planChangeOf(
        reading(nine, week: 40),
        reading(tenPast, week: 20),
        SubscriptionPlan.max,
      );

      expect(change?.pick, SubscriptionPlan.ultra);
    },
  );

  test(
    'Given Second on Pro, its week 60% used at 09:00, '
    'when it reads its week 59% used at 09:10 with the same reset, '
    'then a point\'s change is none.',
    () {
      final change = planChangeOf(
        reading(nine, week: 60),
        reading(tenPast, week: 59),
        SubscriptionPlan.pro,
      );

      expect(change, isNull);
    },
  );

  test(
    'Given Second on Max, its week 60% used at 09:00, '
    'when it reads its week 12% used at 09:10 with a new reset, as a new week, '
    'then its allowance didn\'t change.',
    () {
      final change = planChangeOf(
        reading(nine, week: 60),
        reading(
          tenPast,
          week: 12,
          weekEnd: weekEnds.add(const Duration(days: 7)),
        ),
        SubscriptionPlan.max,
      );

      expect(change, isNull);
    },
  );

  test(
    'Given Second on Max, its 5 hours 30% used until 12:00 at 09:00, '
    'when it reads no 5 hours at 09:10, before their reset, '
    'then its allowance changed, and Ultra is picked.',
    () {
      final change = planChangeOf(
        reading(
          nine,
          week: 20,
          hours: 30,
          hoursEnd: DateTime.utc(2026, 11, 27, 12),
        ),
        reading(tenPast, week: 20),
        SubscriptionPlan.max,
      );

      expect(change?.pick, SubscriptionPlan.ultra);
    },
  );

  test(
    'Given Second on Max, its 5 hours 30% used until 09:05 at 09:00, '
    'when it reads no 5 hours at 09:10, past their reset, '
    'then its allowance changed all the same, and Ultra is picked.',
    () {
      final change = planChangeOf(
        reading(
          nine,
          week: 20,
          hours: 30,
          hoursEnd: DateTime.utc(2026, 11, 27, 9, 5),
        ),
        reading(tenPast, week: 20),
        SubscriptionPlan.max,
      );

      expect(change?.pick, SubscriptionPlan.ultra);
    },
  );

  test(
    'Given Second on Max, with no 5 hours and its week 20% used at 09:00, '
    'when it reads 5 hours 1% used and its week 20% at 09:10 with the same reset, '
    'then its allowance changed, and Max, as its week stayed, is picked.',
    () {
      final change = planChangeOf(
        reading(nine, week: 20),
        reading(
          tenPast,
          week: 20,
          hours: 1,
          hoursEnd: DateTime.utc(2026, 11, 27, 14),
        ),
        SubscriptionPlan.max,
      );

      expect(change?.pick, SubscriptionPlan.max);
    },
  );

  test(
    'Given Second on Pro, its week 60% used at 09:10, '
    'when a reading from 09:00, older, says its week 12% used with the same reset, '
    'then its allowance didn\'t change.',
    () {
      final change = planChangeOf(
        reading(tenPast, week: 60),
        reading(nine, week: 12),
        SubscriptionPlan.pro,
      );

      expect(change, isNull);
    },
  );

  test(
    'Given Second on Ultra, with no 5 hours and its week 10% used at 09:00, '
    'when it reads 5 hours 1% used and its week 20% at 09:10 with the same reset, '
    'then its allowance changed, and Max is picked.',
    () {
      final change = planChangeOf(
        reading(nine, week: 10),
        reading(
          tenPast,
          week: 20,
          hours: 1,
          hoursEnd: DateTime.utc(2026, 11, 27, 14),
        ),
        SubscriptionPlan.ultra,
      );

      expect(change?.pick, SubscriptionPlan.max);
    },
  );
}
