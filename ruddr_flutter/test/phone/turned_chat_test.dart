import 'dart:async';

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';

import '../shell/far_day_test.dart'
    show
        holdTheThumbTo,
        letGo,
        longSearch,
        openScrolledUpOnThePhone,
        scrollToItsFoot;
import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';

// The line you read in a chat keeps its place as you turn the phone, and as
// you turn it back (L657): the first line whole in sight, near the chat's
// start as further down.

/// Thirty messages, yours and the agent's by turns, each long enough to wrap
/// over several lines, every word another: `m4w7` is the seventh of the
/// fourth.
final longChat = [
  for (var n = 1; n <= 30; n++)
    if (n.isOdd)
      YourMessage(id: 'm$n', at: DateTime(2026, 11, 6, 10, n), text: _said(n))
    else
      AgentMessage(
        id: 'm$n',
        messageId: 'reply$n',
        at: DateTime(2026, 11, 6, 10, n),
        text: _said(n),
      ),
];

String _said(int n) => _words(n, 20 + n * 37 % 80);

/// [count] words of message [n].
String _words(int n, int count) =>
    [for (var w = 1; w <= count; w++) 'm${n}w$w'].join(' ');

/// The last message of [longChat], as the agent has written it so far.
AgentMessage reply(String text) => AgentMessage(
  id: 'm30',
  messageId: 'reply30',
  at: DateTime(2026, 11, 6, 10, 30),
  text: text,
);

/// Holds the phone [size] large, its bars at its top and foot, and its
/// camera's cutout at its left held sideways.
void hold(WidgetTester tester, Size size) {
  setWindowSize(tester, size);
  final bars = size.width > size.height
      ? const FakeViewPadding(left: 48, top: 24, bottom: 20)
      : const FakeViewPadding(top: 24, bottom: 15);
  tester.view
    ..padding = bars
    ..viewPadding = bars;
}

/// Turns the phone to [size], and waits until nothing moves.
Future<void> turnTo(WidgetTester tester, Size size) async {
  hold(tester, size);
  await tester.pump();
  await settle(tester);
}

/// Opens Search, [longChat] in it, on a phone [size] large, its text at
/// [scale].
Future<void> openLongChat(
  WidgetTester tester, {
  required Size size,
  required double scale,
}) async {
  hold(tester, size);
  setTextScale(tester, scale);
  await pumpApp(
    tester,
    backend: FakeBackend(
      chats: ChatState.atRest,
      threads: {ChatState.search.id: longChat},
    ),
  );
  openChat(tester, ChatState.search.id);
  await settle(tester);
}

/// Opens Search on a phone 412 px wide, [longChat] in it but for its last
/// reply, which reads [text], and scrolls it [up] px from its foot. The
/// backend it opened on.
Future<FakeBackend> openAtReply(
  WidgetTester tester,
  String text, {
  required double up,
}) async {
  final backend = FakeBackend(
    chats: ChatState.atRest,
    threads: {
      ChatState.search.id: [...longChat.take(29), reply(text)],
    },
  );
  hold(tester, phoneDrawing);
  await pumpApp(tester, backend: backend);
  openChat(tester, ChatState.search.id);
  await settle(tester);
  scrollOf(tester).jumpTo(up);
  await settle(tester);
  return backend;
}

/// The open chat's scroll, whose start is its end, at the top.
ScrollPosition scrollOf(WidgetTester tester) => tester
    .state<ScrollableState>(
      find
          .descendant(
            of: find.byType(ThreadView),
            matching: find.byType(Scrollable),
          )
          .first,
    )
    .position;

/// Scrolls the open chat to [down] px under its start.
Future<void> readAt(WidgetTester tester, {required double down}) async {
  final scroll = scrollOf(tester);
  // Its messages up there are laid out as the view comes to them, and only
  // then is its start where it stands.
  scroll.jumpTo(scroll.maxScrollExtent);
  await tester.pump();
  scroll.jumpTo(scroll.maxScrollExtent - down);
  await tester.pump();
}

/// How far down the chat's view the line that holds [word] stands.
double placeOf(WidgetTester tester, String word) =>
    _read(tester).singleWhere((each) => each.word == word).down;

/// The first word of the first line whole in sight, under the thread's fade.
String firstRead(WidgetTester tester) => _read(tester)
    .where((each) => each.down >= threadFade)
    .reduce((first, each) => each.down < first.down - .5 ? each : first)
    .word;

/// Each word of [longChat] the chat has laid out, and how far down its view
/// its line stands.
Iterable<({String word, double down})> _read(WidgetTester tester) sync* {
  final top = tester.getRect(find.byType(ThreadView)).top;
  final texts = find.descendant(
    of: find.byType(ThreadView),
    matching: find.byType(RichText),
  );
  for (final text in tester.renderObjectList<RenderParagraph>(texts)) {
    for (final word in RegExp(
      r'm\d+w\d+',
    ).allMatches(text.text.toPlainText())) {
      final box = text
          .getBoxesForSelection(
            TextSelection(baseOffset: word.start, extentOffset: word.end),
          )
          .first;
      yield (
        word: word[0]!,
        down: text.localToGlobal(Offset(0, box.top)).dy - top,
      );
    }
  }
}

/// Each message of the days up the chat, as "Oct 31, message 9", that the
/// chat has laid out, and how far down its view it stands.
Iterable<({String said, double down})> _messages(WidgetTester tester) {
  final top = tester.getRect(find.byType(ThreadView)).top;
  final texts = find.descendant(
    of: find.byType(ThreadView),
    matching: find.byType(RichText),
  );
  return [
    for (final text in tester.renderObjectList<RenderParagraph>(texts))
      if (text.text.toPlainText() case final said
          when said.contains(', message '))
        (said: said, down: text.localToGlobal(Offset.zero).dy - top),
  ];
}

/// The first of those messages whole in sight, under the thread's fade.
({String said, double down}) firstMessage(WidgetTester tester) =>
    _messages(tester)
        .where((each) => each.down >= threadFade)
        .reduce((first, each) => each.down < first.down ? each : first);

/// How far down the chat's view the message that says [said] stands.
double messageDown(WidgetTester tester, String said) =>
    _messages(tester).singleWhere((each) => each.said == said).down;

void main() {
  group(
    'Given a long chat on a phone 412 px wide, its text at 100 %, read 60 px under its start,',
    () {
      testWidgets('when the phone is turned, '
          'then the first line you read stays where it stood.', (tester) async {
        await openLongChat(tester, size: phoneDrawing, scale: 1);
        await readAt(tester, down: 60);
        final word = firstRead(tester);
        final stood = placeOf(tester, word);

        await turnTo(tester, phoneSideways);

        expect(placeOf(tester, word), moreOrLessEquals(stood, epsilon: 1));
      });

      testWidgets('when the phone is turned and turned back, '
          'then the same line is the first you read, where it stood.', (
        tester,
      ) async {
        await openLongChat(tester, size: phoneDrawing, scale: 1);
        await readAt(tester, down: 60);
        final word = firstRead(tester);
        final stood = placeOf(tester, word);

        await turnTo(tester, phoneSideways);
        await turnTo(tester, phoneDrawing);

        expect(firstRead(tester), word);
        expect(placeOf(tester, word), moreOrLessEquals(stood, epsilon: 1));
      });

      testWidgets(
        'when the phone is turned, the chat scrolled on to its fifth message, and the phone turned back, '
        'then the line you read last stays where it stood.',
        (tester) async {
          await openLongChat(tester, size: phoneDrawing, scale: 1);
          await readAt(tester, down: 60);
          await turnTo(tester, phoneSideways);
          final scroll = scrollOf(tester);
          scroll.jumpTo(scroll.pixels - 600);
          await tester.pump();
          final word = firstRead(tester);
          final stood = placeOf(tester, word);

          await turnTo(tester, phoneDrawing);

          expect(placeOf(tester, word), moreOrLessEquals(stood, epsilon: 1));
        },
      );
    },
  );

  testWidgets(
    'Given a long chat on a phone 412 px wide, its text at 160 %, read 60 px under its start, '
    'when the phone is turned and turned back, '
    'then the same line is the first you read, where it stood.',
    (tester) async {
      await openLongChat(tester, size: phoneDrawing, scale: 1.6);
      await readAt(tester, down: 60);
      final word = firstRead(tester);
      final stood = placeOf(tester, word);

      await turnTo(tester, phoneSideways);
      await turnTo(tester, phoneDrawing);

      expect(firstRead(tester), word);
      expect(placeOf(tester, word), moreOrLessEquals(stood, epsilon: 1));
    },
  );

  testWidgets(
    'Given a long chat on a phone 360 px wide, its text at 100 %, read 60 px under its start, '
    'when the phone is turned and turned back, '
    'then the same line is the first you read, where it stood.',
    (tester) async {
      await openLongChat(tester, size: narrowPhone, scale: 1);
      await readAt(tester, down: 60);
      final word = firstRead(tester);
      final stood = placeOf(tester, word);

      await turnTo(tester, narrowPhone.flipped);
      await turnTo(tester, narrowPhone);

      expect(firstRead(tester), word);
      expect(placeOf(tester, word), moreOrLessEquals(stood, epsilon: 1));
    },
  );

  testWidgets(
    'Given a long chat on a phone 360 px wide, its text at 160 %, read 60 px under its start, '
    'when the phone is turned and turned back, '
    'then the same line is the first you read, where it stood.',
    (tester) async {
      await openLongChat(tester, size: narrowPhone, scale: 1.6);
      await readAt(tester, down: 60);
      final word = firstRead(tester);
      final stood = placeOf(tester, word);

      await turnTo(tester, narrowPhone.flipped);
      await turnTo(tester, narrowPhone);

      expect(firstRead(tester), word);
      expect(placeOf(tester, word), moreOrLessEquals(stood, epsilon: 1));
    },
  );

  testWidgets(
    'Given a long chat on a phone 412 px wide, read far under its start, '
    'when the phone is turned and turned back, '
    'then the same line is the first you read, where it stood.',
    (tester) async {
      await openLongChat(tester, size: phoneDrawing, scale: 1);
      await readAt(tester, down: 3000);
      final word = firstRead(tester);
      final stood = placeOf(tester, word);

      await turnTo(tester, phoneSideways);
      await turnTo(tester, phoneDrawing);

      expect(firstRead(tester), word);
      expect(placeOf(tester, word), moreOrLessEquals(stood, epsilon: 1));
    },
  );

  group(
    'Given a long chat on a phone 412 px wide, read inside its last reply, which the agent still writes,',
    () {
      testWidgets('when the phone is turned as the reply gains a sentence, '
          'then the first line you read stays where it stood.', (tester) async {
        final backend = await openAtReply(tester, _words(30, 720), up: 420);
        final word = firstRead(tester);
        final stood = placeOf(tester, word);

        backend.write(ChatState.search.id, [
          reply('${_words(30, 720)} This came as the phone turned.'),
        ]);
        await turnTo(tester, phoneSideways);

        expect(word, startsWith('m30w'));
        expect(placeOf(tester, word), moreOrLessEquals(stood, epsilon: 1));
      });

      testWidgets(
        'when the phone is turned as the reply is written again in other words, '
        'then the view stands as far up from its foot as it stood.',
        (tester) async {
          final backend = await openAtReply(tester, _words(30, 720), up: 420);
          final stood = scrollOf(tester).pixels;

          backend.write(ChatState.search.id, [reply(_words(31, 720))]);
          await turnTo(tester, phoneSideways);

          expect(scrollOf(tester).pixels, moreOrLessEquals(stood, epsilon: 1));
        },
      );
    },
  );

  testWidgets(
    'Given a long chat opened days up on a phone 412 px wide, read at the foot of what it read there, the page after it on its way, '
    'when the phone is turned as that page comes in, '
    'then the first message you read stays where it stood.',
    (tester) async {
      final backend = longSearch();
      hold(tester, phoneDrawing);
      await openScrolledUpOnThePhone(tester, backend);
      final touch = await holdTheThumbTo(tester, 'Oct 29');
      await letGo(tester, touch);
      await deliver(tester);
      await settle(tester);
      final held = Completer<void>();
      backend.threadReadsWait[ChatState.search.id] = held.future;
      await scrollToItsFoot(tester);
      final (:said, :down) = firstMessage(tester);
      final before = scrollOf(tester).maxScrollExtent;

      held.complete();
      await tester.idle();
      await turnTo(tester, phoneSideways);

      expect(scrollOf(tester).maxScrollExtent, greaterThan(before));
      expect(messageDown(tester, said), moreOrLessEquals(down, epsilon: 1));
    },
  );

  testWidgets('Given a long chat on a phone 412 px wide, open at its foot, '
      'when the phone is turned and turned back, '
      'then it stands at its foot.', (tester) async {
    await openLongChat(tester, size: phoneDrawing, scale: 1);

    await turnTo(tester, phoneSideways);
    await turnTo(tester, phoneDrawing);

    final scroll = scrollOf(tester);
    expect(scroll.pixels, scroll.minScrollExtent);
  });
}
