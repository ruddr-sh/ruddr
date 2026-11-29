import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/team.dart';

import '../shell/team_test.dart' show withMember;
import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/system.dart';
import 'background_command_test.dart' show waitOutMotion;

// Captures of design page 40's section 9 (polish.md, *9*; L253): Search's
// strip with its implementer's pick of sol · high on its way, waiting,
// compacting and switching, and once it runs on it.

/// Search's team, its implementer [implementer], and Search's thread.
FakeBackend pickBackend(Chat implementer) => FakeBackend(
  chats: withMember(TeamState.atRest, implementer),
  threads: {TeamState.search.id: TeamState.searchThread},
);

/// Opens Search's strip on [backend] at the desktop drawing's size, in the
/// light theme.
Future<void> openSearchStrip(WidgetTester tester, FakeBackend backend) async {
  setDesktopDrawingSize(tester);
  setSystemBrightness(tester, Brightness.light);
  await pumpApp(tester, backend: backend, frame: FakeFrame());
  openChat(tester, TeamState.search.id);
  await waitOutMotion(tester);
  await tester.tap(find.byType(TeamButton));
  await waitOutMotion(tester);
}

void main() {
  final picked = TeamState.implementer.copyWith(
    runsOn: const RunsOn('terra', 'high'),
    pick: const RunsOn('sol', 'high'),
    context: const AgentContext(tokens: 182000, window: 600000),
  );

  testWidgets(
    "Given Search's implementer working on terra · high, sol · high picked for its next turn, in the light theme, "
    "when Search's strip opens and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await openSearchStrip(
        tester,
        pickBackend(picked.copyWith(state: AgentState.working)),
      );

      final size = await captureWindow(tester, 'pick-waits.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Search's implementer at rest at 182k, the compaction its pick of sol · high asked for running, in the light theme, "
    "when Search's strip opens and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await openSearchStrip(
        tester,
        pickBackend(
          picked.copyWith(
            pickStep: PickStep.compacting,
            compactingSince: DateTime(2026, 11, 6, 14, 28),
          ),
        ),
      );

      final size = await captureWindow(tester, 'pick-compacting.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Search's implementer at rest, its pick of sol · high's commands going in, in the light theme, "
    "when Search's strip opens and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await openSearchStrip(
        tester,
        pickBackend(picked.copyWith(pickStep: PickStep.switching)),
      );

      final size = await captureWindow(tester, 'pick-switching.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Search's implementer at rest on sol · high, the pick it ran on, in the light theme, "
    "when Search's strip opens and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await openSearchStrip(
        tester,
        pickBackend(
          picked.copyWith(runsOn: const RunsOn('sol', 'high'), pick: null),
        ),
      );

      final size = await captureWindow(tester, 'pick-done.light');

      expect(size, desktopDrawing);
    },
  );
}
