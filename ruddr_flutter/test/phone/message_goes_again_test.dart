import 'package:flutter_test/flutter_test.dart';

import '../shell/composer_test.dart' show written;
import '../shell/on_its_way_test.dart' show send;
import '../shell/queue_test.dart' as queue;
import '../support/app.dart';
import '../support/cut_off.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/semantics.dart';

// A message sent on the phone while its computer can't be reached goes by
// itself once it's back, as on the desktop (A515; chat.md, *Your message
// shows as you send it*): the chat's one thread, in the phone's screen.

final _search = ChatState.search.id;

/// Opens Search at rest on the phone, on [backend], with [sends] the
/// device's file.
Future<void> _open(
  WidgetTester tester,
  CutOff backend,
  SendsOnDevice sends,
) async {
  setPhoneDrawingSize(tester);
  await pumpApp(
    tester,
    backend: backend,
    overrides: cutOffStart(backend, sends: sends),
  );
  await queue.showChat(tester, _search);
}

void main() {
  readsSemantics();

  group(
    'Given Search open at rest on the phone, and "B it is." sent from its composer with the computer out of reach,',
    () {
      late CutOff backend;
      late SendsOnDevice sends;

      setUp(() {
        backend = CutOff(
          chats: ChatState.atRest,
          threads: {_search: ChatState.searchThread},
          clock: drawingClock(),
        );
        sends = SendsOnDevice();
      });

      Future<void> sendOutOfReach(WidgetTester tester) async {
        await _open(tester, backend, sends);
        backend.goAway();
        await send(tester, 'B it is.');
      }

      testWidgets('when a minute passes with the computer still away, '
          'then it says On its way, with Cancel, and never Not sent.', (
        tester,
      ) async {
        await sendOutOfReach(tester);

        await tester.pump(const Duration(minutes: 1));

        expect(
          (
            onItsWay: linesSaying('On its way · '),
            cancel: find.text('Cancel').evaluate().length,
            notSent: linesSaying('Not sent'),
          ),
          (onItsWay: 1, cancel: 1, notSent: 0),
        );
      });

      testWidgets('when the computer is back, '
          'then Search has it once, and nothing is said under it.', (
        tester,
      ) async {
        await sendOutOfReach(tester);

        await comeBack(tester, backend);

        expect(
          (
            sent: '${backend.sent}',
            shown: queue.inThread('B it is.').evaluate().length,
            onItsWay: linesSaying('On its way'),
          ),
          (sent: '${[(_search, 'B it is.')]}', shown: 1, onItsWay: 0),
        );
      });

      testWidgets('when Cancel is tapped and the computer is back, '
          'then its words are in the composer, and never reached it.', (
        tester,
      ) async {
        await sendOutOfReach(tester);

        await tester.tap(find.text('Cancel'));
        await settle(tester);
        await comeBack(tester, backend);

        expect(
          (box: written(tester), reached: backend.reached.length),
          (box: 'B it is.', reached: 0),
        );
      });

      testWidgets(
        'when the system ends the app, and it starts again on its list with the computer back, '
        'then Search has it once, without being opened, and the phone keeps nothing of it.',
        (tester) async {
          await sendOutOfReach(tester);

          await closeWindow(tester);
          backend.comeBack();
          await pumpApp(
            tester,
            backend: backend,
            overrides: cutOffStart(backend, sends: sends),
          );
          await deliver(tester);
          await settle(tester);

          expect(
            (sent: '${backend.sent}', left: sends.holds),
            (sent: '${[(_search, 'B it is.')]}', left: null),
          );
        },
      );
    },
  );

  group(
    'Given "B it is.", "Then the dark theme." and "And the footer." sent from Search on the phone with the server out of reach, then "Also the" begun in its composer,',
    () {
      late CutOff backend;
      late SendsOnDevice sends;

      setUp(() {
        backend = CutOff(
          chats: ChatState.atRest,
          threads: {_search: ChatState.searchThread},
          clock: drawingClock(),
        );
        sends = SendsOnDevice();
      });

      Future<void> sendThree(WidgetTester tester) async {
        await _open(tester, backend, sends);
        backend.goAway();
        await send(tester, 'B it is.');
        await send(tester, 'Then the dark theme.');
        await send(tester, 'And the footer.');
        await writeInComposer(tester, 'Also the');
        await tester.pump(const Duration(seconds: 1));
      }

      testWidgets(
        'when the app closes, and starts again over a day later with the server back, '
        'then the composer holds the three in the order they were written, above what was begun.',
        (tester) async {
          await sendThree(tester);

          await closeWindow(tester);
          sends.waitADay();
          backend.comeBack();
          await _open(tester, backend, sends);
          await settle(tester);

          expect(
            written(tester),
            'B it is.\n\nThen the dark theme.\n\nAnd the footer.\n\nAlso the',
          );
        },
      );
    },
  );
}
