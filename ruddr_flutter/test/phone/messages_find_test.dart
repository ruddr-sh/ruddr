import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat_find.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/phone/home.dart';
import 'package:ruddr_flutter/src/shell/chat_find_view.dart';

import '../shell/chat_find_test.dart' show foundIn, said, searchSaying, wordIn;
import '../support/app.dart';
import '../support/chat_find.dart';
import '../support/fixtures.dart';
import '../support/messages_find.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/phone_decision.dart' show tapAndSettle;
import '../support/semantics.dart';
import '../support/way_back.dart';
import 'home_find_test.dart' show homeGlass, typeIn, wordsIn;

// Home's Find looks in what was said too, on the phone as on the desktop
// (A630; design page 133's `#phone-a`; small-r10/p1 A): the same rows and
// words; a tap opens the chat's own Find at that message, and Back comes to
// the list as you left it.

void main() {
  readsSemantics();

  group(
    'Given Search on the phone, whose message of twelve days ago alone says lantern, and Home with lantern in Find,',
    () {
      late YourMessage lantern;
      late FakeBackend backend;

      setUp(() {
        lantern = said('Is the lantern lit?', back: 12, n: 3);
        backend = searchSaying([lantern])
          ..messagesSaying = (_) => [
            MessagesIn(
              chat: ChatState.search.id,
              newest: foundIn(lantern),
              at: lantern.at,
              by: FoundKind.yours,
              count: 1,
            ),
          ];
      });

      Future<void> openFound(WidgetTester tester) async {
        setPhoneDrawingSize(tester);
        await pumpApp(tester, backend: backend);
        await tapAndSettle(tester, homeGlass);
        await typeIn(tester, Home, 'lantern');
      }

      testWidgets('when it stands, '
          'then Search stands under Messages with that message.', (
        tester,
      ) async {
        await openFound(tester);

        expect(messagesHeading(tester), ('Messages', 1));
        expect(messageRows(tester), [
          (
            chat: 'Search',
            line: 'You: Is the lantern lit?',
            day: 'Oct 25',
            count: null,
          ),
        ]);
      });

      testWidgets(
        'when its row is tapped, '
        'then Search shows at that message, its word lit, its head saying 1 of 1.',
        (tester) async {
          await openFound(tester);

          await tapAndSettle(tester, messageRowOf('Search'));

          expect(
            (
              shows: phoneShows(tester),
              says: foundSaid(tester),
              lit: wordIn(tester, 'Is the lantern lit?'),
            ),
            (shows: 'Search', says: '1 of 1', lit: true),
          );
        },
      );

      testWidgets(
        'when its row is tapped and Back pressed, '
        'then Home shows with lantern still in Find, and Search under Messages.',
        (tester) async {
          await openFound(tester);
          await tapAndSettle(tester, messageRowOf('Search'));

          await tester.binding.handlePopRoute();
          await settle(tester);

          expect(phoneShows(tester), 'Home');
          expect(wordsIn(tester, Home), 'lantern');
          expect(messageChats(tester), ['Search']);
        },
      );

      testWidgets('when its row is tapped and then its words in the head, '
          "then Search's Find shows, the cursor in its field, over Search.", (
        tester,
      ) async {
        await openFound(tester);
        await tapAndSettle(tester, messageRowOf('Search'));

        await tapAndSettle(tester, find.byType(ChatFindField).hitTestable());

        expect(chatFindCursor(tester).keys, isTrue);
        expect(await backToHome(tester), [
          "Search's Find", 'Search', 'Home', //
        ]);
      });
    },
  );
}
