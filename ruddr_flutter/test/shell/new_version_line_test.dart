import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/info_run.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';

// Ruddr's line where a chat's agent moved onto a newer Claude Code or Codex
// (S147; agents.md, Onto a new Claude Code or Codex), where a pick's line
// draws, on the desktop and the phone: "Now on Claude Code 2.1.330", when
// after it, or "Couldn't move to Claude Code 2.1.330" and why.

/// What each line of the thread that says [what] shows after it.
List<String?> detailsOf(WidgetTester tester, String what) => [
  for (final row in tester.widgetList<InfoLineRow>(
    find.byWidgetPredicate(
      (widget) => widget is InfoLineRow && widget.what == what,
    ),
  ))
    row.detail?.text,
];

/// Starts the app at Retry fix's time, opens Retry fix, and lets [line] come
/// into its thread.
Future<void> lineComes(WidgetTester tester, NewVersion line) async {
  final backend = FakeBackend(
    chats: [FailedState.blocked],
    threads: {ChatState.retryFix.id: FailedState.thread},
  );
  await pumpApp(
    tester,
    backend: backend,
    clock: drawingClock(FailedState.drawnAt),
  );
  await showChat(tester, ChatState.retryFix.id);
  backend.write(ChatState.retryFix.id, [line]);
  await deliver(tester);
  await tester.pump(motionLimit);
}

void main() {
  group(
    "Given Retry fix open, its agent moved onto Claude Code 2.1.330 at 15:29,",
    () {
      late NewVersion moved;

      setUp(() {
        moved = NewVersion(
          id: 'move:1',
          at: DateTime(2026, 11, 6, 15, 29),
          onto: 'Claude Code 2.1.330',
        );
      });

      testWidgets(
        'when its line comes on the desktop, '
        'then one line says Now on Claude Code 2.1.330, with 15:29 after it.',
        (tester) async {
          await lineComes(tester, moved);

          expect(detailsOf(tester, 'Now on Claude Code 2.1.330'), ['15:29']);
        },
      );

      testWidgets(
        'when its line comes on the phone, '
        'then one line says Now on Claude Code 2.1.330, with 15:29 after it.',
        (tester) async {
          setPhoneDrawingSize(tester);

          await lineComes(tester, moved);

          expect(detailsOf(tester, 'Now on Claude Code 2.1.330'), ['15:29']);
        },
      );
    },
  );

  group(
    "Given Retry fix open, its agent's move onto Claude Code 2.1.330 refused by hc at 15:29,",
    () {
      late NewVersion refused;

      setUp(() {
        refused = NewVersion(
          id: 'move:2',
          at: DateTime(2026, 11, 6, 15, 29),
          onto: 'Claude Code 2.1.330',
          failure: 'refused',
        );
      });

      testWidgets(
        'when its line comes on the desktop, '
        "then one line says Couldn't move to Claude Code 2.1.330, with · refused after it.",
        (tester) async {
          await lineComes(tester, refused);

          expect(detailsOf(tester, "Couldn't move to Claude Code 2.1.330"), [
            '· refused',
          ]);
        },
      );

      testWidgets(
        'when its line comes on the phone, '
        "then one line says Couldn't move to Claude Code 2.1.330, with · refused after it.",
        (tester) async {
          setPhoneDrawingSize(tester);

          await lineComes(tester, refused);

          expect(detailsOf(tester, "Couldn't move to Claude Code 2.1.330"), [
            '· refused',
          ]);
        },
      );
    },
  );
}
