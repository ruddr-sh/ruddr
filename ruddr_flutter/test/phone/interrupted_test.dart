import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/phone/machine_foot.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/shell/live_line.dart';
import 'package:ruddr_flutter/src/shell/needs_you.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/pause_all.dart';
import '../support/phone.dart';

// Auto resume on the phone (A127; agents.md, *Auto resume*): an interrupted
// chat's row and working line say why and when Ruddr tries again, past its
// 6 hours it waits in Needs you, and Home's foot counts the interrupted,
// opening Pause all's panel at them. The page's rows were drawn at 14:31
// on Friday, 6 November 2026.

/// [line] on a chat's row in the list.
Finder rowLine(String line) =>
    find.descendant(of: find.byType(ChatRow), matching: find.text(line));

/// What Home's foot says, [words].
Finder footSays(String words) =>
    find.descendant(of: find.byType(MachineFoot), matching: find.text(words));

/// A time on the page's day, 6 November 2026.
DateTime at(int hour, int minute) => DateTime(2026, 11, 6, hour, minute);

/// Every chat at rest, Design pages' agent live in t3.
List<Chat> get chats => [
  for (final chat in ChatState.atRest)
    chat.id == ChatState.designPages.id ? chat.copyWith(agentId: 't3') : chat,
];

/// Starts the app on the phone, at the drawing's size, on [backend].
Future<void> showPhone(WidgetTester tester, FakeBackend backend) async {
  setPhoneDrawingSize(tester);
  await pumpApp(tester, backend: backend);
  await deliver(tester);
}

void main() {
  group('Given Design pages at capacity, on the phone, '
      'its next try at 14:36,', () {
    late FakeBackend backend;

    setUp(() {
      backend = FakeBackend(chats: chats, projects: Projects.all)
        ..endsShort(
          ChatState.designPages.id,
          Interruption(
            cause: InterruptionCause.capacity,
            since: at(14, 30),
            nextTryAt: at(14, 36),
          ),
        );
    });

    testWidgets('when Home shows, '
        'then its row says Claude is at capacity, '
        'trying again at 14:36.', (tester) async {
      await showPhone(tester, backend);

      expect(
        rowLine('Claude is at capacity · trying again at 14:36'),
        findsOneWidget,
      );
    });

    testWidgets('when its chat opens, '
        'then its working line says Claude is at capacity, '
        'trying again at 14:36.', (tester) async {
      await showPhone(tester, backend);

      await showChat(tester, ChatState.designPages.id);

      expect(
        find.descendant(
          of: find.byType(LiveLine),
          matching: find.text('Claude is at capacity · trying again at 14:36'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('when Home shows, '
        'then its foot says 1 interrupted, next try 14:36.', (tester) async {
      await showPhone(tester, backend);

      expect(footSays('1 interrupted · next try 14:36'), findsOneWidget);
    });

    testWidgets("when the foot's count is tapped, "
        "then Pause all's panel shows Design pages with its next try.", (
      tester,
    ) async {
      await showPhone(tester, backend);

      // What the foot says opens in as its line comes.
      await tester.pump(motionLimit);
      await tester.tap(footSays('1 interrupted · next try 14:36'));
      await opens(tester);

      expect(sheetRows(tester), [
        'Design pages · herdr | trying again at 14:36',
      ]);
    });
  });

  testWidgets('Given Design pages at capacity, on the phone, '
      'tried for 6 hours since 8:30, '
      'when Home shows, '
      'then Needs you lists it, Claude was at capacity for 6 hours.', (
    tester,
  ) async {
    final backend = FakeBackend(chats: chats, projects: Projects.all)
      ..endsShort(
        ChatState.designPages.id,
        Interruption(
          cause: InterruptionCause.capacity,
          since: at(8, 30),
          attempt: 28,
          waitsForYouSince: at(14, 30),
        ),
      );

    await showPhone(tester, backend);

    expect(
      find.ancestor(
        of: find.text('Claude was at capacity for 6 hours'),
        matching: find.byType(NeedRow),
      ),
      findsOneWidget,
    );
  });

  testWidgets(
    "Given Design pages stopped by Claude's usage limit, on the phone, its reset at 14:40, Ruddr having answered its question at 14:30, its own try at 14:45, "
    'when Home shows at 14:31, and the clock passes the reset with nothing new from the fleet, '
    "then its foot's next try is Ruddr's own, at 14:45.",
    (tester) async {
      final backend = FakeBackend(chats: chats, projects: Projects.all)
        ..endsShort(
          ChatState.designPages.id,
          Interruption(
            cause: InterruptionCause.usageLimit,
            since: at(14, 30),
            resetsAt: at(14, 40),
            nextTryAt: at(14, 45),
            answeredAt: at(14, 30),
          ),
        );
      await showPhone(tester, backend);

      await tester.pump(const Duration(minutes: 10));

      expect(footSays('1 interrupted · next try 14:45'), findsOneWidget);
    },
  );
}
