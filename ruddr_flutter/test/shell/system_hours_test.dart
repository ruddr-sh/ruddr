import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart' show ChatRow;
import 'package:ruddr_flutter/src/shell/system_hours.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart' show ThreadView;
import 'package:ruddr_flutter/src/shell/time.dart' show Hours;

import '../support/app.dart';
import '../support/captures.dart' show setDesktopDrawingSize;
import '../support/fixtures.dart';
import '../support/system.dart';

// The hours you read follow the system's own clock, and as you change it with
// Ruddr open (A676): Linux tells it by Flutter's own flag, and every other
// system by the app's runner, which here is the channel it answers and tells
// on. A phone's are in ../phone/system_hours_test.dart.

const onLinux = TargetPlatformVariant({TargetPlatform.linux});
const onWindows = TargetPlatformVariant({TargetPlatform.windows});
const onAMac = TargetPlatformVariant({TargetPlatform.macOS});

/// Starts Ruddr as `main` does, going by what the system says of its hours,
/// with Search open, its agent's last message of 14:29.
Future<void> openSearch(WidgetTester tester) async {
  setDesktopDrawingSize(tester);
  await pumpApp(
    tester,
    backend: FakeBackend(
      chats: [ChatState.search],
      threads: {ChatState.search.id: ChatState.searchThread},
    ),
    frame: FakeFrame(),
    hours: await SystemHours.start(),
  );
  await showChat(tester, ChatState.search.id);
}

/// How many times [hour] stands on Search's row in Chats, and over its
/// messages.
({int row, int message}) says(String hour) => (
  row: find
      .descendant(of: find.byType(ChatRow), matching: find.text(hour))
      .evaluate()
      .length,
  message: find
      .descendant(of: find.byType(ThreadView), matching: find.text(hour))
      .evaluate()
      .length,
);

void main() {
  testWidgets(
    "Given Search's last message at 14:29, on Windows set to 12 hours as Ruddr opens, "
    'when it shows, '
    'then its row and its message say 2:29 PM.',
    (tester) async {
      answerSystemHours(tester, Hours.twelve);

      await openSearch(tester);

      expect(says('2:29\u00A0PM'), (row: 1, message: 1));
    },
    variant: onWindows,
  );

  testWidgets(
    "Given Search's last message at 14:29, on Windows set to 24 hours as Ruddr opens, "
    'when it shows, '
    'then its row and its message say 14:29.',
    (tester) async {
      setHours(Hours.twelve);
      answerSystemHours(tester, Hours.twentyFour);

      await openSearch(tester);

      expect(says('14:29'), (row: 1, message: 1));
    },
    variant: onWindows,
  );

  testWidgets(
    "Given Search's last message at 14:29, open on Windows set to 24 hours, "
    'when you set Windows to 12 hours, '
    'then its row and its message say 2:29 PM.',
    (tester) async {
      answerSystemHours(tester, Hours.twentyFour);
      await openSearch(tester);

      await tellSystemHours(tester, Hours.twelve);
      await tester.pump();

      expect(says('2:29\u00A0PM'), (row: 1, message: 1));
    },
    variant: onWindows,
  );

  testWidgets(
    "Given Search's last message at 14:29, open on Windows set to 12 hours, "
    'when you set Windows to 24 hours, '
    'then its row and its message say 14:29.',
    (tester) async {
      answerSystemHours(tester, Hours.twelve);
      await openSearch(tester);

      await tellSystemHours(tester, Hours.twentyFour);
      await tester.pump();

      expect(says('14:29'), (row: 1, message: 1));
    },
    variant: onWindows,
  );

  testWidgets(
    "Given Search's last message at 14:29, open on a Mac set to 24 hours, "
    'when you set the Mac to 12 hours, '
    'then its row and its message say 2:29 PM.',
    (tester) async {
      answerSystemHours(tester, Hours.twentyFour);
      await openSearch(tester);

      await tellSystemHours(tester, Hours.twelve);
      await tester.pump();

      expect(says('2:29\u00A0PM'), (row: 1, message: 1));
    },
    variant: onAMac,
  );

  testWidgets(
    "Given Search's last message at 14:29, open on Linux set to 24 hours, "
    'when you set Linux to 12 hours, '
    'then its row and its message say 2:29 PM.',
    (tester) async {
      await openSearch(tester);

      tellHoursAsLinux(tester, Hours.twelve);
      await tester.pump();

      expect(says('2:29\u00A0PM'), (row: 1, message: 1));
    },
    variant: onLinux,
  );

  testWidgets(
    "Given Search's last message at 14:29, on Windows set to 12 hours, whose runner has no word of its hours, "
    'when it shows, '
    'then its row and its message say 2:29 PM, as Flutter tells it.',
    (tester) async {
      setHours(Hours.twelve);
      answerNoSystemHours(tester);

      await openSearch(tester);

      expect(says('2:29\u00A0PM'), (row: 1, message: 1));
    },
    variant: onWindows,
  );
}
