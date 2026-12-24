import 'dart:async';

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/star.dart';
import 'package:ruddr_flutter/src/shell/account.dart' show starRuddrLabel;
import 'package:ruddr_flutter/src/shell/rail.dart' show Rail;
import 'package:ruddr_flutter/src/shell/star_ask.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:url_launcher/url_launcher.dart' show LaunchMode;

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/focus.dart' show chatRowOf;
import '../support/links.dart';
import '../support/motion.dart';
import '../support/sign_in.dart';
import '../support/stars.dart';

// The ask for a star (stars.md, *The app asks once*; stars/p1 A, the stars
// page's In the app): a card at the foot of Chats, once the server asks,
// nothing waits on you and you've paused for 30 seconds; one click stars
// Ruddr and the card thanks you, Post on X beside its words; with no login,
// or a star GitHub refuses, Ruddr's page on GitHub opens and the card goes
// for good; and Star Ruddr behind the R until you've starred it.

void main() {
  group(
    'Given the server asking for a star as ana-dev, Docs pass and Ship 2.1 at rest with nothing waiting on you, in a desktop window,',
    () {
      late FakeBackend backend;
      late OpenedLinks links;

      setUp(() {
        links = OpenedLinks();
        backend = starBackend(
          chats: quietChats,
          ask: const StarAsk(login: 'ana-dev', asks: true),
        );
      });

      testWidgets(
        'when 30 seconds pass with nothing typed, clicked or scrolled, '
        'then the card at the foot of Chats asks "Would you star Ruddr?" with its line and Star as ana-dev (stars/p1 A).',
        (tester) async {
          await startForStars(tester, backend, links);

          await waitQuiet(tester);

          expect(starCardWords(tester), [
            'Would you star Ruddr?',
            "If it's useful to you, a star on GitHub helps other people find it.",
            'Star as ana-dev',
          ]);
        },
      );

      testWidgets('when a key is pressed 29 seconds in, '
          'then the card asks only 30 seconds after the key (stars/p1 A).', (
        tester,
      ) async {
        await startForStars(tester, backend, links);

        await tester.pump(const Duration(seconds: 29));
        await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
        await tester.pump(const Duration(seconds: 1));
        final atThirty = starCard.evaluate().length;
        await tester.pump(const Duration(seconds: 28));
        final beforeItsThirty = starCard.evaluate().length;
        await tester.pump(const Duration(seconds: 1));
        await settle(tester);

        expect(
          (
            atThirty: atThirty,
            beforeItsThirty: beforeItsThirty,
            atItsThirty: starCard.evaluate().length,
          ),
          (atThirty: 0, beforeItsThirty: 0, atItsThirty: 1),
        );
      });

      testWidgets('when a click lands 29 seconds in, '
          'then the card asks only 30 seconds after the click (stars/p1 A).', (
        tester,
      ) async {
        await startForStars(tester, backend, links);

        await tester.pump(const Duration(seconds: 29));
        await tester.tapAt(tester.getCenter(find.byType(Rail)));
        await tester.pump(const Duration(seconds: 1));
        final atThirty = starCard.evaluate().length;
        await tester.pump(const Duration(seconds: 28));
        final beforeItsThirty = starCard.evaluate().length;
        await tester.pump(const Duration(seconds: 1));
        await settle(tester);

        expect(
          (
            atThirty: atThirty,
            beforeItsThirty: beforeItsThirty,
            atItsThirty: starCard.evaluate().length,
          ),
          (atThirty: 0, beforeItsThirty: 0, atItsThirty: 1),
        );
      });

      testWidgets('when a wheel scrolls 29 seconds in, '
          'then the card asks only 30 seconds after the scroll (stars/p1 A).', (
        tester,
      ) async {
        await startForStars(tester, backend, links);
        final wheel = TestPointer(1, PointerDeviceKind.mouse);

        await tester.pump(const Duration(seconds: 29));
        await tester.sendEventToBinding(
          wheel.hover(tester.getCenter(find.byType(Rail))),
        );
        await tester.sendEventToBinding(wheel.scroll(const Offset(0, 40)));
        await tester.pump(const Duration(seconds: 1));
        final atThirty = starCard.evaluate().length;
        await tester.pump(const Duration(seconds: 28));
        final beforeItsThirty = starCard.evaluate().length;
        await tester.pump(const Duration(seconds: 1));
        await settle(tester);

        expect(
          (
            atThirty: atThirty,
            beforeItsThirty: beforeItsThirty,
            atItsThirty: starCard.evaluate().length,
          ),
          (atThirty: 0, beforeItsThirty: 0, atItsThirty: 1),
        );
      });

      testWidgets(
        'when the card grows in, '
        "then it grows from the list's foot, partly midway and whole by motion.md's limit, Docs pass's row standing where it stood.",
        (tester) async {
          await startForStars(tester, backend, links);
          final rowAt = tester.getTopLeft(chatRowOf('Docs pass')).dy;

          await tester.pump(starQuiet);
          await tester.pump();
          await tester.pump(midMotion);
          final midway = drawnShareOf(tester, starCard);
          await tester.pump(motionLimit - midMotion);
          await tester.pump();

          expect(
            (
              midway: midway > 0 && midway < 1,
              atLimit: drawnShareOf(tester, starCard),
              row: tester.getTopLeft(chatRowOf('Docs pass')).dy,
            ),
            (midway: true, atLimit: 1.0, row: rowAt),
          );
        },
      );

      testWidgets(
        "when the card asks, then its star is drawn in the button's ink, never in gold (stars.md).",
        (tester) async {
          await startForStars(tester, backend, links);

          await waitQuiet(tester);

          expect(
            tester.widget<Glyph>(inStarCard(findGlyph(Glyphs.star))).color,
            Palette.of(tester.element(starCard)).ink,
          );
        },
      );

      testWidgets('when Star as ana-dev is clicked, '
          'then the server is asked for the star.', (tester) async {
        await startForStars(tester, backend, links);
        await waitQuiet(tester);

        await clickAndSettle(tester, inStarCard(find.text('Star as ana-dev')));

        expect(backend.starCalls, ['star']);
      });

      testWidgets(
        'when Star as ana-dev is clicked, '
        'then the card says "Thank you!", its line and Post on X (stars/p2; the coordinator\'s word on A452).',
        (tester) async {
          await startForStars(tester, backend, links);
          await waitQuiet(tester);

          await clickAndSettle(
            tester,
            inStarCard(find.text('Star as ana-dev')),
          );

          expect(starCardWords(tester), [
            'Thank you!',
            'If you feel like it, mention @ruddr_sh in a post on X for more people to find us!',
            'Post on X',
          ]);
        },
      );

      testWidgets(
        'when Star as ana-dev is clicked, '
        "then the ask turns into the thanks in place, the two crossing midway and the thanks alone by motion.md's limit.",
        (tester) async {
          await startForStars(tester, backend, links);
          await waitQuiet(tester);

          await tester.tap(inStarCard(find.text('Star as ana-dev')));
          await tester.pump();
          await tester.pump();
          await tester.pump(midMotion);
          final midway = (
            ask: opacityOf(
              tester,
              inStarCard(find.text('Would you star Ruddr?')),
            ),
            thanks: opacityOf(tester, inStarCard(find.text('Thank you!'))),
          );
          await tester.pump(motionLimit - midMotion);
          await tester.pump();

          expect(
            (
              crossing:
                  midway.ask > 0 &&
                  midway.ask < 1 &&
                  midway.thanks > 0 &&
                  midway.thanks < 1,
              asks: inStarCard(
                find.text('Would you star Ruddr?'),
              ).evaluate().length,
              thanks: inStarCard(find.text('Thank you!')).evaluate().length,
            ),
            (crossing: true, asks: 0, thanks: 1),
          );
        },
      );

      testWidgets(
        "when Star as ana-dev is clicked while GitHub hasn't answered, "
        "then the card still asks, its button faded (A452's answer 4).",
        (tester) async {
          await startForStars(tester, backend, links);
          await waitQuiet(tester);
          backend.starHeld = Completer();
          addTearDown(() => backend.starHeld!.complete());

          await clickAndSettle(
            tester,
            inStarCard(find.text('Star as ana-dev')),
          );

          expect(
            (
              words: starCardWords(tester).first,
              pressable:
                  tester
                      .widget<Button>(
                        inStarCard(
                          find.widgetWithText(Button, 'Star as ana-dev'),
                        ),
                      )
                      .onPressed !=
                  null,
            ),
            (words: 'Would you star Ruddr?', pressable: false),
          );
        },
      );

      testWidgets(
        'when the card thanks you and Post on X is clicked, '
        'then a new post opens in your browser with only "@ruddr_sh " in it.',
        (tester) async {
          await startForStars(tester, backend, links);
          await waitQuiet(tester);
          await clickAndSettle(
            tester,
            inStarCard(find.text('Star as ana-dev')),
          );

          await clickAndSettle(tester, inStarCard(find.text('Post on X')));

          expect(links.opened, [
            (
              Uri.parse('https://x.com/intent/post?text=%40ruddr_sh%20'),
              LaunchMode.externalApplication,
            ),
          ]);
        },
      );

      testWidgets('when the card thanks you and 20 seconds pass, '
          'then it folds away (stars.md).', (tester) async {
        await startForStars(tester, backend, links);
        await waitQuiet(tester);
        await clickAndSettle(tester, inStarCard(find.text('Star as ana-dev')));

        await tester.pump(starThanksStays);
        await settle(tester);

        expect(starCard, findsNothing);
      });

      testWidgets(
        'when the card thanks you and the pointer rests on it for 20 seconds, '
        'then it stays open.',
        (tester) async {
          await startForStars(tester, backend, links);
          await waitQuiet(tester);
          await clickAndSettle(
            tester,
            inStarCard(find.text('Star as ana-dev')),
          );

          final mouse = await mouseIn(tester);
          await mouse.moveTo(
            tester.getCenter(inStarCard(find.text('Thank you!'))),
          );
          await tester.pump();
          await tester.pump(starThanksStays);
          await settle(tester);

          expect(inStarCard(find.text('Thank you!')), findsOneWidget);
        },
      );

      testWidgets(
        "when the card's ✕ is clicked, "
        'then the server is told the ask goes for good, and the card folds away.',
        (tester) async {
          await startForStars(tester, backend, links);
          await waitQuiet(tester);

          await clickAndSettle(tester, starCardClose);

          expect(
            (
              calls: backend.starCalls.join(', '),
              cards: starCard.evaluate().length,
            ),
            (calls: 'closeStar', cards: 0),
          );
        },
      );

      testWidgets(
        "when the card's ✕ is clicked, the app starts again and 30 seconds pass, "
        'then no card asks (stars.md: "Once closed, it never comes back").',
        (tester) async {
          await startForStars(tester, backend, links);
          await waitQuiet(tester);
          await clickAndSettle(tester, starCardClose);

          await tester.pumpWidget(const SizedBox.shrink());
          await startForStars(tester, backend, links);
          await waitQuiet(tester);

          expect(starCard, findsNothing);
        },
      );

      testWidgets('when the card asks and a decision comes to wait on you, '
          'then the card folds away (stars/p1 A).', (tester) async {
        await startForStars(tester, backend, links);
        await waitQuiet(tester);

        backend.decisions = [docsDecision];
        await readDecisions(tester);
        await settle(tester);

        expect(starCard, findsNothing);
      });

      testWidgets(
        'when a decision comes while the card asks, then is settled, and 30 seconds pass, '
        "then the card asks again (A452's answer 2).",
        (tester) async {
          await startForStars(tester, backend, links);
          await waitQuiet(tester);
          backend.decisions = [docsDecision];
          await readDecisions(tester);
          await settle(tester);

          backend.decisions = [
            docsDecision.copyWith(state: DecisionState.settled),
          ];
          await readDecisions(tester);
          await tester.pump(const Duration(seconds: 29));
          final before = starCard.evaluate().length;
          await waitQuiet(tester);

          expect(
            (before: before, after: starCardWords(tester).first),
            (before: 0, after: 'Would you star Ruddr?'),
          );
        },
      );

      testWidgets(
        'when the R is clicked, '
        'then its menu holds Star Ruddr on GitHub after Send feedback, in their group (stars.md).',
        (tester) async {
          await startForStars(tester, backend, links);

          await clickAndSettle(tester, theR);

          final words = accountMenuWords(tester);
          expect(
            words.sublist(
              words.indexOf('Send feedback'),
              words.indexOf('Send feedback') + 3,
            ),
            ['Send feedback', starRuddrLabel, 'GitHub'],
          );
        },
      );

      testWidgets(
        'when Star Ruddr is clicked behind the R, '
        'then the server is asked for the star, and the card thanks you at the foot of Chats.',
        (tester) async {
          await startForStars(tester, backend, links);
          await clickAndSettle(tester, theR);

          await clickAndSettle(
            tester,
            inAccountMenu(find.text(starRuddrLabel)),
          );

          expect(
            (
              calls: backend.starCalls.join(', '),
              title: starCardWords(tester).first,
            ),
            (calls: 'star', title: 'Thank you!'),
          );
        },
      );

      testWidgets(
        'when Star Ruddr is clicked behind the R and the R is clicked again, '
        'then its menu holds Star Ruddr no more.',
        (tester) async {
          await startForStars(tester, backend, links);
          await clickAndSettle(tester, theR);
          await clickAndSettle(
            tester,
            inAccountMenu(find.text(starRuddrLabel)),
          );

          await clickAndSettle(tester, theR);

          expect(accountMenuWords(tester), isNot(contains(starRuddrLabel)));
        },
      );

      testWidgets(
        'when the card asks and the server tells ana-dev starred Ruddr elsewhere, '
        'then the card folds away.',
        (tester) async {
          await startForStars(tester, backend, links);
          await waitQuiet(tester);

          backend.starAsk = const StarAsk(login: 'ana-dev', starred: true);
          await settle(tester);

          expect(starCard, findsNothing);
        },
      );
    },
  );

  group(
    'Given the server asking for a star with no GitHub login on this machine, nothing waiting on you, in a desktop window,',
    () {
      late FakeBackend backend;
      late OpenedLinks links;

      setUp(() {
        links = OpenedLinks();
        backend = starBackend(
          chats: quietChats,
          ask: const StarAsk(asks: true),
        );
      });

      testWidgets(
        'when the card asks, then its button says Star on GitHub (stars.md).',
        (tester) async {
          await startForStars(tester, backend, links);

          await waitQuiet(tester);

          expect(starCardWords(tester).last, 'Star on GitHub');
        },
      );

      testWidgets(
        'when Star on GitHub is clicked, '
        "then Ruddr's page on GitHub opens in your browser, the ask goes for good and the card folds away, with no star asked of the server.",
        (tester) async {
          await startForStars(tester, backend, links);
          await waitQuiet(tester);

          await clickAndSettle(tester, inStarCard(find.text('Star on GitHub')));

          expect(
            (
              opened: links.opened.single,
              calls: backend.starCalls.join(', '),
              cards: starCard.evaluate().length,
            ),
            (
              opened: (
                Uri.parse('https://github.com/ruddr-sh/ruddr'),
                LaunchMode.externalApplication,
              ),
              calls: 'closeStar',
              cards: 0,
            ),
          );
        },
      );

      testWidgets(
        'when Star Ruddr is clicked behind the R, '
        "then Ruddr's page on GitHub opens and the ask goes for good (A452's answer 3).",
        (tester) async {
          await startForStars(tester, backend, links);
          await clickAndSettle(tester, theR);

          await clickAndSettle(
            tester,
            inAccountMenu(find.text(starRuddrLabel)),
          );

          expect(
            (
              opened: links.opened.single.$1,
              calls: backend.starCalls.join(', '),
            ),
            (
              opened: Uri.parse('https://github.com/ruddr-sh/ruddr'),
              calls: 'closeStar',
            ),
          );
        },
      );
    },
  );

  group(
    'Given the server asking for a star as ana-dev, a star GitHub refuses, nothing waiting on you, in a desktop window,',
    () {
      late FakeBackend backend;
      late OpenedLinks links;

      setUp(() {
        links = OpenedLinks();
        backend = starBackend(
          chats: quietChats,
          ask: const StarAsk(login: 'ana-dev', asks: true),
          outcome: StarOutcome.refused,
        );
      });

      testWidgets(
        'when Star as ana-dev is clicked, '
        "then Ruddr's page on GitHub opens, the ask goes for good, and the card folds away with no thanks (stars.md).",
        (tester) async {
          await startForStars(tester, backend, links);
          await waitQuiet(tester);

          await clickAndSettle(
            tester,
            inStarCard(find.text('Star as ana-dev')),
          );

          expect(
            (
              opened: links.opened.single.$1,
              calls: backend.starCalls.join(', '),
              cards: starCard.evaluate().length,
            ),
            (
              opened: Uri.parse('https://github.com/ruddr-sh/ruddr'),
              calls: 'star, closeStar',
              cards: 0,
            ),
          );
        },
      );
    },
  );

  testWidgets(
    'Given the server asking for a star as ana-dev while Docs pass waits on your Allow?, in a desktop window, '
    'when 30 seconds pass with nothing typed, clicked or scrolled, '
    'then no card asks (stars/p1 A).',
    (tester) async {
      final links = OpenedLinks();
      final backend = starBackend(
        chats: [
          MadeUp.docsPass.copyWith(approvals: MadeUp.mapTiles.approvals),
          MadeUp.ship,
        ],
        ask: const StarAsk(login: 'ana-dev', asks: true),
      );
      await startForStars(tester, backend, links);

      await waitQuiet(tester);

      expect(starCard, findsNothing);
    },
  );

  testWidgets(
    'Given a server that asks nothing of a star, as one before S642 and the demo, in a desktop window, '
    'when the R is clicked, '
    'then its menu holds no Star Ruddr.',
    (tester) async {
      final links = OpenedLinks();
      final backend = starBackend(chats: quietChats, ask: null);
      await startForStars(tester, backend, links);

      await clickAndSettle(tester, theR);

      expect(accountMenuWords(tester), isNot(contains(starRuddrLabel)));
    },
  );

  testWidgets(
    "Given the server asking for a star as ana-dev, nothing waiting on you, on a tablet at a desktop's size, which has Chats' rail, "
    'when 30 seconds pass with nothing typed, clicked or scrolled, '
    'then no card asks (stars.md: "The phone never asks").',
    (tester) async {
      final links = OpenedLinks();
      final backend = starBackend(
        chats: quietChats,
        ask: const StarAsk(login: 'ana-dev', asks: true),
      );
      await startForStars(tester, backend, links, onPhone: true);

      await waitQuiet(tester);

      expect(starCard, findsNothing);
    },
  );
}
