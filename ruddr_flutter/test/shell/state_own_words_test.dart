import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/state.dart';
import 'package:ruddr_flutter/src/shell/state_panel.dart';

import '../support/app.dart';
import '../support/motion.dart';
import '../support/state_own_words.dart';
import '../support/state_page_fixtures.dart';
import '../support/state_strip.dart';

// A strip never stands empty (L608; state.md, *The strip*): with no
// headline it says what Ruddr knows by itself, and with nothing to say
// there's no strip.

void main() {
  group(
    'Given Sync v2 coordinating its team, with no headline and no units,',
    () {
      late FakeBackend backend;

      setUp(() => backend = StatePage.backend(state: const StateView()));

      testWidgets('when its chat shows, '
          'then no strip stands under its header.', (tester) async {
        await showStatePage(tester, backend, StatePage.syncV2.id);

        expect(stripStands(tester), isFalse);
      });

      testWidgets('when its first unit starts, '
          'then its strip says 1 unit under way, in no bold.', (tester) async {
        await showStatePage(tester, backend, StatePage.syncV2.id);

        await tellSyncV2(
          tester,
          backend,
          StateView(units: [unitAt('A1', UnitStatus.working)]),
        );

        expect(
          (stripWords(tester), stripBold(tester)),
          ('1 unit under way', ''),
        );
      });

      testWidgets('when its first unit starts, '
          'then midway its strip is sliding in, neither whole nor gone.', (
        tester,
      ) async {
        await showStatePage(tester, backend, StatePage.syncV2.id);

        backend.tellState(
          StatePage.syncV2.id,
          StateView(units: [unitAt('A1', UnitStatus.working)]),
        );
        await deliver(tester);
        await tester.pump(midMotion);
        final midway = tester.getSize(stateStrip).height;
        await letMotionEnd(tester);

        expect(midway, inExclusiveRange(0, tester.getSize(stateStrip).height));
      });

      testWidgets('when its first unit is only queued, '
          'then its strip says 1 next.', (tester) async {
        await showStatePage(tester, backend, StatePage.syncV2.id);

        await tellSyncV2(
          tester,
          backend,
          StateView(units: [unitAt('A1', UnitStatus.queued)]),
        );

        expect(stripWords(tester), '1 next');
      });
    },
  );

  group(
    'Given Sync v2 coordinating its team with no headline, one unit working, one in review, two queued, one held and one landed,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = StatePage.backend(
          state: StateView(
            blocks: [StatePage.installed],
            units: [
              unitAt('A1', UnitStatus.working),
              unitAt('A2', UnitStatus.review),
              unitAt('A3', UnitStatus.queued),
              unitAt('A4', UnitStatus.queued),
              unitAt('A5', UnitStatus.held),
              unitAt('A6', UnitStatus.landed),
            ],
          ),
        ),
      );

      testWidgets('when its chat shows, '
          'then its strip says 2 units under way, 3 next, with no time.', (
        tester,
      ) async {
        await showStatePage(tester, backend, StatePage.syncV2.id);

        expect(stripWords(tester), '2 units under way, 3 next');
        expect(onStrip(find.textContaining(':')), findsNothing);
      });

      testWidgets('when its chat shows on the phone, '
          'then its strip says 2 units under way, 3 next.', (tester) async {
        await showStatePageOnPhone(tester, backend, StatePage.syncV2.id);

        expect(stripWords(tester), '2 units under way, 3 next');
      });

      testWidgets('when its last unit lands, '
          'then its strip slides away.', (tester) async {
        await showStatePage(tester, backend, StatePage.syncV2.id);

        await tellSyncV2(
          tester,
          backend,
          StateView(
            blocks: [StatePage.installed],
            units: [unitAt('A6', UnitStatus.landed)],
          ),
        );

        expect(stripStands(tester), isFalse);
      });

      testWidgets('when its last unit lands while its state is open, '
          'then the state stays open under its strip.', (tester) async {
        await showStatePage(tester, backend, StatePage.syncV2.id);
        await openState(tester);

        await tellSyncV2(
          tester,
          backend,
          StateView(
            blocks: [StatePage.installed],
            units: [unitAt('A6', UnitStatus.landed)],
          ),
        );

        expect(
          (stripStands(tester), find.byType(StatePanel).evaluate().length),
          (true, 1),
        );
      });

      testWidgets('when its headline is written, '
          'then its strip says the headline in their place, and when.', (
        tester,
      ) async {
        await showStatePage(tester, backend, StatePage.syncV2.id);

        await tellSyncV2(
          tester,
          backend,
          StateView(
            blocks: [StatePage.headline],
            units: [unitAt('A1', UnitStatus.working)],
          ),
        );

        expect(
          (stripWords(tester), onStrip(find.text('18:40')).evaluate().length),
          (StatePage.headline.latest!.text, 1),
        );
      });
    },
  );

  testWidgets(
    'Given Sync v2 coordinating its team with a headline and one unit working, '
    'when its headline goes, '
    'then its strip says 1 unit under way.',
    (tester) async {
      final units = [unitAt('A1', UnitStatus.working)];
      final backend = StatePage.backend(
        state: StateView(blocks: [StatePage.headline], units: units),
      );
      await showStatePage(tester, backend, StatePage.syncV2.id);

      await tellSyncV2(tester, backend, StateView(units: units));

      expect(stripWords(tester), '1 unit under way');
    },
  );

  testWidgets(
    'Given Sync v2 working alone with no headline, two items under way and one next, '
    'when its chat shows, '
    'then its strip says 2 under way, 1 next.',
    (tester) async {
      final backend = StatePage.backend(
        chats: StatePage.alone,
        state: StateView(
          blocks: [itemAt('s1'), itemAt('s2'), itemAt('s3', next: true)],
        ),
      );

      await showStatePage(tester, backend, StatePage.syncV2.id);

      expect(stripWords(tester), '2 under way, 1 next');
    },
  );

  testWidgets(
    'Given Sync v2 working alone with no headline, only Installed in its state, '
    'when its chat shows, '
    'then no strip stands under its header.',
    (tester) async {
      final backend = StatePage.backend(
        chats: StatePage.alone,
        state: StateView(blocks: [StatePage.installed]),
      );

      await showStatePage(tester, backend, StatePage.syncV2.id);

      expect(stripStands(tester), isFalse);
    },
  );
}
