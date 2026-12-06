import 'dart:async';

import 'package:ruddr_server/src/agents/agent_service.dart';
import 'package:ruddr_server/src/generated/protocol.dart';

import '../../hc/support/waits.dart';
import 'fake_terminals.dart';

/// Runs [report], what hc tells of terminal [address], and waits until
/// [agents]'s fleet shows [address] as [shows] wants. The fleet counts from
/// the moment it's called, as it is then and at each change after it, so a
/// view the fleet showed and dropped between two reads counts too, as a
/// rest that relaunches the agent and so ends its terminal (L230). Returns
/// the view that showed it; fails naming [what] after [hangAfter].
Future<AgentView> fleetShows(
  AgentService agents,
  String address,
  bool Function(AgentView view) shows, {
  required void Function() report,
  required String what,
}) async {
  final shown = Completer<AgentView>();
  void look(AgentView? view) {
    if (view == null || view.id != address || shown.isCompleted) return;
    if (shows(view)) shown.complete(view);
  }

  final changes = agents.watchFleet().listen((event) {
    switch (event.kind) {
      case FleetEventKind.snapshot:
        event.agents?.forEach(look);
      case FleetEventKind.added || FleetEventKind.changed:
        look(event.agent);
      case FleetEventKind.removed || FleetEventKind.unknown:
        break;
    }
  });
  try {
    look(agents.agents[address]);
    report();
    return await untilDone(shown.future, what);
  } finally {
    await changes.cancel();
  }
}

/// Sets [address]'s status to [state], as hc tells it on [terminals], with
/// its words [msg] when given, and waits until [agents]'s fleet shows it,
/// as [fleetShows] does. Returns the view that showed it.
Future<AgentView> statusShown(
  AgentService agents,
  FakeTerminals terminals,
  String address,
  String state, {
  String? msg,
}) => fleetShows(
  agents,
  address,
  (view) =>
      view.status?.state.name == state &&
      (msg == null || view.status?.message == msg),
  report: () => terminals.status(address, state, msg: msg),
  what: 'the fleet to show $address $state',
);
