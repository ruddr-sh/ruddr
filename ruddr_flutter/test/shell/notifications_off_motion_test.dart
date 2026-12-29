import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/machine_foot.dart';
import 'package:ruddr_flutter/src/phone/push.dart';
import 'package:ruddr_flutter/src/shell/notifications_off.dart';

import '../support/calls.dart';
import '../support/fixtures.dart';
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart';
import '../support/notifications_off.dart';
import '../support/system.dart' show setReducedMotion;
import '../support/threads.dart' show iconNamed;

// What a phone whose notifications are off says moves in place (A599;
// motion.md): Home's line opens as you come back and folds away at its ×,
// and Machine's row folds away as you come back with them on.

/// How tall Home's foot stands now.
double footHeight(WidgetTester tester) =>
    tester.getSize(find.byType(MachineFoot)).height;

/// How far down Machine's tiles stand now.
double tilesAt(WidgetTester tester) =>
    tester.getRect(inMachinePanel(find.text('CPU'))).top;

/// The first line of Machine's head, which its tiles stand under.
double headAt(WidgetTester tester) =>
    tester.getRect(inMachinePanel(find.text('Unpair…'))).top;

void main() {
  late FakeBackend backend;
  late FakePush push;

  setUp(() {
    push = FakePush()..shows = false;
    backend = FakeBackend(chats: ChatState.atRest, machine: MachinePage.drawn);
  });

  /// Home on the phone, Search having called you while Ruddr was away.
  Future<void> showCalled(WidgetTester tester) async {
    backend.chats = [
      for (final chat in backend.chats)
        chat.id == ChatState.search.id
            ? chat.copyWith(forYouAt: DateTime(2026, 11, 6, 14, 26))
            : chat,
    ];
    final kept = KeptOff(OffKept(away: DateTime(2026, 11, 6, 14, 21)));
    await showPhone(
      tester,
      backend,
      overrides: [pushProvider.overrideWithValue(push), ...kept.overrides],
    );
    await settle(tester);
  }

  testWidgets("Given Home's foot saying that notifications are off, "
      'when × is tapped and half the motion passes, '
      'then the foot is folding its line away.', (tester) async {
    await showCalled(tester);
    final whole = footHeight(tester);

    await tester.tap(onFoot(iconNamed('Close')));
    await tester.pump();
    await tester.pump(midMotion);
    final halfway = footHeight(tester);
    await settle(tester);

    expect(halfway, allOf(lessThan(whole), greaterThan(footHeight(tester))));
  });

  testWidgets("Given Home's foot saying that notifications are off, "
      'when × is tapped with reduced motion, '
      'then its line is gone at once.', (tester) async {
    setReducedMotion(tester);
    await showCalled(tester);

    await tester.tap(onFoot(iconNamed('Close')));
    await tester.pump();
    await tester.pump();
    final atOnce = footHeight(tester);
    await settle(tester);

    expect(atOnce, footHeight(tester));
  });

  testWidgets(
    'Given Machine open on a phone, its row saying that notifications are off, '
    'when you come back with them on and half the motion passes, '
    'then its tiles are gliding up to where the row stood.',
    (tester) async {
      await showPhone(
        tester,
        backend,
        overrides: [pushProvider.overrideWithValue(push)],
      );
      await openMachineSheet(tester);
      double under() => tilesAt(tester) - headAt(tester);
      final whole = under();

      await putAway(tester);
      push.shows = true;
      await comeBack(tester);
      await tester.pump(midMotion);
      final halfway = under();
      await settle(tester);

      expect(halfway, allOf(lessThan(whole), greaterThan(under())));
    },
  );
}
