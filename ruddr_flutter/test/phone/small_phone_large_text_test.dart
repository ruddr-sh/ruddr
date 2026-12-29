import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/phone/bring_in_screen.dart';
import 'package:ruddr_flutter/src/phone/chat_screen.dart';
import 'package:ruddr_flutter/src/phone/decision_history_screen.dart';
import 'package:ruddr_flutter/src/phone/emergency_screen.dart';
import 'package:ruddr_flutter/src/phone/issue_screen.dart';
import 'package:ruddr_flutter/src/phone/page_screen.dart';
import 'package:ruddr_flutter/src/phone/pair_with_pc.dart';
import 'package:ruddr_flutter/src/phone/roles_screen.dart';
import 'package:ruddr_flutter/src/shell/chat_threads.dart' show ThreadWhole;
import 'package:ruddr_flutter/src/shell/composer.dart'
    show Composer, SendButton;
import 'package:ruddr_flutter/src/shell/find_field.dart' show FindField;
import 'package:ruddr_flutter/src/widgets/follows_foot.dart' show FollowsFoot;

import '../support/boxes_on_phone.dart' show openThreadScreen;
import '../support/bring_in.dart' show foundRowOf, inFoundRow;
import '../support/large_text.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/phone_reader.dart' show phoneReaderScreens;
import '../support/semantics.dart' show readsSemantics;
import '../support/templates.dart' show buttonSaying, iconButtonSaying;
import 'emergency_test.dart' show narrowLine;
import 'sideways_test.dart' show setKeyboard;

// A small phone, 320 × 568, with its text at 200 %, the phone's most (A649):
// what a row names is read, its button in reach, and a box you write in leaves
// what you answer in sight.

const _small = Size(320, 568);

/// Opens [screen] as the screen reader's list has it, on the drawing's phone.
Future<void> _open(WidgetTester tester, Type screen) =>
    phoneReaderScreens.firstWhere((each) => each.type == screen).open(tester);

/// Draws the phone [size], its text at [text] of its size, over a keyboard
/// [keyboard] px tall.
Future<void> _draw(
  WidgetTester tester,
  Size size, {
  required double text,
  double keyboard = 0,
}) async {
  setWindowSize(tester, size);
  setTextScale(tester, text);
  setKeyboard(tester, keyboard);
  await tester.pump();
  await settle(tester);
}

/// The paragraph that holds [words].
RenderParagraph _paragraphWith(WidgetTester tester, String words) =>
    tester.renderObject(find.textContaining(words, findRichText: true).first);

/// How tall [words] stand on the screen, in the paragraph that holds them.
double _heightOf(WidgetTester tester, String words) {
  final paragraph = _paragraphWith(tester, words);
  final at = paragraph.text.toPlainText().indexOf(words);
  final box = paragraph
      .getBoxesForSelection(
        TextSelection(baseOffset: at, extentOffset: at + words.length),
      )
      .first
      .toRect();
  return MatrixUtils.transformRect(paragraph.getTransformTo(null), box).height;
}

/// Where the last line of the words [last] stands.
Rect _lastLineOf(WidgetTester tester, String last) {
  final paragraph = _paragraphWith(tester, last);
  final boxes = paragraph.getBoxesForSelection(
    TextSelection(
      baseOffset: 0,
      extentOffset: paragraph.text.toPlainText().length,
    ),
  );
  return MatrixUtils.transformRect(
    paragraph.getTransformTo(null),
    boxes.last.toRect(),
  );
}

void main() {
  readsSemantics();

  group('Given Bring in open on the phone, its agents found,', () {
    Finder bringIn(String name) => find.descendant(
      of: foundRowOf(name),
      matching: buttonSaying('Bring in'),
    );

    testWidgets('when the phone is small and its text at 200 %, '
        "then an agent's Bring in stands under its name, which stands whole.", (
      tester,
    ) async {
      await _open(tester, BringInScreen);

      await _draw(tester, _small, text: 2);

      const agent = 'Why the pool test flakes';
      final name = tester.getRect(inFoundRow(agent, find.text(agent)));
      final button = tester.getRect(bringIn(agent));
      expect(button.top, greaterThan(name.bottom));
      expect(button.left, name.left);
      expect(button.right, lessThan(tester.getRect(foundRowOf(agent)).right));
      expect(_paragraphWith(tester, agent).didExceedMaxLines, isFalse);
      expect(unreadable(tester), isEmpty);
    });

    testWidgets('when its text is at 100 %, '
        "then an agent's Bring in stands at its row's end, beside its name.", (
      tester,
    ) async {
      await _open(tester, BringInScreen);

      await _draw(tester, phoneDrawing, text: 1);

      final name = tester.getRect(
        inFoundRow('Design pages', find.text('Design pages')),
      );
      final button = tester.getRect(bringIn('Design pages'));
      expect(button.left, greaterThan(name.right));
      expect(button.top, lessThan(name.bottom));
    });
  });

  testWidgets(
    "Given kestrel's issue #6150 open on the phone, "
    'when its text is at 200 %, '
    'then its number stands as tall as the words beside it, within a fifth.',
    (tester) async {
      await _open(tester, IssueScreen);

      await _draw(tester, _small, text: 2);

      final words = _heightOf(tester, 'opened it on');
      expect(_heightOf(tester, '#6150'), closeTo(words, words / 5));
    },
  );

  group("Given a chat's Pages open on the phone,", () {
    testWidgets('when the phone is small and its text at 200 %, '
        'then its title stands whole, its Find beside it as its glass.', (
      tester,
    ) async {
      await _open(tester, PagesScreen);

      await _draw(tester, _small, text: 2);

      expect(_paragraphWith(tester, 'Pages').didExceedMaxLines, isFalse);
      expect(iconButtonSaying('Find').hitTestable(), findsOneWidget);
      expect(find.byType(FindField).hitTestable(), findsNothing);
    });

    testWidgets(
      'when the phone is small, its text at 200 %, and its glass is pressed, '
      'then its Find takes the bar, the cursor in it.',
      (tester) async {
        await _open(tester, PagesScreen);
        await _draw(tester, _small, text: 2);

        await tester.tap(iconButtonSaying('Find'));
        await settle(tester);

        final field = find.descendant(
          of: find.byType(FindField),
          matching: find.byType(EditableText),
        );
        expect(field.hitTestable(), findsOneWidget);
        expect(
          tester.state<EditableTextState>(field).widget.focusNode.hasFocus,
          isTrue,
        );
        expect(iconButtonSaying('Find').hitTestable(), findsNothing);
      },
    );

    testWidgets('when its text is at 100 %, '
        'then its Find stands as its field beside its title.', (tester) async {
      await _open(tester, PagesScreen);

      await _draw(tester, phoneDrawing, text: 1);

      expect(find.byType(FindField).hitTestable(), findsOneWidget);
      expect(iconButtonSaying('Find').hitTestable(), findsNothing);
    });
  });

  testWidgets(
    'Given Roles and teams open on the phone, '
    'when the phone is small and its text at 200 %, '
    "then coordinator's row says its name whole and alone, and navigator's its name whole, what it runs on ending in ….",
    (tester) async {
      await _open(tester, RolesScreen);

      await _draw(tester, _small, text: 2);

      expect(_paragraphWith(tester, 'coordinator').didExceedMaxLines, isFalse);
      expect(find.text('Opus · max'), findsNothing);
      expect(_paragraphWith(tester, 'navigator').didExceedMaxLines, isFalse);
      expect(_paragraphWith(tester, 'terra · ').didExceedMaxLines, isTrue);
      expect(
        _paragraphWith(tester, 'Roles and teams').didExceedMaxLines,
        isFalse,
      );
      expect(unreadable(tester), isEmpty);
    },
  );

  group("Given a decision's History open on the phone, its v3 first,", () {
    testWidgets('when the phone is small and its text at 200 %, '
        'then v3 stands over what happened, no word of it broken.', (
      tester,
    ) async {
      await _open(tester, DecisionHistoryScreen);

      await _draw(tester, _small, text: 2);

      final version = tester.getRect(find.text('v3'));
      final happened = tester.getRect(find.text('Block B rewritten'));
      expect(happened.top, greaterThanOrEqualTo(version.bottom));
      expect(happened.left, version.left);
      expect(unreadable(tester), isEmpty);
    });

    testWidgets('when the phone is small and its text at 100 %, '
        'then v3 stands before what happened, on its line.', (tester) async {
      await _open(tester, DecisionHistoryScreen);

      await _draw(tester, _small, text: 1);

      final version = tester.getRect(find.text('v3'));
      final happened = tester.getRect(find.text('Block B rewritten'));
      expect(happened.left, greaterThan(version.right));
      expect(happened.top, lessThan(version.bottom));
    });
  });

  group("Given Design pages' chat on a small phone, its text at 200 %,", () {
    Future<void> open(WidgetTester tester) async {
      await _open(tester, ChatScreen);
      await _draw(tester, _small, text: 2);
    }

    Finder box() => find.descendant(
      of: find.byType(Composer),
      matching: find.byType(EditableText),
    );

    testWidgets(
      'when you press its box and a keyboard 250 px tall comes up, '
      "then the answer's last line stands whole over the box, and Send over the keyboard.",
      (tester) async {
        await open(tester);

        await tester.showKeyboard(box());
        await _draw(tester, _small, text: 2, keyboard: 250);

        final last = _lastLineOf(tester, 'On it: page 11');
        expect(last.top, greaterThanOrEqualTo(0));
        expect(
          last.bottom,
          lessThanOrEqualTo(tester.getRect(find.byType(Composer)).top),
        );
        final send = find.descendant(
          of: find.byType(Composer),
          matching: find.byType(SendButton),
        );
        expect(
          tester.getRect(send).bottom,
          lessThanOrEqualTo(_small.height - 250),
        );
      },
    );

    testWidgets('when you write six lines over a keyboard 250 px tall, '
        "then the answer's last line still stands whole over the box.", (
      tester,
    ) async {
      await open(tester);
      await tester.showKeyboard(box());
      await _draw(tester, _small, text: 2, keyboard: 250);

      await tester.enterText(box(), 'One\nTwo\nThree\nFour\nFive\nSix');
      await settle(tester);

      final last = _lastLineOf(tester, 'On it: page 11');
      expect(last.top, greaterThanOrEqualTo(0));
      expect(
        last.bottom,
        lessThanOrEqualTo(tester.getRect(find.byType(Composer)).top),
      );
    });

    testWidgets('when the keyboard it came up for goes, '
        'then its head stands where it did.', (tester) async {
      await open(tester);
      final name = find.text('Design pages').hitTestable();
      final before = tester.getRect(name);
      await tester.showKeyboard(box());
      await _draw(tester, _small, text: 2, keyboard: 250);

      await _draw(tester, _small, text: 2);

      expect(tester.getRect(name), before);
    });
  });

  testWidgets(
    "Given a thread on its own screen on a small phone, its text at 200 %, read down to its agent's answer, its last, "
    'when you write a word in its box over a keyboard 250 px tall, '
    "then the answer's last line stands whole over the box, and Send over the keyboard.",
    (tester) async {
      final (:field, :beside) = await openThreadScreen(tester);
      await _draw(tester, _small, text: 2);
      final read = find.descendant(
        of: find.byType(ThreadWhole),
        matching: find.byType(FollowsFoot),
      );
      await tester.drag(read, const Offset(0, -5000));
      await settle(tester);

      await tester.showKeyboard(field);
      await _draw(tester, _small, text: 2, keyboard: 250);
      await tester.enterText(field, 'Yes');
      await settle(tester);

      final last = _lastLineOf(tester, 'The same: 212k beside Send');
      expect(last.top, greaterThanOrEqualTo(0));
      expect(last.bottom, lessThanOrEqualTo(tester.getRect(field).top));
      expect(
        tester.getRect(beside['Send']!).bottom,
        lessThanOrEqualTo(_small.height - 250),
      );
    },
  );

  group("Given Retry fix's screen open on the phone, its terminal narrow,", () {
    testWidgets(
      'when the phone is small, its text at 200 %, and a keyboard 250 px tall leaves the terminal one line, '
      'then the narrow line stands aside.',
      (tester) async {
        await _open(tester, EmergencyScreen);

        await _draw(tester, _small, text: 2, keyboard: 250);

        expect(narrowLine, findsNothing);
      },
    );

    testWidgets(
      'when the phone is small, its text at 200 %, and a keyboard 250 px tall comes up over it, '
      'then the narrow line goes, nothing running over.',
      (tester) async {
        await _open(tester, EmergencyScreen);
        await _draw(tester, _small, text: 2);

        await _draw(tester, _small, text: 2, keyboard: 250);

        expect(tester.takeException(), isNull);
        expect(narrowLine, findsNothing);
      },
    );

    testWidgets(
      'when the phone is small and its text at 200 %, no keyboard up, '
      'then the narrow line stands at its top.',
      (tester) async {
        await _open(tester, EmergencyScreen);

        await _draw(tester, _small, text: 2);

        expect(narrowLine, findsOneWidget);
      },
    );
  });

  testWidgets('Given Scan the code open on the phone, '
      'when the phone is small and its text at 200 %, '
      'then its title is whole, on two lines, and nothing of it is cut.', (
    tester,
  ) async {
    await _open(tester, ScanScreen);

    await _draw(tester, _small, text: 2);

    final title = _paragraphWith(tester, 'Scan the code on your PC');
    expect(title.didExceedMaxLines, isFalse);
    expect(title.maxLines, 2);
    expect(unreadable(tester), isEmpty);
  });
}
