import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/chat_area.dart';
import 'package:ruddr_flutter/src/widgets/avatar.dart';
import 'package:ruddr_flutter/src/widgets/beam.dart';
import 'package:ruddr_flutter/src/widgets/chips.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';

/// The colours of the new chat's avatar in its header.
List<Color> headerColours(WidgetTester tester) => tester
    .widget<Avatar>(
      find
          .descendant(of: find.byType(ChatArea), matching: find.byType(Avatar))
          .first,
    )
    .colors;

void main() {
  testWidgets(
    "Given the server listing no projects yet, as a phone that hasn't read them, and Retry fix open, "
    'when you tap +, '
    "then the new chat opens in Retry fix's project, pebble_sync, in its colours.",
    (tester) async {
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest, projects: const []),
      );
      await showChat(tester, ChatState.retryFix.id);

      await tapPlus(tester);
      await tester.pump(motionLimit);

      expect(find.widgetWithText(HeaderChip, 'pebble_sync'), findsOneWidget);
      expect(headerColours(tester), AvatarPalettes.pebbleSync);
    },
  );

  testWidgets('Given a new chat opened from Search, in Larch, '
      'when you choose kestrel from its project menu, '
      "then its avatar takes kestrel's colours.", (tester) async {
    await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
    await showChat(tester, ChatState.search.id);
    await tapPlus(tester);
    await tester.pump(motionLimit);
    await tester.tap(find.widgetWithText(HeaderChip, 'Larch'));
    await tester.pump();
    await tester.pump(motionLimit);

    await tester.tap(find.widgetWithText(MenuItem, 'kestrel'));
    await tester.pump();
    await tester.pump(motionLimit);

    expect(headerColours(tester), AvatarPalettes.kestrel);
  });

  testWidgets(
    'Given a new chat opened from Search, in Larch, '
    'when you type the path of a folder no project holds, '
    "then its chip names the folder, and its avatar is in teal, kestrel's colours.",
    (tester) async {
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: ChatState.atRest,
          folders: {'~/code/ruddr_site'},
        ),
      );
      await showChat(tester, ChatState.search.id);
      await tapPlus(tester);
      await tester.pump(motionLimit);
      await tester.tap(find.widgetWithText(HeaderChip, 'Larch'));
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.tap(find.widgetWithText(MenuItem, 'Another folder…'));
      await tester.pump();
      await tester.pump(motionLimit);

      await tester.enterText(
        find.descendant(
          of: find.byType(MenuPanel),
          matching: find.byType(EditableText),
        ),
        '~/code/ruddr_site',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      await tester.pump(motionLimit);

      expect(find.widgetWithText(HeaderChip, 'ruddr_site'), findsOneWidget);
      expect(headerColours(tester), AvatarPalettes.kestrel);
    },
  );
}
