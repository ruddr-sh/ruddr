import 'package:serverpod/serverpod.dart';

import 'call_times.dart';
import 'call_timing.dart';

/// Times every call of [endpoints]' (S155), but a stream's: each runs in a
/// [CallTiming] of its own, counted among the calls running
/// ([CallTiming.idle]), and as its session closes, its time goes to
/// [times] and, when it took [slow] or more, where that time went goes in
/// its session's log, which Serverpod writes as the slow session's.
///
/// A call's time runs from its method's start to its session's close on
/// a [watch] of its own, a [Stopwatch]: never the session's duration, which
/// is the wall clock's and jumps as the machine's clock is set, as WSL's
/// after a pause.
void timeCalls(
  EndpointDispatch endpoints,
  CallTimes times, {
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
          final timing = CallTiming()..begin();
          final clock = watch()..start();
          session.addWillCloseListener((session) {
            timing.end();
            final took = clock.elapsed;
            times.record(call, took);
            if (took >= slow) {
              session.log('where its time went: ${timing.summary(took)}');
            }
          });
          return timing.run(() => method.call(session, params));
        },
      );
    }
  }
}
