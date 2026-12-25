import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/pairing.dart';
import 'package:ruddr_flutter/src/shell/on_its_way.dart' show onItsWayAfter;

import '../support/first_minutes.dart';
import '../support/fixtures.dart' show MadeUp;
import '../support/focus.dart' show chatRowOf;
import '../support/machine.dart' show showDesktop;

// On Linux, the window comes while your keyring asks for its password, and
// says what it waits for (A542): in Ruddr's stop on a first start, else in
// the chat's place, or the list's in a window as narrow as the phone's frame.
// Nothing is read until you answer, so no list says that it reads.

final linux = TargetPlatformVariant.only(TargetPlatform.linux);

/// Whether [words] stand in the window, once.
bool says(String words) => find.text(words).evaluate().length == 1;

void main() {
  testWidgets(
    "Given Linux's first start, the keyring asking for its password, "
    'when the window opens, '
    "then Ruddr's stop says that your keyring is locked, and who asks, with nothing to press.",
    (tester) async {
      final backend = notAnsweringYet()..pairing.value = AppPairing.locked;

      await startFirst(tester, backend);
      await letItMove(tester);

      expect(firstSays(tester), [
        'Your keyring is locked',
        'Your computer asks for its password.',
      ]);
    },
    variant: linux,
  );

  testWidgets("Given Linux's first start, the keyring asking for its password, "
      'when you answer it, '
      "then Ruddr's stop goes on to set Ruddr up.", (tester) async {
    final backend = notAnsweringYet()..pairing.value = AppPairing.locked;
    await startFirst(tester, backend);
    await letItMove(tester);

    backend.pairing.value = AppPairing.unknown;
    await letItMove(tester);

    expect(firstSays(tester).first, 'Setting up Ruddr');
  }, variant: linux);

  group(
    'Given the window past its first start on Linux, its server holding Docs pass, and the keyring asking for its password,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = notAnsweringYet(chats: [MadeUp.docsPass])
          ..pairing.value = AppPairing.locked;
      });

      testWidgets(
        "when it opens, then the chat's place says that your keyring is locked, and who asks.",
        (tester) async {
          await startFirst(tester, backend, later: true);
          await letItMove(tester);

          expect(
            [
              says('Your keyring is locked'),
              says('Your computer asks for its password.'),
            ],
            [true, true],
          );
        },
        variant: linux,
      );

      testWidgets(
        'when it has stood as long as a wait holds before it shows, then no list says that it reads your chats.',
        (tester) async {
          await startFirst(tester, backend, later: true);

          await tester.pump(onItsWayAfter);
          await letItMove(tester);

          expect(find.textContaining('Reading your chats').evaluate(), isEmpty);
        },
        variant: linux,
      );

      testWidgets(
        'when you answer it, and the server lists its chats, then the window has them, and says nothing of the keyring.',
        (tester) async {
          await startFirst(tester, backend, later: true);
          await letItMove(tester);

          backend.pairing.value = AppPairing.paired;
          await answerWith(tester, backend, readingWith());
          await letItMove(tester);

          expect(
            [
              chatRowOf('Docs pass').evaluate().length,
              says('Your keyring is locked'),
            ],
            [1, false],
          );
        },
        variant: linux,
      );

      testWidgets(
        "when it opens as narrow as the phone's frame, then the list's place says that your keyring is locked, and who asks.",
        (tester) async {
          await showDesktop(tester, backend, window: const Size(500, 700));
          await letItMove(tester);

          expect(
            [
              says('Your keyring is locked'),
              says('Your computer asks for its password.'),
            ],
            [true, true],
          );
        },
        variant: linux,
      );
    },
  );
}
