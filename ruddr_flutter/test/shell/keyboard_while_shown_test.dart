import 'package:command_flutter/src/backend/backend.dart';
import 'package:command_flutter/src/backend/fake_backend.dart';
import 'package:command_flutter/src/shell/keyboard_while_shown.dart';
import 'package:command_flutter/src/shell/new_chat.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fixtures.dart';

void main() {
  testWidgets(
    'Given a view shown while Retry fix has no new chat\'s key, with the keyboard in it, '
    'when Retry fix takes a new chat\'s key, '
    'then the view gives up the keyboard.',
    (tester) async {
      final field = FocusNode();
      addTearDown(field.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            backendProvider.overrideWithValue(
              FakeBackend(chats: ChatState.atRest),
            ),
          ],
          child: KeyboardWhileShown(
            shows: (ref) =>
                !ref.read(chatKeysProvider).containsKey(ChatState.retryFix.id),
            child: Focus(focusNode: field, child: const SizedBox()),
          ),
        ),
      );
      field.requestFocus();
      await tester.pump();
      final focused = field.hasFocus;

      ProviderScope.containerOf(
        tester.element(find.byType(KeyboardWhileShown)),
      ).read(chatKeysProvider.notifier).keep(ChatState.retryFix.id, Object());
      await tester.pump();

      expect(focused, isTrue);
      expect(field.hasFocus, isFalse);
    },
  );
}
