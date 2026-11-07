import 'package:command_flutter/src/backend/fake_backend.dart';
import 'package:command_flutter/src/model/chat.dart';
import 'package:command_flutter/src/shell/chat_area.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/system.dart';

/// Finds [text] in the chat area.
Finder inChatArea(String text) =>
    find.descendant(of: find.byType(ChatArea), matching: find.text(text));

void main() {
  testWidgets('Given chats, '
      'when the app starts, '
      'then no chat is open and the chat area is bare.', (tester) async {
    await pumpApp(tester, backend: FakeBackend(chats: ChatState.chats));

    expect(
      find.descendant(of: find.byType(ChatArea), matching: find.byType(Text)),
      findsNothing,
    );
  });

  group('Given chats and none open,', () {
    testWidgets('when a chat opens, '
        'then its header names it and its project.', (tester) async {
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.chats));

      openChat(tester, ChatState.search.id);
      await tester.pumpAndSettle();

      final name = tester.getBottomLeft(inChatArea('Search'));
      final project = tester.getBottomLeft(inChatArea('Larch'));
      expect(project.dx, greaterThan(name.dx));
    });

    testWidgets('when a chat opens, '
        'then it starts fading in.', (tester) async {
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.chats));

      openChat(tester, ChatState.search.id);
      await tester.pump();
      final moving = tester.hasRunningAnimations;
      await tester.pump(midMotion);

      expect(moving, isTrue);
      expect(opacityOf(tester, inChatArea('Search')), inExclusiveRange(0, 1));
    });

    testWidgets('when a chat opens, '
        'then it is in full within motion.md\'s limit.', (tester) async {
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.chats));

      openChat(tester, ChatState.search.id);
      await tester.pump();
      final frames = await tester.pumpAndSettle(midMotion);

      expect(midMotion * frames, lessThanOrEqualTo(motionLimit));
      expect(opacityOf(tester, inChatArea('Search')), 1);
    });
  });

  testWidgets('Given a chat whose repository name is longer than its header, '
      'when it opens, '
      'then the header shows its name in full and cuts the project short.', (
    tester,
  ) async {
    setDesktopDrawingSize(tester);
    final project = 'command_${'repository_' * 16}';
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: [Chat(id: const ChatId(1), name: 'Search', project: project)],
      ),
    );

    openChat(tester, const ChatId(1));
    await tester.pumpAndSettle();
    final overflow = tester.takeException();
    final name = tester.renderObject<RenderParagraph>(inChatArea('Search'));
    final cut = tester.renderObject<RenderParagraph>(inChatArea(project));

    expect(overflow, isNull);
    expect((name.didExceedMaxLines, cut.didExceedMaxLines), (false, true));
  });

  testWidgets('Given reduced motion and chats with none open, '
      'when a chat opens, '
      'then one frame shows it in full and nothing moves.', (tester) async {
    setReducedMotion(tester);
    await pumpApp(tester, backend: FakeBackend(chats: ChatState.chats));

    openChat(tester, ChatState.search.id);
    await tester.pump();

    expect(tester.hasRunningAnimations, isFalse);
    expect(opacityOf(tester, inChatArea('Search')), 1);
  });
}
