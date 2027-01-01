import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/widgets/window_shots.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/kept_chats.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/motion.dart';
import '../support/semantics.dart';
import 'warm_chat_test.dart' show rowOf, threadInSight;

// L194, A131: every chat opens at once, as its model stands, with nothing
// read for it.

/// Starts the window on Search, and lets every chat's model come, as slow
/// as [backend] is.
Future<void> startOnSearch(WidgetTester tester, FakeBackend backend) async {
  await pumpApp(tester, backend: backend);
  await showChat(tester, ChatState.search.id);
  await tester.pump(const Duration(seconds: 10));
  await settle(tester);
}

/// Holds the server's next read of [chat]'s thread until the test ends.
void holdNextRead(FakeBackend backend, ChatId chat) {
  final held = Completer<void>();
  addTearDown(held.complete);
  backend.threadReadsWait[chat] = held.future;
}

/// Opens [chat] from its row, and lets it settle.
Future<void> openFromRow(WidgetTester tester, ChatId chat) async {
  await tester.tap(rowOf(chat));
  await settle(tester);
}

/// Clicks each of [chats]' rows in turn, and gives back, for each frame of
/// the second and a half after each click, what [read] reads of the chat
/// clicked.
Future<List<T>> switchThrough<T>(
  WidgetTester tester,
  List<ChatId> chats,
  T Function(ChatId chat) read,
) async {
  final seen = <T>[];
  for (final chat in chats) {
    await tester.tap(rowOf(chat));
    await tester.pump();
    seen
      ..add(read(chat))
      ..addAll(
        await eachFrame(
          tester,
          const Duration(milliseconds: 1500),
          () => read(chat),
        ),
      );
  }
  return seen;
}

/// Ten switches, Marketing every other one.
final tenSwitches = [
  marketing.id,
  payments.id,
  marketing.id,
  ChatState.search.id,
  marketing.id,
  payments.id,
  marketing.id,
  ChatState.search.id,
  marketing.id,
  payments.id,
];

/// How opaque what [finder] finds is drawn: the opacities of the fades
/// around it, together.
double drawnOpacity(WidgetTester tester, Finder finder) {
  var opacity = 1.0;
  for (final fade in tester.widgetList<FadeTransition>(
    find.ancestor(of: finder, matching: find.byType(FadeTransition)),
  )) {
    opacity *= fade.opacity.value;
  }
  for (final fade in tester.widgetList<Opacity>(
    find.ancestor(of: finder, matching: find.byType(Opacity)),
  )) {
    opacity *= fade.opacity;
  }
  return opacity;
}

void main() {
  readsSemantics();

  group(
    "Given the decisions page, which loads in 300 ms, in Design pages' panel, 1200 px down, and Search open,",
    () {
      late FakeBackend backend;
      late FakePageWeb web;

      setUp(() {
        backend = PagesPage.backend();
        web = FakePageWeb()..loadTakes = const Duration(milliseconds: 300);
      });

      testWidgets(
        'when Design pages opens again, '
        'then every frame from the first draws its page 1200 px down, as far into its fade as its chat (A811).',
        (tester) async {
          await startWithPage(tester, backend, web);
          await openPageIn(tester);
          web.shown.scrollBy(1200);
          await letPageSettle(tester);
          await showChat(tester, ChatState.search.id);
          await settle(tester);
          final semantics = tester.ensureSemantics();
          ({double at, double page, double chat}) shown() => (
            at: web.shown.drawnAt,
            page: drawnOpacity(tester, find.bySemanticsLabel('The page')),
            chat: drawnOpacity(tester, threadInSight(PagesPage.chat.id)),
          );

          openChat(tester, PagesPage.chat.id);
          await tester.pump();
          final frames = [
            shown(),
            ...await eachFrame(
              tester,
              const Duration(milliseconds: 400),
              shown,
            ),
          ];
          semantics.dispose();

          expect([for (final frame in frames) frame.at], everyElement(1200));
          expect(frames.first.page, greaterThan(0));
          expect(
            [for (final frame in frames) frame.page],
            [for (final frame in frames) frame.chat],
          );
          expect(frames.last.page, 1);
        },
      );
    },
  );

  group(
    "Given the decisions page in Design pages' panel, 1200 px down, its view painting a while after it wakes, as WebView2 does, "
    'and Search open,',
    () {
      late FakeBackend backend;
      late FakePageWeb web;

      setUp(() {
        backend = PagesPage.backend();
        web = FakePageWeb()..paintsLate = true;
      });

      testWidgets(
        'when Design pages opens again, and its view paints once it has woken, '
        'then each frame draws what the window drew of the page as it went, where the page stands, until the view draws it there, 1200 px down.',
        (tester) async {
          await startWithPage(tester, backend, web);
          await openPageIn(tester);
          web.shown.scrollBy(1200);
          await letPageSettle(tester);
          final semantics = tester.ensureSemantics();
          final place = tester.getRect(find.bySemanticsLabel('The page'));
          await showChat(tester, ChatState.search.id);
          await settle(tester);
          ({String draws, Rect at}) drawn() {
            final shot = find.byType(WindowShotView);
            if (shot.evaluate().isNotEmpty) {
              return (draws: 'what the window drew', at: tester.getRect(shot));
            }
            final view = find.bySemanticsLabel('The page');
            if (!web.shown.draws || view.evaluate().isEmpty) {
              return (draws: 'nothing', at: Rect.zero);
            }
            return (
              draws: 'its view, ${web.shown.drawnAt} px down',
              at: tester.getRect(view),
            );
          }

          openChat(tester, PagesPage.chat.id);
          await tester.pump();
          final asleep = web.shown.paused;
          // It wakes once the chat has faded in (A815), and paints after.
          final until = [
            drawn(),
            ...await eachFrame(tester, motionLimit, drawn),
          ];
          final woken = !web.shown.paused;
          web.shown.paint();
          final after = await eachFrame(
            tester,
            const Duration(milliseconds: 300),
            drawn,
          );
          semantics.dispose();

          expect((asleep: asleep, woken: woken), (asleep: true, woken: true));
          expect(
            until,
            everyElement((draws: 'what the window drew', at: place)),
          );
          expect(
            after,
            everyElement((draws: 'its view, 1200.0 px down', at: place)),
          );
        },
      );
    },
  );

  group('Given Marketing at work on "$nowTheClip", in chat 29\'s shape: its newest page of $keptPageSize items, mostly calls, '
      'saying nothing of where its turn began, two pages and a half back at "$launchPost", '
      'and the window started on Search,', () {
    late FakeBackend backend;

    setUp(
      () => backend = SlowPages(
        chats: [ChatState.search, marketing],
        threads: {marketing.id: marketingThread()},
      ),
    );

    testWidgets(
      "when its row is clicked while the server takes its time with its thread, "
      'then its reply "$postDrawn" and your "$nowTheClip" show in the first frame.',
      (tester) async {
        await startOnSearch(tester, backend);
        holdNextRead(backend, marketing.id);

        await tester.tap(rowOf(marketing.id));
        await tester.pump();

        expect(
          (
            drawn: inKeptThread(marketing.id, postDrawn).evaluate().length,
            clip: inKeptThread(marketing.id, nowTheClip).evaluate().length,
          ),
          (drawn: 1, clip: 1),
        );
      },
    );

    testWidgets(
      'when it is opened, left for Search, its agent replies "The clip is cut." while it\'s away, '
      'and its row is clicked while the server takes its time with its thread, '
      'then "The clip is cut." shows in the first frame.',
      (tester) async {
        await startOnSearch(tester, backend);
        await openFromRow(tester, marketing.id);
        await openFromRow(tester, ChatState.search.id);
        backend.write(marketing.id, [
          AgentMessage(
            id: 'mk-cut',
            at: ChatState.drawnAt,
            text: 'The clip is cut.',
          ),
        ]);
        await deliver(tester);
        holdNextRead(backend, marketing.id);

        await tester.tap(rowOf(marketing.id));
        await tester.pump();

        expect(inKeptThread(marketing.id, 'The clip is cut.'), findsOneWidget);
      },
    );
  });

  group(
    'Given Marketing in chat 29\'s shape, Payments and Search, each with its turns, a server that takes a second over each page, '
    "and the window started on Search, every chat's model in,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = SlowPages(
          chats: [ChatState.search, marketing, payments],
          threads: {
            marketing.id: marketingThread(),
            payments.id: keptTurnsOf('Payments', 30),
            ChatState.search.id: keptTurnsOf('Search', 8),
          },
          delay: const Duration(seconds: 1),
        ),
      );

      testWidgets('when you switch between them ten times, '
          "then no frame shows a face where a chat's history will stand.", (
        tester,
      ) async {
        await startOnSearch(tester, backend);

        final lines = await switchThrough(
          tester,
          tenSwitches,
          (_) => historyFaceShows(),
        );

        expect(lines, everyElement(isFalse));
      });

      testWidgets('when you switch between them ten times, '
          'then every frame draws the text of the chat clicked.', (
        tester,
      ) async {
        await startOnSearch(tester, backend);

        final drawn = await switchThrough(tester, tenSwitches, threadDrawsText);

        expect(drawn, everyElement(isTrue));
      });

      testWidgets(
        'when you switch between them ten times, '
        'then the server is asked for none of their pages, history or models.',
        (tester) async {
          await startOnSearch(tester, backend);

          await switchThrough(tester, tenSwitches, (_) => null);

          expect(
            [backend.pagesAsked, backend.historyRead, backend.modelsRead],
            [isEmpty, isEmpty, isEmpty],
          );
        },
      );
    },
  );
}
