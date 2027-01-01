import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/model/thread.dart' show YourImage;
import 'package:ruddr_flutter/src/shell/composer_images.dart';
import 'package:ruddr_flutter/src/shell/decision_field.dart';
import 'package:ruddr_flutter/src/shell/decision_text.dart';
import 'package:ruddr_flutter/src/shell/decision_view.dart';
import 'package:ruddr_flutter/src/shell/page_card.dart';
import 'package:ruddr_flutter/src/shell/screen_view.dart';
import 'package:ruddr_flutter/src/theme/form_factor.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/theme/theme.dart';
import 'package:ruddr_flutter/src/widgets/among_words.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';
import 'package:ruddr_flutter/src/widgets/chips.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';
import 'package:ruddr_flutter/src/widgets/whole_line.dart';

import '../support/images.dart';
import '../support/large_text.dart';
import '../support/phone.dart';

// The pieces the phone's screens are made of, at larger text (A496): each
// as tall as its words need, two buttons at a foot under each other where
// they don't fit side by side, and what stands among words as many times
// larger as the words are, once. On the desktop, each as it is drawn.

/// Draws [piece] on a narrow phone, or on the desktop, its text at [scale].
Future<void> draw(
  WidgetTester tester,
  Widget piece, {
  required double scale,
  FormFactor on = FormFactor.phone,
}) async {
  setWindowSize(tester, switch (on) {
    FormFactor.phone => const Size(360, 800),
    FormFactor.desktop => const Size(1280, 800),
  });
  setTextScale(tester, scale);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: FormFactorScope(
        formFactor: on,
        child: Scaffold(
          body: Padding(padding: const EdgeInsets.all(20), child: piece),
        ),
      ),
    ),
  );
}

/// Where the words [text] are drawn, their lines whole, whatever the box
/// around them gives them.
Rect wordsAt(WidgetTester tester, String text) {
  final words = tester.renderObject<RenderParagraph>(
    find.descendant(of: find.text(text), matching: find.byType(RichText)),
  );
  final box = tester.getRect(find.text(text));
  final tall = words.textSize.height;
  return Rect.fromLTWH(box.left, box.center.dy - tall / 2, box.width, tall);
}

/// The ground the control named [label] draws around its words.
Rect groundOf(WidgetTester tester, String label) => tester.getRect(
  find
      .ancestor(of: find.text(label), matching: find.byType(DecoratedBox))
      .first,
);

/// Whether [inner] stands within [outer].
bool within(Rect inner, Rect outer) =>
    outer.top <= inner.top &&
    outer.bottom >= inner.bottom &&
    outer.left <= inner.left &&
    outer.right >= inner.right;

/// Two buttons at a foot.
final foot = FootButtons(
  children: [
    Button(label: 'Cancel', tall: true, onPressed: () {}),
    Button(label: 'Start the reviewers', tall: true, onPressed: () {}),
  ],
);

void main() {
  testWidgets("Given a small button on the phone, its text at 200 %, "
      'when it shows, '
      'then its words stand whole on its ground.', (tester) async {
    await draw(
      tester,
      Align(
        child: Button(label: 'Post review', small: true, onPressed: () {}),
      ),
      scale: largestText,
    );

    expect(
      within(wordsAt(tester, 'Post review'), groundOf(tester, 'Post review')),
      isTrue,
    );
  });

  testWidgets("Given a small button on the desktop, its text at 100 %, "
      'when its text grows to 200 %, '
      'then it stands as tall as it was.', (tester) async {
    final button = Align(
      child: Button(label: 'Post review', small: true, onPressed: () {}),
    );
    await draw(tester, button, scale: 1, on: FormFactor.desktop);
    final before = tester.getSize(find.byType(Button));

    await draw(tester, button, scale: largestText, on: FormFactor.desktop);

    expect(tester.getSize(find.byType(Button)).height, before.height);
  });

  testWidgets("Given tabs on the phone, their text at 200 %, "
      'when they show, '
      "then a tab's words stand whole on its ground.", (tester) async {
    await draw(
      tester,
      Align(
        child: Tabs<String>(
          values: const ['Open', 'Settled'],
          chosen: 'Open',
          labelOf: (value) => value,
          onChosen: (_) {},
        ),
      ),
      scale: largestText,
    );

    expect(within(wordsAt(tester, 'Open'), groundOf(tester, 'Open')), isTrue);
  });

  testWidgets('Given three tabs on the phone that one row holds at 100 %, '
      'when they show at 200 %, too wide for it, '
      'then the last stands on a row of its own, whole in their well.', (
    tester,
  ) async {
    await draw(
      tester,
      Align(
        child: Tabs<String>(
          values: const ['Comment', 'Approve', 'Request changes'],
          chosen: 'Comment',
          labelOf: (value) => value,
          onChosen: (_) {},
        ),
      ),
      scale: largestText,
    );
    final first = wordsAt(tester, 'Comment');
    final last = wordsAt(tester, 'Request changes');

    expect(last.top, greaterThan(first.bottom));
    expect(within(last, tester.getRect(find.byType(Tabs<String>))), isTrue);
  });

  group("Given a bar's line on the phone, as wide as its place at 100 %,", () {
    const says = '4 running in 3 repositories';

    /// Draws the line at [scale] in a place as wide as it is at 100 %.
    Future<void> drawInPlace(WidgetTester tester, double scale) async {
      const line = Text(
        says,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
      );
      await draw(tester, const Align(child: line), scale: 1);
      final place = tester.getSize(find.text(says)).width;
      await draw(
        tester,
        Align(
          child: SizedBox(
            width: place,
            child: const WholeLine(child: line),
          ),
        ),
        scale: scale,
      );
    }

    bool isCut(WidgetTester tester) => tester
        .renderObject<RenderParagraph>(find.byType(RichText))
        .didExceedMaxLines;

    testWidgets('when its text grows to 130 %, '
        'then it says all its words, within its place.', (tester) async {
      await drawInPlace(tester, largestBefore14);

      expect(isCut(tester), isFalse);
      expect(
        within(
          tester.getRect(find.text(says)),
          tester.getRect(find.byType(WholeLine)),
        ),
        isTrue,
      );
    });

    testWidgets('when its text grows to 200 %, '
        'then it ends in …, as large as its text is set to.', (tester) async {
      await drawInPlace(tester, largestText);

      expect(isCut(tester), isTrue);
    });
  });

  testWidgets("Given Ctrl+C's question on the phone, over the agent's screen, "
      'when it shows at 130 %, too wide for one line, '
      'then it says all its words, beside its buttons.', (tester) async {
    const asks = 'Send Ctrl+C to the agent?';

    await draw(tester, AskCtrlCBox(onAnswer: (_) {}), scale: 1.3);

    final words = tester.renderObject<RenderParagraph>(
      find.descendant(of: find.text(asks), matching: find.byType(RichText)),
    );
    expect(words.didExceedMaxLines, isFalse);
    expect(
      within(
        tester.getRect(find.text(asks)),
        tester.getRect(find.byType(AskCtrlCBox)),
      ),
      isTrue,
    );
    expect(
      tester.getRect(find.text(asks)).right,
      lessThan(groundOf(tester, 'Send').left),
    );
  });

  testWidgets("Given Ctrl+C's question on the phone, over the agent's screen, "
      'when it shows at 200 %, its buttons leaving it less than two lines, '
      'then it says all its words, over its buttons.', (tester) async {
    await draw(tester, AskCtrlCBox(onAnswer: (_) {}), scale: largestText);

    expect(
      (
        told: unreadable(tester).join('; '),
        over:
            tester.getRect(find.text('Send Ctrl+C to the agent?')).bottom <
            groundOf(tester, 'Send').top,
      ),
      (told: '', over: true),
    );
  });

  testWidgets("Given a note's pin on the phone, its text at 200 %, "
      'when it shows, '
      'then its words stand whole in it.', (tester) async {
    await draw(
      tester,
      const Align(child: PinChip(label: 'Option A', pinned: true)),
      scale: largestText,
    );

    expect(unreadable(tester), isEmpty);
  });

  testWidgets(
    'Given a picture waiting in a message on the phone, its text at 200 %, '
    'when its chip shows, '
    'then its number stands whole in it.',
    (tester) async {
      await draw(
        tester,
        Align(
          child: ImageChip(
            image: YourImage(name: 'today.png', bytes: gifDot),
            number: 1,
            onDrop: () {},
          ),
        ),
        scale: largestText,
      );

      expect(unreadable(tester), isEmpty);
    },
  );

  testWidgets("Given a question on a page's card on the phone, at 200 %, "
      'when it shows with its three options, '
      "then its words and its options' letters stand whole.", (tester) async {
    await draw(
      tester,
      const PageCardQuestion(
        code: 'P9',
        text: 'Which corner?',
        letters: ['A', 'B', 'C'],
      ),
      scale: largestText,
    );

    expect(unreadable(tester), isEmpty);
  });

  testWidgets("Given a decision's table on the phone, its text at 200 %, "
      'when it shows, '
      "then each cell's words stand whole in it.", (tester) async {
    await draw(
      tester,
      const DecisionTable(
        TablePart(
          head: ['', 'Today'],
          rows: [
            ['In use', '53 GB'],
          ],
        ),
      ),
      scale: largestText,
    );

    expect(unreadable(tester), isEmpty);
  });

  testWidgets(
    'Given an option the agent recommends on the phone, its text at 200 %, '
    'when RECOMMENDED shows on a line narrower than the word, '
    'then it stands whole on it.',
    (tester) async {
      const line = 100.0;

      await draw(
        tester,
        const Align(
          child: SizedBox(width: line, child: Recommended()),
        ),
        scale: largestText,
      );

      expect(
        (
          told: unreadable(tester).join('; '),
          within: within(
            tester.getRect(find.text('RECOMMENDED')),
            tester.getRect(find.byType(Recommended)),
          ),
        ),
        (told: '', within: true),
      );
    },
  );

  testWidgets('Given a menu over words picked on the phone, in no sheet, '
      'when it shows at 200 %, '
      "then its item's words stand whole.", (tester) async {
    await draw(
      tester,
      Align(
        child: MenuItem(label: 'Copy', onTap: () {}),
      ),
      scale: largestText,
    );

    expect(unreadable(tester), isEmpty);
  });

  testWidgets("Given a command's mark on the phone at 100 %, "
      'when its text grows to 200 %, '
      "then the mark stays as large, as the icons it stands among do.", (
    tester,
  ) async {
    final mark = Builder(
      builder: (context) => Align(
        child: CodeMark(CodeMark.command, color: Palette.of(context).ink2),
      ),
    );
    await draw(tester, mark, scale: 1);
    final before = tester.getSize(find.text(CodeMark.command));

    await draw(tester, mark, scale: largestText);

    expect(tester.getSize(find.text(CodeMark.command)), before);
  });

  testWidgets("Given two buttons at a sheet's foot on the phone, "
      'when they show at 100 %, '
      'then they stand side by side, in their order.', (tester) async {
    await draw(tester, foot, scale: 1);
    final cancel = tester.getRect(find.widgetWithText(Button, 'Cancel'));
    final start = tester.getRect(
      find.widgetWithText(Button, 'Start the reviewers'),
    );

    expect(cancel.top, start.top);
    expect(cancel.right, lessThan(start.left));
  });

  testWidgets("Given two buttons at a sheet's foot on the phone, "
      'when they show at 200 %, too wide for one line, '
      'then the second stands under the first, whole.', (tester) async {
    await draw(tester, foot, scale: largestText);
    final cancel = tester.getRect(find.widgetWithText(Button, 'Cancel'));
    final start = tester.getRect(
      find.widgetWithText(Button, 'Start the reviewers'),
    );

    expect(cancel.bottom, lessThan(start.top));
    expect(within(start, tester.getRect(find.byType(FootButtons))), isTrue);
  });

  testWidgets('Given a chip among the words of a line at 100 %, '
      "when the line's text grows to 200 %, "
      'then the chip stands twice as large, as its words do.', (tester) async {
    final line = Text.rich(
      TextSpan(
        text: 'Ask ',
        children: [
          AmongWords(
            alignment: PlaceholderAlignment.middle,
            child: const Padding(
              padding: EdgeInsets.all(4),
              child: Text('Harbor', key: ValueKey('chip')),
            ),
          ),
        ],
      ),
    );
    await draw(tester, line, scale: 1);
    final before = tester.getRect(find.byKey(const ValueKey('chip')));

    await draw(tester, line, scale: largestText);
    final after = tester.getRect(find.byKey(const ValueKey('chip')));

    expect(after.height, moreOrLessEquals(before.height * largestText));
  });
}
