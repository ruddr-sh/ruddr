import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/system_hours.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart' show ThreadView;
import 'package:ruddr_flutter/src/shell/time.dart' show Hours;

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/phone.dart';
import '../support/system.dart';

// The hours you read on a phone follow the phone's own clock, and as you
// change it with Ruddr open (A676), which its runner tells. A desktop's are in
// ../shell/system_hours_test.dart.

const _phones = TargetPlatformVariant({
  TargetPlatform.android,
  TargetPlatform.iOS,
});

/// Starts Ruddr as `main` does, going by what the phone says of its hours,
/// with Search open, its agent's last message of 14:29.
Future<void> openSearch(WidgetTester tester) async {
  setPhoneDrawingSize(tester);
  await pumpApp(
    tester,
    backend: FakeBackend(
      chats: [ChatState.search],
      threads: {ChatState.search.id: ChatState.searchThread},
    ),
    hours: await SystemHours.start(),
  );
  await showChat(tester, ChatState.search.id);
}

/// [hour] over a message of the open chat.
Finder overAMessage(String hour) =>
    find.descendant(of: find.byType(ThreadView), matching: find.text(hour));

void main() {
  testWidgets(
    "Given Search's last message at 14:29, on a phone set to 12 hours as Ruddr opens, "
    'when it shows, '
    'then its message says 2:29 PM.',
    (tester) async {
      answerSystemHours(tester, Hours.twelve);

      await openSearch(tester);

      expect(overAMessage('2:29\u00A0PM'), findsOneWidget);
    },
    variant: _phones,
  );

  testWidgets(
    "Given Search's last message at 14:29, open on a phone set to 24 hours, "
    'when you set the phone to 12 hours, '
    'then its message says 2:29 PM.',
    (tester) async {
      answerSystemHours(tester, Hours.twentyFour);
      await openSearch(tester);

      await tellSystemHours(tester, Hours.twelve);
      await tester.pump();

      expect(overAMessage('2:29\u00A0PM'), findsOneWidget);
    },
    variant: _phones,
  );

  testWidgets(
    "Given Search's last message at 14:29, open on a phone set to 12 hours, "
    'when you set the phone to 24 hours, '
    'then its message says 14:29.',
    (tester) async {
      answerSystemHours(tester, Hours.twelve);
      await openSearch(tester);

      await tellSystemHours(tester, Hours.twentyFour);
      await tester.pump();

      expect(overAMessage('14:29'), findsOneWidget);
    },
    variant: _phones,
  );
}
