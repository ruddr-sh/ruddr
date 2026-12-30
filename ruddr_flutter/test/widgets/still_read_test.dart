import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/widgets/follows_foot.dart';
import 'package:ruddr_flutter/src/widgets/glide_column.dart';

import '../support/motion.dart';
import '../support/phone.dart';

// What you tapped of what you read keeps its top as it opens what it held,
// so that what comes shows under your finger, not over the view (A567).

/// A thread's view 200 tall, its lines 1 to 40 each 40 tall, but lines 11 to
/// 30, which [folded] keeps under a row of its own, `20 more`, until a tap
/// on it.
Widget _thread(ValueListenable<bool> folded, VoidCallback onMore) => Center(
  child: SizedBox(
    height: 200,
    child: ValueListenableBuilder<bool>(
      valueListenable: folded,
      builder: (context, folds, _) => FollowsFoot(
        entries: 40,
        child: GlideColumn(
          still: true,
          children: [
            for (var line = 1; line <= 40; line++)
              if (!folds || line <= 10 || line > 30)
                SizedBox(
                  key: ValueKey(line),
                  height: 40,
                  child: Text('Line $line'),
                )
              else if (line == 11)
                GestureDetector(
                  key: const ValueKey('more'),
                  onTap: onMore,
                  child: const SizedBox(height: 40, child: Text('20 more')),
                ),
          ],
        ),
      ),
    ),
  ),
);

void main() {
  testWidgets(
    "Given a thread scrolled until its row of 20 more lines stands at the view's top, "
    'when you tap that row, '
    'then the first of those lines stands where the row stood.',
    (tester) async {
      final folded = ValueNotifier(true);
      addTearDown(folded.dispose);
      await pumpFrame(tester, _thread(folded, () => folded.value = false));
      final more = find.text('20 more');
      tester
          .state<ScrollableState>(find.byType(Scrollable))
          .position
          .jumpTo(400);
      await settle(tester);
      final stood = tester.getTopLeft(more).dy;

      await tester.tap(more);
      await tester.pump();
      await settle(tester);

      // Within what the row still took as it went.
      expect(
        tester.getTopLeft(find.text('Line 11')).dy,
        moreOrLessEquals(stood, epsilon: 2),
      );
    },
  );

  testWidgets(
    "Given a thread scrolled until its line 18 and the field under it stand in its view, the mouse resting on that line, your cursor in the field, "
    'when three lines come in between the two, '
    'then the field stands where it stood (A721).',
    (tester) async {
      final came = ValueNotifier(false);
      addTearDown(came.dispose);
      await _pumpWritten(tester, came, over: 18, under: 22);
      _scrollOf(tester).jumpTo(600);
      await settle(tester);
      await tester.showKeyboard(find.byType(EditableText));
      await settle(tester);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(tester.getCenter(find.text('Line 18')));
      await settle(tester);
      final stood = tester.getTopLeft(find.byType(EditableText)).dy;

      came.value = true;
      await settle(tester);

      expect(
        tester.getTopLeft(find.byType(EditableText)).dy,
        moreOrLessEquals(stood, epsilon: 1),
      );
    },
  );

  testWidgets(
    'Given a thread at its foot, whose last is the field your cursor is in, over 18 lines, '
    'when three lines come in under the field, '
    'then the field stands where it stood (A721).',
    (tester) async {
      final came = ValueNotifier(false);
      addTearDown(came.dispose);
      await _pumpWritten(tester, came, over: 18, comesUnder: true);
      final scroll = _scrollOf(tester);
      scroll.jumpTo(scroll.maxScrollExtent);
      await settle(tester);
      await tester.showKeyboard(find.byType(EditableText));
      await settle(tester);
      final stood = tester.getTopLeft(find.byType(EditableText)).dy;

      came.value = true;
      await settle(tester);

      expect(
        tester.getTopLeft(find.byType(EditableText)).dy,
        moreOrLessEquals(stood, epsilon: 1),
      );
    },
  );
}

/// The thread's own scroll, not its field's.
ScrollPosition _scrollOf(WidgetTester tester) =>
    tester.state<ScrollableState>(find.byType(Scrollable).first).position;

/// Shows a thread's view 200 tall that follows its foot: [over] lines, each 40
/// tall, a field as tall, and [under] lines; once [came], three lines more
/// over the field, or under it where it [comesUnder].
Future<void> _pumpWritten(
  WidgetTester tester,
  ValueListenable<bool> came, {
  required int over,
  int under = 0,
  bool comesUnder = false,
}) async {
  final words = TextEditingController();
  final focus = FocusNode();
  addTearDown(words.dispose);
  addTearDown(focus.dispose);
  final news = [for (var line = 1; line <= 3; line++) _line('New $line')];
  await pumpFrame(
    tester,
    Center(
      child: SizedBox(
        height: 200,
        child: ValueListenableBuilder(
          valueListenable: came,
          builder: (context, more, _) => FollowsFoot(
            entries: over + under + (more ? news.length : 0),
            child: GlideColumn(
              still: true,
              children: [
                for (var line = 1; line <= over; line++) _line('Line $line'),
                if (more && !comesUnder) ...news,
                SizedBox(
                  key: const ValueKey('field'),
                  height: 40,
                  child: EditableText(
                    controller: words,
                    focusNode: focus,
                    style: const TextStyle(fontSize: 12),
                    cursorColor: const Color(0xff000000),
                    backgroundCursorColor: const Color(0xff000000),
                  ),
                ),
                if (more && comesUnder) ...news,
                for (var line = over + 1; line <= over + under; line++)
                  _line('Line $line'),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// A line of a thread, 40 tall, reading [words].
Widget _line(String words) =>
    SizedBox(key: ValueKey(words), height: 40, child: Text(words));
