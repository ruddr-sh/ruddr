import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;

import '../support/app.dart' show showChat;
import '../support/pages.dart' show doorTo, letPageSettle;
import '../support/reviews.dart' show lineTextReading;
import '../support/thread_on_file.dart';
import '../support/work_fixtures.dart';
import 'files_test.dart' show inFileScreen;

// A thread on a file's lines in the chat's Threads sheet on the phone
// (threads.md, *A thread on a file's lines says where it is*): its card
// names its file and lines, and a tap on them opens the file's screen at
// its lines.

/// Starts the app on the phone with [backend], opens Design pages and its
/// Threads' sheet.
Future<void> openDesignPagesThreadsOnPhone(
  WidgetTester tester,
  FakeBackend backend,
) async {
  await startOnKestrelPhone(tester, backend);
  await showChat(tester, CodeWork.designPages.id);
  await letPageSettle(tester);
  await tester.tap(doorTo(PanelKind.threads));
  await letPageSettle(tester);
}

void main() {
  group(
    "Given Design pages' Threads open on the phone, its note on picker.dart 92–93 and a thread on no file's lines,",
    () {
      late FakeBackend backend;

      setUp(() => backend = pickerNoteBackend());

      testWidgets(
        'when they show, '
        "then the note's card names lib/src/picker.dart:92-93, and the other's no file.",
        (tester) async {
          await openDesignPagesThreadsOnPhone(tester, backend);

          expect(
            (
              note: find
                  .descendant(
                    of: onFileOf(pickerNote),
                    matching: find.text('lib/src/picker.dart:92-93'),
                  )
                  .evaluate()
                  .length,
              plain: onFileOf(plainThread).evaluate().length,
            ),
            (note: 1, plain: 0),
          );
        },
      );

      testWidgets("when you tap the note's lib/src/picker.dart:92-93, "
          "then picker.dart's screen opens at line 92.", (tester) async {
        await openDesignPagesThreadsOnPhone(tester, backend);

        await tester.tap(find.text('lib/src/picker.dart:92-93'));
        await letPageSettle(tester);

        expect(
          inFileScreen(
            lineTextReading(pickerLine(92)),
          ).hitTestable().evaluate().length,
          1,
        );
      });
    },
  );
}
