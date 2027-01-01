import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart' show ProviderScope;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/phone/app_bar.dart' show PhoneAppBar;
import 'package:ruddr_flutter/src/theme/form_factor.dart';
import 'package:ruddr_flutter/src/theme/theme.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/keys.dart' show tipSays;
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/phone_decision.dart';
import '../support/phone_decision_fixtures.dart';
import '../support/thread_fixtures.dart';
import '../support/threads.dart' show showThreads;
import 'package:ruddr_flutter/src/widgets/tip.dart' show Tip, TipLayer;

// Every icon has a tip (navigation.md, rule 1; L270): an icon button shows
// its label as its tip, or the tip it's given with the keys that do what
// it does, on hover on the desktop and on a long press on the phone,
// through the app's one Tip, and none shows two.

/// [button], or any control, alone on the light theme's page, in
/// [formFactor], on the phone for the phone's.
Widget alone(FormFactor formFactor, Widget button) => ProviderScope(
  overrides: [
    onPhoneProvider.overrideWithValue(formFactor == FormFactor.phone),
  ],
  child: MaterialApp(
    theme: AppTheme.light,
    // The window's one tip, as the app's root holds it.
    builder: (context, child) => TipLayer(child: child!),
    home: FormFactorScope(
      formFactor: formFactor,
      child: Scaffold(body: Center(child: button)),
    ),
  ),
);

/// The icon button [label] the app draws.
Finder ghost(String label) => find.byWidgetPredicate(
  (widget) => widget is IconButtonGhost && widget.label == label,
);

/// The icon button [label] in the phone's app bar.
Finder inAppBar(String label) =>
    find.descendant(of: find.byType(PhoneAppBar), matching: ghost(label));

/// The labels of the icon buttons drawn that show other than one tip: their
/// own, or one over them too. On the phone, a tip shows only where a long
/// press or a tap shows it ([Tip.onPhone], [Tip.onPhoneTap]).
List<String> notTippedOnce(WidgetTester tester, {required bool onPhone}) {
  final tips = find.byWidgetPredicate(
    (widget) =>
        widget is Tip && (!onPhone || widget.onPhone || widget.onPhoneTap),
  );
  return [
    for (final element in find.byType(IconButtonGhost).evaluate())
      if ([
            find.ancestor(
              of: find.byElementPredicate((each) => each == element),
              matching: tips,
            ),
            find.descendant(
              of: find.byElementPredicate((each) => each == element),
              matching: tips,
            ),
          ].fold(0, (tips, each) => tips + each.evaluate().length) !=
          1)
        (element.widget as IconButtonGhost).label,
  ];
}

void main() {
  testWidgets('Given Measure now, an icon button, on the desktop, '
      'when the pointer rests on it, '
      'then its tip says Measure now.', (tester) async {
    await tester.pumpWidget(
      alone(
        FormFactor.desktop,
        IconButtonGhost(
          glyph: Glyphs.reload,
          label: 'Measure now',
          onPressed: () {},
        ),
      ),
    );
    final mouse = await mouseIn(tester);

    await mouse.moveTo(tester.getCenter(ghost('Measure now')));
    await tester.pump();

    expect(tipSays(ghost('Measure now'), 'Measure now'), findsOneWidget);
  });

  testWidgets('Given Measure now, an icon button, on the phone, '
      'when it is pressed long, '
      'then its tip says Measure now.', (tester) async {
    await tester.pumpWidget(
      alone(
        FormFactor.phone,
        IconButtonGhost(
          glyph: Glyphs.reload,
          label: 'Measure now',
          onPressed: () {},
        ),
      ),
    );

    await tester.longPress(ghost('Measure now'));
    await tester.pump();

    expect(tipSays(ghost('Measure now'), 'Measure now'), findsOneWidget);
  });

  testWidgets(
    'Given Open in VS Code, an icon button given the tip Open in VS Code, at line 12, on the desktop, '
    'when the pointer rests on it, '
    'then its tip says Open in VS Code, at line 12.',
    (tester) async {
      await tester.pumpWidget(
        alone(
          FormFactor.desktop,
          IconButtonGhost(
            glyph: Glyphs.pop,
            label: 'Open in VS Code',
            tip: 'Open in VS Code, at line 12',
            onPressed: () {},
          ),
        ),
      );
      final mouse = await mouseIn(tester);

      await mouse.moveTo(tester.getCenter(ghost('Open in VS Code')));
      await tester.pump();

      expect(
        tipSays(ghost('Open in VS Code'), 'Open in VS Code, at line 12'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Given New page, an icon button that Ctrl+Shift+P does, on the desktop, '
    'when the pointer rests on it, '
    'then its tip says New page and names Ctrl+Shift+P.',
    (tester) async {
      await tester.pumpWidget(
        alone(
          FormFactor.desktop,
          IconButtonGhost(
            glyph: Glyphs.plus,
            label: 'New page',
            keys: const SingleActivator(
              LogicalKeyboardKey.keyP,
              control: true,
              shift: true,
            ),
            onPressed: () {},
          ),
        ),
      );
      final mouse = await mouseIn(tester);

      await mouse.moveTo(tester.getCenter(ghost('New page')));
      await tester.pump();

      expect(
        tipSays(ghost('New page'), 'New page', keys: 'Ctrl+Shift+P'),
        findsOneWidget,
      );
    },
  );

  testWidgets("Given Home on the phone, "
      "when its app bar's + is pressed long, "
      'then its tip says New chat.', (tester) async {
    setPhoneDrawingSize(tester);
    await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
    await settle(tester);

    await tester.longPress(inAppBar('New chat'));
    await tester.pump();

    expect(tipSays(inAppBar('New chat'), 'New chat'), findsOneWidget);
  });

  testWidgets("Given P13's screen on the phone, "
      "when its app bar's More is pressed long, "
      'then its tip says More.', (tester) async {
    await showPhoneDecision(
      tester,
      PhoneDecisionPage.backend(),
      PhoneDecisionPage.p13.id,
    );

    await tester.longPress(onDecision(inAppBar('More')));
    await tester.pump();

    expect(tipSays(onDecision(inAppBar('More')), 'More'), findsOneWidget);
  });

  testWidgets("Given Search's chat on the phone, "
      "when its app bar's Back is pressed long, "
      'then its tip says Back.', (tester) async {
    setPhoneDrawingSize(tester);
    await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
    await tester.tap(find.text('Search · Larch'));
    await settle(tester);

    await tester.longPress(inAppBar('Back'));
    await tester.pump();

    expect(tipSays(inAppBar('Back'), 'Back'), findsOneWidget);
  });

  testWidgets("Given Design pages' threads in the panel, on the desktop, "
      'when they show, '
      'then every icon button stands under one tip alone.', (tester) async {
    await showThreads(tester, Threaded.backend());

    expect(notTippedOnce(tester, onPhone: false), isEmpty);
  });

  testWidgets("Given P13's screen on the phone, "
      'when it shows, '
      'then every icon button stands under one tip alone.', (tester) async {
    await showPhoneDecision(
      tester,
      PhoneDecisionPage.backend(),
      PhoneDecisionPage.p13.id,
    );

    expect(notTippedOnce(tester, onPhone: true), isEmpty);
  });
}
