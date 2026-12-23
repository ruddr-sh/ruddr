import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/local_network.dart';
import 'package:ruddr_flutter/src/phone/phone_shell.dart';
import 'package:ruddr_flutter/src/widgets/over_keyboard.dart';

import '../shell/icon_button_tips_test.dart' show inAppBar;
import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/keys.dart' show tipSays;
import '../support/motion.dart';
import '../support/phone.dart';

// An iPhone is the phone, as Android is (S548): the app takes the phone's
// frame and its ways from the platform it runs on, not only from its
// screen's size, and asks to reach the Wi-Fi through the runner, waiting
// for your answer, as Pair with your PC does on Android (A315).

/// The iOS runner's local network ask, answered as the runner answers once
/// iOS heard yours.
const _localNetwork = MethodChannel('ruddr/local_network');

void main() {
  testWidgets('Given Home on an iPhone, its phone the one its platform says, '
      "when its app bar's + is pressed long, "
      'then its tip says New chat, as on Android (S548).', (tester) async {
    setPhoneDrawingSize(tester);
    await pumpApp(
      tester,
      backend: FakeBackend(chats: ChatState.atRest),
      asItsPlatform: true,
    );
    await settle(tester);

    await tester.longPress(inAppBar('New chat'));
    await tester.pump();

    expect(
      (
        find.byType(PhoneShell).evaluate().length,
        tipSays(inAppBar('New chat'), 'New chat').evaluate().length,
      ),
      (1, 1),
    );
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  test(
    'Given an iPhone, whose runner answers its local network ask once you answered iOS, '
    'when the app asks to reach the Wi-Fi, '
    "then the ask waits for the runner's answer (S548).",
    () async {
      final messenger =
          TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final answered = Completer<void>();
      final asked = <String>[];
      messenger.setMockMethodCallHandler(_localNetwork, (call) async {
        asked.add(call.method);
        await answered.future.timeout(const Duration(seconds: 10));
        return true;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(_localNetwork, null),
      );
      final container = ProviderContainer();
      addTearDown(container.dispose);

      var done = false;
      final asking = container.read(localNetworkProvider)!.ask();
      unawaited(asking.then((_) => done = true));
      await pumpEventQueue();
      final before = done;
      answered.complete();
      await asking;

      expect(
        (before: before, after: done, asked: asked.join(', ')),
        (before: false, after: true, asked: 'ask'),
      );
    },
  );

  testWidgets(
    'Given Design pages open on an iPhone, its keyboard up 300 px, '
    'when the keyboard goes and iOS tells its height as -3, '
    "then the chat draws whole, at its screen's full height, with no error (L511).",
    (tester) async {
      setPhoneDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        asItsPlatform: true,
      );
      await settle(tester);
      await showChat(tester, ChatState.designPages.id);
      await raiseKeyboard(tester, 300);

      await keyboardInsetAt(tester, -3);

      final screen = tester.widget<OverKeyboard>(find.byType(OverKeyboard));
      expect(
        (
          error: tester.takeException(),
          height: tester.getSize(find.byWidget(screen.child)).height,
        ),
        (error: null, height: tester.getSize(find.byType(OverKeyboard)).height),
      );
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );
}
