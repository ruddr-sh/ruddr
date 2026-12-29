import 'package:flutter_test/flutter_test.dart';

import '../shell/composer_test.dart' show written;
import '../support/cut_off.dart' show cutOff;
import '../support/next_messages.dart';
import '../support/phone.dart' show phoneDrawing;

// What you send on the phone in a new chat before its agent started (A635), as
// on the desktop: `test/shell/new_chat_next_message_test.dart`.

const _first = 'Count the free berths.';
const _second = 'Both quays, please.';
const _third = 'And the pontoon.';

void main() {
  group(
    'Given a new chat on the phone that you sent Count the free berths., Both quays, please. and And the pontoon. with no connection,',
    () {
      late NewChatApart ruddr;

      setUp(() => ruddr = NewChatApart(phoneDrawing));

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
    },
  );

  group(
    'Given a new chat that you sent Count the free berths., Both quays, please. and And the pontoon. with no connection, the server getting the first alone, and Ruddr closed before its answer,',
    () {
      late NewChatApart ruddr;

      setUp(() => ruddr = NewChatApart(phoneDrawing));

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
}
