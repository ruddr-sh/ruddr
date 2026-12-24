import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/star.dart';
import 'package:ruddr_flutter/src/shell/account.dart' show starRuddrLabel;

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/links.dart';
import '../support/motion.dart';
import '../support/sign_in.dart';
import '../support/stars.dart';
import '../support/system.dart';

// Captures of the ask for a star (A452), for the coordinator to hold to the
// stars page's In the app, states card, thanks and menu: the shell page's
// chats at rest with nothing waiting on you, Search open, the server asking
// as ana-dev.

/// The shell page's chats at rest, Retry fix's Allow? answered, so that
/// nothing waits on you.
final _chats = [
  for (final chat in ChatState.atRest)
    chat.id == ChatState.retryFix.id
        ? chat.copyWith(approvals: const [])
        : chat,
];

FakeBackend _asking() => FakeBackend(
  chats: _chats,
  threads: {ChatState.search.id: ChatState.searchThread},
  starAsk: const StarAsk(login: 'ana-dev', asks: true),
);

/// Starts on Search, the card asking.
Future<FakeBackend> _onTheCard(WidgetTester tester) async {
  final backend = _asking();
  await startForStars(tester, backend, OpenedLinks());
  await showChat(tester, ChatState.search.id);
  await settle(tester);
  await waitQuiet(tester);
  return backend;
}

void main() {
  testWidgets(
    'Given Search open, the server asking for a star as ana-dev, nothing waiting, in the light theme, '
    'when 30 seconds pass and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await _onTheCard(tester);

      final size = await captureWindow(tester, 'star-card.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Search open, the server asking for a star as ana-dev, nothing waiting, in the dark theme, '
    'when 30 seconds pass and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await _onTheCard(tester);

      final size = await captureWindow(tester, 'star-card.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Search open, the card asking for a star as ana-dev, in the light theme, '
    'when Star as ana-dev is clicked and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await _onTheCard(tester);
      await clickAndSettle(tester, inStarCard(find.text('Star as ana-dev')));

      final size = await captureWindow(tester, 'star-thanks.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Search open, the card asking for a star as ana-dev, in the dark theme, '
    'when Star as ana-dev is clicked and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await _onTheCard(tester);
      await clickAndSettle(tester, inStarCard(find.text('Star as ana-dev')));

      final size = await captureWindow(tester, 'star-thanks.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Search open, the server asking for a star as ana-dev, in the light theme, '
    'when the R is clicked, the pointer on Star Ruddr, and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startForStars(tester, _asking(), OpenedLinks());
      await showChat(tester, ChatState.search.id);
      await settle(tester);
      await clickAndSettle(tester, theR);
      final mouse = await mouseIn(tester);
      await mouse.moveTo(
        tester.getCenter(inAccountMenu(find.text(starRuddrLabel))),
      );
      await settle(tester);

      final size = await captureWindow(tester, 'star-menu.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Search open, the server asking for a star as ana-dev, in the dark theme, '
    'when the R is clicked, the pointer on Star Ruddr, and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startForStars(tester, _asking(), OpenedLinks());
      await showChat(tester, ChatState.search.id);
      await settle(tester);
      await clickAndSettle(tester, theR);
      final mouse = await mouseIn(tester);
      await mouse.moveTo(
        tester.getCenter(inAccountMenu(find.text(starRuddrLabel))),
      );
      await settle(tester);

      final size = await captureWindow(tester, 'star-menu.dark');

      expect(size, desktopDrawing);
    },
  );
}
