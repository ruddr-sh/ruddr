import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:flutter/gestures.dart' show kDoubleTapTimeout;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/page_typing.dart' show PageTyping;
import 'package:ruddr_flutter/src/shell/page_field.dart';

import '../support/images.dart' show fakeClipboard;
import '../support/page_field.dart';
import '../support/page_typing.dart';
import '../support/read_page.dart' show berthsTo;

// What a finger and a keyboard on the screen do in the page you type in (docs.md,
// *You type into the page*; design page 151; A762), beside the mouse's and the keys'
// own in page_field_test.dart. A test's finger is a touch of Android's.

const _tide = 'High water comes late today.';
const _gauge = 'The gauge is read by hand.';

void main() {
  testWidgets('Given a page with the caret at its start, '
      'when a finger touches the letter before "late", '
      'then the caret stands there.', (tester) async {
    final typing = typingIn('¦$_tide');
    await showPageField(tester, typing);

    await touchOn(tester, beforeLetter(tester, _tide, _tide.indexOf('late')));

    expect(written(typing), 'High water comes ¦late today.');
  });

  testWidgets('Given a page longer than its window, the caret at its start, '
      'when a finger drags it up, '
      'then the page scrolls, and the caret stays where it was.', (
    tester,
  ) async {
    final typing = typingIn('¦${berthsTo(60)}');
    final was = typing.value;
    final scroll = await showPageField(tester, typing);

    await tester.dragFrom(const Offset(400, 500), const Offset(0, -200));
    await tester.pump();

    expect(scroll.offset, greaterThan(100));
    expect(typing.value, was);
  });

  testWidgets('Given a page with the caret at its start, '
      'when a finger is drawn along a line of its words, '
      'then nothing is selected.', (tester) async {
    final typing = typingIn('¦$_tide');
    await showPageField(tester, typing);

    await tester.dragFrom(
      letterDrawn(tester, _tide, 2).center,
      const Offset(120, 0),
    );
    await tester.pump();

    expect(written(typing), '¦$_tide');
  });

  group(
    'Given a page with the caret at its start, a finger held on "comes",',
    () {
      late PageTyping typing;
      late TestGesture finger;

      Future<void> hold(WidgetTester tester) async {
        fakeClipboard(tester);
        typing = typingIn('¦$_tide');
        await showPageField(tester, typing);
        finger = await holdOn(
          tester,
          letterDrawn(tester, _tide, _tide.indexOf('omes')).center,
        );
      }

      testWidgets('when it lifts, '
          'then the word is selected, and the menu offers to cut or copy it.', (
        tester,
      ) async {
        await hold(tester);

        await finger.up();
        await letMenuShow(tester);

        expect(written(typing), 'High water ¦comes¦ late today.');
        expect(find.text('Cut'), findsOneWidget);
        expect(find.text('Copy'), findsOneWidget);
      });

      testWidgets('when it moves on to "today" and lifts, '
          'then all the words between are selected.', (tester) async {
        await hold(tester);

        await finger.moveTo(
          letterDrawn(tester, _tide, _tide.indexOf('oday')).center,
        );
        await tester.pump();
        await finger.up();
        await letMenuShow(tester);

        expect(written(typing), 'High water ¦comes late today¦.');
      });
    },
  );

  testWidgets('Given a page with the caret at its start, '
      'when a finger touches "late" twice in a row, '
      'then the word is selected.', (tester) async {
    final typing = typingIn('¦$_tide');
    await showPageField(tester, typing);

    await touchOn(
      tester,
      letterDrawn(tester, _tide, _tide.indexOf('late') + 1).center,
      times: 2,
    );

    expect(written(typing), 'High water comes ¦late¦ today.');
  });

  group('Given two paragraphs, "water" selected in the first by a finger,', () {
    late PageTyping typing;

    Future<void> select(WidgetTester tester) async {
      typing = typingIn('¦$_tide\n\n$_gauge');
      await showPageField(tester, typing);
      final finger = await holdOn(
        tester,
        letterDrawn(tester, _tide, _tide.indexOf('ater')).center,
      );
      await finger.up();
      await letMenuShow(tester);
    }

    testWidgets('when the handle at its end is dragged under "gauge", '
        'then all up to there is selected.', (tester) async {
      await select(tester);

      await dragHandle(
        tester,
        handleDrawn(tester, _tide, _tide.indexOf('r comes')),
        letterDrawn(tester, _gauge, _gauge.indexOf('auge')),
      );

      final (:from, :to) = typing.selected;
      expect(from.offset, _tide.indexOf('water'));
      expect(
        to.offset - '$_tide\n\n'.length,
        inInclusiveRange(_gauge.indexOf('gauge'), _gauge.indexOf('uge')),
      );
    });

    testWidgets('when the handle at its end is dragged back past its start, '
        'then what is selected still starts at "water".', (tester) async {
      await select(tester);

      await dragHandle(
        tester,
        handleDrawn(tester, _tide, _tide.indexOf('r comes')),
        letterDrawn(tester, _tide, 0),
      );

      expect(typing.selects, isTrue);
      expect(typing.selected.from.offset, _tide.indexOf('water'));
    });

    testWidgets('when Copy is chosen from its menu, '
        'then the clipboard has the word, which stays selected.', (
      tester,
    ) async {
      final clipboard = fakeClipboard(tester);
      await select(tester);

      await tester.tap(find.text('Copy'));
      await tester.pump();

      expect(clipboard.text, 'water');
      expect(typing.copied, 'water');
    });

    testWidgets('when a word is typed over it, '
        'then its menu is gone.', (tester) async {
      fakeClipboard(tester);
      await select(tester);

      await SystemKeyboard(tester).type('tide');

      expect(written(typing), 'High tide¦ comes late today.\n\n$_gauge');
      expect(find.text('Copy'), findsNothing);
    });
  });

  testWidgets('Given a page with the caret put before "late" by a finger, '
      'when the finger touches there again, '
      'then the menu offers to select all of it.', (tester) async {
    fakeClipboard(tester);
    final typing = typingIn('¦$_tide');
    await showPageField(tester, typing);
    final place = beforeLetter(tester, _tide, _tide.indexOf('late'));
    await touchOn(tester, place);
    await tester.pump(kDoubleTapTimeout);

    await touchOn(tester, place);

    expect(find.text('Select all'), findsOneWidget);
  });

  testWidgets('Given a list with a box to tick, the page without the keys, '
      'when a finger touches the box, '
      "then it's ticked, and no keyboard is asked for.", (tester) async {
    final typing = typingIn('- [ ] Read the gauge¦');
    await showPageField(tester, typing, autofocus: false);
    final words = letterDrawn(tester, 'Read the gauge', 0);

    await touchOn(tester, words.centerLeft - const Offset(12, 0));

    expect(typing.value.text, '- [x] Read the gauge');
    expect(tester.testTextInput.isVisible, isFalse);
  });

  group('Given two paragraphs, the caret at the start of the second,', () {
    testWidgets("when the screen's keyboard says Backspace, "
        'then the two are one.', (tester) async {
      final typing = typingIn('$_tide\n\n¦$_gauge');
      await showPageField(tester, typing);

      await SystemKeyboard(tester).backspace();

      expect(written(typing), '$_tide¦$_gauge');
    });

    testWidgets("when the screen's keyboard slides its caret a letter back, "
        'then the caret stands at the end of the first.', (tester) async {
      final typing = typingIn('$_tide\n\n¦$_gauge');
      await showPageField(tester, typing);

      await SystemKeyboard(tester).slide(-1);

      expect(written(typing), '$_tide¦\n\n$_gauge');
    });
  });

  group('Given a paragraph over a block of code,', () {
    const code = 'final tide = 3;';

    testWidgets('when a finger touches the paragraph, '
        "then the screen's keyboard corrects what you type.", (tester) async {
      final typing = typingIn('$_tide\n\n```\n$code¦\n```\n');
      await showPageField(tester, typing);

      await touchOn(tester, beforeLetter(tester, _tide, 0));

      expect(tester.testTextInput.setClientArgs!['autocorrect'], isTrue);
    });

    testWidgets('when a finger touches the code, '
        "then the screen's keyboard leaves it as you type it.", (tester) async {
      final typing = typingIn('$_tide¦\n\n```\n$code\n```\n');
      await showPageField(tester, typing);

      await touchOn(tester, beforeLetter(tester, code, 0));

      expect(tester.testTextInput.setClientArgs!['autocorrect'], isFalse);
    });
  });

  testWidgets('Given a page whose changes are shown in it, '
      'when a finger touches it, '
      'then it goes back to typing.', (tester) async {
    final typing = typingIn('$_tide¦');
    final changes = ValueNotifier(false);
    addTearDown(changes.dispose);
    await showPageField(tester, typing, changes: changes);
    await SystemKeyboard(tester).type(' Always.');
    changes.value = true;
    await tester.pump();

    await tester.tapAt(tester.getCenter(find.byType(PageField)));
    await tester.pump();

    expect(changes.value, isFalse);
  });
}
