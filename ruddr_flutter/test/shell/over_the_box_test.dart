import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/phone/decision_screen.dart';
import 'package:ruddr_flutter/src/shell/composer.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/decision_fixtures.dart';
import '../support/fixtures.dart';
import '../support/phone.dart';
import '../support/phone_decision.dart';
import 'thread_foot_test.dart' show longP8Reply, scrollToFoot, talkIn;

// The last message stands clearly further above its box than the message
// before it stands above it (the owner, 2026-11-12: "A bit more margin
// between the closest message and the message box"), in a chat's thread and
// in a decision's alike.

/// Your question in Search at 14:10, and its agent's answer at 14:12.
const yourQuestion = 'Where does the empty state stand?';
const agentAnswer = 'Drawn, and waiting on the reviewer.';

/// Search at rest, its thread [yourQuestion] and [agentAnswer].
FakeBackend searchAnswered() => FakeBackend(
  chats: ChatState.atRest,
  threads: {
    ChatState.search.id: [
      YourMessage(
        id: 'question',
        at: DateTime(2026, 11, 6, 14, 10),
        text: yourQuestion,
      ),
      AgentMessage(
        id: 'answer',
        messageId: 'answer',
        at: DateTime(2026, 11, 6, 14, 12),
        text: agentAnswer,
      ),
    ],
  },
);

/// Where the message holding [text] is drawn in the open chat's thread,
/// its time over it included.
Rect pieceOf(WidgetTester tester, String text) => tester.getRect(
  find.ancestor(
    of: find.descendant(of: find.byType(ThreadView), matching: find.text(text)),
    matching: find.byType(BubbleView),
  ),
);

/// Where the entry of a decision's thread keyed [key] is drawn in [where].
Rect entryOf(WidgetTester tester, Finder where, Object key) => tester.getRect(
  find.descendant(
    of: where,
    matching: find.byWidgetPredicate(
      (widget) => widget is KeyedSubtree && widget.key == ValueKey(key),
    ),
  ),
);

/// Matches a gap clearly wider than [gap]: by more than the pixel that
/// placing each piece on whole pixels may give or take.
Matcher clearlyWiderThan(double gap) => greaterThan(gap + 1);

void main() {
  testWidgets('Given Search open on the desktop, its agent having answered '
      'your question, '
      'when the chat opens, '
      'then the answer stands clearly further above the box than your '
      'question stands above the answer.', (tester) async {
    setDesktopDrawingSize(tester);
    await pumpApp(tester, backend: searchAnswered());

    await showChat(tester, ChatState.search.id);

    final question = pieceOf(tester, yourQuestion);
    final answer = pieceOf(tester, agentAnswer);
    final box = tester.getRect(find.byType(Composer));
    expect(
      box.top - answer.bottom,
      clearlyWiderThan(answer.top - question.bottom),
    );
  });

  testWidgets('Given Search open on the phone, its agent having answered '
      'your question, '
      'when the chat opens, '
      'then the answer stands clearly further above the box than your '
      'question stands above the answer.', (tester) async {
    setPhoneDrawingSize(tester);
    await pumpApp(tester, backend: searchAnswered());

    await showChat(tester, ChatState.search.id);

    final question = pieceOf(tester, yourQuestion);
    final answer = pieceOf(tester, agentAnswer);
    final box = tester.getRect(find.byType(Composer));
    expect(
      box.top - answer.bottom,
      clearlyWiderThan(answer.top - question.bottom),
    );
  });

  testWidgets("Given P8 at v2 on the phone's decision screen, its thread "
      "ending on the coordinator's reply, longer than the screen holds, "
      'when it is scrolled to its foot, '
      'then the reply stands clearly further above the box than the patch '
      'line stands above the reply.', (tester) async {
    final reply = longP8Reply('Collapse docks it again.');
    await showPhoneDecision(
      tester,
      DecisionsPage.backend(
        views: {
          DecisionsPage.p8.id: DecisionsPage.p8Patched.copyWith(
            thread: [...DecisionsPage.p8Patched.thread, reply],
          ),
        },
      ),
      DecisionsPage.p8.id,
    );

    await scrollToFoot(tester, find.byType(DecisionScreen));

    final screen = find.byType(DecisionScreen);
    final patch = entryOf(tester, screen, (
      DecisionEntryKind.patch,
      DecisionsPage.p8Patch.at,
    ));
    final replied = entryOf(tester, screen, reply.id!);
    final box = tester.getRect(talkIn(screen));
    expect(
      box.bottom - replied.bottom,
      clearlyWiderThan(replied.top - patch.bottom),
    );
  });
}
