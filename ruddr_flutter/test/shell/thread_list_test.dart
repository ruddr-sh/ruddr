import 'dart:math' as math;

import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/thread_pages.dart';

/// What the long thread's messages are made of.
const _words =
    'The results list holds kind, date and place under the field, and the '
    'filters keep what you chose until you clear them, as the chat list does.';

/// Your question [n] of the long thread: three to eleven words.
String question(int n) =>
    'Question $n: ${_words.split(' ').take(3 + n % 9).join(' ')}?';

/// A paragraph of the agent's answer [n].
String answer(int n) => 'Answer $n. $_words';

/// A thread of [count] messages, your questions and the agent's answers in
/// turn, each answer one to six paragraphs long.
List<ThreadItem> questionsAndAnswers(int count) => [
  for (var n = 0; n < count; n++)
    if (n.isEven)
      YourMessage(id: 'm$n', at: DateTime(2026, 11, 6, 0, n), text: question(n))
    else
      AgentMessage(
        id: 'm$n',
        at: DateTime(2026, 11, 6, 0, n),
        text: List.filled(1 + n * 7 % 6, answer(n)).join('\n\n'),
      ),
];

/// The open chat's thread, as it scrolls.
Finder get _thread => find.descendant(
  of: find.byType(ThreadView),
  matching: find.byType(Scrollable),
);

ScrollPosition _positionOf(WidgetTester tester) =>
    tester.state<ScrollableState>(_thread).position;

/// Where the message [n] of [questionsAndAnswers] is drawn, or null while
/// the thread hasn't built it.
Rect? _rectOf(WidgetTester tester, int n) {
  final words = find.descendant(
    of: find.byType(ThreadView),
    matching: find.text(n.isEven ? question(n) : answer(n)),
  );
  if (words.evaluate().isEmpty) return null;
  return tester.getRect(
    find.ancestor(of: words, matching: find.byType(BubbleView)).first,
  );
}

/// How far up its track the scroll bar's thumb is, from 0 at the latest to
/// 1 past the first.
double _thumbOf(ScrollPosition position) =>
    position.pixels / (position.maxScrollExtent + position.viewportDimension);

void main() {
  testWidgets(
    'Given Search\'s thread of 240 questions and answers of varied length, read 40 a page, '
    'when you scroll up 400 px at a time from its latest message to its first, '
    'then the scroll bar never steps back between the pages it reads.',
    (tester) async {
      final backend = CountedPages(
        chats: ChatState.atRest,
        threads: {ChatState.search.id: questionsAndAnswers(240)},
        pageSize: 40,
      );
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);

      final position = _positionOf(tester);
      var reachedFirst = false;
      var betweenPages = 0;
      final backwards = <int>[];
      for (var step = 0; step < 300; step++) {
        if (_rectOf(tester, 0) != null &&
            position.pixels >= position.maxScrollExtent - .01) {
          reachedFirst = true;
          break;
        }
        final thumb = _thumbOf(position);
        final read = backend.older;
        position.jumpTo(
          math.min(position.pixels + 400, position.maxScrollExtent),
        );
        await deliver(tester);
        await tester.pump();
        if (backend.older != read) continue;
        betweenPages++;
        if (_thumbOf(position) < thumb - 1e-6) backwards.add(step);
      }

      expect(reachedFirst, isTrue);
      expect(betweenPages, greaterThan(0));
      expect(backwards, isEmpty);
    },
  );

  testWidgets(
    'Given Search\'s thread of 240 questions and answers scrolled up to its middle, '
    'when the stream brings the answer just below the window longer, '
    'then the question in the middle of the window stays where it is.',
    (tester) async {
      final backend = CountedPages(
        chats: ChatState.atRest,
        threads: {ChatState.search.id: questionsAndAnswers(240)},
        pageSize: 40,
      );
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);
      _positionOf(tester).jumpTo(3000);
      await deliver(tester);
      await settle(tester);
      final window = tester.getRect(_thread);
      final shown = {
        for (var n = 0; n < 240; n++)
          if (_rectOf(tester, n) case final rect? when rect.top < window.bottom)
            n: rect,
      };
      final read = shown.keys
          .where((n) => n.isEven)
          .reduce(
            (a, b) =>
                (shown[a]!.center.dy - window.center.dy).abs() <=
                    (shown[b]!.center.dy - window.center.dy).abs()
                ? a
                : b,
          );
      final lowest = shown.keys.reduce(math.max);
      final growing = lowest.isOdd ? lowest + 2 : lowest + 1;
      final before = _rectOf(tester, read)!;

      backend.write(ChatState.search.id, [
        AgentMessage(
          id: 'm$growing',
          at: DateTime(2026, 11, 6, 0, growing),
          text: List.filled(9, answer(growing)).join('\n\n'),
        ),
      ]);
      await deliver(tester);
      await settle(tester);

      expect(_rectOf(tester, read)!.top, moreOrLessEquals(before.top));
    },
  );
}
