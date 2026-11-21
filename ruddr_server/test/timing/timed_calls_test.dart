import 'package:ruddr_server/src/timing/call_times.dart';
import 'package:ruddr_server/src/timing/call_timing.dart';
import 'package:ruddr_server/src/timing/timed_endpoints.dart';
import 'package:serverpod/serverpod.dart';
import 'package:test/test.dart';

import '../transcripts/support/fixtures.dart';

/// Every call timed (S155): its time kept as its endpoint's and method's,
/// and a call of 100 ms or more telling its session's log, which
/// Serverpod writes as a slow session's, where that time went.
void main() {
  group(
    'Given decisions.answer timed, the calls\' times kept in a scratch folder, its call waiting 120 ms for a lock,',
    () {
      late String folder;
      late CallTimes times;
      late MethodConnector answer;
      late Duration took;

      setUp(() async {
        folder = (await scratchFolder()).path;
        final endpoints = _Endpoints({
          'decisions': {
            'answer': (session, params) async {
              CallTiming.add(
                CallPart.lock,
                const Duration(milliseconds: 120),
              );
              return 'answered';
            },
          },
        });
        times = CallTimes(folder: folder);
        addTearDown(times.close);
        timeCalls(endpoints, times, watch: () => _Watch(() => took));
        answer =
            endpoints.connectors['decisions']!.methodConnectors['answer']!
                as MethodConnector;
      });

      test(
        'when it\'s called, taking 150 ms in all, '
        'then its log says where its time went: lock 120 ms · files 0 ms · database 0 ms · voice check 0 ms · the rest 30 ms.',
        () async {
          took = const Duration(milliseconds: 150);
          final session = _Session();

          await answer.call(session, {});
          await session.closeNow();

          expect(session.logged, [
            'where its time went: lock 120 ms · files 0 ms · database 0 ms · voice check 0 ms · the rest 30 ms',
          ]);
        },
      );

      test(
        'when it\'s called, taking 50 ms in all, '
        'then its log says nothing, and its 50 ms are kept as decisions.answer\'s.',
        () async {
          took = const Duration(milliseconds: 50);
          final session = _Session();

          await answer.call(session, {});
          await session.closeNow();
          await times.flush();
          final kept = await CallTimes.read(
            folder,
            since: DateTime.utc(2000),
          );

          expect(
            [session.logged, kept],
            [
              <String>[],
              {
                'decisions.answer': [50.0],
              },
            ],
          );
        },
      );
    },
  );
}

/// Endpoints of [methods], each by its endpoint's name and its own.
final class _Endpoints extends EndpointDispatch {
  _Endpoints(Map<String, Map<String, MethodCall>> methods) {
    for (final MapEntry(key: name, value: calls) in methods.entries) {
      connectors[name] = EndpointConnector(
        name: name,
        endpoint: _Endpoint(),
        methodConnectors: {
          for (final MapEntry(key: method, value: call) in calls.entries)
            method: MethodConnector(name: method, params: {}, call: call),
        },
      );
    }
  }

  @override
  void initializeEndpoints(Server server) {}
}

final class _Endpoint extends Endpoint {}

/// A call's watch whose time is [elapsedNow]'s, however long it ran.
final class _Watch implements Stopwatch {
  _Watch(this.elapsedNow);

  final Duration Function() elapsedNow;

  @override
  Duration get elapsed => elapsedNow();

  @override
  void start() {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// A call's session as the timing sees it: what it was told to log, and
/// its listeners to its close.
final class _Session implements Session {
  final logged = <String>[];
  final _closing = <WillCloseListener>[];

  @override
  void addWillCloseListener(WillCloseListener listener) =>
      _closing.add(listener);

  @override
  void log(
    String message, {
    LogLevel? level,
    dynamic exception,
    StackTrace? stackTrace,
    Map<String, Object?>? metadata,
  }) => logged.add(message);

  /// Closes it, as Serverpod does once the call replied.
  Future<void> closeNow() async {
    for (final listener in _closing) {
      await listener(this);
    }
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
