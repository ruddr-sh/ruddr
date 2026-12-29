import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/machine_foot.dart';
import 'package:ruddr_flutter/src/shell/disk_trouble.dart';
import 'package:ruddr_flutter/src/widgets/fold.dart';

import '../support/app.dart';
import '../support/disk_trouble.dart';
import '../support/fixtures.dart';
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart';
import '../support/system.dart' show setReducedMotion;

// What a disk that keeps nothing brings and takes, moves in place (A536;
// motion.md): the line under an agent's words from memory folds away as
// they're kept, and Home's foot opens as it's told, on the phone.

/// How tall the line under words from memory stands now.
double lineHeight(WidgetTester tester) => tester
    .getSize(
      find
          .ancestor(
            of: find.byType(FromMemoryLine),
            matching: find.byType(Fold),
          )
          .first,
    )
    .height;

/// How tall Home's foot stands now.
double footHeight(WidgetTester tester) =>
    tester.getSize(find.byType(MachineFoot)).height;

void main() {
  group("Given Search open, its agent's last words in memory alone,", () {
    late FakeBackend backend;

    setUp(() {
      backend = FakeBackend(chats: ChatState.atRest)
        ..write(diskChat, [heldWords(fromMemory: true)]);
    });

    testWidgets('when the server keeps them and half the motion passes, '
        'then the line under them is folding away.', (tester) async {
      await pumpApp(tester, backend: backend);
      await showChat(tester, diskChat);
      final whole = lineHeight(tester);

      await tellThread(tester, backend, diskChat, [
        heldWords(fromMemory: false),
      ]);
      await tester.pump(midMotion);

      expect(lineHeight(tester), allOf(greaterThan(0), lessThan(whole)));
    });

    testWidgets('when the server keeps them with reduced motion, '
        'then the line under them is gone at once.', (tester) async {
      setReducedMotion(tester);
      await pumpApp(tester, backend: backend);
      await showChat(tester, diskChat);

      await tellThread(tester, backend, diskChat, [
        heldWords(fromMemory: false),
      ]);
      await tester.pump();

      expect(find.byType(FromMemoryLine), findsNothing);
    });
  });

  group('Given Home on the phone, its PC keeping all it writes,', () {
    late FakeBackend backend;

    setUp(() => backend = FakeBackend(machine: MachinePage.drawn));

    testWidgets(
      "when the PC's disk takes no writes and the motion passes, "
      'then the foot opens to its words, taller halfway than before and than halfway at its end.',
      (tester) async {
        await showPhone(tester, backend);
        final before = footHeight(tester);

        await tellDisk(tester, backend, DiskState.refuses);
        await tester.pump(midMotion);
        final halfway = footHeight(tester);
        await settle(tester);

        expect([before, halfway, footHeight(tester)], _rises);
      },
    );

    testWidgets("when the PC's disk takes no writes with reduced motion, "
        'then the foot stands whole at once.', (tester) async {
      setReducedMotion(tester);
      await showPhone(tester, backend);

      await tellDisk(tester, backend, DiskState.refuses);
      await tester.pump();
      final atOnce = footHeight(tester);
      await settle(tester);

      expect(atOnce, footHeight(tester));
    });
  });
}

/// Matches heights each more than the one before.
final _rises = predicate<List<double>>(
  (heights) => [
    for (var at = 1; at < heights.length; at++) heights[at] > heights[at - 1],
  ].every((rose) => rose),
  'each more than the one before',
);
