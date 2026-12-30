import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show ScrollController;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/model/page_typing.dart';
import 'package:ruddr_flutter/src/shell/diagram.dart' show DiagramRead;
import 'package:ruddr_flutter/src/shell/page_field.dart';
import 'package:ruddr_flutter/src/shell/page_pictures.dart' show PagePictures;
import 'package:ruddr_flutter/src/shell/page_texts.dart' show picturesBeside;
import 'package:ruddr_flutter/src/widgets/buttons.dart' show Button;
import 'package:ruddr_flutter/src/widgets/coming_picture.dart'
    show ComingPicture;

import '../support/diagrams.dart' show drawnDiagrams;
import '../support/images.dart' show fakeClipboard;
import '../support/motion.dart';
import '../support/page_field.dart';
import '../support/page_typing.dart';
import '../support/read_page.dart' show berthsTo;
import '../support/readme_page.dart' show dial;

// A picture and a Mermaid drawing in the Markdown page you type in, by the keys and
// the pointer: one thing to the caret, with the app's ring round it as it's selected,
// and Edit in its corner (docs.md, *You type into the page*; A760).

const _drawing = '```mermaid\nflowchart LR\n  disk --> copy\n```';
const _picture = '![dial](dial.png)';

/// Shows [typing]'s page, dial.png come, or with none beside it, in the scroll it returns.
Future<ScrollController> _showPictured(
  WidgetTester tester,
  PageTyping typing, {
  bool isThere = true,
}) async {
  final PagePictures pictures = picturesBeside(
    'README.md',
    at: '1',
    read: (_) async => isThere ? dial : throw const Refused('No such file.'),
  );
  addTearDown(pictures.dispose);
  final scroll = await showPageField(tester, typing, pictures: pictures);
  await tester.pump();
  await tester.pump();
  return scroll;
}

Finder get _ring => find.byKey(PageField.ring);
Finder get _pictureDrawn => find.byType(ComingPicture);

/// Whether the ring goes round all of what [drawn] finds, as far out on each side.
bool _isRound(WidgetTester tester, Finder drawn) {
  final (ring, thing) = (tester.getRect(_ring), tester.getRect(drawn));
  return ring.intersect(thing) == thing &&
      (ring.center - thing.center).distance < 1;
}

/// Edit in a corner, and whether it's there to be clicked.
Finder get _edit => find.text('Edit').hitTestable();
Finder get _editButton =>
    find.ancestor(of: _edit, matching: find.byType(Button));

Future<void> _press(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pump(motionLimit);
}

void main() {
  group('Given a Mermaid drawing between two paragraphs,', () {
    late PageTyping typing;

    setUp(
      () => typing = typingIn(
        'one¦\n\n$_drawing\n\ntwo',
        draws: DiagramRead.draws,
      ),
    );

    testWidgets('when it is clicked, '
        "then it's selected whole, the ring round it.", (tester) async {
      await showPageField(tester, typing);

      await clickOn(tester, tester.getCenter(drawnDiagrams));

      expect(written(typing), 'one\n\n¦$_drawing¦\n\ntwo');
      expect(_isRound(tester, drawnDiagrams), isTrue);
    });

    testWidgets('when it is clicked and Edit is, in its corner, '
        'then its lines stand in its place, the caret in the first.', (
      tester,
    ) async {
      await showPageField(tester, typing);

      await clickOn(tester, tester.getCenter(drawnDiagrams));
      await tester.pump(motionLimit);
      await clickOn(tester, tester.getCenter(_edit));

      expect(drawnDiagrams, findsNothing);
      expect(
        written(typing),
        'one\n\n```mermaid\n¦flowchart LR\n  disk --> copy\n```\n\ntwo',
      );
    });

    testWidgets(
      'when its lines are opened, an arrow more typed there and the paragraph under it is clicked, '
      "then it's drawn again, with that arrow.",
      (tester) async {
        await showPageField(tester, typing);

        await clickOn(tester, tester.getCenter(drawnDiagrams));
        await tester.pump(motionLimit);
        await clickOn(tester, tester.getCenter(_edit));
        await _press(tester, LogicalKeyboardKey.end);
        await SystemKeyboard(tester).type('; copy-->shelf');
        await clickOn(tester, beforeLetter(tester, 'two', 1));

        expect(drawnDiagrams, findsOneWidget);
        expect(
          written(typing),
          'one\n\n```mermaid\nflowchart LR; copy-->shelf\n  disk --> copy\n```\n\nt¦wo',
        );
      },
    );

    testWidgets('when its lines are opened and Escape is pressed, '
        "then it's drawn again and selected whole.", (tester) async {
      await showPageField(tester, typing);

      await clickOn(tester, tester.getCenter(drawnDiagrams));
      await tester.pump(motionLimit);
      await clickOn(tester, tester.getCenter(_edit));
      await _press(tester, LogicalKeyboardKey.escape);

      expect(_isRound(tester, drawnDiagrams), isTrue);
      expect(written(typing), 'one\n\n¦$_drawing¦\n\ntwo');
    });

    testWidgets('when it is clicked and → is pressed, '
        'then the caret stands at the start of the second.', (tester) async {
      await showPageField(tester, typing);

      await clickOn(tester, tester.getCenter(drawnDiagrams));
      await _press(tester, LogicalKeyboardKey.arrowRight);

      expect(written(typing), 'one\n\n$_drawing\n\n¦two');
      expect(_ring, findsNothing);
    });

    testWidgets('when it is clicked and ↑ is pressed, '
        'then the caret stands at the end of the first.', (tester) async {
      await showPageField(tester, typing);

      await clickOn(tester, tester.getCenter(drawnDiagrams));
      await _press(tester, LogicalKeyboardKey.arrowUp);

      expect(written(typing), 'one¦\n\n$_drawing\n\ntwo');
    });

    testWidgets('when it is clicked and Shift+→ pressed, '
        "then what's selected goes on from it to the second.", (tester) async {
      await showPageField(tester, typing);

      await clickOn(tester, tester.getCenter(drawnDiagrams));
      await pressShift(tester, LogicalKeyboardKey.arrowRight);

      expect(written(typing), 'one\n\n¦$_drawing\n\n¦two');
    });

    testWidgets('when it is clicked and Backspace is pressed, '
        'then it goes.', (tester) async {
      await showPageField(tester, typing);

      await clickOn(tester, tester.getCenter(drawnDiagrams));
      await _press(tester, LogicalKeyboardKey.backspace);

      expect(drawnDiagrams, findsNothing);
      expect(written(typing), 'one\n\n¦\n\ntwo');
    });

    testWidgets('when it is clicked and the system keyboard types a letter, '
        'then that letter stands in its place.', (tester) async {
      await showPageField(tester, typing);

      await clickOn(tester, tester.getCenter(drawnDiagrams));
      await SystemKeyboard(tester).type('x');

      expect(written(typing), 'one\n\nx¦\n\ntwo');
    });

    testWidgets('when a finger touches it, '
        "then it's selected whole, the ring round it.", (tester) async {
      await showPageField(tester, typing);

      await touchOn(tester, tester.getCenter(drawnDiagrams));

      expect(written(typing), 'one\n\n¦$_drawing¦\n\ntwo');
      expect(_isRound(tester, drawnDiagrams), isTrue);
    });

    testWidgets('when a finger touches it and Edit, in its corner, '
        'then its lines stand in its place, the caret in the first.', (
      tester,
    ) async {
      await showPageField(tester, typing);

      await touchOn(tester, tester.getCenter(drawnDiagrams));
      await tester.pump(motionLimit);
      await touchOn(tester, tester.getCenter(_edit));

      expect(drawnDiagrams, findsNothing);
      expect(
        written(typing),
        'one\n\n```mermaid\n¦flowchart LR\n  disk --> copy\n```\n\ntwo',
      );
    });

    testWidgets(
      'when its lines are opened by a finger, which then touches the paragraph under it, '
      "then it's drawn again.",
      (tester) async {
        await showPageField(tester, typing);

        await touchOn(tester, tester.getCenter(drawnDiagrams));
        await tester.pump(motionLimit);
        await touchOn(tester, tester.getCenter(_edit));
        await touchOn(tester, beforeLetter(tester, 'two', 1));

        expect(drawnDiagrams, findsOneWidget);
        expect(written(typing), 'one\n\n$_drawing\n\nt¦wo');
      },
    );

    testWidgets('when a finger held on it lifts, '
        'then the menu offers to cut or copy it.', (tester) async {
      fakeClipboard(tester);
      await showPageField(tester, typing);

      final finger = await holdOn(tester, tester.getCenter(drawnDiagrams));
      await finger.up();
      await letMenuShow(tester);

      expect(written(typing), 'one\n\n¦$_drawing¦\n\ntwo');
      expect(find.text('Cut'), findsOneWidget);
      expect(find.text('Copy'), findsOneWidget);
    });
  });

  group(
    'Given two Mermaid drawings one under the other, the first selected,',
    () {
      const other = '```mermaid\nflowchart LR\n  copy --> shelf\n```';
      late PageTyping typing;

      setUp(
        () => typing = typingIn(
          'one\n\n¦$_drawing¦\n\n$other\n\ntwo',
          draws: DiagramRead.draws,
        ),
      );

      testWidgets('when ↓ is pressed, '
          'then the second is selected whole, the ring round it.', (
        tester,
      ) async {
        await showPageField(tester, typing);

        await _press(tester, LogicalKeyboardKey.arrowDown);

        expect(written(typing), 'one\n\n$_drawing\n\n¦$other¦\n\ntwo');
        expect(_isRound(tester, drawnDiagrams.last), isTrue);
      });

      testWidgets('when ↓ is pressed twice, '
          'then the caret stands at the start of the words under them.', (
        tester,
      ) async {
        await showPageField(tester, typing);

        await _press(tester, LogicalKeyboardKey.arrowDown);
        await _press(tester, LogicalKeyboardKey.arrowDown);

        expect(written(typing), 'one\n\n$_drawing\n\n$other\n\n¦two');
      });

      testWidgets('when ↓ is pressed twice and ↑ once, '
          'then the first is selected whole, the ring round it.', (
        tester,
      ) async {
        await showPageField(tester, typing);

        await _press(tester, LogicalKeyboardKey.arrowDown);
        await _press(tester, LogicalKeyboardKey.arrowDown);
        await _press(tester, LogicalKeyboardKey.arrowUp);

        expect(written(typing), 'one\n\n¦$_drawing¦\n\n$other\n\ntwo');
        expect(_isRound(tester, drawnDiagrams.first), isTrue);
      });
    },
  );

  group('Given a picture among the words of a paragraph,', () {
    late PageTyping typing;

    setUp(() => typing = typingIn('The gauge¦ $_picture reads.'));

    testWidgets('when → is pressed twice, '
        'then the caret stands right after the picture.', (tester) async {
      await _showPictured(tester, typing);

      await _press(tester, LogicalKeyboardKey.arrowRight);
      await _press(tester, LogicalKeyboardKey.arrowRight);

      expect(written(typing), 'The gauge $_picture¦ reads.');
    });

    testWidgets('when it is clicked, '
        "then it's selected whole, the ring round it.", (tester) async {
      await _showPictured(tester, typing);

      await clickOn(tester, tester.getCenter(_pictureDrawn));

      expect(written(typing), 'The gauge ¦$_picture¦ reads.');
      expect(_isRound(tester, _pictureDrawn), isTrue);
    });

    testWidgets(
      'when it is clicked, too small to hold Edit, '
      "then Edit stands over it, at its right corner, and covers none of it.",
      (tester) async {
        await _showPictured(tester, typing);

        await clickOn(tester, tester.getCenter(_pictureDrawn));
        await tester.pump(motionLimit);

        final (edit, picture) = (
          tester.getRect(_editButton),
          tester.getRect(_pictureDrawn),
        );
        expect(edit.bottom, lessThan(picture.top));
        expect(edit.right, greaterThan(picture.right));
        expect(edit.left, lessThan(picture.right));
      },
    );

    testWidgets('when the pointer rests on it and Edit is clicked, '
        "then its paragraph's line stands as the file has it.", (tester) async {
      await _showPictured(tester, typing);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);

      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(tester.getCenter(_pictureDrawn));
      await tester.pump(motionLimit);
      await tester.pump(motionLimit);
      final edit = tester.getCenter(_edit);
      await mouse.moveTo(edit);
      await mouse.down(edit);
      await mouse.up();
      await tester.pump(motionLimit);

      expect(_pictureDrawn, findsNothing);
      expect(wordsDrawn(tester, 'The gauge $_picture reads.').hasSize, isTrue);
    });
  });

  testWidgets(
    'Given a small picture selected in a page longer than its window, Edit over it, '
    'when the page scrolls, '
    'then Edit goes with the picture.',
    (tester) async {
      final typing = typingIn(
        '${berthsTo(5)}\n\n¦$_picture¦\n\n${berthsTo(60)}',
      );
      final scroll = await _showPictured(tester, typing);
      await tester.pump(motionLimit);
      Offset apart() =>
          tester.getTopLeft(_editButton) - tester.getTopLeft(_pictureDrawn);
      final (stood, was) = (tester.getTopLeft(_pictureDrawn), apart());

      scroll.jumpTo(40);
      await tester.pump();

      expect(tester.getTopLeft(_pictureDrawn), isNot(stood));
      expect(apart(), was);
    },
  );

  testWidgets(
    'Given a picture among the words of a paragraph, its file not there, '
    'when its name is clicked and Edit is, over it, '
    "then its paragraph's line stands as the file has it.",
    (tester) async {
      const drawn = 'The gauge dial reads.';
      final typing = typingIn('¦The gauge $_picture reads.');
      await _showPictured(tester, typing, isThere: false);

      await clickOn(
        tester,
        letterDrawn(tester, drawn, drawn.indexOf('dial') + 1).center,
      );
      await tester.pump(motionLimit);
      await clickOn(tester, tester.getCenter(_edit));

      expect(written(typing), 'The gauge ¦$_picture reads.');
      expect(wordsDrawn(tester, 'The gauge $_picture reads.').hasSize, isTrue);
    },
  );

  group('Given a picture alone between two paragraphs,', () {
    late PageTyping typing;

    setUp(() => typing = typingIn('one¦\n\n$_picture\n\ntwo'));

    testWidgets('when it is clicked, '
        "then it's selected whole, the ring round it.", (tester) async {
      await _showPictured(tester, typing);

      await clickOn(tester, tester.getCenter(_pictureDrawn));

      expect(written(typing), 'one\n\n¦$_picture¦\n\ntwo');
      expect(_isRound(tester, _pictureDrawn), isTrue);
    });

    testWidgets(
      "when its line is opened, another picture's name typed over its own and Escape pressed, "
      'then the page draws that one, selected whole.',
      (tester) async {
        await _showPictured(tester, typing);

        await clickOn(tester, tester.getCenter(_pictureDrawn));
        await tester.pump(motionLimit);
        await clickOn(tester, tester.getCenter(_edit));
        await clickOn(tester, beforeLetter(tester, _picture, 3), times: 2);
        await SystemKeyboard(tester).type('gauge');
        await _press(tester, LogicalKeyboardKey.escape);

        expect(written(typing), 'one\n\n¦![gauge](dial.png)¦\n\ntwo');
        expect(_pictureDrawn, findsOneWidget);
      },
    );

    testWidgets(
      'when an x is typed in the name in its line, Escape is pressed, the x undone and a y typed, '
      'then its line is open, the y in it where the caret is seen.',
      (tester) async {
        await _showPictured(tester, typing);

        await clickOn(tester, tester.getCenter(_pictureDrawn));
        await tester.pump(motionLimit);
        await clickOn(tester, tester.getCenter(_edit));
        await clickOn(tester, beforeLetter(tester, _picture, 4));
        await SystemKeyboard(tester).type('x');
        await _press(tester, LogicalKeyboardKey.escape);
        await pressCtrl(tester, LogicalKeyboardKey.keyZ);
        await tester.pump();
        await SystemKeyboard(tester).type('y');
        await tester.pump();

        const line = '![diyal](dial.png)';
        expect(written(typing), 'one\n\n![diy¦al](dial.png)\n\ntwo');
        expect(
          caretDrawn(tester).left,
          moreOrLessEquals(letterDrawn(tester, line, 5).left, epsilon: 1),
        );
      },
    );
  });

  group(
    "Given a picture alone between two paragraphs, its file not there,",
    () {
      late PageTyping typing;

      setUp(() => typing = typingIn('one¦\n\n$_picture\n\ntwo'));

      testWidgets('when its name is clicked, '
          "then it's selected whole, the ring round its name.", (tester) async {
        await _showPictured(tester, typing, isThere: false);

        await clickOn(tester, letterDrawn(tester, 'dial', 1).center);

        expect(written(typing), 'one\n\n¦$_picture¦\n\ntwo');
        expect(
          tester.getRect(_ring).contains(letterDrawn(tester, 'dial', 1).center),
          isTrue,
        );
      });

      testWidgets('when its name is clicked and Edit is, over it, '
          'then its line stands as the file has it.', (tester) async {
        await _showPictured(tester, typing, isThere: false);

        await clickOn(tester, letterDrawn(tester, 'dial', 1).center);
        await tester.pump(motionLimit);
        await clickOn(tester, tester.getCenter(_edit));

        expect(written(typing), 'one\n\n¦$_picture\n\ntwo');
        expect(wordsDrawn(tester, _picture).hasSize, isTrue);
      });
    },
  );
}
