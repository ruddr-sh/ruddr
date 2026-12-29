import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/machine.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

import '../shell/providers_unconfirmed_test.dart'
    show addingSays, fillInSecond, secondRefused;
import '../shell/subscription_pick_test.dart' show openOn;
import '../support/app.dart' show deliver;
import '../support/captures.dart';
import '../support/limits_fixtures.dart';
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/picker_fixtures.dart';
import '../support/system.dart';
import '../support/templates.dart' show buttonSaying;
import '../support/threads.dart' show restOn;
import 'machine_test.dart' show pageBackend;

// Captures of a Claude subscription added while Claude is slow to answer
// (S779), for the coordinator: Add as it asks Claude, and with Second added
// unconfirmed; Providers with Second unconfirmed, combined and opened; Second
// refused after all, on the desktop and on the phone; and the lines of a
// chat whose subscription went.

/// Design page 32's Claude, Second's token not confirmed yet and nothing
/// read of it.
final Machine _secondUnconfirmed = ProvidersDrawn.machine.copyWith(
  subscriptions: [
    SubscriptionsDrawn.machine.subscriptions.first,
    Subscription(
      vendor: SubscriptionsDrawn.machine.subscriptions.first.vendor,
      name: 'Second',
      id: 2,
      plan: SubscriptionPlan.max,
      unconfirmedSince: ProvidersDrawn.now,
    ),
  ],
);

void main() {
  testWidgets('Given Claude still to answer of a token, in the light theme, '
      'when you add Second and the window is captured, '
      'then the capture shows Add asking Claude.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await showDesktop(
      tester,
      pageBackend(ProvidersDrawn.machine)
        ..subscriptionHeld = Completer<void>().future,
    );
    await openProvidersPanel(tester, claudeMark);
    await fillInSecond(tester);

    await tapInProviders(tester, inAdding(buttonSaying('Add')));
    await captureWindow(tester, 's779-add-asking.light');

    expect(addingSays(tester).buttons, ['Cancel', 'Asking Claude…']);
  });

  testWidgets(
    "Given a Claude that doesn't answer in time of a token, in the light theme, "
    'when you add Second and the window is captured, '
    'then the capture shows Second added, its token not confirmed yet.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showDesktop(
        tester,
        pageBackend(ProvidersDrawn.machine)..subscriptionUnconfirmed = true,
      );
      await openProvidersPanel(tester, claudeMark);
      await fillInSecond(tester);

      await tapInProviders(tester, inAdding(buttonSaying('Add')));
      await deliver(tester);
      await captureWindow(tester, 's779-add-unconfirmed.light');

      expect(addingSays(tester).buttons, ['Done']);
    },
  );

  testWidgets(
    "Given a Claude that doesn't answer in time of a token, in the dark theme, "
    'when you add Second and the window is captured, '
    'then the capture shows Second added, its token not confirmed yet.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showDesktop(
        tester,
        pageBackend(ProvidersDrawn.machine)..subscriptionUnconfirmed = true,
      );
      await openProvidersPanel(tester, claudeMark);
      await fillInSecond(tester);

      await tapInProviders(tester, inAdding(buttonSaying('Add')));
      await deliver(tester);
      await captureWindow(tester, 's779-add-unconfirmed.dark');

      expect(addingSays(tester).buttons, ['Done']);
    },
  );

  testWidgets(
    "Given Second kept, its token not confirmed yet, in the light theme, "
    'when Providers opens from Claude and the window is captured, '
    'then the capture shows Second under the combined bars, its token not confirmed yet.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showDesktop(tester, pageBackend(_secondUnconfirmed));

      await openProvidersPanel(tester, claudeMark);
      await captureWindow(tester, 's779-providers-folded.light');

      expect(
        providersWords(tester),
        contains('Second · no chats · token not confirmed yet'),
      );
    },
  );

  testWidgets(
    "Given Second kept, its token not confirmed yet, in the light theme, "
    "when Claude's row opens and the window is captured, "
    "then the capture shows Second's head saying so.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showDesktop(tester, pageBackend(_secondUnconfirmed));
      await openProvidersPanel(tester, claudeMark);

      await tapInProviders(tester, inProvidersPanel(find.text('Claude')));
      await captureWindow(tester, 's779-providers-open.light');

      expect(providersWords(tester), contains('token not confirmed yet'));
    },
  );

  testWidgets('Given Second refused after it was added, in the light theme, '
      'when Providers opens, the pointer rests on Second and the window is captured, '
      'then the capture shows why, with Add again and Remove.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await showDesktop(tester, pageBackend(secondRefused()));
    await openProvidersPanel(tester, claudeMark);

    await restOn(tester, inProvidersPanel(find.text('Second')));
    await captureWindow(tester, 's779-providers-refused.light');

    expect(providersWords(tester), contains("Claude didn't accept this token"));
  });

  testWidgets('Given Second refused after it was added, in the dark theme, '
      'when Providers opens, the pointer rests on Second and the window is captured, '
      'then the capture shows why, with Add again and Remove.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await showDesktop(tester, pageBackend(secondRefused()));
    await openProvidersPanel(tester, claudeMark);

    await restOn(tester, inProvidersPanel(find.text('Second')));
    await captureWindow(tester, 's779-providers-refused.dark');

    expect(providersWords(tester), contains("Claude didn't accept this token"));
  });

  testWidgets(
    "Given the phone, and a Claude that doesn't answer in time of a token, in the light theme, "
    'when you add Second and the window is captured, '
    'then the capture shows Second added, its token not confirmed yet.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showPhone(
        tester,
        pageBackend(ProvidersDrawn.machine)..subscriptionUnconfirmed = true,
      );
      await openProvidersSheet(tester);
      await fillInSecond(tester);

      await tapInProviders(tester, inAdding(buttonSaying('Add')));
      await deliver(tester);
      await captureWindow(tester, 's779-phone-unconfirmed.light');

      expect(addingSays(tester).buttons, ['Done']);
    },
  );

  testWidgets(
    'Given a Claude that refuses a token after it was added, in the light theme, '
    'when you add Second and the window is captured, '
    'then the capture shows why, with Add again.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = pageBackend(ProvidersDrawn.machine)
        ..subscriptionUnconfirmed = true;
      await showDesktop(tester, backend);
      await openProvidersPanel(tester, claudeMark);
      await fillInSecond(tester);

      await tapInProviders(tester, inAdding(buttonSaying('Add')));
      backend.answersSubscription(1, refused: 401);
      await deliver(tester);
      await captureWindow(tester, 's779-add-refused.light');

      expect(addingSays(tester).buttons, ['Cancel', 'Add again']);
    },
  );

  testWidgets('Given Second refused after it was added, in the light theme, '
      "when Providers' sheet opens on the phone and the window is captured, "
      'then the capture shows why, with Add again.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await showPhone(tester, pageBackend(secondRefused()));

    await openProvidersSheet(tester);
    await captureWindow(tester, 's779-phone-refused.light');

    expect(providersWords(tester), contains("Claude didn't accept this token"));
  });

  testWidgets(
    'Given Design pages, pinned to Second as you removed it, then on Third as Claude refused its token, in the light theme, '
    'when the window is captured, '
    'then the capture shows both lines.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      setDesktopDrawingSize(tester);
      await openOn(
        tester,
        LimitsPin.backend(
          LimitsPin.designPagesOn('Main'),
          subscriptions: [LimitsPin.main],
          thread: [
            ...PickerPage.thread,
            SubscriptionChange(
              id: 'switch:1',
              at: LimitsPin.now,
              ranOut: false,
              subscription: 'Second',
              went: SubscriptionWent.removed,
              runsNextOn: 'Main',
            ),
            SubscriptionChange(
              id: 'switch:2',
              at: LimitsPin.now,
              ranOut: false,
              subscription: 'Third',
              went: SubscriptionWent.refused,
              runsNextOn: 'Main',
            ),
          ],
        ),
        PickerPage.designPages.id,
      );

      final size = await captureWindow(tester, 's779-lines.light');

      expect(size, desktopDrawing);
    },
  );
}
