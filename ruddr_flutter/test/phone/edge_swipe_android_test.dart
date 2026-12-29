import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/chat_screen.dart';

import '../support/app.dart';
import '../support/edge_swipe.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/semantics.dart';
import '../support/way_back.dart';

// Android's edge is its own Back's, never the app's (A560). By itself: the
// app keeps the platform it first drew on.

void main() {
  readsSemantics();

  testWidgets('Given Search open from Home on an Android phone, '
      'when it is swiped from the edge 70% across and let go, '
      'then it never moves, and still shows.', (tester) async {
    setPhoneDrawingSize(tester);
    await pumpApp(tester, backend: FakeBackend(chats: ChatState.chats));
    await showChat(tester, ChatState.search.id);

    final finger = await holdFromEdge(tester, from: 6, across: .7);
    final held = acrossOf(tester, find.byType(ChatScreen));
    await finger.up();
    await settle(tester);

    expect((held: held, shows: phoneShows(tester)), (held: 0, shows: 'Search'));
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));
}
