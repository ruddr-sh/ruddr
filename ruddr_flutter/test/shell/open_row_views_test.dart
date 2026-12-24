import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../support/app.dart';
import '../support/chat_filter.dart' show listLines;
import '../support/fixtures.dart';
import '../support/captures.dart' show setDesktopDrawingSize;
import '../support/motion.dart' show settle;
import 'chat_list_test.dart' show at, rowOf;
import 'list_order_test.dart' show deliverAndGlide;
import 'projects_rail_test.dart' show showView;

// The open chat's row keeps its place until you leave it, so it never moves
// under you (navigation.md; A160's ruling). Chats and each project keep
// their own place for it, so going between them leaves it where each list
// last had it, until you leave it in either (L530).

/// Five chats at rest, none waiting on you, which Chats lists by their
/// news: Search in Larch at 14:30, Observações in field_notebook at 14:25,
/// Home in Larch at 14:20, Contagens in field_notebook at 14:10, and Retry
/// fix in pebble_sync at 14:05.
FakeBackend fiveChats() => FakeBackend(
  chats: [
    ChatState.search.copyWith(newsAt: at(14, 30)),
    ChatState.observacoes.copyWith(newsAt: at(14, 25)),
    ChatState.home.copyWith(newsAt: at(14, 20)),
    ChatState.contagens.copyWith(newsAt: at(14, 10)),
    ChatState.retryFix.copyWith(approvals: const [], newsAt: at(14, 5)),
  ],
  projects: Projects.all,
  clock: drawingClock(),
);

/// Contagens's agent answering you at 14:31, its event for you then, as
/// the server tells it (mechanics only).
Future<void> contagensAnswers(WidgetTester tester, FakeBackend backend) async {
  backend.chats = [
    for (final chat in backend.chats)
      chat.id == ChatState.contagens.id
          ? chat.copyWith(
              latest: 'Done.',
              latestAt: at(14, 31),
              newsAt: at(14, 31),
              forYouAt: at(14, 31),
            )
          : chat,
  ];
  await deliverAndGlide(tester);
}

void main() {
  testWidgets(
    'Given Search, Observações, Home, Contagens and Retry fix in Chats, by their news, '
    "and Contagens open, fourth in Chats and second in field_notebook's list, "
    'when you go to Projects and back to Chats, '
    'then its row stands fourth, where you left it.',
    (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: fiveChats());
      await tester.tap(rowOf('Contagens · field_notebook'));
      await settle(tester);

      await showView(tester, 'Projects');
      await showView(tester, 'Chats');

      expect(listLines(tester), [
        'Search · Larch',
        'Observações · field_notebook',
        'Home · Larch',
        'Contagens · field_notebook',
        'Retry fix · pebble_sync',
      ]);
    },
  );

  testWidgets(
    'Given Search, Observações, Home, Contagens and Retry fix in Chats, by their news, '
    'and Contagens open, fourth in Chats, '
    "when you go to Projects, Retry fix's agent answers you at 14:31, its event for you then, and you come back to Chats, "
    'then Retry fix leads and Contagens stands fourth, where you left it, Home under it.',
    (tester) async {
      final backend = fiveChats();
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: backend);
      await tester.tap(rowOf('Contagens · field_notebook'));
      await settle(tester);

      await showView(tester, 'Projects');
      backend.chats = [
        for (final chat in backend.chats)
          chat.id == ChatState.retryFix.id
              ? chat.copyWith(
                  latest: 'Done, as you asked.',
                  latestAt: at(14, 31),
                  newsAt: at(14, 31),
                  forYouAt: at(14, 31),
                )
              : chat,
      ];
      await deliverAndGlide(tester);
      await showView(tester, 'Chats');

      expect(listLines(tester), [
        'Retry fix · pebble_sync',
        'Search · Larch',
        'Observações · field_notebook',
        'Contagens · field_notebook',
        'Home · Larch',
      ]);
    },
  );

  testWidgets(
    'Given Search, Observações, Home, Contagens and Retry fix in Chats, by their news, '
    "and Contagens opened in Projects from field_notebook's list, where it stands second, "
    'when you go to Chats, '
    'then its row stands at its own place there, fourth.',
    (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: fiveChats());
      await showProject(tester, Projects.fieldNotebook.id);
      await tester.tap(rowOf('Contagens'));
      await settle(tester);

      await showView(tester, 'Chats');

      expect(listLines(tester), [
        'Search · Larch',
        'Observações · field_notebook',
        'Home · Larch',
        'Contagens · field_notebook',
        'Retry fix · pebble_sync',
      ]);
    },
  );

  testWidgets(
    'Given Search, Observações, Home, Contagens and Retry fix in Chats, by their news, '
    'and Contagens open, fourth in Chats, '
    "when you go to field_notebook in Projects and open Observações, Contagens's agent answers you at 14:31, and you open Contagens there and come back to Chats, "
    'then Contagens leads Chats by its news, as you left it in between.',
    (tester) async {
      final backend = fiveChats();
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: backend);
      await tester.tap(rowOf('Contagens · field_notebook'));
      await settle(tester);

      await showProject(tester, Projects.fieldNotebook.id);
      await tester.tap(rowOf('Observações'));
      await settle(tester);
      await contagensAnswers(tester, backend);
      await tester.tap(rowOf('Contagens'));
      await settle(tester);
      await showView(tester, 'Chats');

      expect(listLines(tester), [
        'Contagens · field_notebook',
        'Search · Larch',
        'Observações · field_notebook',
        'Home · Larch',
        'Retry fix · pebble_sync',
      ]);
    },
  );

  testWidgets(
    'Given Search, Observações, Home, Contagens and Retry fix in Chats, by their news, '
    "and Contagens opened in Projects from field_notebook's list, where it stands second, "
    "when you go to Chats and open Search, Contagens's agent answers you at 14:31, and you open Contagens there and go back to Projects, "
    "then Contagens leads field_notebook's list by its news, as you left it in between.",
    (tester) async {
      final backend = fiveChats();
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: backend);
      await showProject(tester, Projects.fieldNotebook.id);
      await tester.tap(rowOf('Contagens'));
      await settle(tester);

      await showView(tester, 'Chats');
      await tester.tap(rowOf('Search · Larch'));
      await settle(tester);
      await contagensAnswers(tester, backend);
      await tester.tap(rowOf('Contagens · field_notebook'));
      await settle(tester);
      await showView(tester, 'Projects');

      expect(listLines(tester), ['Contagens', 'Observações']);
    },
  );
}
