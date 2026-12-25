import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/focus.dart';
import '../support/machine.dart';
import '../support/motion.dart';
import '../support/semantics.dart';

// What a screen reader hears of a chat's row (L635): what the row shows, in
// the order you'd read it, its name, its project where the row shows it, and
// its state, then its last words, then its time and what's new.

void main() {
  readsSemantics();

  group(
    'Given Retry fix waiting on your Allow?, Design pages at work and Home at rest,',
    () {
      late FakeBackend backend;

      setUp(() => backend = FakeBackend(chats: ChatState.chats));

      testWidgets(
        'when Chats show on the desktop, '
        "then Retry fix's row says that it needs you, what it asks, its time and its count.",
        (tester) async {
          await showDesktop(tester, backend);

          expect(
            rowHeard(tester, 'Retry fix'),
            'Retry fix, pebble_sync, Needs you\n'
            'Allow? · git push origin fix/sync-retry\n'
            '14:30, 1 needs you',
          );
        },
      );

      testWidgets(
        'when Chats show on the desktop, '
        "then Design pages' row says that it works, its last words and its time.",
        (tester) async {
          await showDesktop(tester, backend);

          expect(
            rowHeard(tester, 'Design pages'),
            'Design pages, kestrel, Working\nDrawing the Projects view.\n14:20',
          );
        },
      );

      testWidgets('when Chats show on the desktop, '
          "then Home's row says its last words and its time, and no state.", (
        tester,
      ) async {
        await showDesktop(tester, backend);

        expect(
          rowHeard(tester, 'Home'),
          'Home, Larch\nThree header spacings captured.\nYesterday',
        );
      });

      testWidgets("when Larch opens in Projects, whose rows show no project, "
          "then Home's row says none.", (tester) async {
        await showDesktop(tester, backend);

        await showProject(tester, Projects.larch.id);
        await settle(tester);

        expect(
          rowHeard(tester, 'Home'),
          'Home\nThree header spacings captured.\nYesterday',
        );
      });

      testWidgets('when Home shows on the phone, '
          "then Retry fix's row says what the desktop's does.", (tester) async {
        await showPhone(tester, backend);

        expect(
          rowHeard(tester, 'Retry fix'),
          'Retry fix, pebble_sync, Needs you\n'
          'Allow? · git push origin fix/sync-retry\n'
          '14:30, 1 needs you',
        );
      });
    },
  );
}
