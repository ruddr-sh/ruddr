import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/draft_sync.dart' show draftPause;

import '../support/pressed.dart';
import '../support/pull_asks.dart';
import '../support/semantics.dart';

// An ask you give an agent on the phone is known once Ruddr, ended before it
// was answered, starts again (A646), as on the desktop:
// `test/shell/pressed_after_restart_test.dart`.

const _ask = 'Read only the tide parser.';

void main() {
  readsSemantics();

  group(
    "Given Read only the tide parser. given to Docs pass from harbor's PR #5602's row on the phone, which the server took, its answer on its way as Android ended Ruddr,",
    () {
      late FakeBackend server;
      late Asks ruddr;

      setUp(() {
        server = harborOnStudioPc();
        ruddr = Asks(server, onPhone: true);
      });

      Future<void> given(WidgetTester tester) async {
        await ruddr.opensAsk(tester);
        await writesAsk(tester, _ask);
        server.answersHeld.add(Completer<void>().future);
        await clickInSheet(tester, 'Docs pass');
        await tester.pump(const Duration(seconds: 2));
        await ruddr.quits(tester);
      }

      testWidgets(
        'when Ruddr starts again, and Ask an agent is opened on the PR, '
        'then its box holds the ask, saying that the PC may have it, and nothing went again.',
        (tester) async {
          await given(tester);

          await ruddr.opensAsk(tester);

          expect(
            (holds: askHolds(tester), asked: askedOf(server).asked),
            (holds: (words: _ask, says: true), asked: 1),
          );
        },
      );

      testWidgets('when Ruddr starts again, and Docs pass is tapped once more, '
          'then it was given the review once.', (tester) async {
        await given(tester);

        await ruddr.opensAsk(tester);
        await clickInSheet(tester, 'Docs pass');

        expect(
          (given: server.reviewsGiven.length, sends: askedOf(server)),
          (given: 1, sends: (asked: 2, ids: 1)),
        );
      });
    },
  );

  testWidgets(
    "Given Read only the tide parser. given to Docs pass from harbor's PR #5602's row on the phone, which never reached the server, and its words cleared, "
    'when Android ends Ruddr, it starts again, and Ask an agent is opened on the PR, '
    'then its box holds none of it, and says nothing of it.',
    (tester) async {
      final server = harborOnStudioPc();
      final ruddr = Asks(server, onPhone: true);
      await ruddr.opensAsk(tester);
      await writesAsk(tester, _ask);
      server.answersLost.add(Completer<void>().future);
      await clickInSheet(tester, 'Docs pass');
      tester.takeException();
      await writesAsk(tester, '');
      await tester.pump(draftPause);

      await ruddr.quits(tester);
      await ruddr.opensAsk(tester);

      final (:words, :says) = askHolds(tester);
      expect(
        (holdsIt: words == _ask, says: says),
        (holdsIt: false, says: false),
      );
    },
  );
}
