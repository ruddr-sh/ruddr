import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat_find.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/phone/chat_screen.dart';
import 'package:ruddr_flutter/src/phone/find_screen.dart';
import 'package:ruddr_flutter/src/shell/chat_find_view.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;
import 'package:ruddr_flutter/src/shell/thread_view.dart';

import '../shell/chat_find_test.dart'
    show foundIn, said, searchSaying, standsAt, wordIn;
import '../shell/to_the_latest_test.dart' show scrollUp;
import '../support/app.dart';
import '../support/chat_find.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/pages.dart' show doorTo;
import '../support/phone.dart';
import '../support/semantics.dart';
import '../support/thread_fixtures.dart';
import '../support/threads.dart' show startThreadedPhone;
import '../support/unreached_head.dart';
import '../support/way_back.dart';
import 'unreached_head_test.dart' show painted;

// Find in a chat on the phone (A550; design page 129, `#phone-find` and
// `#phone-at`; asked in small-r7/p2): a screen of its own over its chat,
// from its ⋮, listing what the desktop's panel does; a tap opens the chat at
// one, its head saying which of how many it is; Back goes to the list as you
// left it, and Back from the list to the chat where you were reading.

/// Android's Back, and all it moves.
Future<void> back(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await settle(tester);
}

/// How far from the screen's left the chat's thread, while it's drawn, and
/// Find's list stand, frame by frame, until all a Back moved rests.
Future<({List<double> chat, List<double> list})> slidingOut(
  WidgetTester tester,
) async {
  final chat = <double>[];
  final list = <double>[];
  await tester.pump();
  for (
    var moved = Duration.zero;
    moved <= motionLimit;
    moved += const Duration(milliseconds: 20)
  ) {
    await tester.pump(const Duration(milliseconds: 20));
    final thread = find.byType(ThreadView);
    if (thread.evaluate().isNotEmpty) chat.add(tester.getTopLeft(thread).dx);
    list.add(tester.getTopLeft(find.byType(FindScreen)).dx);
  }
  return (chat: chat, list: list);
}

/// How far down its screen the row that says [text] stands.
double rowAt(WidgetTester tester, String text) =>
    tester.getRect(foundRow(text)).top;

void main() {
  readsSemantics();

  group(
    'Given Design pages open on the phone, its Threads and Pages in its doors,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = Threaded.backend();
      });

      /// Opens its Find on context, which finds six so far.
      Future<void> openFound(WidgetTester tester) async {
        await startThreadedPhone(tester, backend);
        await chooseChatFind(tester);
        await lookInChat(tester, 'context');
        await tellFound(tester, backend, ContextFound.soFar);
      }

      testWidgets('when Find in this chat is chosen in its ⋮, '
          'then Find has the screen, the cursor in its field.', (tester) async {
        await startThreadedPhone(tester, backend);

        await chooseChatFind(tester);

        expect(
          (shows: phoneShows(tester), keys: chatFindCursor(tester).keys),
          (shows: "Design pages' Find", keys: true),
        );
      });

      testWidgets('when its Find finds six as it reads back, '
          "then it lists them as the desktop's panel does.", (tester) async {
        await openFound(tester);

        expect(foundList(tester), [
          'TODAY', '2', //
          '14:02', ContextFound.question.text,
          'Design pages · 11:48', ContextFound.ring.text,
          'YESTERDAY', '3', //
          'Design pages · 17:21', ContextFound.exact.text,
          '17:20', ContextFound.ours.text,
          'Decision P4 · 16:02', ContextFound.decision.text,
          '2 NOVEMBER', '1', //
          'Thread · 10:31', ContextFound.subscription.text,
          'Looking further back · 28 October…',
        ]);
      });

      testWidgets(
        'when it found your message and its agent\'s, '
        'then yours has no face, its words nearer the row\'s edge, and a screen reader hears that it\'s yours (L742).',
        (tester) async {
          await openFound(tester);

          final yours = foundRowIn(
            tester,
            ContextFound.question.text,
            when: '14:02',
          );
          final agents = foundRowIn(
            tester,
            ContextFound.ring.text,
            when: '11:48',
          );
          expect(
            (
              faces: (yours.faces, agents.faces),
              nearer: yours.inset < agents.inset,
              heard: yours.heard,
            ),
            (faces: (0, 1), nearer: true, heard: 'You · 14:02'),
          );
        },
      );

      testWidgets('when the newest it found is tapped, '
          'then the chat shows at it, its head saying 1 of 6, with no doors.', (
        tester,
      ) async {
        await openFound(tester);

        await tester.tap(foundRow(ContextFound.question.text));
        await settle(tester);

        expect(
          (
            shows: phoneShows(tester),
            says: foundSaid(tester),
            doors: doorTo(PanelKind.threads).hitTestable().evaluate().length,
            lit: wordIn(tester, ContextFound.question.text),
          ),
          (shows: 'Design pages', says: '1 of 6', doors: 0, lit: true),
        );
      });

      testWidgets(
        'when the newest it found is tapped and then the server is lost, '
        "then the chat's head is painted as every screen's is, nothing in it moving.",
        (tester) async {
          await openFound(tester);
          await tester.tap(foundRow(ContextFound.question.text));
          await settle(tester);
          final head = headOf(find.byType(ChatScreen));
          final before = placesOf(tester, head);

          await serverGoes(tester, backend, after: const Duration(seconds: 9));

          expect(
            (ground: groundOf(tester, head), places: placesOf(tester, head)),
            (ground: painted(tester, head), places: before),
          );
        },
      );

      testWidgets(
        'when the newest it found is tapped and Back pressed until Home, '
        'then you go back to its list, the chat, then Home.',
        (tester) async {
          await openFound(tester);
          await tester.tap(foundRow(ContextFound.question.text));
          await settle(tester);

          final way = await backToHome(tester);

          expect(way, [
            'Design pages', "Design pages' Find", 'Design pages', 'Home', //
          ]);
        },
      );

      testWidgets(
        'when the newest it found is tapped and then its words in the head, '
        'then its list shows, the cursor in its field.',
        (tester) async {
          await openFound(tester);
          await tester.tap(foundRow(ContextFound.question.text));
          await settle(tester);

          await tester.tap(find.byType(ChatFindField).hitTestable());
          await settle(tester);

          expect(
            (shows: phoneShows(tester), keys: chatFindCursor(tester).keys),
            (shows: "Design pages' Find", keys: true),
          );
        },
      );

      testWidgets(
        'when Back goes from the chat at one it found to its list, '
        'then the chat slides out to the right over the list, which stands still.',
        (tester) async {
          await openFound(tester);
          await tester.tap(foundRow(ContextFound.question.text));
          await settle(tester);

          await tester.binding.handlePopRoute();
          final (:chat, :list) = await slidingOut(tester);

          expect(
            (
              slides: chat.any((left) => left > 0 && left < phoneDrawing.width),
              stays: list.every((left) => left == 0),
            ),
            (slides: true, stays: true),
            reason: 'the chat at $chat, the list at $list',
          );
        },
      );

      testWidgets('when it goes back from its list to the chat, '
          "then the chat's head and its doors show again.", (tester) async {
        await openFound(tester);
        await tester.tap(foundRow(ContextFound.question.text));
        await settle(tester);
        await back(tester);

        await back(tester);

        expect(
          (
            says: foundSaid(tester),
            doors: doorTo(PanelKind.threads).hitTestable().evaluate().length,
            lit: litIn(tester, find.byType(ThreadView)).length,
          ),
          (says: null, doors: 1, lit: 0),
        );
      });
    },
  );

  group(
    'Given Search, six hundred messages, on the phone, its Find open on context, in one of this morning and in twelve of 22 October, 460 up,',
    () {
      final near = said('Where does the context stand?', back: 0, n: 4);
      final far = [
        for (var n = 21; n >= 10; n--)
          said('The context ring, take $n.', back: 15, n: n),
      ];
      late FakeBackend backend;

      setUp(() {
        backend = searchSaying([near, ...far]);
      });

      /// Opens Search.
      Future<void> openSearch(WidgetTester tester) async {
        setPhoneDrawingSize(tester);
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.search.id);
        await settle(tester);
      }

      /// Opens Search's Find on context, which finds them all.
      Future<void> findContext(WidgetTester tester) async {
        await chooseChatFind(tester);
        await lookInChat(tester, 'context');
        await tellFound(
          tester,
          backend,
          ChatFound(
            items: [
              for (final YourMessage message in [near, ...far])
                foundIn(message),
            ],
            done: true,
          ),
        );
      }

      testWidgets('when the newest is tapped and then ↓ in its head, '
          'then the chat shows the one 460 up, its head saying 2 of 13.', (
        tester,
      ) async {
        await openSearch(tester);
        await findContext(tester);
        await tester.tap(foundRow(near.text));
        await settle(tester);

        await tester.tap(find.bySemanticsLabel('Next result'));
        await settle(tester);

        expect(
          (says: foundSaid(tester), lit: wordIn(tester, far.first.text)),
          (says: '2 of 13', lit: true),
        );
      });

      testWidgets('when the second is tapped and then ↑ in its head, '
          'then the chat shows the newest, its head saying 1 of 13.', (
        tester,
      ) async {
        await openSearch(tester);
        await findContext(tester);
        await tester.tap(foundRow(far.first.text));
        await settle(tester);

        await tester.tap(find.bySemanticsLabel('Previous result'));
        await settle(tester);

        expect(
          (says: foundSaid(tester), lit: wordIn(tester, near.text)),
          (says: '1 of 13', lit: true),
        );
      });

      testWidgets(
        'when its list is scrolled to its end, the last row tapped, and Back pressed, '
        'then the list stands where you left it.',
        (tester) async {
          await openSearch(tester);
          await findContext(tester);
          await tester.drag(find.byType(ChatFoundList), const Offset(0, -2000));
          await settle(tester);
          final before = rowAt(tester, far.last.text);
          await tester.tap(foundRow(far.last.text));
          await settle(tester);

          await back(tester);

          expect(rowAt(tester, far.last.text), before);
        },
      );

      testWidgets(
        'when one is tapped from message 20 of today, and Back pressed twice, '
        'then message 20 stands where it stood as Find opened.',
        (tester) async {
          await openSearch(tester);
          await scrollUp(tester, 500);
          final before = standsAt(tester, 'Nov 6, message 20');
          await findContext(tester);
          await tester.tap(foundRow(far.first.text));
          await settle(tester);
          await back(tester);

          await back(tester);

          expect(standsAt(tester, 'Nov 6, message 20'), closeTo(before, 1));
        },
      );
    },
  );
}
