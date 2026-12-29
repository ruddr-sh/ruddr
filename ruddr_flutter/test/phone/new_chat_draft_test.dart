import 'package:flutter/gestures.dart' show kLongPressTimeout;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/chat_screen.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/focus.dart';
import '../support/images.dart' show gifDot, insertFromKeyboard;
import '../support/motion.dart';
import '../support/phone.dart';

// A new chat you leave with words in its box keeps its row on the phone's
// Home too (shell.md, *A new chat's draft keeps its row*; A206).

/// Starts the app on the phone over the shell page's chats at rest, opens
/// a new chat with +, and writes [words] in its box, letting each move end.
Future<void> newChatOnPhoneWith(WidgetTester tester, String words) async {
  setPhoneDrawingSize(tester);
  await pumpApp(
    tester,
    backend: FakeBackend(chats: ChatState.atRest),
    seeds: () => 'as56',
  );
  await chooseNewChat(tester);
  await settle(tester);
  await writeInComposer(tester, words);
}

/// Goes back to Home with Android's Back, letting its move end.
Future<void> backToHome(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await settle(tester);
}

/// Starts the app on the phone with a new chat you wrote [words] in, and
/// goes back to Home with Android's Back.
Future<void> leaveNewChatOnPhone(WidgetTester tester, String words) async {
  await newChatOnPhoneWith(tester, words);
  await backToHome(tester);
}

void main() {
  testWidgets(
    'Given a new chat on the phone you wrote "Next: the empty state for Search." in, '
    "when Android's Back takes you to Home, "
    'then its row there reads Draft: before your words.',
    (tester) async {
      await newChatOnPhoneWith(tester, 'Next: the empty state for Search.');

      await backToHome(tester);

      expect(
        rowReads(tester, 'New chat').line,
        'Draft: Next: the empty state for Search.',
      );
    },
  );

  testWidgets(
    'Given a new chat on the phone left with "Next: the empty state for Search.", '
    'when its row on Home is long-pressed, '
    'then its sheet holds Discard the draft alone.',
    (tester) async {
      await leaveNewChatOnPhone(tester, 'Next: the empty state for Search.');

      final press = await tester.startGesture(
        tester.getCenter(chatRowOf('New chat')),
      );
      await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
      await press.up();
      await settle(tester);

      expect(
        [
          for (final item in tester.widgetList<MenuItem>(
            find.descendant(
              of: find.byType(MenuPanel),
              matching: find.byType(MenuItem),
            ),
          ))
            item.label,
        ],
        ['Discard the draft'],
      );
    },
  );

  testWidgets(
    'Given a new chat on the phone left with "Next: the empty state for Search.", '
    'when its row on Home is tapped, '
    'then the new chat comes over Home with your words in its box.',
    (tester) async {
      await leaveNewChatOnPhone(tester, 'Next: the empty state for Search.');

      await tester.tap(chatRowOf('New chat'));
      await settle(tester);

      expect(
        tester
            .widget<EditableText>(
              find.descendant(
                of: find.byType(ChatScreen),
                matching: composerField,
              ),
            )
            .controller
            .text,
        'Next: the empty state for Search.',
      );
    },
  );

  testWidgets(
    'Given a new chat on the phone, a GIF its keyboard inserted in its box and no words, '
    "when Android's Back takes you to Home, "
    'then its row there reads Draft: Picture (L682).',
    (tester) async {
      await newChatOnPhoneWith(tester, '');
      await tester.showKeyboard(composerField);
      await insertFromKeyboard(
        tester,
        mimeType: 'image/gif',
        bytes: gifDot,
        uri: 'content://com.google.android.inputmethod.latin/sticker.gif',
      );

      await backToHome(tester);

      expect(rowReads(tester, 'New chat').line, 'Draft: Picture');
    },
  );
}
