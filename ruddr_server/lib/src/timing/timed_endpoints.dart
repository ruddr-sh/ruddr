import 'dart:async';

import 'package:serverpod/serverpod.dart';

import '../agents/agent_service.dart' show AgentService;
import '../generated/protocol.dart' show AgentErrorKind, AgentException;
import '../machine/disk_writes.dart';
import '../reads_aside.dart' show ReadsOver;
import '../refusals.dart' show noLongerThere;
import 'call_time.dart';
import 'call_times.dart';
import 'call_timing.dart';
import 'calls_that_read.dart';
import 'loop_watch.dart';

/// Times every call of [endpoints]' (S155), but a stream's: each runs in a
/// [CallTiming] of its own, counted among the calls running
/// ([CallTiming.idle]), and as its session closes, its time and where it
/// went go to [times] (S629), a call of the chat's endpoint with its
/// chat's id (L589), with how long [loop] saw the event loop held
/// meanwhile, and, when it took [slow] or more, in its session's log, which
/// Serverpod writes as the slow session's.
///
/// A call's time runs from its method's start to its session's close on
/// a [watch] of its own, a [Stopwatch]: never the session's duration, which
/// is the wall clock's and jumps as the machine's clock is set, as WSL's
/// after a pause.
void timeCalls(
  EndpointDispatch endpoints,
  CallTimes times, {
  LoopWatch? loop,
  Duration slow = const Duration(milliseconds: 100),
  Stopwatch Function() watch = Stopwatch.new,
}) => _wrapCalls(endpoints, (endpoint, name, method) {
  final call = '$endpoint.$name';
  return (session, params) {
    final timing = CallTiming(call)..begin();
    final clock = watch()..start();
    final before = loop?.late ?? Duration.zero;
    session.addWillCloseListener((session) {
      timing.end();
      final time = CallTime.of(
        call,
        clock.elapsed,
        timing,
        chat: switch (params) {
          {'chatId': final int chat} when endpoint == 'chat' => chat,
          _ => null,
        },
        loop: (loop?.late ?? Duration.zero) - before,
      );
      times.record(time);
      if (time.took >= slow) {
        session.log('where its time went: ${time.words}');
      }
    });
    return timing.run(() => method.call(session, params));
  };
});

/// Whether [method] carries words of yours to an agent, which one the disk
/// refused lost ([refuseOnDisk]): each such call takes the app's id for
/// them, `sendId`, to be taken once.
bool _carriesYourWords(MethodConnector method) =>
    method.params.containsKey('sendId');

/// Answers each call of [endpoints]' that has to write in words while your
/// PC's disk takes no writes (S749; loading.md, *A disk that takes no
/// writes*), but a stream's: the one place for all of them. The database's
/// writes are refused so already (TimedDatabase); a file's error of the
/// disk's, which [disk] is told of here, is answered as they are
/// ([DiskWrites.refusalOf]). Words of yours it refused are something lost in
/// the chat they were for, by what the call names, as [chatOf] finds it.
void refuseOnDisk(
  EndpointDispatch endpoints,
  DiskWrites disk, {
  required Future<int?> Function(Map<String, dynamic> params) chatOf,
}) => _wrapCalls(endpoints, (endpoint, name, method) {
  final carries = _carriesYourWords(method);
  return (session, params) async {
    try {
      return await method.call(session, params);
    } on Object catch (error, trace) {
      final refusal = DiskWrites.isRefusal(error)
          ? error
          : await disk.refusalOf(error);
      if (refusal == null) rethrow;
      if (carries) {
        if (await chatOf(params) case final chat?) disk.lostIn(chat);
      }
      Error.throwWithStackTrace(refusal, trace);
    }
  };
});

/// Answers each refusal of a call of yours, or of a stream of yours, in words
/// for you (S839), the one place for all of them: one for what isn't there,
/// with none of its own, says [noLongerThere]. An app shows those of a server
/// from before by their message, which this one's `no chat 8` isn't fit for.
///
/// A call's whose words leave its cause out has it logged; a stream's is in
/// its session's log. An agent's call, one with a `token`, needs neither:
/// what it's answered holds the cause.
void sayRefusals(
  EndpointDispatch endpoints, {
  required void Function(String message) log,
}) {
  _wrapCalls(endpoints, (endpoint, name, method) {
    if (method.params.containsKey('token')) return method.call;
    return (session, params) async {
      try {
        return await method.call(session, params);
      } on AgentException catch (error, trace) {
        final said = _said(error);
        if (said.says != null) {
          log('$endpoint.$name refused (${error.kind.name}): ${error.message}');
        }
        Error.throwWithStackTrace(said, trace);
      }
    };
  });
  _wrapStreams(endpoints, (endpoint, name, method) {
    if (method.params.containsKey('token')) return method.call;
    return (session, params, streams) =>
        switch (method.call(session, params, streams)) {
          final Stream<dynamic> events => events.handleError(
            (Object error, StackTrace trace) => Error.throwWithStackTrace(
              _said(error as AgentException),
              trace,
            ),
            test: (error) => error is AgentException,
          ),
          final other => other,
        };
  });
}

/// Has each call and each stream of [endpoints]' whose read the server's stop
/// cut ([ReadsOver]; S983) end with no word of its own in the log, as the stop
/// says so of them all, once (S968): the one place for all of them, whichever
/// listener they came through.
///
/// - **A call's session** closes here, with no error for it to log, and its
///   device is answered as for any error (OwnServer).
/// - **A stream** tells nothing more until the server ends its connection, as
///   one with nothing new to tell: an error would be logged, and its end would
///   say that it told all there is.
void endWithReads(EndpointDispatch endpoints) {
  _wrapCalls(
    endpoints,
    (endpoint, name, method) => (session, params) async {
      try {
        return await method.call(session, params);
      } on ReadsOver {
        await session.close();
        rethrow;
      }
    },
  );
  _wrapStreams(
    endpoints,
    (endpoint, name, method) =>
        (session, params, streams) =>
            switch (method.call(session, params, streams)) {
              final Stream<dynamic> events => _untilCut(events),
              final other => other,
            },
  );
}

/// What [events] tell, and neither an error nor an end once a read of theirs
/// was cut ([endWithReads]).
Stream<dynamic> _untilCut(Stream<dynamic> events) {
  var isCut = false;
  return StreamTransformer<dynamic, dynamic>.fromHandlers(
    handleError: (error, trace, told) {
      if (error is ReadsOver) {
        isCut = true;
      } else {
        told.addError(error, trace);
      }
    },
    handleDone: (told) {
      if (!isCut) told.close();
    },
  ).bind(events);
}

/// Has each call and each stream of [endpoints]' that writes wait for what
/// [until] gives, asked as it comes, null for nothing, its time counted as
/// [part]'s. The one place for all of them, whichever listener they came
/// through. Those of [reads], by name, go on at once, and those that wait by
/// themselves ([callsThatWaitThemselves]); any other is taken for one that
/// writes. It holds them for two things:
///
/// - the update that put this server in, which can still be taken back, and
///   with it all that was written since (S871; WayBack.settled);
/// - the server's start, until it has read what they look in ([chatsRead]),
///   but those of the endpoints [but], which look in none of it.
///
/// They go on in the order they came. Where [until] fails, as the server stops
/// first, so do they, none of them begun: whoever called has no answer, and
/// asks the next server. What the server does by itself waits for nothing here.
void holdWrites(
  EndpointDispatch endpoints,
  Future<void>? Function() until, {
  Set<String> reads = callsThatRead,
  Set<String> but = const {},
  CallPart part = CallPart.update,
}) {
  bool goesOn(String endpoint, String name) =>
      but.contains(endpoint) ||
      reads.contains('$endpoint.$name') ||
      callsThatWaitThemselves.contains('$endpoint.$name');
  _wrapCalls(endpoints, (endpoint, name, method) {
    if (goesOn(endpoint, name)) return method.call;
    return (session, params) async {
      if (until() case final settled?) {
        await CallTiming.timed(
          part,
          () => CallTiming.waiting(() => settled),
        );
      }
      return method.call(session, params);
    };
  });
  _wrapStreams(endpoints, (endpoint, name, method) {
    if (goesOn(endpoint, name)) return method.call;
    return (session, params, streams) => switch (until()) {
      null => method.call(session, params, streams),
      final settled
          when method.returnType == MethodStreamReturnType.streamType =>
        Stream.fromFuture(settled).asyncExpand(
          (_) => method.call(session, params, streams) as Stream<dynamic>,
        ),
      final settled => settled.then(
        (_) => method.call(session, params, streams),
      ),
    };
  });
}

/// What each call that writes waits for as the server starts ([holdWrites];
/// S901): the chats' read of [agents], which comes after the rows of each
/// service that `run` starts before it. The server answers before it, and an
/// app opens on what it kept, so you may act on what's there and isn't read
/// yet: a routine turned off then was "no routine", and a note went to another
/// chat than its own. Null once they're read. It fails with [StartUndone] once
/// the server stops first.
///
/// What `run` starts after the chats isn't read by then: the threads and your
/// drafts, for which what's asked of them waits by itself, as it has to of any
/// other that starts there, and the calls, asked for nothing they read there.
///
/// One that reads waits for its own read by itself, as each knows what that
/// is: a list goes on as soon as it's there.
Future<void>? chatsRead(AgentService agents) => agents.isLoaded
    ? null
    : agents.loaded.onError<AgentException>(
        (_, _) => throw const StartUndone(),
      );

/// What a call that writes ends with where its server stops before it has read
/// its chats ([chatsRead]): nothing of it was begun.
final class StartUndone implements Exception {
  const StartUndone();

  @override
  String toString() =>
      'the server stops before it has read its chats: nothing of this call '
      'was begun';
}

/// [refused], with words for you where it's for what isn't there and has none.
AgentException _said(AgentException refused) => switch (refused) {
  AgentException(
    says: null,
    kind: AgentErrorKind.notFound || AgentErrorKind.gone,
  ) =>
    refused.copyWith(says: noLongerThere),
  _ => refused,
};

/// Puts in place of each call of [endpoints]', but a stream's, what [around]
/// makes of it.
void _wrapCalls(
  EndpointDispatch endpoints,
  MethodCall Function(String endpoint, String name, MethodConnector method)
  around,
) {
  for (final MapEntry(key: endpoint, value: connector)
      in endpoints.connectors.entries) {
    final methods = connector.methodConnectors;
    for (final MapEntry(key: name, value: method) in methods.entries.toList()) {
      if (method is! MethodConnector) continue;
      methods[name] = MethodConnector(
        name: method.name,
        params: method.params,
        returnsVoid: method.returnsVoid,
        call: around(endpoint, name, method),
      );
    }
  }
}

/// Puts in place of each stream of [endpoints]' what [around] makes of it.
void _wrapStreams(
  EndpointDispatch endpoints,
  MethodStream Function(
    String endpoint,
    String name,
    MethodStreamConnector method,
  )
  around,
) {
  for (final MapEntry(key: endpoint, value: connector)
      in endpoints.connectors.entries) {
    final methods = connector.methodConnectors;
    for (final MapEntry(key: name, value: method) in methods.entries.toList()) {
      if (method is! MethodStreamConnector) continue;
      methods[name] = MethodStreamConnector(
        name: method.name,
        params: method.params,
        returnType: method.returnType,
        streamParams: method.streamParams,
        call: around(endpoint, name, method),
      );
    }
  }
}
