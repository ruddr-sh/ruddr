import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/chat_area.dart';
import 'package:ruddr_flutter/src/shell/new_chat.dart';
import 'package:ruddr_flutter/src/shell/open_chat.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart' show openRunsOn;
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import 'leaving_sheet_test.dart' as leaving;

void main() {
  testWidgets(
    'Given a new chat with its card open as a sheet in the phone layout, '
    'when Search opens and the scrim is tapped before the next frame, '
    'then the departing chat ignores the tap instead of dismissing its sheet.',
    (tester) async {
      setPhoneDrawingSize(tester);
      await pumpFrame(
        tester,
        const Ground(child: ChatArea()),
        backend: FakeBackend(chats: ChatState.atRest),
      );
      final store = leaving.storeOf(tester);
      store.read(newChatProvider.notifier).open();
      await tester.pump();
      await tester.pump();
      await tester.pump(motionLimit);
      await openRunsOn(tester);
      final menu = find.byType(MenuPanel);
      final risen = tester.getRect(menu);
      final scrimPoint = Offset(risen.center.dx, risen.top / 2);

      store.read(openChatIdProvider.notifier).open(ChatState.search.id);
      await tester.tapAt(scrimPoint);
      await tester.pump();
      await tester.pump(midMotion);
      final duringDeparture = tester.getRect(menu);
      await tester.pump(motionLimit);
      await tester.pump();

      expect(duringDeparture, risen);
      expect(menu, findsNothing);
      expect(find.byType(AnimatedModalBarrier), findsNothing);
    },
  );

  testWidgets(
    "Given a press held on the scrim of a new chat's card in the phone layout, "
    'when Search opens before the press is released, '
    'then the cancelled press leaves the sheet in place until its chat leaves.',
    (tester) async {
      setPhoneDrawingSize(tester);
      await pumpFrame(
        tester,
        const Ground(child: ChatArea()),
        backend: FakeBackend(chats: ChatState.atRest),
      );
      final store = leaving.storeOf(tester);
      store.read(newChatProvider.notifier).open();
      await tester.pump();
      await tester.pump();
      await tester.pump(motionLimit);
      await openRunsOn(tester);
      final menu = find.byType(MenuPanel);
      final risen = tester.getRect(menu);
      final press = await tester.startGesture(
        Offset(risen.center.dx, risen.top / 2),
      );

      store.read(openChatIdProvider.notifier).open(ChatState.search.id);
      await tester.idle();
      await press.up();
      await tester.pump();
      await tester.pump(midMotion);
      final duringDeparture = tester.getRect(menu);
      await tester.pump(motionLimit);
      await tester.pump();

      expect(duringDeparture, risen);
      expect(menu, findsNothing);
      expect(find.byType(AnimatedModalBarrier), findsNothing);
    },
  );
}
