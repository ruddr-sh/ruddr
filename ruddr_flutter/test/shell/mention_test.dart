import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/theme/tokens.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import 'formatted_bubble_test.dart' show styleOf;

/// Your message at 14:30, its words [text].
YourMessage yours(String text) =>
    YourMessage(id: 'yours', at: DateTime(2026, 11, 6, 14, 30), text: text);

void main() {
  testWidgets(
    "Given Search's thread ending with your message naming its reviewer, "
    'when Search opens, '
    'then @reviewer is drawn semibold and the words around it are not.',
    (tester) async {
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: TeamState.atRest,
          threads: {
            TeamState.search.id: [
              yours('Ask @reviewer for a second pass on B with no history.'),
            ],
          },
        ),
      );

      await showChat(tester, TeamState.search.id);

      expect(
        [
          styleOf(tester, '@reviewer').fontWeight,
          styleOf(tester, 'for a second pass').fontWeight,
        ],
        [FontWeight.w600, FontWeight.w400],
      );
    },
  );

  testWidgets(
    "Given Search's thread ending with your message naming Retry fix's tester and a coordinator, "
    'when Search opens, '
    "then neither @ is drawn semibold, as Search's team names neither.",
    (tester) async {
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: TeamState.atRest,
          threads: {
            TeamState.search.id: [
              yours('Ask @tester and @coordinator for their logs.'),
            ],
          },
        ),
      );

      await showChat(tester, TeamState.search.id);

      expect(
        [
          styleOf(tester, '@tester').fontWeight,
          styleOf(tester, '@coordinator').fontWeight,
        ],
        [FontWeight.w400, FontWeight.w400],
      );
    },
  );

  testWidgets(
    "Given the reviewer's chat ending with your message naming its coordinator, its sibling implementer and itself, "
    "when the reviewer's chat opens, "
    'then @coordinator and @implementer are drawn semibold, and @reviewer, its own name, is not.',
    (tester) async {
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: TeamState.atRest,
          threads: {
            TeamState.reviewer.id: [
              yours('Tell @coordinator and @implementer what @reviewer found.'),
            ],
          },
        ),
      );

      await showChat(tester, TeamState.reviewer.id);

      expect(
        [
          styleOf(tester, '@coordinator').fontWeight,
          styleOf(tester, '@implementer').fontWeight,
          styleOf(tester, '@reviewer').fontWeight,
        ],
        [FontWeight.w600, FontWeight.w600, FontWeight.w400],
      );
    },
  );

  testWidgets(
    "Given Search's thread ending with your message naming its reviewer in a code span, "
    'when Search opens, '
    'then @reviewer is drawn as code, as you wrote it, and not semibold.',
    (tester) async {
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: TeamState.atRest,
          threads: {
            TeamState.search.id: [yours('Run it as `@reviewer`, its hc name.')],
          },
        ),
      );

      await showChat(tester, TeamState.search.id);

      final code = tester.widget<Text>(
        find.descendant(
          of: find.byType(ThreadView),
          matching: find.text('@reviewer'),
        ),
      );
      expect(code.style?.fontFamily, Fonts.code);
      expect(code.style?.fontWeight, isNot(FontWeight.w600));
    },
  );

  testWidgets(
    "Given Search's thread ending with its coordinator's reply naming its reviewer, "
    'when Search opens, '
    'then @reviewer stays as the agent wrote it, not semibold.',
    (tester) async {
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: TeamState.atRest,
          threads: {
            TeamState.search.id: [
              yours('Who looks at B next?'),
              AgentMessage(
                id: 'reply',
                at: DateTime(2026, 11, 6, 14, 31),
                messageId: 'reply',
                text: 'I asked @reviewer for a second pass on B.',
              ),
            ],
          },
        ),
      );

      await showChat(tester, TeamState.search.id);

      expect(styleOf(tester, '@reviewer').fontWeight, FontWeight.w400);
    },
  );

  testWidgets(
    "Given Search open on your message naming a reviewer while its team is its prototyper and its implementer, "
    'when its reviewer joins its team, '
    'then @reviewer is drawn semibold.',
    (tester) async {
      final backend = FakeBackend(
        chats: [
          for (final chat in TeamState.atRest)
            if (chat.id == TeamState.search.id)
              TeamState.teamOf(ChatState.search, [
                TeamState.prototyper,
                TeamState.implementer,
              ])
            else if (chat.id != TeamState.reviewer.id)
              chat,
        ],
        threads: {
          TeamState.search.id: [yours('Start a @reviewer for B.')],
        },
      );
      await pumpApp(tester, backend: backend);
      await showChat(tester, TeamState.search.id);

      backend.chats = [
        for (final chat in TeamState.atRest)
          if (chat.id == TeamState.search.id)
            TeamState.teamOf(ChatState.search, [
              TeamState.prototyper,
              TeamState.implementer,
              TeamState.reviewer,
            ])
          else
            chat,
      ];
      await deliver(tester);

      expect(styleOf(tester, '@reviewer').fontWeight, FontWeight.w600);
    },
  );
}
