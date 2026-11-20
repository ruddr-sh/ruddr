import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/phone/chat_screen.dart';

import '../shell/copy_test.dart' show copyOf;
import '../shell/mention_test.dart' show chipsInThread;
import '../shell/team_lines_test.dart' show clipboardOf;
import '../support/app.dart';
import '../support/chat_number_fixtures.dart';
import '../support/mention_fixtures.dart';
import '../support/mentions.dart';
import '../support/motion.dart';
import '../support/phone_decision.dart' show showHome;

// On the phone, a chat written by its number, `chat 26` or `chat:26`, is
// that chat's chip too, a tap away from it, while the app lists it; in
// code, in a link and in a mention written out it stays as written (L181).

/// Starts the app on the phone on Design pages' thread, its first word
/// then [thread], and opens it.
Future<void> showDesignPagesOnPhone(
  WidgetTester tester,
  List<ThreadItem> thread,
) async {
  await showHome(tester, ChatNumbers.backend(thread));
  await showChat(tester, MentionsPage.designPages.id);
}

void main() {
  testWidgets(
    "Given Design pages' thread on the phone ending with its agent's Tell chat 26 the plans are in., "
    'when Design pages opens, '
    "then chat 26 is Payments' chip.",
    (tester) async {
      await showDesignPagesOnPhone(tester, [
        ChatNumbers.says('Tell chat 26 the plans are in.'),
      ]);

      expect(
        (
          chip: chipsInThread(tester).single,
          written: find.textContaining('chat 26').evaluate().length,
        ),
        (chip: ChatNumbers.payments.id, written: 0),
      );
    },
  );

  testWidgets(
    "Given Design pages' thread on the phone ending with its agent's Tell chat 26 the plans are in., "
    "when Payments' chip is tapped, "
    "then Payments' chat shows.",
    (tester) async {
      await showDesignPagesOnPhone(tester, [
        ChatNumbers.says('Tell chat 26 the plans are in.'),
      ]);

      await tester.tap(chipNamed('Payments'));
      await settle(tester);

      expect(
        tester.widget<ChatScreen>(find.byType(ChatScreen).last).chat.id,
        ChatNumbers.payments.id,
      );
    },
  );

  testWidgets(
    "Given Design pages' thread on the phone ending with its agent's chat:26 has the plans., "
    'when Design pages opens, '
    "then chat:26 is Payments' chip.",
    (tester) async {
      await showDesignPagesOnPhone(tester, [
        ChatNumbers.says('chat:26 has the plans.'),
      ]);

      expect(chipsInThread(tester), [ChatNumbers.payments.id]);
    },
  );

  testWidgets(
    "Given Design pages' thread on the phone ending with its agent's Chat 26's plans are in., "
    'when Design pages opens, '
    "then Chat 26 is Payments' chip, and 's plans are in. follows it.",
    (tester) async {
      await showDesignPagesOnPhone(tester, [
        ChatNumbers.says("Chat 26's plans are in."),
      ]);

      expect(
        (
          chip: chipsInThread(tester).single,
          after: find.textContaining("'s plans are in.").evaluate().length,
        ),
        (chip: ChatNumbers.payments.id, after: 1),
      );
    },
  );

  testWidgets(
    "Given Design pages' thread on the phone ending with its agent's Tell chat 99 the plans are in., chat 99 a chat the app doesn't list, "
    'when Design pages opens, '
    'then it stays as written.',
    (tester) async {
      await showDesignPagesOnPhone(tester, [
        ChatNumbers.says('Tell chat 99 the plans are in.'),
      ]);

      expect(
        (
          chips: chipsInThread(tester).length,
          written: find
              .textContaining('Tell chat 99 the plans are in.')
              .evaluate()
              .length,
        ),
        (chips: 0, written: 1),
      );
    },
  );

  testWidgets(
    "Given Design pages' thread on the phone ending with its agent's Run `ruddr agent send chat:26` now., "
    'when Design pages opens, '
    'then chat:26 stays as written, and no chip.',
    (tester) async {
      await showDesignPagesOnPhone(tester, [
        ChatNumbers.says('Run `ruddr agent send chat:26` now.'),
      ]);

      expect(
        (
          code: find
              .textContaining('ruddr agent send chat:26')
              .evaluate()
              .length,
          chips: chipsInThread(tester).length,
        ),
        (code: 1, chips: 0),
      );
    },
  );

  testWidgets(
    "Given Design pages' thread on the phone ending with its agent's link [Tell chat 26](https://ruddr.sh/plans), "
    'when Design pages opens, '
    'then the link reads Tell chat 26, as written, and no chip.',
    (tester) async {
      await showDesignPagesOnPhone(tester, [
        ChatNumbers.says('See [Tell chat 26](https://ruddr.sh/plans) next.'),
      ]);

      expect(
        (
          link: find.textContaining('Tell chat 26').evaluate().length,
          chips: chipsInThread(tester).length,
        ),
        (link: 1, chips: 0),
      );
    },
  );

  testWidgets(
    "Given Design pages' thread on the phone ending with your Ask @Payments (chat 26) for the plans., "
    'when Design pages opens, '
    "then it is one chip, Payments'.",
    (tester) async {
      await showDesignPagesOnPhone(tester, [
        ChatNumbers.yours('Ask @Payments (chat 26) for the plans.'),
      ]);

      expect(chipsInThread(tester), [ChatNumbers.payments.id]);
    },
  );

  testWidgets(
    "Given Design pages' thread on the phone ending with its agent's Tell chat 26 the plans are in., "
    "when you tap the message and its Copy, "
    'then the clipboard holds Tell chat 26 the plans are in., as written.',
    (tester) async {
      await showDesignPagesOnPhone(tester, [
        ChatNumbers.says('Tell chat 26 the plans are in.'),
      ]);
      final copied = clipboardOf(tester);

      // At its words' end, past the chip, which a tap would open.
      await tester.tapAt(
        tester.getRect(find.textContaining('the plans are in.')).centerRight -
            const Offset(8, 0),
      );
      await settle(tester);
      await tester.tap(copyOf('the plans are in.'));
      await settle(tester);

      expect(copied, ['Tell chat 26 the plans are in.']);
    },
  );
}
