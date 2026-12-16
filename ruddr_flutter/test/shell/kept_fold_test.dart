import 'package:flutter/widgets.dart' show SizedBox;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/rail_choices.dart';

import '../support/chat_filter.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import 'projects_rail_test.dart' show footNames, footRow, showView;

// The projects at the rail's foot stay folded or unfolded as each device
// left them, between starts (shell.md, *The project list folds*), kept with
// the rail's other choices.

void main() {
  group(
    "Given the shell page's chats, this device keeping the rail's choices, the projects at the rail's foot folded to Larch as they first are,",
    () {
      late KeptRailChoices kept;

      setUp(() => kept = KeptRailChoices());

      testWidgets(
        "when you click Larch at the foot, and the window starts again, "
        'then every project shows at the foot, in the order they were made.',
        (tester) async {
          await showDesktopKept(
            tester,
            FakeBackend(chats: ChatState.atRest),
            kept,
          );
          await showView(tester, 'Projects');
          await tester.tap(footRow('Larch'));
          await settle(tester);

          await tester.pumpWidget(const SizedBox.shrink());
          await showDesktopKept(
            tester,
            FakeBackend(chats: ChatState.atRest),
            kept,
          );
          await showView(tester, 'Projects');

          expect(footNames(tester), [
            'Larch',
            'field_notebook',
            'kestrel',
            'Basalt upkeep',
            'pebble_sync',
          ]);
        },
      );
    },
  );

  group(
    "Given the shell page's chats, the projects at the rail's foot left unfolded on this device,",
    () {
      late KeptRailChoices kept;

      setUp(() async {
        kept = KeptRailChoices();
        await kept.write(const RailChoices(folded: false));
      });

      testWidgets(
        "when you click Larch at the foot, and the window starts again, "
        'then the foot is folded to Larch.',
        (tester) async {
          await showDesktopKept(
            tester,
            FakeBackend(chats: ChatState.atRest),
            kept,
          );
          await showView(tester, 'Projects');
          await tester.tap(footRow('Larch'));
          await settle(tester);

          await tester.pumpWidget(const SizedBox.shrink());
          await showDesktopKept(
            tester,
            FakeBackend(chats: ChatState.atRest),
            kept,
          );
          await showView(tester, 'Projects');

          expect(footNames(tester), ['Larch']);
        },
      );
    },
  );
}
