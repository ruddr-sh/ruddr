import 'package:command_flutter/src/backend/fake_backend.dart';
import 'package:command_flutter/src/model/chat.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';

void main() {
  testWidgets('Given a fake backend set from a list of chats, '
      'when an agent in that same list stops and the list is set again, '
      'then the rail shows Needs you.', (tester) async {
    final chats = [ChatState.search];
    final backend = FakeBackend(chats: chats);
    await pumpApp(tester, backend: backend);

    chats[0] = const Chat(
      id: ChatId(2),
      name: 'Search',
      project: 'Larch',
      state: AgentState.stopped,
    );
    backend.chats = chats;
    await deliver(tester);

    expect(find.text('NEEDS YOU'), findsOneWidget);
  });
}
