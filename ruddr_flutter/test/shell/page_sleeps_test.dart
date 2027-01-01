import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/page_life.dart';

import '../support/app.dart';
import '../support/decision_fixtures.dart' show DecisionsPage;
import '../support/fixtures.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/semantics.dart' show readsSemantics;
import '../support/system.dart' show setReducedMotion;
import 'opens_in_turn_test.dart' show seenOf;

// A page beside a chat falls asleep and wakes once no chat fades in over another
// (motion.md, *Opening a chat*; A815): each holds the window's own thread for some
// milliseconds on Windows, which made the frames of the fade late. A page you reach for
// meanwhile wakes at once, before it hears you.

/// Design pages, with the decisions page beside it, and Search, each opened before.
Future<FakePageSurface> _openBoth(WidgetTester tester) async {
  final web = FakePageWeb();
  await startWithPage(tester, PagesPage.backend(), web);
  await showChat(tester, _search);
  await showChat(tester, _withPage);
  await openPageIn(tester);
  return web.shown;
}

/// The same, with Search in sight and the page asleep.
Future<FakePageSurface> _leftForSearch(WidgetTester tester) async {
  final page = await _openBoth(tester);
  await showChat(tester, _search);
  await letPageSettle(tester);
  page
    ..sleeps = 0
    ..resumes = 0;
  return page;
}

final ChatId _withPage = PagesPage.chat.id;
final ChatId _search = ChatState.search.id;

/// Draws each frame until [chat] stands whole, and gives what [read] says after each
/// but the last.
Future<List<T>> _asItFades<T>(
  WidgetTester tester,
  ChatId chat,
  T Function() read,
) async {
  final said = <T>[];
  await tester.pump();
  while (seenOf(tester, chat) < 1) {
    said.add(read());
    await tester.pump(const Duration(milliseconds: 16));
  }
  return said;
}

/// Draws frames until [chat] is halfway in.
Future<void> _halfway(WidgetTester tester, ChatId chat) async {
  await tester.pump();
  while (seenOf(tester, chat) < .5) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

void main() {
  readsSemantics();

  group('Given a page beside a chat, and another chat open before it,', () {
    testWidgets(
      'when you go to the other, '
      'then the page is awake in each frame of the fade, and sleeps once after it (A815).',
      (tester) async {
        final page = await _openBoth(tester);

        openChat(tester, _search);
        final asleep = await _asItFades(tester, _search, () => page.paused);
        await letPageSettle(tester);

        expect(asleep, isNotEmpty);
        expect(asleep, everyElement(isFalse));
        expect(
          (paused: page.paused, sleeps: page.sleeps),
          (paused: true, sleeps: 1),
        );
      },
    );

    testWidgets('when you go to the other, '
        'then the page gives its keys back as the first frame is built (A815).', (
      tester,
    ) async {
      final page = await _openBoth(tester);
      // Before all that waits for that frame to end, which the app asks for later.
      int? given;
      tester.binding.addPostFrameCallback((_) => given = page.keysLeft);

      openChat(tester, _search);
      await tester.pump();
      await letPageSettle(tester);

      expect(given, 1);
    });

    testWidgets('when you go to the other under reduced motion, '
        'then the page sleeps right after the one frame it takes (A815).', (
      tester,
    ) async {
      setReducedMotion(tester);
      final page = await _openBoth(tester);

      openChat(tester, _search);
      await tester.pump();
      final paused = page.paused;
      await letPageSettle(tester);

      expect((paused: paused, sleeps: page.sleeps), (paused: true, sleeps: 1));
    });

    testWidgets('when you go to the other, and halfway on to a third, '
        'then the page sleeps once, after the last fade (A815).', (
      tester,
    ) async {
      final page = await _openBoth(tester);

      openChat(tester, _search);
      await _halfway(tester, _search);
      openChat(tester, DecisionsPage.brief.id);
      final asleep = await _asItFades(
        tester,
        DecisionsPage.brief.id,
        () => page.paused,
      );
      await letPageSettle(tester);

      expect(asleep, isNotEmpty);
      expect(asleep, everyElement(isFalse));
      expect(
        (paused: page.paused, sleeps: page.sleeps),
        (paused: true, sleeps: 1),
      );
    });

    testWidgets('when you go to the other, and halfway back, '
        'then the page never sleeps (A815).', (tester) async {
      final page = await _openBoth(tester);

      openChat(tester, _search);
      await _halfway(tester, _search);
      openChat(tester, _withPage);
      await letPageSettle(tester);

      expect(
        (paused: page.paused, sleeps: page.sleeps),
        (paused: false, sleeps: 0),
      );
    });

    testWidgets('when the window is on the other and back before it draws, '
        'then the page never sleeps (A815).', (tester) async {
      final page = await _openBoth(tester);

      openChat(tester, _search);
      openChat(tester, _withPage);
      await letPageSettle(tester);

      expect(
        (paused: page.paused, sleeps: page.sleeps),
        (paused: false, sleeps: 0),
      );
    });
  });

  group('Given a page beside a chat you left, asleep,', () {
    testWidgets(
      'when you come back, '
      'then the page sleeps in each frame of the fade, and wakes once after it (A815).',
      (tester) async {
        final page = await _leftForSearch(tester);

        openChat(tester, _withPage);
        final asleep = await _asItFades(tester, _withPage, () => page.paused);
        await letPageSettle(tester);

        expect(asleep, isNotEmpty);
        expect(asleep, everyElement(isTrue));
        expect(
          (paused: page.paused, resumes: page.resumes),
          (paused: false, resumes: 1),
        );
      },
    );

    testWidgets('when you come back under reduced motion, '
        'then the page wakes right after the one frame it takes (A815).', (
      tester,
    ) async {
      setReducedMotion(tester);
      final page = await _leftForSearch(tester);

      openChat(tester, _withPage);
      await tester.pump();
      final paused = page.paused;
      await letPageSettle(tester);

      expect(
        (paused: paused, resumes: page.resumes),
        (paused: false, resumes: 1),
      );
    });

    testWidgets('when you come back and click it in the first frame, '
        'then it wakes before it has the press (A815).', (tester) async {
      final page = await _leftForSearch(tester);

      openChat(tester, _withPage);
      await tester.pump();
      await tester.tapAt(
        tester.getCenter(viewOf(page)),
        kind: PointerDeviceKind.mouse,
      );
      final heard = (
        presses: page.presses.length,
        asleep: page.heardAsleep,
        paused: page.paused,
      );
      await letPageSettle(tester);

      expect(heard, (presses: 1, asleep: 0, paused: false));
      expect(page.resumes, 1);
    });

    testWidgets('when you come back and turn the wheel over it at once, '
        'then it wakes before it has the turn (A815).', (tester) async {
      final page = await _leftForSearch(tester);

      openChat(tester, _withPage);
      await tester.pump();
      final mouse = TestPointer(1, PointerDeviceKind.mouse);
      await tester.sendEventToBinding(
        mouse.hover(tester.getCenter(viewOf(page))),
      );
      final hovered = page.paused;
      await tester.sendEventToBinding(mouse.scroll(const Offset(0, 100)));
      final heard = (turns: page.turns, asleep: page.heardAsleep);
      await letPageSettle(tester);

      expect(
        (hovered: hovered, heard: heard),
        (hovered: true, heard: (turns: 1, asleep: 0)),
      );
    });

    testWidgets('when you come back and turn Note on in the first frame, '
        'then it wakes at once (A815).', (tester) async {
      final page = await _leftForSearch(tester);

      openChat(tester, _withPage);
      await tester.pump();
      final before = page.paused;
      await tester.tap(noteButton);
      final after = page.paused;
      await letPageSettle(tester);

      expect((before: before, after: after), (before: true, after: false));
    });
  });

  group("Given a web page beside a chat, opened from its agent's line,", () {
    Future<FakeSiteSurface> openSite(WidgetTester tester) async {
      final web = siteWeb();
      await startWithPage(tester, artifactBackend(), web);
      await showChat(tester, DecisionsPage.brief.id);
      await showChat(tester, _withPage);
      await tester.tap(artifactLine);
      await letPageSettle(tester);
      return web.shownSite;
    }

    testWidgets(
      'when you leave for Brief, '
      'then it is awake in each frame of the fade, and sleeps once after it (A815).',
      (tester) async {
        final site = await openSite(tester);

        openChat(tester, DecisionsPage.brief.id);
        final asleep = await _asItFades(
          tester,
          DecisionsPage.brief.id,
          () => site.paused,
        );
        await letPageSettle(tester);

        expect(asleep, isNotEmpty);
        expect(asleep, everyElement(isFalse));
        expect(
          (paused: site.paused, sleeps: site.sleeps),
          (paused: true, sleeps: 1),
        );
      },
    );

    testWidgets(
      'when you leave for Brief and come back, '
      'then it sleeps in each frame of the fade, and wakes once after it (A815).',
      (tester) async {
        final site = await openSite(tester);
        await showChat(tester, DecisionsPage.brief.id);
        await letPageSettle(tester);

        openChat(tester, _withPage);
        final asleep = await _asItFades(tester, _withPage, () => site.paused);
        await letPageSettle(tester);

        expect(asleep, isNotEmpty);
        expect(asleep, everyElement(isTrue));
        expect(
          (paused: site.paused, resumes: site.resumes),
          (paused: false, resumes: 1),
        );
      },
    );

    testWidgets(
      'when you leave for Brief, come back and press Ctrl+R in the first frame, '
      'then it wakes before it loads again (A815).',
      (tester) async {
        final site = await openSite(tester);
        await showChat(tester, DecisionsPage.brief.id);
        await letPageSettle(tester);

        openChat(tester, _withPage);
        await tester.pump();
        final before = (paused: site.paused, reloads: site.reloads);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyR);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        final after = (
          paused: site.paused,
          reloads: site.reloads,
          asleep: site.askedAsleep,
        );
        await letPageSettle(tester);

        expect(before, (paused: true, reloads: 0));
        expect(after, (paused: false, reloads: 1, asleep: 0));
      },
    );

    testWidgets(
      "when you leave for Brief, come back and click its head's Back in the first frame, "
      'then it wakes before it goes back (A815).',
      (tester) async {
        final site = await openSite(tester);
        site.go(ClaudeArtifact.shared);
        await letPageSettle(tester);
        await showChat(tester, DecisionsPage.brief.id);
        await letPageSettle(tester);

        openChat(tester, _withPage);
        await tester.pump();
        final before = site.paused;
        await tester.tap(inLiveHead(find.bySemanticsLabel('Back')));
        final after = (paused: site.paused, asleep: site.askedAsleep);
        await letPageSettle(tester);

        expect(before, isTrue);
        expect(after, (paused: false, asleep: 0));
      },
    );
  });

  testWidgets("Given a page's view told to sleep once the chats are still, "
      'when the window lets its build go before that, '
      'then it sleeps while its view still hears it (A815).', (tester) async {
    final web = FakePageWeb();
    final once = <VoidCallback>[];
    final life = AgentPageLife.at(
      web,
      web.pageRoot(PagesPage.id),
      onceStill: once.add,
    );
    addTearDown(life.dispose);
    await tester.pumpWidget(
      Directionality(textDirection: TextDirection.ltr, child: life.view()),
    );
    life.pause();
    final told = web.shown.paused;

    await tester.pumpWidget(const SizedBox());

    expect(
      (told: told, unbuilt: web.shown.paused),
      (told: false, unbuilt: true),
    );
  });
}
