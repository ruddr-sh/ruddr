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

/// What a chat stream event tells (SPEC §12.1, §12.4).
enum ChatEventKind implements _isc.SerializableModel {
  resync,
  items,
  status,
  approval,
  approvalResolved,
  turnFinished,
  transcriptSwitched,
  needsAttention,
  historyExpiry,
  context,
  draft,
  map,
  unknown;

  static ChatEventKind fromJson(String name) {
    switch (name) {
      case 'resync':
        return ChatEventKind.resync;
      case 'items':
        return ChatEventKind.items;
      case 'status':
        return ChatEventKind.status;
      case 'approval':
        return ChatEventKind.approval;
      case 'approvalResolved':
        return ChatEventKind.approvalResolved;
      case 'turnFinished':
        return ChatEventKind.turnFinished;
      case 'transcriptSwitched':
        return ChatEventKind.transcriptSwitched;
      case 'needsAttention':
        return ChatEventKind.needsAttention;
      case 'historyExpiry':
        return ChatEventKind.historyExpiry;
      case 'context':
        return ChatEventKind.context;
      case 'draft':
        return ChatEventKind.draft;
      case 'map':
        return ChatEventKind.map;
      case 'unknown':
        return ChatEventKind.unknown;
      default:
        return ChatEventKind.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
