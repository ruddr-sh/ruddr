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
import '../agents/agent_kind.dart' as _i36msw6e;

/// A kind of account an agent's own login signs in with, for an agent that
/// takes more than one (S580; Machine.signInWays), as Grok Build's Cursor
/// account and Grok account.
abstract class AgentSignInWay
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  AgentSignInWay._({
    required this.id,
    required this.agent,
    required this.name,
  });

  factory AgentSignInWay({
    required String id,
    required _i36msw6e.AgentKind agent,
    required String name,
  }) = _AgentSignInWayImpl;

  factory AgentSignInWay.fromJson(Map<String, dynamic> jsonSerialization) {
    return AgentSignInWay(
      id: jsonSerialization['id'] as String,
      agent: _i36msw6e.AgentKind.fromJson(
        (jsonSerialization['agent'] as String),
      ),
      name: jsonSerialization['name'] as String,
    );
  }

  _i36msw6e.AgentKind agent;

  /// What `machine.signInAgent` takes as its `way`, as `cursor` and `grok`.
  String id;

  /// Its name as the app shows it, "Cursor account", "Grok account".
  String name;

  /// Returns a shallow copy of this [AgentSignInWay]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  AgentSignInWay copyWith({
    String? id,
    _i36msw6e.AgentKind? agent,
    String? name,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'AgentSignInWay',
      'id': id,
      'agent': agent.toJson(),
      'name': name,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'AgentSignInWay',
      'id': id,
      'agent': agent.toJson(),
      'name': name,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _AgentSignInWayImpl extends AgentSignInWay {
  _AgentSignInWayImpl({
    required String id,
    required _i36msw6e.AgentKind agent,
    required String name,
  }) : super._(
         id: id,
         agent: agent,
         name: name,
       );

  /// Returns a shallow copy of this [AgentSignInWay]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  AgentSignInWay copyWith({
    String? id,
    _i36msw6e.AgentKind? agent,
    String? name,
  }) {
    return AgentSignInWay(
      id: id ?? this.id,
      agent: agent ?? this.agent,
      name: name ?? this.name,
    );
  }
}
