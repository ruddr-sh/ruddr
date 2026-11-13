import 'package:flutter/foundation.dart';

import 'chat.dart';

/// A role a new chat's agent can start in (SPEC §19): a file in the server's
/// roles/ folder, `<name>.md`, which names the agent it runs on unless Runs
/// on picks another, and the model and effort it runs on, unless you pick
/// others (picker.md, *A new chat*).
@immutable
class Role {
  const Role({
    required this.name,
    required this.agent,
    this.model,
    this.effort,
  });

  /// The coordinator's name: the role a new chat starts in unless you choose
  /// another, while the server has it (shell.md, *A chat in any role*).
  static const coordinator = 'coordinator';

  /// Its file's name without `.md`: 1 to 32 of a-z 0-9 - _.
  final String name;

  /// The agent its file names, which Runs on shows once you choose it.
  final AgentKind agent;

  /// The model its file names for [agent], by its name as the agent's card
  /// shows it, which the server gives (S98: `opus` is Opus); null for none.
  /// Each of [model] and [effort] stands alone: a file can name either
  /// without the other.
  final String? model;

  /// The effort its file names for [agent]; null for none.
  final String? effort;

  /// Its name as the role chip and its menu write it.
  String get label => labelOf(name);

  /// The role [name] as the role chip and its menu write it: its file's
  /// name, with a capital first letter.
  static String labelOf(String name) =>
      name.isEmpty ? name : '${name[0].toUpperCase()}${name.substring(1)}';

  @override
  bool operator ==(Object other) =>
      other is Role &&
      other.name == name &&
      other.agent == agent &&
      other.model == model &&
      other.effort == effort;

  @override
  int get hashCode => Object.hash(name, agent, model, effort);

  @override
  String toString() =>
      'Role(${[name, agent.name, ?model, ?effort].join(', ')})';
}
