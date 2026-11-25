import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/home.dart';
import 'package:ruddr_flutter/src/shell/providers_panel.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';

import '../support/machine.dart';
import '../support/machine_fixtures.dart';

// Providers as the phone's sheet (design page 24, `#p-pprov`; machine.md,
// *Two panels*, *Providers*; A125), from the vendors' half of Home's foot.

/// Reset now in Providers' Resets row.
final resetNow = inProvidersPanel(
  find.ancestor(of: find.text('Reset now'), matching: find.byType(Button)),
);

/// What [finder] finds in Reset now's confirm.
Finder inResetSheet(Finder finder) =>
    find.descendant(of: find.byType(ResetSheet), matching: finder);

void main() {
  group("Given design page 24's providers, Codex's account holding 2 resets,", () {
    late FakeBackend backend;

    setUp(() {
      backend = FakeBackend(machine: ProvidersDrawn.machine);
    });

    testWidgets("when you tap the vendors' half of Home's foot, "
        'then the Providers panel rises as a sheet across the screen.', (
      tester,
    ) async {
      await showPhone(tester, backend);

      await openProvidersSheet(tester);

      final screen = tester.getRect(find.byType(Home));
      final sheet = tester.getRect(providersPanel);
      expect((sheet.left, sheet.right), (screen.left, screen.right));
      // To the screen's foot, as zoomed sizes add up to it (L128).
      expect(sheet.bottom, greaterThanOrEqualTo(screen.bottom - 1e-9));
    });

    testWidgets(
      "when you tap the vendors' half of Home's foot, "
      "then the sheet reads each vendor and its windows, Add a subscription under Claude's, Codex's week saying under its bar when it runs out at this pace, then its 2 resets.",
      (tester) async {
        await showPhone(tester, backend);

        await openProvidersSheet(tester);

        expect(providersWords(tester), [
          'Providers',
          'Claude',
          'read 2 min ago',
          '5 h',
          '82% left',
          'resets in 3h 12m',
          'Week',
          '53% left',
          'resets in 2d 20h',
          'Fable',
          '100% left',
          'resets in 2d 20h',
          'Add a subscription',
          'Codex',
          'read 1 min ago',
          'Week',
          '68% left',
          'resets in 6d 7h · at this pace, out Sun 02:35',
          'Resets',
          '2 available',
          'Reset now',
        ]);
      },
    );

    testWidgets("when you tap the vendors' half of Home's foot, "
        "then Codex's week's words sit under its bar, from the bar's start.", (
      tester,
    ) async {
      await showPhone(tester, backend);

      await openProvidersSheet(tester);

      final bar = tester.getRect(barBeside(tester, '68% left'));
      final words = tester.getRect(
        inProvidersPanel(
          find.text('resets in 6d 7h · at this pace, out Sun 02:35'),
        ),
      );
      expect(words.top, greaterThan(bar.bottom));
      expect(words.left, moreOrLessEquals(bar.left));
    });

    testWidgets(
      "when you tap the vendors' half of Home's foot, "
      "then Codex's week's pace mark stands at the share of its week still to run, 6d 7h of 7 days.",
      (tester) async {
        await showPhone(tester, backend);

        await openProvidersSheet(tester);

        final bar = tester.getRect(barBeside(tester, '68% left'));
        final mark = tester.getCenter(
          paceMarkOn(tester, barBeside(tester, '68% left')),
        );
        expect(
          mark.dx,
          moreOrLessEquals(bar.left + bar.width * 151 / 168, epsilon: .5),
        );
      },
    );

    testWidgets(
      "when you tap the vendors' half of Home's foot and then Reset now, "
      "then its confirm rises, asking Reset Codex's windows?, with none used yet.",
      (tester) async {
        await showPhone(tester, backend);
        await openProvidersSheet(tester);

        await tapInProviders(tester, resetNow);

        expect(
          (
            head: tester.any(inResetSheet(find.text("Reset Codex's windows?"))),
            used: backend.codexResets,
          ),
          (head: true, used: 0),
        );
      },
    );

    testWidgets(
      "when you tap the vendors' half of Home's foot, Reset now, and Reset now in its confirm, "
      "then the confirm goes and Codex's resets read 1 available.",
      (tester) async {
        await showPhone(tester, backend);
        await openProvidersSheet(tester);
        await tapInProviders(tester, resetNow);

        await tapInProviders(tester, inResetSheet(find.text('Reset now')));

        expect(
          (
            confirm: tester.any(find.byType(ResetSheet)),
            used: backend.codexResets,
            count: tester.any(inProvidersPanel(find.text('1 available'))),
          ),
          (confirm: false, used: 1, count: true),
        );
      },
    );
  });

  testWidgets(
    "Given Claude's windows as design page 24 draws them, and Codex not read yet, "
    "when you tap the vendors' half of Home's foot, "
    'then Codex says it has no reading yet, its week reading – with no reset, and no resets.',
    (tester) async {
      await showPhone(tester, FakeBackend(machine: ProvidersDrawn.codexUnread));

      await openProvidersSheet(tester);

      final words = providersWords(tester);
      expect(words.sublist(words.indexOf('Codex')), [
        'Codex',
        'no reading yet',
        'Week',
        '–',
      ]);
    },
  );
}
