import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/thread.dart' show YourImage;
import 'package:ruddr_flutter/src/shell/composer_images.dart' show AttachButton;

import '../support/app.dart';
import '../support/captures.dart' show desktopDrawing;
import '../support/cut_off.dart' show cutOff, linesSaying;
import '../support/fixtures.dart' show ChatState;
import '../support/focus.dart' show rowReads;
import '../support/images.dart' show GivenImages, searchScreen;
import '../support/motion.dart';
import '../support/next_messages.dart';
import 'composer_test.dart' show written;

// What you send in a new chat before its agent started is kept as its first
// message is, goes after it, in order, and shows on its way under it (A635;
// chat.md, *Your message shows as you send it*). The phone's:
// `test/phone/new_chat_next_message_test.dart`.

const _first = 'Count the free berths.';
const _second = 'Both quays, please.';
const _third = 'And the pontoon.';

void main() {
  group(
    'Given a new chat that you sent Count the free berths., Both quays, please. and And the pontoon. with no connection,',
    () {
      late NewChatApart ruddr;

      setUp(() => ruddr = NewChatApart(desktopDrawing));

      Future<void> given(WidgetTester tester) async {
        await ruddr.opensNewChat(tester);
        cutOff(ruddr.server);
        await ruddr.sends(tester, [_first, _second, _third]);
      }

      testWidgets(
        'when nothing of them can go, '
        'then the three stand in its thread in that order, and its box is empty.',
        (tester) async {
          await given(tester);

          expect(
            [
              ...bubblesOf(tester, [_third, _second, _first]),
              'box: ${written(tester)}',
            ],
            [_first, _second, _third, 'box: '],
          );
        },
      );

      testWidgets(
        'when the connection is back, '
        'then one chat starts on the first, and gets the other two after it, in order.',
        (tester) async {
          await given(tester);

          await ruddr.isBack(tester);

          expect(ruddr.took, ['starts on $_first', _second, _third]);
        },
      );

      testWidgets(
        'when you quit Ruddr, and open it with the connection back, '
        'then one chat starts on the first, and gets the other two after it, in order.',
        (tester) async {
          await given(tester);

          await ruddr.quits(tester);
          await ruddr.isBack(tester);
          await ruddr.opens(tester);

          expect(ruddr.took, ['starts on $_first', _second, _third]);
        },
      );

      testWidgets(
        'when you quit Ruddr, open it with the connection still gone, and open the new chat, '
        'then the three stand in its thread in that order.',
        (tester) async {
          await given(tester);

          await ruddr.quits(tester);
          await ruddr.opens(tester);
          await ruddr.opensItsRow(tester);

          expect(bubblesOf(tester, [_third, _second, _first]), [
            _first,
            _second,
            _third,
          ]);
        },
      );

      testWidgets(
        'when the connection is back, and the server refuses its start, '
        'then its box holds the three again, in that order.',
        (tester) async {
          await given(tester);
          ruddr.server.launchRefusal = 'no room for another agent';

          await ruddr.isBack(tester);

          expect(written(tester), '$_first\n\n$_second\n\n$_third');
        },
      );

      testWidgets(
        'when you quit Ruddr, and open it and the new chat over a day later, the connection back, '
        'then its box holds the three again, in that order, and nothing went.',
        (tester) async {
          await given(tester);

          await ruddr.quits(tester);
          ruddr.waitsADay();
          await ruddr.isBack(tester);
          await ruddr.opens(tester);
          await ruddr.opensItsRow(tester);

          expect(
            [...ruddr.took, written(tester)],
            ['$_first\n\n$_second\n\n$_third'],
          );
        },
      );

      testWidgets('when you leave it, '
          'then its row reads the last of them.', (tester) async {
        await given(tester);

        await showChat(tester, ChatState.search.id);

        expect(rowReads(tester, 'New chat').line, _third);
      });

      testWidgets(
        'when the connection is back, and its chat takes its place, '
        'then its thread reads the three once each, in that order.',
        (tester) async {
          await given(tester);

          await ruddr.isBack(tester);

          expect(bubblesOf(tester, [_third, _second, _first]), [
            _first,
            _second,
            _third,
          ]);
        },
        // The second can stand above the first until the chat's agent takes
        // them, though the server gets them in order: mended in the next part.
        skip: true,
      );
    },
  );

  group(
    'Given a new chat that you sent Count the free berths., Both quays, please. and And the pontoon. with no connection, the server getting the first alone, and Ruddr closed before its answer,',
    () {
      late NewChatApart ruddr;

      setUp(() => ruddr = NewChatApart(desktopDrawing));

      Future<void> given(WidgetTester tester) async {
        await ruddr.opensNewChat(tester);
        cutOff(ruddr.server);
        await ruddr.sends(tester, [_first, _second, _third]);
        await ruddr.quits(tester);
        await ruddr.tookItsStart();
        await ruddr.isBack(tester);
      }

      testWidgets(
        'when you open it, its chats listed before what waited goes on, '
        'then that chat gets the other two, in order, and no other starts.',
        (tester) async {
          await given(tester);

          await ruddr.opensOnItsChats(tester);

          expect(ruddr.took, ['starts on $_first', _second, _third]);
        },
      );

      testWidgets(
        'when you open it, its chats listed only once what waited goes on, '
        'then that chat gets the other two, in order, and no other starts.',
        (tester) async {
          await given(tester);

          await ruddr.opensBeforeItsChats(tester);

          expect(ruddr.took, ['starts on $_first', _second, _third]);
        },
      );
    },
  );

  testWidgets(
    'Given a new chat that you sent Count the free berths., Both quays, please. and And the pontoon. with no connection, the server getting the first alone, and Ruddr closed before its answer, '
    'when you open Ruddr over a day later, and then that chat, '
    'then its box holds the other two, in order, saying why, and nothing more went.',
    (tester) async {
      final ruddr = NewChatApart(desktopDrawing);
      await ruddr.opensNewChat(tester);
      cutOff(ruddr.server);
      await ruddr.sends(tester, [_first, _second, _third]);
      await ruddr.quits(tester);
      await ruddr.tookItsStart();
      ruddr.waitsADay();
      await ruddr.isBack(tester);

      await ruddr.opensOnItsChats(tester);
      await ruddr.opensItsRow(tester);

      expect(
        [
          ...ruddr.took,
          'box: ${written(tester)}',
          find.textContaining('It waited over a day.').evaluate().length,
        ],
        ['starts on $_first', 'box: $_second\n\n$_third', 1],
      );
    },
  );

  testWidgets(
    'Given a new chat that you sent Count the free berths. and then !ls docks with no connection, '
    'when the connection is back, '
    'then its chat gets the command once, and nothing stands on its way.',
    (tester) async {
      final ruddr = NewChatApart(desktopDrawing);
      await ruddr.opensNewChat(tester);
      cutOff(ruddr.server);
      await ruddr.sends(tester, [_first, '!ls docks']);

      await ruddr.isBack(tester);

      expect(ruddr.took, ['starts on $_first', '!ls docks']);
      expect(linesSaying('On its way'), 0);
    },
  );

  testWidgets(
    'Given a new chat that you sent Count the free berths. and then Like this: with a picture, with no connection, '
    'when you quit Ruddr, and open it with the connection back, '
    'then its chat gets the picture with those words.',
    (tester) async {
      final ruddr = NewChatApart(
        desktopDrawing,
        overrides: [
          GivenImages(
            files: [YourImage(name: 'belt.png', bytes: searchScreen())],
          ).override,
        ],
      );
      await ruddr.opensNewChat(tester);
      cutOff(ruddr.server);
      await ruddr.sends(tester, [_first]);
      await writeInComposer(tester, 'Like this:');
      await tester.tap(find.byType(AttachButton));
      await deliver(tester);
      await settle(tester);
      await ctrlEnter(tester);
      await settle(tester);

      await ruddr.quits(tester);
      await ruddr.isBack(tester);
      await ruddr.opens(tester);

      expect(
        [
          for (final (_, words) in ruddr.server.sent) words.split(' [').first,
          for (final (_, image) in ruddr.server.sentImages) image.name,
        ],
        ['Like this:', 'belt.png'],
      );
    },
  );
}
