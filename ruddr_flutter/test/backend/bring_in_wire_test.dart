import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/backend/wire.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/found.dart';

import '../support/app.dart';
import '../support/bring_in.dart';
import '../support/captures.dart';
import '../support/fake_api.dart';
import '../support/wire_fixtures.dart';
import 'server_backend_test.dart' show backendOver, snapshotOf;

/// Starts the app as a desktop drawing over [api]'s server, which holds no
/// chat, letting Bring in open.
Future<void> showOver(WidgetTester tester, FakeApi api) async {
  setDesktopDrawingSize(tester);
  await pumpApp(tester, backend: backendOver(api), frame: FakeFrame());
  api.lists.single.add(snapshotOf([]));
  await letBringInCome(tester);
}

/// Design pages as the server lists it: Claude, idle in herdr's terminal 4.
wire.FoundAgent designPagesOnTheWire() => wire.FoundAgent(
  kind: wire.AgentKind.claude,
  session: 'design-pages',
  folder: '~/code/kestrel',
  via: wire.FoundVia.main,
  title: 'Design pages',
  lastActivityAt: DateTime.utc(2026, 11, 14, 1, 2),
  state: wire.SessionState.runningIdle,
  place: wire.FoundPlace.herdr,
  placeName: 'terminal 4',
  avatarSeed: 'aa53',
);

void main() {
  test(
    "Given kestrel's repository on the wire, Design pages in it, "
    'when the app maps it, '
    "then it lists Design pages, idle in herdr's terminal 4, with its face, in project 3.",
    () {
      final repository = foundRepositoryOf(
        wire.FoundRepository(
          name: 'kestrel',
          folder: '~/code/kestrel',
          projectId: 3,
          agents: [designPagesOnTheWire()],
        ),
      );
      final agent = repository.agents.single;

      expect(
        (
          project: repository.projectId?.value,
          title: agent.title,
          state: agent.state,
          place: agent.place,
          placeName: agent.placeName,
          seed: agent.seed,
          via: agent.via,
        ),
        (
          project: 3,
          title: 'Design pages',
          state: FoundState.idle,
          place: FoundPlace.herdr,
          placeName: 'terminal 4',
          seed: 'aa53',
          via: FoundVia.main,
        ),
      );
    },
  );

  test('Given a session the server can neither place nor tell, '
      'when the app maps it, '
      'then it is not running, at no place.', () {
    final agent = foundAgentOf(
      designPagesOnTheWire().copyWith(
        state: wire.SessionState.unknown,
        place: wire.FoundPlace.unknown,
      ),
    );

    expect((agent.running, agent.place), (false, null));
  });

  test(
    'Given a session the server places in its agent\'s own app, which only `where` names (S180), '
    'when the app maps it, '
    'then it is at no place.',
    () {
      final agent = foundAgentOf(
        designPagesOnTheWire().copyWith(place: wire.FoundPlace.desktop),
      );

      expect(agent.place, isNull);
    },
  );

  test("Given Retry fix's row coming in after its turn, "
      'when the app maps it, '
      'then the chat is coming in after its turn.', () {
    final chat = chatOf(
      retryFixRow().copyWith(comingIn: wire.ComingIn.afterTurn),
    );

    expect(chat.comingIn, ComingIn.afterTurn);
  });

  test("Given Retry fix's row coming in a way the app doesn't know, "
      'when the app maps it, '
      'then the chat is loading.', () {
    final chat = chatOf(
      retryFixRow().copyWith(comingIn: wire.ComingIn.unknown),
    );

    expect(chat.comingIn, ComingIn.loading);
  });

  group(
    'Given the server answering Bring in with chat 21, stopping where it runs,',
    () {
      late FakeApi api;
      late ServerBackend backend;

      setUp(() {
        api = FakeApi();
        backend = backendOver(api);
      });

      test(
        'when you bring Design pages in named Design as chat 2\'s member, '
        'then the server is asked to bring its session in from its folder, with its face, named Design, as chat 2\'s member.',
        () async {
          await backend.bringIn(
            BringInPage.designPages,
            name: 'Design',
            coordinator: const ChatId(2),
          );

          final request = api.calls.single[1]! as wire.LaunchRequest;
          expect(
            (
              kind: request.kind,
              cwd: request.cwd,
              session: request.session,
              seed: request.avatarSeed,
              name: request.name,
              coordinator: request.coordinatorChatId,
            ),
            (
              kind: wire.AgentKind.claude,
              cwd: '~/code/kestrel',
              session: 'design-pages',
              seed: 'aa53',
              name: 'Design',
              coordinator: 2,
            ),
          );
        },
      );

      test('when you bring Design pages in, '
          'then it answers chat 21, stopping where it runs.', () async {
        final start = await backend.bringIn(BringInPage.designPages);

        expect(
          (start.chat, start.coming),
          (const ChatId(21), ComingIn.stopping),
        );
      });
    },
  );

  group("Given the server finding kestrel's Design pages, and no chat,", () {
    late FakeApi api;

    setUp(
      () => api = FakeApi()
        ..foundRepositories = [
          wire.FoundRepository(
            name: 'kestrel',
            folder: '~/code/kestrel',
            agents: [designPagesOnTheWire()],
          ),
        ],
    );

    testWidgets(
      'when you bring it in without renaming it, '
      "then the server is asked to bring its session in with no name of yours, its chat to follow the session's title.",
      (tester) async {
        await showOver(tester, api);

        await tester.tap(inFoundRow('Design pages', find.text('Bring in')));
        await letBringInCome(tester);

        final request =
            api.calls.singleWhere((call) => call.first == 'bringInFound')[1]!
                as wire.LaunchRequest;
        expect((request.session, request.name), ('design-pages', null));
      },
    );

    testWidgets(
      "when you bring it in and the server refuses it, as its session's folder is gone, "
      "then its row says why, in the server's words (L697).",
      (tester) async {
        api.bringInRefusal = wire.AgentException(
          kind: wire.AgentErrorKind.invalid,
          message: 'no folder at ~/code/kestrel',
        );
        await showOver(tester, api);

        await tester.tap(inFoundRow('Design pages', find.text('Bring in')));
        await letBringInCome(tester);

        expect(
          inFoundRow('Design pages', find.text('No folder at ~/code/kestrel.')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'when you bring it in and the server ends its chat 21 before it came in, with no status 20 s after launch, '
      "then its row says so, and not that it's in.",
      (tester) async {
        await showOver(tester, api);
        await tester.tap(inFoundRow('Design pages', find.text('Bring in')));
        await letBringInCome(tester);

        api.lists.single.add(
          snapshotOf([
            retryFixRow().copyWith(
              chatId: 21,
              name: 'Design pages',
              agentId: null,
              comingIn: null,
              stopped: wire.AgentStop.noStatus,
              hadTerminal: false,
            ),
          ]),
        );
        await letBringInCome(tester);

        expect(
          (
            said: inFoundRow(
              'Design pages',
              find.text('No status 20 s after launch'),
            ).evaluate().length,
            isIn: inFoundRow(
              'Design pages',
              find.text('✓ Brought in, chat 21'),
            ).evaluate().length,
          ),
          (said: 1, isIn: 0),
        );
      },
    );
  });

  test(
    "Given the server finding kestrel's Design pages, "
    "when the app follows Bring in's list, "
    'then its first list is kestrel with Design pages, its read not ended yet.',
    () async {
      final api = FakeApi()
        ..foundRepositories = [
          wire.FoundRepository(
            name: 'kestrel',
            folder: '~/code/kestrel',
            agents: [designPagesOnTheWire()],
          ),
        ];

      final found = await backendOver(api).watchFound().first;

      expect(_said(found), 'kestrel: Design pages');
    },
  );

  group(
    "Given Bring in's list followed, the server finding kestrel's Design pages, the read the watch started under way,",
    () {
      late FakeApi api;
      late List<FoundList> told;

      setUp(() async {
        api = FakeApi()
          ..foundReadAtOnce = false
          ..foundRepositories = [
            wire.FoundRepository(
              name: 'kestrel',
              folder: '~/code/kestrel',
              agents: [designPagesOnTheWire()],
            ),
          ];
        told = [];
        final following = backendOver(api).watchFound().listen(told.add);
        addTearDown(following.cancel);
        await pumpEventQueue();
      });

      test('when the server tells a change, pebble_sync with Design pages, '
          'then the next list is pebble_sync with Design pages.', () async {
        api.foundStreams.single.add(
          wire.FoundEvent(
            kind: wire.FoundEventKind.changed,
            repositories: [
              wire.FoundRepository(
                name: 'pebble_sync',
                folder: '~/code/pebble_sync',
                agents: [designPagesOnTheWire()],
              ),
            ],
          ),
        );
        await pumpEventQueue();

        expect(
          [for (final found in told) _said(found)],
          ['kestrel: Design pages', 'pebble_sync: Design pages'],
        );
      });

      test(
        'when the server tells that the read the watch started ended, '
        'then the next list is kestrel with Design pages again, read.',
        () async {
          api.foundStreams.single.add(
            wire.FoundEvent(kind: wire.FoundEventKind.read),
          );
          await pumpEventQueue();

          expect(
            [for (final found in told) _said(found)],
            ['kestrel: Design pages', 'kestrel: Design pages, read'],
          );
        },
      );

      test(
        'when the server tells an event of a kind the app does not know, pebble_sync with Design pages in it, '
        'then no list comes for it.',
        () async {
          api.foundStreams.single.add(
            wire.FoundEvent(
              kind: wire.FoundEventKind.unknown,
              repositories: [
                wire.FoundRepository(
                  name: 'pebble_sync',
                  folder: '~/code/pebble_sync',
                  agents: [designPagesOnTheWire()],
                ),
              ],
            ),
          );
          await pumpEventQueue();

          expect(
            [for (final found in told) _said(found)],
            ['kestrel: Design pages'],
          );
        },
      );
    },
  );
}

/// [found]'s repositories, each with the titles of its sessions, and
/// whether its read ended.
String _said(FoundList found) => [
  for (final each in found.repositories)
    '${each.name}: ${each.agents.map((agent) => agent.title).join()}',
  if (found.read) 'read',
].join(', ');
