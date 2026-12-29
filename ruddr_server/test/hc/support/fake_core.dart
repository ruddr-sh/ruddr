/// The fakes of hc for the server's tests: the package's
/// (`package:hc_client/testing.dart`), with hc's terminal records labelled
/// as the server's own by default.
library;

import 'package:hc_client/testing.dart' as hc show FakeHcCore, terminalRecord;

export 'package:hc_client/testing.dart' hide terminalRecord;

/// A terminal record as hc sends it, with the given facts: the package's,
/// with [labels] `app=ruddr` unless given, as a terminal the server
/// launched carries (SPEC §7.4).
Map<String, Object?> terminalRecord(
  String address, {
  Map<String, String> labels = const {'app': 'ruddr'},
  Map<String, Object?>? status,
  int turn = 0,
  String state = 'live',
}) => hc.terminalRecord(
  address,
  labels: labels,
  status: status,
  turn: turn,
  state: state,
);

/// The calls a test is about, of those [hc.FakeHcCore.calls] holds.
extension CallsAbout on hc.FakeHcCore {
  /// hc's calls, less the machine reader's `server.status`: a server
  /// started whole asks it once a minute (S143), by its own clock, so one
  /// can fall between any two of a test's reads.
  List<(String, Map<String, Object?>)> get callsButStatus => [
    for (final call in calls)
      if (call.$1 != 'server.status') call,
  ];

  /// What the server did in [terminal], in order: each send as
  /// `send <text>`, each keys call as `keys <keys>`.
  List<String> typedAndPressed(String terminal) => [
    for (final (method, params) in calls)
      if (params['terminal'] == terminal)
        if (method == 'terminal.send')
          'send ${params['text']}'
        else if (method == 'terminal.keys' &&
            (params['keys']! as List).isNotEmpty)
          'keys ${(params['keys']! as List).join(' ')}',
  ];
}
