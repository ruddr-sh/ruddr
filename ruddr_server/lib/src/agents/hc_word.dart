import 'package:hc_client/hc_client.dart';

/// What hc tells of a terminal's agent.
extension HcWord on HcTerminal {
  /// Its agent's own word: its status; or, before it has given one, what it
  /// asks as it starts (SPEC §8.3; S677). Codex reports each question it
  /// starts with by an id of its own, `startup/trust` its folder's, so hc
  /// keeps it among its records and gives no status for it.
  HcStatus? get word =>
      status ??
      (live
          ? records.values.where((it) => it.state == 'blocked').firstOrNull
          : null);
}
