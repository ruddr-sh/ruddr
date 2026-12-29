import 'dart:math' as math;

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/decision_card.dart';
import 'package:ruddr_flutter/src/shell/page_card.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';

import '../support/app.dart';
import '../support/captures.dart' show setDesktopDrawingSize;
import '../support/chat_find.dart';
import '../support/decision_fixtures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';

// What a chat's Find lights in its thread (A550; design page 129's `mark`):
// your words, wherever a message draws them, its text, a table, code or a
// link, case and accents aside, each word of several where they stand
// together; and the names of its decisions, its pages and its threads.

/// Search with one message of its agent, [text].
FakeBackend sayingAlone(String text) => FakeBackend(
  chats: ChatState.atRest,
  threads: {
    ChatState.search.id: [
      AgentMessage(id: 'm1', at: DateTime(2026, 11, 6, 14), text: text),
    ],
  },
  clock: drawingClock(),
);

/// Opens [chat], Search unless given, on [backend], and types [words] in its
/// Find.
Future<void> lookFor(
  WidgetTester tester,
  FakeBackend backend,
  String words, {
  ChatId? chat,
}) async {
  setDesktopDrawingSize(tester);
  await pumpApp(tester, backend: backend);
  await readDecisions(tester);
  await showChat(tester, chat ?? ChatState.search.id);
  await settle(tester);
  await openChatFind(tester);
  await lookInChat(tester, words);
  await settle(tester);
}

/// How opaque the soft ground of what's lit in the open chat's thread is
/// drawn; 0 while it draws none.
double groundDrawn(WidgetTester tester) {
  final soft = Palette.of(tester.element(find.byType(ThreadView))).accentSoft;
  var drawn = 0.0;
  final reads = paints
    ..everything((method, arguments) {
      if (method == #drawRRect) {
        final color = (arguments[1] as Paint).color;
        if (color.toARGB32() & 0xffffff == soft.toARGB32() & 0xffffff) {
          drawn = math.max(drawn, color.a);
        }
      }
      return true;
    });
  (reads as Matcher).matches(tester.renderObject(find.byType(ThreadView)), {});
  return drawn;
}

/// What's lit in the open chat's thread.
List<String> lit(WidgetTester tester) => litIn(tester, find.byType(ThreadView));

void main() {
  testWidgets(
    'Given a message that says Context, a cóntext and contexts, '
    'when Find looks for context, '
    'then each is lit where it stands, contexts by its first seven letters.',
    (tester) async {
      final backend = sayingAlone('Context: a cóntext, of all the contexts.');

      await lookFor(tester, backend, 'context');

      expect(lit(tester), ['Context', 'cóntext', 'context']);
    },
  );

  testWidgets(
    'Given a message with a table whose cell says the context is full, '
    'when Find looks for context, '
    'then it is lit in the cell.',
    (tester) async {
      final backend = sayingAlone(
        '| Model | Says |\n| --- | --- |\n| Opus | The context is full |',
      );

      await lookFor(tester, backend, 'context');

      expect(lit(tester), ['context']);
    },
  );

  testWidgets('Given a message with a block of code that reads context.size, '
      'when Find looks for context, '
      'then it is lit in the code.', (tester) async {
    final backend = sayingAlone(
      '```dart\nfinal full = context.size > 80;\n```',
    );

    await lookFor(tester, backend, 'context');

    expect(lit(tester), ['context']);
  });

  testWidgets('Given a message with a link that reads the context page, '
      'when Find looks for context, '
      'then it is lit in the link.', (tester) async {
    final backend = sayingAlone(
      'As [the context page](https://example.com/ring) says.',
    );

    await lookFor(tester, backend, 'context');

    expect(lit(tester), ['context']);
  });

  testWidgets('Given a message that says the ring of the context, '
      'when Find looks for context ring, '
      'then both words are lit.', (tester) async {
    final backend = sayingAlone('The ring of the context goes gold.');

    await lookFor(tester, backend, 'context ring');

    expect(lit(tester), ['ring', 'context']);
  });

  testWidgets(
    'Given a message that says the context goes gold, its chat at rest, '
    'when context is typed in Find, '
    'then midway its ground is fainter than once it rests.',
    (tester) async {
      final backend = sayingAlone('The context goes gold.');
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);
      await settle(tester);
      await openChatFind(tester);

      await tester.enterText(chatFindWords, 'context');
      await tester.pump();
      await tester.pump(midMotion);
      final midway = groundDrawn(tester);
      await settle(tester);

      expect(midway, allOf(greaterThan(0), lessThan(groundDrawn(tester))));
    },
  );

  testWidgets(
    "Given Design pages' chat with the card of P8, which asks where a window goes, "
    'when Find looks for window, '
    'then it is lit in the question the card asks, and not in its head.',
    (tester) async {
      final backend = DecisionsPage.backend(
        threads: {
          DecisionsPage.designPages.id: [
            DecisionCard(
              id: 'card',
              at: DateTime(2026, 11, 6, 14),
              decision: DecisionsPage.p8.id,
            ),
          ],
        },
      );

      await lookFor(
        tester,
        backend,
        'window',
        chat: DecisionsPage.designPages.id,
      );

      expect(litIn(tester, find.byType(DecisionCardView)), ['window']);
    },
  );

  testWidgets(
    "Given Design pages' chat with the card of its page on decisions, "
    'when Find looks for decisions, '
    "then it is lit in the page's topic and its file.",
    (tester) async {
      final backend = PagesPage.backend();

      await lookFor(tester, backend, 'decisions', chat: PagesPage.chat.id);

      expect(litIn(tester, find.byType(PageCardView)), [
        'Decisions',
        'decisions',
      ]);
    },
  );
}
