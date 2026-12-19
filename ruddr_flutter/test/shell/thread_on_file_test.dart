import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/chat_threads.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;

import '../support/app.dart' show showChat;
import '../support/files_fixtures.dart';
import '../support/pages.dart' show doorTo, letPageSettle;
import '../support/reviews.dart' show lineTextReading;
import '../support/semantics.dart';
import '../support/thread_on_file.dart';
import '../support/threads.dart' show cardOf;
import '../support/work_fixtures.dart';

// A thread on a file's lines in the chat's Threads on the desktop
// (threads.md, *A thread on a file's lines says where it is*): its card
// names its file and lines, and a click on them opens Code's Files there,
// its card focused, as Expand gives a chat's Files the window.

/// Starts the app on kestrel with [backend], opens Design pages and its
/// Threads.
Future<void> openDesignPagesThreads(
  WidgetTester tester,
  FakeBackend backend,
) async {
  await startOnKestrel(tester, backend);
  await showChat(tester, CodeWork.designPages.id);
  await tester.tap(doorTo(PanelKind.threads));
  await letPageSettle(tester);
}

void main() {
  readsSemantics();

  group(
    "Given Design pages' Threads open on the desktop, its note on picker.dart 92–93 and a thread on no file's lines,",
    () {
      late FakeBackend backend;

      setUp(() => backend = pickerNoteBackend());

      testWidgets(
        'when they show, '
        "then the note's card names lib/src/picker.dart:92-93, and the other's no file.",
        (tester) async {
          await openDesignPagesThreads(tester, backend);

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

      testWidgets(
        "when you click the note's lib/src/picker.dart:92-93, "
        "then Code's Files shows picker.dart at line 92, the note's card focused beside it.",
        (tester) async {
          await openDesignPagesThreads(tester, backend);

          await tester.tap(find.text('lib/src/picker.dart:92-93'));
          await letPageSettle(tester);

          expect(
            (
              line: inFilesCode(
                lineTextReading(pickerLine(92)),
              ).hitTestable().evaluate().length,
              focused: tester
                  .widget<ThreadCard>(
                    find.descendant(
                      of: filesMargin,
                      matching: cardOf(pickerNote),
                    ),
                  )
                  .focused,
            ),
            (line: 1, focused: true),
          );
        },
      );
    },
  );
}
