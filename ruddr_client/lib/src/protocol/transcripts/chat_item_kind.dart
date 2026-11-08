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

/// What a chat item draws (SPEC §9.4, §9.5, §12.2).
enum ChatItemKind implements _isc.SerializableModel {
  userText,
  assistantText,
  thinking,
  toolCall,
  toolResult,
  artifact,
  notice,
  tooLarge,
  compaction,

  /// A message another agent sent this one through hc (SPEC §9.4): never
  /// yours, never queued.
  fromAgent,
  unknown;

  static ChatItemKind fromJson(String name) {
    switch (name) {
      case 'userText':
        return ChatItemKind.userText;
      case 'assistantText':
        return ChatItemKind.assistantText;
      case 'thinking':
        return ChatItemKind.thinking;
      case 'toolCall':
        return ChatItemKind.toolCall;
      case 'toolResult':
        return ChatItemKind.toolResult;
      case 'artifact':
        return ChatItemKind.artifact;
      case 'notice':
        return ChatItemKind.notice;
      case 'tooLarge':
        return ChatItemKind.tooLarge;
      case 'compaction':
        return ChatItemKind.compaction;
      case 'fromAgent':
        return ChatItemKind.fromAgent;
      case 'unknown':
        return ChatItemKind.unknown;
      default:
        return ChatItemKind.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
