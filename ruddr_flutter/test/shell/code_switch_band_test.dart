import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/files_view.dart'
    show ChatCode, ProjectFiles;
import 'package:ruddr_flutter/src/shell/project_work.dart' show CodeShows;
import 'package:ruddr_flutter/src/widgets/chips.dart' show Tabs;

import '../phone/code_door_test.dart' show openBriefsCode, showCodesFiles;
import '../support/files_fixtures.dart';
import '../support/work_fixtures.dart';
import 'code_door_test.dart' show openCodeDoor, showDoorsFiles;

// Code's switch in a band of its own (A272; review.md, *Round 5*, *Code's
// switch*): Work and Files stand as far under the door's title as over the
// column's edge under them, as the review's list holds its keys, in a
// chat's Code door beside the chat and on the phone's Code screen, which
// share it (ChatCode).

/// How far Code's switch in a chat's Code door, or the phone's Code
/// screen, stands under its title, and over Files' column.
({double over, double under}) switchBandOf(WidgetTester tester) {
  final door = tester.getRect(find.byType(ChatCode));
  final tabs = tester.getRect(
    find.descendant(
      of: find.byType(ChatCode),
      matching: find.byType(Tabs<CodeShows>),
    ),
  );
  final column = tester.getRect(
    find.descendant(
      of: find.byType(ChatCode),
      matching: find.byType(ProjectFiles),
    ),
  );
  return (over: tabs.top - door.top, under: column.top - tabs.bottom);
}

void main() {
  testWidgets(
    "Given kestrel's work and its worktrees, on the desktop, "
    "when Optimizer's Code door and its Files are clicked, "
    "then Code's switch stands as far over Files' column as under the door's title.",
    (tester) async {
      await startOnKestrel(
        tester,
        CodeWork.backend(
          worktrees: CodeFiles.worktrees,
          files: CodeFiles.files,
        ),
      );
      await openCodeDoor(tester, CodeWork.optimizer.id);

      await showDoorsFiles(tester);

      final band = switchBandOf(tester);
      expect(
        (under: band.under, apart: band.over > 0),
        (under: band.over, apart: true),
      );
    },
  );

  testWidgets(
    "Given kestrel's work and its worktrees on the phone, Brief open, "
    "when its doors row's Code and then its Files are tapped, "
    "then Code's switch stands as far over Files' column as under the screen's head.",
    (tester) async {
      await openBriefsCode(
        tester,
        CodeWork.backend(
          worktrees: CodeFiles.worktrees,
          files: CodeFiles.files,
        ),
      );

      await showCodesFiles(tester);

      final band = switchBandOf(tester);
      expect(
        (under: band.under, apart: band.over > 0),
        (under: band.over, apart: true),
      );
    },
  );
}
