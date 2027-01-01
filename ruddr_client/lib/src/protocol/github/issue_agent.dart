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
import '../github/issue_agent_how.dart' as _itbgasr1;

/// A chat of a project's that's on an open issue of its, as the issue's row
/// shows it (S1020; github.md, *Issues*, *The list*; issue-agents/p1 A; design
/// page 157, *With your agents*). It's off it once the pull request it's on it
/// for merged or closed, or the chat was archived or deleted.
abstract class IssueAgent
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  IssueAgent._({
    required this.chatId,
    required this.how,
    this.pull,
  });

  factory IssueAgent({
    required int chatId,
    required _itbgasr1.IssueAgentHow how,
    int? pull,
  }) = _IssueAgentImpl;

  factory IssueAgent.fromJson(Map<String, dynamic> jsonSerialization) {
    return IssueAgent(
      chatId: jsonSerialization['chatId'] as int,
      how: _itbgasr1.IssueAgentHow.fromJson(
        (jsonSerialization['how'] as String),
      ),
      pull: jsonSerialization['pull'] as int?,
    );
  }

  int chatId;

  /// How it's on it, the first that holds for one that's on it in more ways
  /// than one.
  _itbgasr1.IssueAgentHow how;

  /// The open pull request that closes the issue and that the chat wrote, else
  /// the one it holds the review of, the latest of more than one; null for
  /// neither.
  int? pull;

  /// Returns a shallow copy of this [IssueAgent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  IssueAgent copyWith({
    int? chatId,
    _itbgasr1.IssueAgentHow? how,
    int? pull,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'IssueAgent',
      'chatId': chatId,
      'how': how.toJson(),
      if (pull != null) 'pull': pull,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'IssueAgent',
      'chatId': chatId,
      'how': how.toJson(),
      if (pull != null) 'pull': pull,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _IssueAgentImpl extends IssueAgent {
  _IssueAgentImpl({
    required int chatId,
    required _itbgasr1.IssueAgentHow how,
    int? pull,
  }) : super._(
         chatId: chatId,
         how: how,
         pull: pull,
       );

  /// Returns a shallow copy of this [IssueAgent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  IssueAgent copyWith({
    int? chatId,
    _itbgasr1.IssueAgentHow? how,
    Object? pull = _Undefined,
  }) {
    return IssueAgent(
      chatId: chatId ?? this.chatId,
      how: how ?? this.how,
      pull: pull is int? ? pull : this.pull,
    );
  }
}
