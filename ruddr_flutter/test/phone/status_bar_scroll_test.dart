import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/phone/home.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/picker_fixtures.dart';
import '../support/sheet_pulls.dart';
import '../support/system.dart';
import 'agent_sheet_test.dart' show openSheet;

final _iphone = TargetPlatformVariant.only(TargetPlatform.iOS);
final _home = find.byType(Home);
final _thread = find.byType(ThreadView);

Future<void> _tapStatusBar(WidgetTester tester) async {
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    SystemChannels.statusBar.name,
    SystemChannels.statusBar.codec.encodeMethodCall(
      const MethodCall('handleScrollToTop'),
    ),
    (_) {},
  );
}

List<Chat> _chats(int count) => [
  for (var index = 1; index <= count; index++)
    Chat(
      id: ChatId(index),
      name: 'Review $index',
      project: 'kestrel',
      folder: '/scratch/kestrel',
      seed: 'review-$index',
      latestAt: ChatState.drawnAt.subtract(Duration(minutes: index)),
    ),
];

List<YourMessage> _messages(int count) => [
  for (var index = 1; index <= count; index++)
    YourMessage(
      id: 'line-$index',
      at: ChatState.drawnAt.add(Duration(minutes: index)),
      text: 'Message $index',
    ),
];

void main() {
  testWidgets('Given the iPhone on Home with twenty chats and scrolled down, '
      'when you tap the status bar, '
      'then the list glides to its top.', (tester) async {
    setPhoneDrawingSize(tester);
    await pumpApp(tester, backend: FakeBackend(chats: _chats(20)));
    await scrollTo(tester, _home, .6);
    final list = scrollIn(tester, _home);
    final before = list.pixels;

    await _tapStatusBar(tester);
    await tester.pump();
    final animates = tester.hasRunningAnimations;
    await settle(tester);

    expect(before, greaterThan(list.minScrollExtent));
    expect(animates, isTrue);
    expect(list.pixels, list.minScrollExtent);
  }, variant: _iphone);

  testWidgets('Given an iPhone using reduced motion with Home scrolled down, '
      'when you tap the status bar, '
      'then Home returns to its top in one frame.', (tester) async {
    setPhoneDrawingSize(tester);
    setReducedMotion(tester);
    await pumpApp(tester, backend: FakeBackend(chats: _chats(20)));
    await scrollTo(tester, _home, .6);
    final list = scrollIn(tester, _home);
    final before = list.pixels;

    await _tapStatusBar(tester);
    await tester.pump();
    final animates = tester.hasRunningAnimations;

    expect(before, greaterThan(list.minScrollExtent));
    expect(list.pixels, list.minScrollExtent);
    expect(animates, isFalse);
  }, variant: _iphone);

  testWidgets(
    'Given Home scrolled down behind a chat with twenty of forty uneven answers loaded, '
    "when you tap the iPhone's status bar, "
    'then the chat goes to the start of the loaded turn and leaves the other scroll and unread history alone.',
    (tester) async {
      setPhoneDrawingSize(tester);
      final chats = _chats(20);
      final chat = chats.first.id;
      final backend = FakeBackend(
        chats: chats,
        threads: {
          chat: [
            for (var index = 1; index <= 40; index++) ...[
              if (index == 21)
                YourMessage(
                  id: 'remaining-tiles',
                  at: ChatState.drawnAt.add(
                    const Duration(minutes: 20, seconds: 30),
                  ),
                  text: 'Check the remaining tiles.',
                ),
              AgentMessage(
                id: 'answer-$index',
                at: ChatState.drawnAt.add(Duration(minutes: index)),
                messageId: 'answer-$index',
                text: index.isOdd
                    ? 'Answer $index'
                    : 'Answer $index. ${'The tiles need another pass. ' * (index + 20)}',
              ),
            ],
          ],
        },
        pageSize: 20,
      );
      await pumpApp(tester, backend: backend);
      await scrollTo(tester, _home, .5);
      final home = scrollIn(tester, _home);
      final homeBefore = home.pixels;
      await showChat(tester, chat);
      await settle(tester);
      final thread = scrollIn(tester, _thread);
      final threadBefore = thread.pixels;

      await _tapStatusBar(tester);
      await settle(tester);

      expect(homeBefore, greaterThan(home.minScrollExtent));
      expect(home.pixels, homeBefore);
      expect(thread.pixels, greaterThan(threadBefore));
      expect(
        find
            .text('Check the remaining tiles.', findRichText: true)
            .hitTestable(),
        findsOneWidget,
      );
      expect(
        find.textContaining('Answer 20.', findRichText: true),
        findsNothing,
      );
      expect(backend.historyAsked[chat] ?? [], isEmpty);
    },
    variant: _iphone,
  );

  testWidgets(
    'Given a scrolled agent sheet over a chat midway through its messages on a short iPhone, '
    'when you tap the status bar, '
    'then the sheet scrolls back to its top and the chat stays put.',
    (tester) async {
      setWindowSize(tester, const Size(412, 420));
      final design = PickerPage.designPages;
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: [design],
          threads: {design.id: _messages(18)},
        ),
      );
      await showChat(tester, design.id);
      await scrollTo(tester, _thread, .5);
      await openSheet(tester);
      final chat = scrollIn(tester, _thread);
      final chatBefore = chat.pixels;
      await scrollTo(tester, floatingMenus, 1);
      final sheet = scrollIn(tester, floatingMenus);
      final sheetBefore = sheet.pixels;

      await _tapStatusBar(tester);
      await settle(tester);

      expect(chatBefore, lessThan(chat.maxScrollExtent));
      expect(sheetBefore, greaterThan(sheet.minScrollExtent));
      expect(sheet.pixels, sheet.minScrollExtent);
      expect(chat.pixels, chatBefore);
    },
    variant: _iphone,
  );
}
