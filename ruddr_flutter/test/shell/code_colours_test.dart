import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/code_grammar.dart' show CodeGrammar;
import 'package:ruddr_flutter/src/model/highlight.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/theme/highlight.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/theme/motion.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/system.dart' show setSystemBrightness;
import 'formatted_bubble_test.dart' show answer, searchWith, styleOf;
import 'review_language_test.dart' show line12, openPicker, paletteOf, watchAt;

// One way the app colours a code block (A272; review.md, *Round 5*, *The
// code*): a hover's code, its signature and its examples, takes the grammar
// of the file it's on, and a message's code block that of the language its
// fence names, as a review's and Files' code are coloured.

/// The colour [word], its first, is drawn in, in the hover's words.
Color? hoverColourOf(WidgetTester tester, String word) => colourOf(
  tester,
  find.descendant(
    of: theHover,
    matching: find.byWidgetPredicate(
      (widget) =>
          widget is RichText && widget.text.toPlainText().contains(word),
    ),
  ),
  word,
);

/// The picker's review given the window, its language saying [said] of
/// watch on line 12, and the pointer resting there until it shows; the
/// mouse, which the test takes away.
Future<TestGesture> showWatchSaying(WidgetTester tester, String said) async {
  await openPicker(
    tester,
    ReviewPage.backend(
      review: ReviewPage.reviewOf().withCode(
        ReviewPage.picker,
        ReviewPage.pickerCode,
      ),
      hovers: {watchAt: said},
    ),
  );
  final mouse = await restOnWord(tester, line12, 'watch');
  await tester.pump(Motion.hoverDelay);
  await letPageSettle(tester);
  return mouse;
}

/// The theme's colour of [kind] where the open chat's thread is drawn.
Color? threadColourOf(WidgetTester tester, CodeKind kind) =>
    codeColorOf(kind, Palette.of(tester.element(find.byType(ThreadView))));

/// Four hundred lines of Dart, each a class named [name] and its number,
/// extending StatelessWidget: longer than the grammars read on the
/// window's thread ([CodeGrammar.readsNow]). Each test takes a [name] of
/// its own: the grammars' thread reads a text once while it's asked for,
/// for the test that asked first, whose frames end with it.
String fourHundredClasses(String name) => [
  for (var n = 1; n <= 400; n++) 'class $name$n extends StatelessWidget {}',
].join('\n');

/// Starts the app with Search's thread ending in an answer of [code], in a
/// block fenced as Dart, the grammars' own thread started first.
Future<void> startWithAnswerOf(WidgetTester tester, String code) async {
  // The grammars' own thread started outside the test's clock, as the
  // app's is long before a message comes: one started under it answers
  // only as the test's frames go by.
  await codeThreadAnswered(tester);
  await pumpApp(
    tester,
    backend: searchWith([
      answer('Keep the pickers in one place:\n\n```dart\n$code\n```'),
    ]),
  );
}

void main() {
  testWidgets(
    "Given the picker's review given the window, its language saying watch's signature in a code block fenced as Dart, "
    'when the pointer rests on watch on line 12 for the app’s hover delay, '
    'then the hover draws ProviderListenable in the types’ colour.',
    (tester) async {
      final mouse = await showWatchSaying(
        tester,
        '```dart\nT watch<T>(ProviderListenable<T> provider)\n```\n\n'
        'Returns the value of a provider.',
      );
      final colour = hoverColourOf(tester, 'ProviderListenable');
      await mouse.removePointer();

      expect(colour, codeColorOf(CodeKind.type, paletteOf(tester)));
    },
  );

  testWidgets(
    "Given the picker's review given the window, its language saying an example of watch in a code block fenced with no language, "
    'when the pointer rests on watch on line 12 for the app’s hover delay, '
    'then the hover draws the example’s final in the keywords’ colour, as Dart’s grammar reads the picker.',
    (tester) async {
      final mouse = await showWatchSaying(
        tester,
        'Returns the value of a provider:\n\n'
        '```\nfinal model = ref.watch(modelProvider);\n```',
      );
      final colour = hoverColourOf(tester, 'final');
      await mouse.removePointer();

      expect(colour, codeColorOf(CodeKind.keyword, paletteOf(tester)));
    },
  );

  testWidgets(
    "Given an answer with a code block fenced as Dart ending Search's thread, "
    'when the chat opens, '
    'then the block draws StatelessWidget in the types’ colour.',
    (tester) async {
      await pumpApp(
        tester,
        backend: searchWith([
          answer(
            'Keep the picker in one place:\n'
            '\n'
            '```dart\n'
            'class ModelPicker extends StatelessWidget {}\n'
            '```',
          ),
        ]),
      );

      await showChat(tester, ChatState.search.id);

      expect(
        styleOf(tester, 'StatelessWidget').color,
        threadColourOf(tester, CodeKind.type),
      );
    },
  );

  testWidgets(
    "Given an answer with a code block fenced with no language ending Search's thread, "
    'when the chat opens, '
    'then the block draws class in code’s own colour, not the keywords’.',
    (tester) async {
      await pumpApp(
        tester,
        backend: searchWith([
          answer(
            'Keep the picker in one place:\n'
            '\n'
            '```\n'
            'class ModelPicker extends StatelessWidget {}\n'
            '```',
          ),
        ]),
      );

      await showChat(tester, ChatState.search.id);

      expect(
        styleOf(tester, 'class').color,
        isNot(threadColourOf(tester, CodeKind.keyword)),
      );
    },
  );

  group(
    "Given an answer with a code block fenced as Dart, four hundred lines too long to read on the window's thread, ending Search's thread,",
    () {
      testWidgets(
        "when the chat opens, before the grammars' thread answers, "
        'then the block draws StatelessWidget in code’s own colour, not the types’.',
        (tester) async {
          await startWithAnswerOf(tester, fourHundredClasses('ChatPicker'));

          await showChat(tester, ChatState.search.id);

          expect(
            styleOf(tester, 'StatelessWidget').color,
            isNot(threadColourOf(tester, CodeKind.type)),
          );
        },
      );

      testWidgets("when the chat opens and the grammars' thread answers, "
          'then the block draws StatelessWidget in the types’ colour.', (
        tester,
      ) async {
        await startWithAnswerOf(tester, fourHundredClasses('ModelPicker'));

        await showChat(tester, ChatState.search.id);
        await codeThreadAnswered(tester);
        await letPageSettle(tester);

        expect(
          styleOf(tester, 'StatelessWidget').color,
          threadColourOf(tester, CodeKind.type),
        );
      });

      testWidgets(
        'its colours drawn, then another text read, the grammars keeping neither, '
        'when the theme turns dark, '
        'then the block draws StatelessWidget in the dark types’ colour.',
        (tester) async {
          setSystemBrightness(tester, Brightness.light);
          await startWithAnswerOf(tester, fourHundredClasses('PagePicker'));
          await showChat(tester, ChatState.search.id);
          await codeThreadAnswered(tester);
          await letPageSettle(tester);
          roomForColours(1);
          CodeGrammar.shared.read('// Another file.', 'dart');

          setSystemBrightness(tester, Brightness.dark);
          await letPageSettle(tester);

          expect(
            styleOf(tester, 'StatelessWidget').color,
            threadColourOf(tester, CodeKind.type),
          );
        },
      );
    },
  );

  testWidgets(
    "Given the picker's review given the window, its colours drawn, then another text read, the grammars keeping neither, "
    'when the theme turns dark, '
    'then line 12 draws watch in the dark methods’ colour (A729).',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openPicker(tester, ReviewPage.backend());
      roomForColours(1);
      CodeGrammar.shared.read('// Another file.', 'dart');

      setSystemBrightness(tester, Brightness.dark);
      await letPageSettle(tester);

      expect(
        colourOf(tester, codeTextOf(line12), 'watch'),
        codeColorOf(CodeKind.method, paletteOf(tester)),
      );
    },
  );
}
