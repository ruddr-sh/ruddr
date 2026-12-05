/* AUTOMATICALLY GENERATED CODE DO NOT MODIFY */
/*   To generate run: "serverpod generate"    */

// ignore_for_file: implementation_imports
// ignore_for_file: library_private_types_in_public_api
// ignore_for_file: non_constant_identifier_names
// ignore_for_file: public_member_api_docs
// ignore_for_file: type_literal_in_constant_pattern
// ignore_for_file: use_super_parameters
// ignore_for_file: invalid_use_of_internal_member

// ignore_for_file: no_leading_underscores_for_library_prefixes
import 'package:serverpod_client/serverpod_client.dart' as _isc;

/// Where a skill or a command an agent lists comes from, as the agent
/// itself says (S230; shortcuts.md, The box's four lists: "each shows its
/// description and where it comes from"); [unknown] for one the agent
/// doesn't place, as Antigravity's skills that aren't its own.
enum ShortcutSource implements _isc.SerializableModel {
  /// The agent's own, built in: "Claude Code's".
  agent,

  /// Yours, in your home: "yours".
  user,

  /// The folder's project's: "this project".
  project,

  /// A plugin's, which [AgentShortcut.plugin] names when the agent does.
  plugin,

  /// Synced from your account, as claude.ai's.
  synced,

  /// Set by your organisation's admin, as Codex's admin skills.
  admin,
  unknown;

  static ShortcutSource fromJson(String name) {
    switch (name) {
      case 'agent':
        return ShortcutSource.agent;
      case 'user':
        return ShortcutSource.user;
      case 'project':
        return ShortcutSource.project;
      case 'plugin':
        return ShortcutSource.plugin;
      case 'synced':
        return ShortcutSource.synced;
      case 'admin':
        return ShortcutSource.admin;
      case 'unknown':
        return ShortcutSource.unknown;
      default:
        return ShortcutSource.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
