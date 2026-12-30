import 'dart:async';

import 'package:ruddr_server/src/agents/agent_service.dart';
import 'package:ruddr_server/src/chats/pictures_endpoint.dart';
import 'package:ruddr_server/src/generated/endpoints.dart';
import 'package:ruddr_server/src/generated/protocol.dart'
    show AgentKind, AgentSubscription, Routine;
import 'package:ruddr_server/src/machine/subscriptions.dart';
import 'package:ruddr_server/src/routines/routines.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:ruddr_server/src/timing/call_timing.dart';
import 'package:ruddr_server/src/timing/calls_that_read.dart';
import 'package:ruddr_server/src/timing/timed_endpoints.dart';
import 'package:serverpod/serverpod.dart';
import 'package:test/test.dart';

import '../agents/support/starting_agents.dart';
import '../chats/support/chat_world.dart';
import '../hc/support/waits.dart' show untilDone;
import '../integration/test_tools/serverpod_test_tools.dart';
import '../machine/support/subscriptions.dart' show keptSubscriptions;
import '../routines/support/routine_world.dart';

/// A call that writes waits for the update that put its server in to be done,
/// as that server can still be taken back with all it wrote, and one that
/// reads goes on (S871): the one place every call and stream goes through.
void main() {
  group(
    'Given a server whose update isn\'t done, and notes to list, to save and to delete, of which only the list is said to read,',
    () {
      late Completer<void> update;
      late List<String> begun;
      late Future<Object?> Function(String name) call;

      setUp(() {
        update = Completer<void>();
        begun = [];
        final endpoints = _Endpoints(
          calls: {
            for (final name in ['list', 'save', 'delete'])
              name: (session, params) async {
                begun.add(name);
                return '$name done';
              },
          },
        );
        holdWrites(endpoints, () => update.future, reads: {'notes.list'});
        call = (name) async =>
            await (endpoints.methods[name]! as MethodConnector).call(
              _Session(),
              {},
            );
      });

      test(
        'when one saves, one deletes and one lists, '
        'then the list is answered, and nothing else is begun.',
        () async {
          unawaited(call('save'));
          unawaited(call('delete'));

          final listed = await untilDone(call('list'), 'the list');

          expect(
            [listed, begun],
            [
              'list done',
              ['list'],
            ],
          );
        },
      );

      test(
        'when one saves, one deletes, and the update is done, '
        'then both are done, in the order they came.',
        () async {
          final writes = [call('save'), call('delete')];
          update.complete();

          final answers = await untilDone(Future.wait(writes), 'the writes');

          expect(
            [answers, begun],
            [
              ['save done', 'delete done'],
              ['save', 'delete'],
            ],
          );
        },
      );

      test(
        'when one saves, and the server stops before the update is done, '
        'then it ends with no answer, and was never begun.',
        () async {
          final save = expectLater(call('save'), throwsStateError);
          update.completeError(StateError('the server stops'));

          await untilDone(save, 'the save to end');
          expect(begun, isEmpty);
        },
      );
    },
  );

  test(
    'Given a server that no update put in, '
    'when a call that writes comes, '
    'then it\'s done at once.',
    () async {
      final endpoints = _Endpoints(
        calls: {'save': (session, params) async => 'saved'},
      );
      holdWrites(endpoints, () => null, reads: const {});
      final save = endpoints.methods['save']! as MethodConnector;

      final answer = await untilDone(
        save.call(_Session(), {}) as Future<Object?>,
        'the save',
      );

      expect(answer, 'saved');
    },
  );

  test(
    'Given a server whose update isn\'t done, and a message of yours that waits for it, '
    'when the app asks what became of that message, and the update is done, '
    'then it hears that it went in, never that no server had it.',
    () async {
      final update = Completer<void>();
      var fate = 'none';
      final endpoints = _Endpoints(
        endpoint: 'agents',
        calls: {
          'sendToChat': (session, params) async => fate = 'typed',
          'sendFate': (session, params) async => fate,
        },
      );
      holdWrites(endpoints, () => update.future);
      Future<Object?> call(String name) async =>
          await (endpoints.methods[name]! as MethodConnector).call(
            _Session(),
            {},
          );

      unawaited(call('sendToChat'));
      final asked = call('sendFate');
      update.complete();

      expect(await untilDone(asked, 'what became of it'), 'typed');
    },
  );

  group(
    'Given a server whose update isn\'t done, a stream that watches the notes, said to read, and one that signs an agent in,',
    () {
      late Completer<void> update;
      late List<String> begun;
      late Stream<Object?> Function(String name) open;

      setUp(() {
        update = Completer<void>();
        begun = [];
        final endpoints = _Endpoints(
          streams: {
            for (final name in ['watch', 'signIn'])
              name: (session, params, streams) {
                begun.add(name);
                return Stream<Object?>.fromIterable(['$name 1', '$name 2']);
              },
          },
        );
        holdWrites(endpoints, () => update.future, reads: {'notes.watch'});
        open = (name) =>
            (endpoints.methods[name]! as MethodStreamConnector).call(
                  _Session(),
                  {},
                  {},
                )
                as Stream<Object?>;
      });

      test(
        'when both are opened, '
        'then the notes come, and no sign-in is begun.',
        () async {
          final signIn = open('signIn').listen((_) {});
          addTearDown(signIn.cancel);

          final notes = await untilDone(open('watch').toList(), 'the notes');

          expect(
            [notes, begun],
            [
              ['watch 1', 'watch 2'],
              ['watch'],
            ],
          );
        },
      );

      test(
        'when the sign-in is opened, and the update is done, '
        'then it goes on as it would have.',
        () async {
          final signIn = open('signIn').toList();
          update.complete();

          expect(await untilDone(signIn, 'the sign-in'), [
            'signIn 1',
            'signIn 2',
          ]);
        },
      );

      test(
        'when the sign-in is opened, the device goes away, and the update is done, '
        'then it was never begun.',
        () async {
          await open('signIn').listen((_) {}).cancel();
          update.complete();
          await pumpEventQueue();

          expect(begun, isEmpty);
        },
      );
    },
  );

  test(
    'Given what the server does in its spare time waiting for its calls to rest, '
    'when the one call there is waits for the update, '
    'then it goes on, as that call works at nothing.',
    () async {
      final update = Completer<void>();
      addTearDown(update.complete);
      final endpoints = _Endpoints(
        calls: {'save': (session, params) async => 'saved'},
      );
      holdWrites(endpoints, () => update.future, reads: const {});
      final timing = CallTiming('notes.save')..begin();
      addTearDown(timing.end);
      unawaited(
        timing.run(
          () async => (endpoints.methods['save']! as MethodConnector).call(
            _Session(),
            {},
          ),
        ),
      );

      await expectLater(
        untilDone(CallTiming.idle, 'the calls to rest'),
        completes,
      );
    },
  );

  group(
    'Given a server that starts, and hasn\'t read its chats yet,',
    () {
      late Completer<void> chats;
      late List<String> begun;

      setUp(() {
        chats = Completer<void>();
        begun = [];
      });

      /// Calls [endpoint]'s [name] of that server, which holds each call that
      /// it has under its own name.
      Future<Object?> call(String endpoint, String name) async {
        final endpoints = _Endpoints(
          endpoint: endpoint,
          calls: {name: (session, params) async => begun.add(name)},
        );
        holdWrites(
          endpoints,
          () => chats.future,
          but: endpointsWithNoChats,
          part: CallPart.start,
        );
        return (endpoints.methods[name]! as MethodConnector).call(
          _Session(),
          {},
        );
      }

      test(
        'when you turn a routine off, delete one and bring one back, and the chats are read, '
        'then each is begun only then, in the order they came (S901).',
        () async {
          final calls = [
            call('routines', 'setActive'),
            call('routines', 'delete'),
            call('routines', 'undelete'),
          ];
          await pumpEventQueue();
          final early = [...begun];
          chats.complete();
          await untilDone(Future.wait(calls), 'the calls');

          expect(early, isEmpty);
          expect(begun, ['setActive', 'delete', 'undelete']);
        },
      );

      test(
        'when you add a subscription, set one\'s plan and remove one, and the chats are read, '
        'then each is begun only then, in the order they came (S901).',
        () async {
          final calls = [
            call('machine', 'addSubscription'),
            call('machine', 'setSubscriptionPlan'),
            call('machine', 'removeSubscription'),
          ];
          await pumpEventQueue();
          final early = [...begun];
          chats.complete();
          await untilDone(Future.wait(calls), 'the calls');

          expect(early, isEmpty);
          expect(begun, [
            'addSubscription',
            'setSubscriptionPlan',
            'removeSubscription',
          ]);
        },
      );

      test(
        'when you answer a check and note on it, and the chats are read, '
        'then each is begun only then, in the order they came (S901).',
        () async {
          final calls = [
            call('decisions', 'answer'),
            call('decisions', 'note'),
          ];
          await pumpEventQueue();
          final early = [...begun];
          chats.complete();
          await untilDone(Future.wait(calls), 'the calls');

          expect(early, isEmpty);
          expect(begun, ['answer', 'note']);
        },
      );

      test(
        'when you save a Markdown page, open a coordinator\'s review and read a finished item, and the chats are read, '
        'then each is begun only then, in the order they came (S901).',
        () async {
          final calls = [
            call('pages', 'save'),
            call('reviews', 'open'),
            call('state', 'read'),
          ];
          await pumpEventQueue();
          final early = [...begun];
          chats.complete();
          await untilDone(Future.wait(calls), 'the calls');

          expect(early, isEmpty);
          expect(begun, ['save', 'open', 'read']);
        },
      );

      test(
        'when the app asks who the server is, '
        'then it says so at once, as an app that looks for it waits for that (S901).',
        () async {
          await untilDone(call('ruddr', 'identify'), 'who it is');

          expect(begun, ['identify']);
        },
      );

      test(
        'when the computer\'s app says that it goes to sleep, and that it woke, '
        'then each phone hears so at once, as said late it\'s past (S892).',
        () async {
          await untilDone(call('machine', 'goesToSleep'), 'the sleep');
          await untilDone(call('machine', 'wokeUp'), 'the wake');

          expect(begun, ['goesToSleep', 'wokeUp']);
        },
      );

      test(
        'when a phone pairs, '
        'then it does at once, as it looks in no chat (S901).',
        () async {
          await untilDone(call('pairing', 'claim'), 'the pairing');

          expect(begun, ['claim']);
        },
      );
    },
  );

  withServerpod(
    'A server that starts',
    rollbackDatabase: RollbackDatabase.disabled,
    (builder, _) {
      group(
        'Given a chat whose agent set "The week\'s posts" for Sundays at 10:00, its server started again, which has read neither its routines nor its chats,',
        () {
          final thursday = DateTime.utc(2026, 12, 24, 9);
          late Completer<void> reading;
          late Future<void> starting;
          late AgentService agents;
          late Routines routines;
          late int routine;

          setUp(() async {
            final before = await RoutineWorld.start(builder, now: thursday);
            final chat = await before.chat('s901-posts');
            await before.routines.set(
              chat.token,
              'The week\'s posts',
              '0 10 * * 0',
              'Write the week\'s posts.',
            );
            routine = (await _kept(builder)).id!;
            await before.chats.close();
            final read = reading = Completer<void>();
            final made = Completer<ChatWorld>();
            starting = ChatWorld.start(
              builder,
              agentSessions: <T>(action) async {
                await untilDone(read.future, 'the chats to be read');
                return action(builder.build());
              },
              beforeHc: made.complete,
            );
            final world = await untilDone(made.future, 'its services');
            agents = world.agents;
            routines = Routines(
              withSession: world.withSession,
              team: world.team,
              times: ClockTimes(),
              now: () => thursday,
            );
            addTearDown(routines.close);
            RuddrServices.routines = routines;
            addTearDown(() => RuddrServices.routines = null);
          });

          test(
            'when you turn it off, and then both are read, '
            'then it is off (S901).',
            () async {
              final endpoints = Endpoints()..initializeEndpoints(_Server());
              holdWrites(
                endpoints,
                () => chatsRead(agents),
                part: CallPart.start,
              );
              final setActive =
                  endpoints
                          .connectors['routines']!
                          .methodConnectors['setActive']!
                      as MethodConnector;

              final off = setActive.call(builder.build(), {
                'id': routine,
                'active': false,
              });
              await routines.start();
              reading.complete();
              await starting;
              await untilDone(Future.value(off), 'the routine to be off');

              expect((await _kept(builder)).active, isFalse);
            },
          );
        },
      );

      group(
        'Given a subscription Second, and its server started again, which has read neither its subscriptions nor its chats,',
        () {
          late Completer<void> chats;
          late Subscriptions again;
          late int second;

          setUp(() async {
            await keptSubscriptions(builder);
            final added = DateTime.utc(2026, 12, 24, 9);
            final row = await AgentSubscription.db.insertRow(
              builder.build(),
              AgentSubscription(
                agentKind: AgentKind.claude,
                name: 'Second',
                token: 'token-second',
                addedAt: added,
                tokenEndsAt: added.add(const Duration(days: 365)),
              ),
            );
            second = row.id!;
            chats = Completer<void>();
            again = Subscriptions(
              withSession: <T>(action) => action(builder.build()),
            );
            addTearDown(again.close);
            RuddrServices.subscriptions = again;
            addTearDown(() => RuddrServices.subscriptions = null);
          });

          test(
            'when you remove it, and then both are read, '
            'then it is gone (S901).',
            () async {
              final endpoints = Endpoints()..initializeEndpoints(_Server());
              holdWrites(endpoints, () => chats.future, part: CallPart.start);
              final remove =
                  endpoints
                          .connectors['machine']!
                          .methodConnectors['removeSubscription']!
                      as MethodConnector;

              final removed = remove.call(builder.build(), {'id': second});
              await again.start();
              chats.complete();
              await untilDone(Future.value(removed), 'the subscription to go');

              expect(again.taken(AgentKind.claude, 'Second'), isFalse);
            },
          );
        },
      );

      test(
        'Given a server that starts, and hasn\'t read its chats yet, '
        'when it begins to stop, '
        'then a call that writes ends with no answer, its words saying that nothing of it was begun (S901).',
        () async {
          final agents = startingAgents(await ChatWorld.start(builder));
          final waiting = expectLater(
            chatsRead(agents),
            throwsA(
              isA<StartUndone>().having(
                (it) => '$it',
                'words',
                'the server stops before it has read its chats: nothing of this call was begun',
              ),
            ),
          );

          agents.stopLoading();

          await untilDone(waiting, 'the call to end');
        },
      );
    },
  );

  test(
    'Given every call and stream the server has, '
    'when those said to read, those said to wait by themselves, and the endpoints said to look in no chat, are looked up, '
    'then each is one of them.',
    () {
      final server = _Server();
      final endpoints = Endpoints()..initializeEndpoints(server);
      PictureBytesEndpoint.addTo(endpoints, server);
      final known = {
        for (final connector in endpoints.connectors.values)
          for (final name in connector.methodConnectors.keys)
            '${connector.name}.$name',
      };

      expect(callsThatRead.difference(known), isEmpty);
      expect(callsThatWaitThemselves.difference(known), isEmpty);
      expect(
        endpointsWithNoChats.difference({
          for (final connector in endpoints.connectors.values) connector.name,
        }),
        isEmpty,
      );
    },
  );
}

/// The one routine there is, as its row is kept.
Future<Routine> _kept(TestSessionBuilder builder) async =>
    (await Routine.db.find(builder.build())).single;

/// The calls and streams of one [endpoint], by their names (mechanics only).
final class _Endpoints extends EndpointDispatch {
  _Endpoints({
    this.endpoint = 'notes',
    Map<String, MethodCall> calls = const {},
    Map<String, MethodStream> streams = const {},
  }) {
    connectors[endpoint] = EndpointConnector(
      name: endpoint,
      endpoint: _Endpoint(),
      methodConnectors: {
        for (final MapEntry(key: name, value: call) in calls.entries)
          name: MethodConnector(name: name, params: {}, call: call),
        for (final MapEntry(key: name, value: call) in streams.entries)
          name: MethodStreamConnector(
            name: name,
            params: {},
            streamParams: {},
            returnType: MethodStreamReturnType.streamType,
            call: call,
          ),
      },
    );
  }

  final String endpoint;

  Map<String, EndpointMethodConnector> get methods =>
      connectors[endpoint]!.methodConnectors;

  @override
  void initializeEndpoints(Server server) {}
}

final class _Endpoint extends Endpoint {}

final class _Session implements Session {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _Server implements Server {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
