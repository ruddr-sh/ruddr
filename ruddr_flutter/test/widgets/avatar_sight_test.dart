import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/theme/motion.dart';
import 'package:ruddr_flutter/src/theme/theme.dart';
import 'package:ruddr_flutter/src/widgets/avatar.dart';
import 'package:ruddr_flutter/src/widgets/beam.dart';

import '../support/builds.dart';
import '../support/motion.dart';

// A181: a working agent's avatar kept out of sight, as in a view the rail
// keeps between Chats and Projects, stops its steps and builds nothing as
// it goes and comes back; its steps go on as it shows.

/// A working agent's avatar in sight while [shown] says so, else kept out
/// of it, as a kept view is ([TickerMode]).
Widget workingAvatar(ValueNotifier<bool> shown) => MaterialApp(
  theme: AppTheme.light,
  home: ValueListenableBuilder<bool>(
    valueListenable: shown,
    builder: (context, inSight, child) =>
        TickerMode(enabled: inSight, child: child!),
    child: const Center(
      child: Avatar(
        seed: 'search',
        colors: AvatarPalettes.larch,
        working: true,
      ),
    ),
  ),
);

void main() {
  group("Given a working agent's avatar in sight,", () {
    late ValueNotifier<bool> shown;

    setUp(() => shown = ValueNotifier(true));

    tearDown(() => shown.dispose());

    testWidgets('when it goes out of sight and comes back, '
        'then it builds nothing.', (tester) async {
      await tester.pumpWidget(workingAvatar(shown));

      final builds = await buildsOf<Avatar>(() async {
        shown.value = false;
        await tester.pump();
        shown.value = true;
        await tester.pump();
      });

      expect(builds, 0);
    });

    testWidgets(
      'when it goes out of sight, '
      'then the app, which asked a frame a step while it showed, asks none as a second of its steps passes.',
      (tester) async {
        await tester.pumpWidget(workingAvatar(shown));
        final inSight = await framesAskedOver(tester, Motion.loopStep * 2);

        shown.value = false;
        await tester.pump();
        final asked = await framesAskedOver(tester, const Duration(seconds: 1));

        expect((inSight > 0, asked), (true, 0));
      },
    );

    testWidgets('when it goes out of sight and comes back, '
        'then it moves again, a frame a step.', (tester) async {
      await tester.pumpWidget(workingAvatar(shown));
      shown.value = false;
      await tester.pump();
      await framesAskedOver(tester, Motion.loopStep * 2);

      shown.value = true;
      await tester.pump();
      final asked = await framesAskedOver(tester, Motion.loopStep);

      expect(asked, 1);
    });
  });
}
