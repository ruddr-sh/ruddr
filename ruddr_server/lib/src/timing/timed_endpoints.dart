import 'package:serverpod/serverpod.dart';

import '../machine/disk_writes.dart';
import 'call_time.dart';
import 'call_times.dart';
import 'call_timing.dart';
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

/// Whether [method], [call]'s, carries words of yours to an agent, which one
/// the disk refused lost ([refuseOnDisk]): each such call takes the app's id
/// for them, `sendId`, to be taken once, but `agents.send`, which takes none.
bool _carriesYourWords(String call, MethodConnector method) =>
    method.params.containsKey('sendId') || call == 'agents.send';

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
  final carries = _carriesYourWords('$endpoint.$name', method);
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
