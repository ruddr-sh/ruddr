import 'package:flutter/foundation.dart';

import 'chat.dart';

/// A role a new chat's agent can start in (SPEC §19): a file in the server's
/// roles/ folder, `<name>.md`, which names the agent it runs on unless Runs
/// on picks another.
@immutable
class Role {
  const Role({required this.name, required this.agent});

  /// The coordinator's name: the role a new chat starts in unless you choose
  /// another, while the server has it (shell.md, *A chat in any role*).
  static const coordinator = 'coordinator';

  /// Its file's name without `.md`: 1 to 32 of a-z 0-9 - _.
  final String name;

  /// The agent its file names, which Runs on shows once you choose it.
  final AgentKind agent;

  /// Its name as the role chip and its menu write it.
  String get label => labelOf(name);

  /// The role [name] as the role chip and its menu write it: its file's
  /// name, with a capital first letter.
  static String labelOf(String name) =>
      name.isEmpty ? name : '${name[0].toUpperCase()}${name.substring(1)}';

  @override
  bool operator ==(Object other) =>
      other is Role && other.name == name && other.agent == agent;

  @override
  int get hashCode => Object.hash(name, agent);

  @override
  String toString() => 'Role($name, ${agent.name})';
}
