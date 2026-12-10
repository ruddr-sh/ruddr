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

/// A call's kind (S424; tool-icons/p1 A, design page 76): the icon its
/// line leads with, as its agent's adapter gives it from the contract's
/// row (other-agents.md, *A call's kind*), so every agent's calls draw the
/// same icons. A tool its agent's cell doesn't name is [other], by its
/// name ([ChatItem.toolName]).
enum ToolKind implements _isc.SerializableModel {
  /// A command, and a poll of one.
  run,

  /// A file or an image read.
  read,

  /// A file written, edited or deleted.
  edit,

  /// Words in files, and files by name.
  search,

  /// A page fetched, a web search.
  web,

  /// A helper agent it starts.
  agent,

  /// Its to-dos.
  plan,

  /// A skill it takes up, its words the skill's name.
  skill,

  /// Any other tool, by its name.
  other,
  unknown;

  static ToolKind fromJson(String name) {
    switch (name) {
      case 'run':
        return ToolKind.run;
      case 'read':
        return ToolKind.read;
      case 'edit':
        return ToolKind.edit;
      case 'search':
        return ToolKind.search;
      case 'web':
        return ToolKind.web;
      case 'agent':
        return ToolKind.agent;
      case 'plan':
        return ToolKind.plan;
      case 'skill':
        return ToolKind.skill;
      case 'other':
        return ToolKind.other;
      case 'unknown':
        return ToolKind.unknown;
      default:
        return ToolKind.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
