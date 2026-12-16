import 'package:flutter/widgets.dart' show SizedBox;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../shell/projects_rail_test.dart' show footNames, footRow, viewLink;
import '../support/chat_filter.dart';
import '../support/fixtures.dart';
import 'projects_test.dart' show tapAndSettle;

// The projects at Home's foot stay folded or unfolded as the phone left
// them, between starts (shell.md, *The project list folds*), kept with the
// rail's other choices.

void main() {
  group(
    "Given the shell page's chats on the phone, this device keeping Home's choices, the projects at the foot folded to Larch as they first are,",
    () {
      late KeptRailChoices kept;

      setUp(() => kept = KeptRailChoices());

      testWidgets(
        "when you tap Larch at the foot of Projects, and the app starts again, "
        'then every project shows at the foot, in the order they were made.',
        (tester) async {
          await showPhoneKept(
            tester,
            FakeBackend(chats: ChatState.atRest),
            kept,
          );
          await tapAndSettle(tester, viewLink('Projects'));
          await tapAndSettle(tester, footRow('Larch'));

          await tester.pumpWidget(const SizedBox.shrink());
          await showPhoneKept(
            tester,
            FakeBackend(chats: ChatState.atRest),
            kept,
          );
          await tapAndSettle(tester, viewLink('Projects'));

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
}
