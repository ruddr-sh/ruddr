import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../shell/queue_test.dart' show inThread;
import '../shell/team_lines_test.dart' show asked, freshReviewer;
import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/system.dart';
import 'background_command_test.dart' show waitOutMotion;

void main() {
  testWidgets(
    "Given Search's thread ending in its fresh start of the reviewer, in the light theme, "
    "when Search's chat opens and the window is captured, "
    'then its thread shows the line Started reviewer fresh.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: TeamState.atRest,
          threads: {
            TeamState.search.id: [asked, freshReviewer],
          },
        ),
        frame: FakeFrame(),
      );
      openChat(tester, TeamState.search.id);
      await waitOutMotion(tester);

      await captureWindow(tester, 'team-fresh-line.light');

      expect(inThread('Started reviewer fresh'), findsOneWidget);
    },
  );
}
