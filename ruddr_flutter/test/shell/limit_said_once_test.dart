import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/machine.dart' show UsageWindowKind;
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/info_run.dart' show InfoRun;

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/phone.dart' show setPhoneDrawingSize;

// A chat its usage limit holds (L689), as the server tells it: the limit's
// line and its wait's once, and what came meanwhile after them, folded
// together as any run is, on both devices.

/// A time on Friday, 6 November 2026.
DateTime _at(int hour, int minute) => DateTime(2026, 11, 6, hour, minute);

/// Design pages, held at 14:20 by Second's five hours, which reset at 16:00,
/// and three messages of its reviewer's that came since.
FakeBackend heldWithMessages() => FakeBackend(
  chats: ChatState.atRest,
  projects: Projects.all,
  threads: {
    ChatState.designPages.id: [
      YourMessage(id: 'ask', at: _at(14, 10), text: 'Draw the Projects view.'),
      SubscriptionChange(
        id: 'limit',
        at: _at(14, 20),
        ranOut: true,
        subscription: 'Second',
        window: UsageWindowKind.fiveHours,
        resetsAt: _at(16, 0),
      ),
      SubscriptionChange(
        id: 'wait',
        at: _at(14, 20),
        ranOut: false,
        subscription: 'Second',
        window: UsageWindowKind.fiveHours,
        waitsFor: LimitWait.itsReset,
        goesOnAt: _at(16, 1),
      ),
      for (final (index, words) in [
        'The list is reviewed.',
        'The rail is reviewed.',
        'The composer is reviewed.',
      ].indexed)
        FromAgent(
          id: 'mail-$index',
          at: _at(14, 22 + index),
          text: words,
          terminal: 't12',
          name: 'reviewer',
        ),
    ],
  },
);

/// The runs the chat draws, each by the ids of what it holds.
List<List<String>> _runs(WidgetTester tester) => [
  for (final run in tester.widgetList<InfoRun>(find.byType(InfoRun)))
    [for (final item in run.run.items) item.id],
];

void main() {
  testWidgets(
    'Given a chat its usage limit holds, and three messages of its reviewer that came since, on the desktop, '
    'when it opens, '
    'then the three are one run, under the limit and its wait.',
    (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: heldWithMessages(), frame: FakeFrame());
      await deliver(tester);

      await showChat(tester, ChatState.designPages.id);

      expect(_runs(tester), [
        ['mail-0', 'mail-1', 'mail-2'],
      ]);
    },
  );

  testWidgets(
    'Given a chat its usage limit holds, and three messages of its reviewer that came since, on the phone, '
    'when it opens, '
    'then the three are one run, under the limit and its wait.',
    (tester) async {
      setPhoneDrawingSize(tester);
      await pumpApp(tester, backend: heldWithMessages());
      await deliver(tester);

      await showChat(tester, ChatState.designPages.id);

      expect(_runs(tester), [
        ['mail-0', 'mail-1', 'mail-2'],
      ]);
    },
  );
}
