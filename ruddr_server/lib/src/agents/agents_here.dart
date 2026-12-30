import '../generated/protocol.dart';
import 'agent_programs.dart';

/// Which of the registry's agents this machine has, and which of those are
/// signed in, as each stands now (A652; agents.md, *One agent is enough*):
/// what the app lists to run on, and what runs where nobody chose an agent, or
/// the one named isn't here.
///
/// The app says the same from what each descriptor tells of it
/// ([AgentDescriptor.here], [AgentDescriptor.signedIn]): `Agents.first` and
/// `agentOn`.
final class AgentsHere {
  const AgentsHere({
    required this.has,
    required this._signedIn,
    this.look,
    this.gone,
    this.onMac = false,
  });

  /// Whether an agent's own program is on this machine now
  /// (MachineAdds.commandOf).
  final bool Function(AgentKind kind) has;

  /// Whether an agent's own login is in, as it said itself (SignIns.isIn);
  /// null while it isn't known.
  final bool? Function(AgentKind kind) _signedIn;

  /// Looks again for the agents' own programs, one you installed or removed
  /// since (MachineAdds.look; S864), done once [has] says; none looks no more.
  final Future<void> Function()? look;

  /// Whether an agent's own program is gone from this machine, looked for
  /// again now (MachineAdds.gone; S864): one it's asked to run then can't
  /// start. None says it of none.
  final Future<bool> Function(AgentKind kind)? gone;

  /// Whether this machine is a Mac, which the words name.
  final bool onMac;

  /// Whether [kind]'s own login is in; null while it isn't known, as its last
  /// check failed or none answered yet (S864), and for one that isn't here.
  bool? signedIn(AgentKind kind) => has(kind) ? _signedIn(kind) : null;

  /// What nobody chose runs on: the first in the registry's order that's here
  /// and didn't say it's signed out, else the first that's here; null with
  /// none. One not known to be in or out keeps its place.
  AgentKind? get first {
    final here = [
      for (final AgentProgram(:kind) in agentPrograms)
        if (has(kind)) kind,
    ];
    return here.where((kind) => signedIn(kind) != false).firstOrNull ??
        here.firstOrNull;
  }

  /// What runs where a role or a template names [named]: that one while it's
  /// here, else [first]; [named] still with none here, whose launch says why
  /// it can't.
  AgentKind on(AgentKind named) => has(named) ? named : first ?? named;

  /// That [named], which [whose] role names, isn't here: `Claude, which its
  /// role names, isn't on this PC`.
  String notHere(AgentKind named, {String whose = 'its'}) =>
      '${programOf(named)?.name ?? named.name}, which $whose role names, '
      'isn\'t on this ${onMac ? 'Mac' : 'PC'}';
}
