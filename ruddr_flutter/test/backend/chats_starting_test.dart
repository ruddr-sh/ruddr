import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/time.dart' show clockProvider;

import '../support/app.dart' show drawingClock;
import '../support/fixtures.dart';
import '../support/stops.dart' show at;

// One clock tells every place that a chat's agent has been starting for 5 s
// (A487; chatsProvider), each chat's own, and a chat that starts stays the
// one it was while nothing of it changes, so that no row is built again for
// another's news.

/// Observações and Design pages alone, the first's agent starting since
/// 14:31 and the second's since 14:31:02.
List<Chat> twoStarting() => [
  ChatState.observacoes.copyWith(
    state: AgentState.idle,
    startingSince: at(14, 31),
  ),
  ChatState.designPages.copyWith(
    state: AgentState.idle,
    running: false,
    startingSince: DateTime(2026, 11, 6, 14, 31, 2),
  ),
];

/// Listens to the chats of [backend] from 14:31, its first list in, until
/// the test ends.
Future<ProviderContainer> listenTo(
  WidgetTester tester,
  FakeBackend backend,
) async {
  final container = ProviderContainer(
    overrides: [
      backendProvider.overrideWithValue(backend),
      clockProvider.overrideWithValue(drawingClock(at(14, 31))),
    ],
  );
  addTearDown(container.dispose);
  container.listen(chatsProvider, (_, _) {});
  await tester.pump();
  return container;
}

/// The names of the chats whose start shows, in [container]'s list.
String showing(ProviderContainer container) => [
  for (final chat in container.read(chatsProvider).requireValue)
    if (chat.starting) chat.name,
].join(', ');

void main() {
  group(
    'Given Observações starting since 14:31 and Design pages since 14:31:02,',
    () {
      late FakeBackend backend;

      setUp(() => backend = FakeBackend(chats: twoStarting()));

      testWidgets('when it is 14:31:05, '
          "then Observações' start alone shows.", (tester) async {
        final container = await listenTo(tester, backend);

        await tester.pump(const Duration(seconds: 5));
        final shows = showing(container);
        // Design pages' own 5 s aren't over.
        container.dispose();

        expect(shows, 'Observações');
      });

      testWidgets('when it is 14:31:07, '
          'then both starts show.', (tester) async {
        final container = await listenTo(tester, backend);

        await tester.pump(const Duration(seconds: 7));

        expect(showing(container), 'Observações, Design pages');
      });

      testWidgets('when both starts show and Search comes to the list, '
          'then the two draw as they did.', (tester) async {
        final container = await listenTo(tester, backend);
        await tester.pump(const Duration(seconds: 7));
        final before = container.read(chatsProvider).requireValue;

        backend.chats = [...backend.chats, ChatState.search];
        await tester.pump();

        final after = container.read(chatsProvider).requireValue;
        expect(
          (
            count: after.length,
            same: [
              for (final (index, chat) in before.indexed)
                chat.drawsAs(after[index]),
            ].join(', '),
          ),
          (count: 3, same: 'true, true'),
        );
      });

      testWidgets('when both starts show and you see Observações, '
          'then what draws the chats is told nothing.', (tester) async {
        final container = await listenTo(tester, backend);
        await tester.pump(const Duration(seconds: 7));
        var told = 0;
        container.listen(drawnChats, (_, _) => told++);

        backend.chats = [
          for (final chat in backend.chats)
            chat.id == ChatState.observacoes.id
                ? chat.withSeen(at(14, 32))
                : chat,
        ];
        await tester.pump();

        final seen = container.read(chatsProvider).requireValue.first;
        expect(
          (seenAt: seen.seenAt, starting: seen.starting, told: told),
          (seenAt: at(14, 32), starting: true, told: 0),
        );
      });
    },
  );
}
