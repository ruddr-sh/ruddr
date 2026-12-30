import 'dart:async';

import 'package:ruddr_server/src/chats/pictures_endpoint.dart';
import 'package:ruddr_server/src/generated/endpoints.dart';
import 'package:ruddr_server/src/timing/call_timing.dart';
import 'package:ruddr_server/src/timing/calls_that_read.dart';
import 'package:ruddr_server/src/timing/timed_endpoints.dart';
import 'package:serverpod/serverpod.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart' show untilDone;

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

  test(
    'Given every call and stream the server has, '
    'when those said to read are looked up, '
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
    },
  );
}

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
