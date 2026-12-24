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

/// What a chats' models' event tells (S154).
enum ChatModelEventKind implements _isc.SerializableModel {
  listed,
  model,
  gone,
  items,
  turn,
  decision,
  page,
  draft,
  map,
  state,
  threads,
  screen,
  historyExpiry,

  /// Whether the server is caught up with the chat changed (S301).
  caughtUp,

  /// The threads where the chat's agent answered words of yours, and you
  /// haven't read its answer, changed (S356).
  answered,

  /// The parts of the chat's model, or of a page of its history, still
  /// on their way changed (chat-open/p1 A).
  follows,

  /// The chat's goal or loop changed (S531).
  goal,

  /// What moved of a decision the model holds, as its card reads it, on a
  /// stream that names cards (S527).
  decisionMoved,

  /// What moved of a page the model holds, as decisionMoved (S527).
  pageMoved,

  /// A chat the app holds already, as it stands, in its model's place, on
  /// a stream opened again with what the app holds (S643).
  held,
  unknown;

  static ChatModelEventKind fromJson(String name) {
    switch (name) {
      case 'listed':
        return ChatModelEventKind.listed;
      case 'model':
        return ChatModelEventKind.model;
      case 'gone':
        return ChatModelEventKind.gone;
      case 'items':
        return ChatModelEventKind.items;
      case 'turn':
        return ChatModelEventKind.turn;
      case 'decision':
        return ChatModelEventKind.decision;
      case 'page':
        return ChatModelEventKind.page;
      case 'draft':
        return ChatModelEventKind.draft;
      case 'map':
        return ChatModelEventKind.map;
      case 'state':
        return ChatModelEventKind.state;
      case 'threads':
        return ChatModelEventKind.threads;
      case 'screen':
        return ChatModelEventKind.screen;
      case 'historyExpiry':
        return ChatModelEventKind.historyExpiry;
      case 'caughtUp':
        return ChatModelEventKind.caughtUp;
      case 'answered':
        return ChatModelEventKind.answered;
      case 'follows':
        return ChatModelEventKind.follows;
      case 'goal':
        return ChatModelEventKind.goal;
      case 'decisionMoved':
        return ChatModelEventKind.decisionMoved;
      case 'pageMoved':
        return ChatModelEventKind.pageMoved;
      case 'held':
        return ChatModelEventKind.held;
      case 'unknown':
        return ChatModelEventKind.unknown;
      default:
        return ChatModelEventKind.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
