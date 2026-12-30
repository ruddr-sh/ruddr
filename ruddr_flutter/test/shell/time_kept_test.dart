import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/time.dart';

import '../support/app.dart' show drawingClock;
import '../support/builds.dart';

// A181: a time kept out of sight, as a row the rail keeps between Chats and
// Projects, waits, and reads the time again as it shows.

/// When a message that came [at] came, as a row says it, by [clock].
class WhenItCame extends HookWidget {
  const WhenItCame({super.key, required this.clock, required this.at});

  final Clock clock;
  final DateTime at;

  @override
  Widget build(BuildContext context) {
    final now = useTime(clock, (now) => whenLabelChanges(at, now));
    return Text(
      whenLabel(at, now, Hours.twentyFour),
      textDirection: TextDirection.ltr,
    );
  }
}

/// [child] in sight while [shown] says so, else kept out of it, as a kept
/// view is ([TickerMode]).
Widget keptWhile(ValueNotifier<bool> shown, Widget child) =>
    ValueListenableBuilder<bool>(
      valueListenable: shown,
      builder: (context, inSight, child) =>
          TickerMode(enabled: inSight, child: child!),
      child: child,
    );

void main() {
  group(
    "Given a message's time kept out of sight at 14:31:40, reading now, as the message came at 14:31:10,",
    () {
      late ValueNotifier<bool> shown;

      setUp(() => shown = ValueNotifier(false));

      tearDown(() => shown.dispose());

      testWidgets('when its minute passes, '
          'then the time builds nothing.', (tester) async {
        await tester.pumpWidget(
          keptWhile(
            shown,
            WhenItCame(
              clock: drawingClock(DateTime(2026, 11, 6, 14, 31, 40)),
              at: DateTime(2026, 11, 6, 14, 31, 10),
            ),
          ),
        );

        final builds = await buildsOf<WhenItCame>(
          () => tester.pump(const Duration(minutes: 1)),
        );

        expect(builds, 0);
      });

      testWidgets('when its minute passes and it shows again, '
          'then it reads 14:31 in its first frame.', (tester) async {
        await tester.pumpWidget(
          keptWhile(
            shown,
            WhenItCame(
              clock: drawingClock(DateTime(2026, 11, 6, 14, 31, 40)),
              at: DateTime(2026, 11, 6, 14, 31, 10),
            ),
          ),
        );
        await tester.pump(const Duration(minutes: 1));
        shown.value = true;
        await tester.pump();

        expect(find.text('14:31'), findsOneWidget);
      });
    },
  );
}
