import 'package:serverpod/serverpod.dart';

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
}) {
  for (final MapEntry(key: endpoint, value: connector)
      in endpoints.connectors.entries) {
    final methods = connector.methodConnectors;
    for (final MapEntry(key: name, value: method) in methods.entries.toList()) {
      if (method is! MethodConnector) continue;
      final call = '$endpoint.$name';
      methods[name] = MethodConnector(
        name: method.name,
        params: method.params,
        returnsVoid: method.returnsVoid,
        call: (session, params) {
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
        },
      );
    }
  }
}
