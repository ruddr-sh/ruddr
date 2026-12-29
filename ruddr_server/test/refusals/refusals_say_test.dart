import 'dart:async';

import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/agents/server_hc.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/github/github_client.dart';
import 'package:ruddr_server/src/refusals.dart';
import 'package:ruddr_server/src/timing/timed_endpoints.dart';
import 'package:serverpod/serverpod.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart' show untilDone;

/// What a refusal says to a person beside the text it has for an agent (S839;
/// `lib/src/refusals.dart`): of hc and of GitHub, each in a sentence that says
/// what to do; and its cause in the server's log. A chat's record's are with
/// its own tests.
void main() {
  test(
    "Given hc's answer to a send lost on its way, "
    'when the server refuses the send, '
    'then it says to you to check the chat first, and to an agent that it may have gone through.',
    () {
      const lost = HcUnavailableException('connection reset by peer');

      final refused = agentErrorOf(lost)!;

      expect(
        [refused.says, refused.message],
        [
          "Ruddr can't tell whether this went through. Check the chat before "
              'you try again.',
          'its answer was lost, so it may have gone through',
        ],
      );
    },
  );

  test(
    'Given an agent that asks you something, as hc says, '
    'when the server refuses what you send it, '
    'then it says to you to answer it first.',
    () {
      const asking = HcException('blocked', 't7 is blocked');

      final refused = agentErrorOf(asking)!;

      expect(refused.says, 'Its agent is asking something. Answer it first.');
    },
  );

  test(
    "Given an agent's program that hc can't start, in hc's own words, "
    'when the server refuses the start, '
    "then hc's words are the agent's, and yours say what to check.",
    () {
      const unstarted = HcException(
        'spawn_failed',
        'spawn /opt/claude: ENOENT (os error 2)',
      );

      final refused = agentErrorOf(unstarted)!;

      expect(
        [refused.says, refused.message],
        [
          "It didn't start. Check that its program runs in a terminal.",
          'spawn /opt/claude: ENOENT (os error 2)',
        ],
      );
    },
  );

  test(
    "Given GitHub's limit reached until 05:00 UTC, "
    'when the server refuses what reads it, '
    'then it leaves a place for the time, which goes beside it.',
    () {
      final until = DateTime.utc(2026, 12, 28, 5);
      final limited = GitHubException(
        GitHubFailure.rateLimited,
        "GitHub's secondary rate limit (403, 0 of 5000 left)",
        until: until,
      );

      final refused = refusal(
        AgentErrorKind.failed,
        "GitHub can't read #5 now: ${limited.message}",
        says: limited.says,
        at: limited.until,
      );

      expect(
        [refused.says, refused.at],
        ["GitHub's limit is reached. Ruddr reads it again at {at}.", until],
      );
    },
  );

  test(
    'Given GitHub refusing a review, as it approves your own pull request, '
    'when the server says why to you, '
    'then it sends you to GitHub, never to try the same again.',
    () {
      const own = GitHubException(
        GitHubFailure.refused,
        'Can not approve your own pull request',
        status: 422,
      );

      expect(
        own.says,
        'GitHub refused this. Check it on GitHub, then try again.',
      );
    },
  );

  test(
    'Given GitHub answering 502, '
    'when the server says why to you, '
    'then it asks you to try again.',
    () {
      const down = GitHubException(
        GitHubFailure.refused,
        'GitHub answered 502: Bad Gateway',
        status: 502,
      );

      expect(down.says, 'GitHub had an error. Try again.');
    },
  );

  group("Given a call of yours that's refused with words for you,", () {
    late MethodConnector pause;
    late List<String> logged;

    setUp(() {
      logged = [];
      final endpoints = _Endpoints({
        'chats.pause': (session, params) async => throw refusal(
          AgentErrorKind.stopped,
          "chat 8 didn't pause: it stands Moving",
          says: "It didn't pause. Try again.",
        ),
      });
      sayRefusals(endpoints, log: logged.add);
      pause =
          endpoints.connectors['chats']!.methodConnectors['pause']!
              as MethodConnector;
    });

    test(
      "when it's called, "
      'then the log has its cause, and you get the refusal as it was.',
      () async {
        final refused = await pause
            .call(_Session(), {})
            .then<Object?>((_) => null, onError: (Object error) => error);

        expect(
          [logged, (refused as AgentException?)?.says],
          [
            [
              "chats.pause refused (stopped): chat 8 didn't pause: it stands "
                  'Moving',
            ],
            "It didn't pause. Try again.",
          ],
        );
      },
    );
  });

  group(
    "Given a call and a stream of yours refused as there's no chat 8, with no words for you,",
    () {
      late EndpointDispatch endpoints;
      late List<String> logged;

      setUp(() {
        logged = [];
        final gone = AgentException(
          kind: AgentErrorKind.notFound,
          message: 'no chat 8',
        );
        endpoints = _Endpoints(
          {'chats.pause': (session, params) async => throw gone},
          streams: {
            'chat.watch': (session, params, streams) =>
                Stream<int>.fromFutures([Future.value(1), Future.error(gone)]),
          },
        );
        sayRefusals(endpoints, log: logged.add);
      });

      test(
        'when the call is made, '
        "then you read that it's no longer there, and the log has what.",
        () async {
          final pause =
              endpoints.connectors['chats']!.methodConnectors['pause']!;

          final refused = await (pause as MethodConnector)
              .call(_Session(), {})
              .then<Object?>((_) => null, onError: (Object error) => error);

          expect(
            [(refused as AgentException?)?.says, logged],
            [
              "It's no longer there.",
              ['chats.pause refused (notFound): no chat 8'],
            ],
          );
        },
      );

      test(
        'when the stream is listened to, '
        "then what it tells comes, and it ends saying that it's no longer there.",
        () async {
          final watch =
              endpoints.connectors['chat']!.methodConnectors['watch']!;

          final heard = <Object?>[];
          final ended = Completer<void>();
          final Stream<Object?> events = (watch as MethodStreamConnector).call(
            _Session(),
            {},
            {},
          );
          events.listen(
            heard.add,
            onError: (Object error) =>
                heard.add((error as AgentException).says),
            onDone: ended.complete,
          );
          await untilDone(ended.future, 'the stream\'s end');

          expect(heard, [1, "It's no longer there."]);
        },
      );
    },
  );

  test(
    "Given an agent's call refused as there's no chat 8, "
    "when it's made, "
    'then the refusal is as it was, with no words for you.',
    () async {
      final endpoints = _Endpoints(
        {
          'chats.pause': (session, params) async => throw AgentException(
            kind: AgentErrorKind.notFound,
            message: 'no chat 8',
          ),
        },
        params: {'token'},
      );
      sayRefusals(endpoints, log: (_) {});
      final pause = endpoints.connectors['chats']!.methodConnectors['pause']!;

      final refused = await (pause as MethodConnector)
          .call(_Session(), {})
          .then<Object?>((_) => null, onError: (Object error) => error);

      expect(
        [
          for (final it in [refused as AgentException?]) ...[
            it?.message,
            it?.says,
          ],
        ],
        ['no chat 8', null],
      );
    },
  );
}

/// [calls]' endpoints, each by its endpoint's and its method's name (mechanics
/// only).
final class _Endpoints extends EndpointDispatch {
  _Endpoints(
    Map<String, MethodCall> calls, {
    Map<String, MethodStream> streams = const {},
    Set<String> params = const {},
  }) {
    final described = {
      for (final name in params)
        name: ParameterDescription(name: name, type: String, nullable: false),
    };
    void add(String key, EndpointMethodConnector Function(String name) make) {
      final [endpoint, method] = key.split('.');
      connectors[endpoint] = EndpointConnector(
        name: endpoint,
        endpoint: _Endpoint(),
        methodConnectors: {method: make(method)},
      );
    }

    for (final MapEntry(:key, value: call) in calls.entries) {
      add(
        key,
        (name) => MethodConnector(name: name, params: described, call: call),
      );
    }
    for (final MapEntry(:key, value: call) in streams.entries) {
      add(
        key,
        (name) => MethodStreamConnector(
          name: name,
          params: described,
          returnType: MethodStreamReturnType.streamType,
          streamParams: {},
          call: call,
        ),
      );
    }
  }

  @override
  void initializeEndpoints(Server server) {}
}

final class _Endpoint extends Endpoint {}

final class _Session implements Session {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
