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

/// Whether an agent here is signed in to its own login (S864;
/// Machine.signIns), in three answers: in, out, or not known.
abstract class AgentSignIn
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  AgentSignIn._({
    required this.agent,
    this.signedIn,
    this.why,
  });

  factory AgentSignIn({
    required _i36msw6e.AgentKind agent,
    bool? signedIn,
    String? why,
  }) = _AgentSignInImpl;

  factory AgentSignIn.fromJson(Map<String, dynamic> jsonSerialization) {
    return AgentSignIn(
      agent: _i36msw6e.AgentKind.fromJson(
        (jsonSerialization['agent'] as String),
      ),
      signedIn: jsonSerialization['signedIn'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['signedIn']),
      why: jsonSerialization['why'] as String?,
    );
  }

  _i36msw6e.AgentKind agent;

  /// Whether it's in, as the agent itself said; null while it isn't known.
  bool? signedIn;

  /// Why it isn't known, as last asked: "it took too long to answer", else
  /// its own words. Null while its first answer is on its way, as of one just
  /// found on this machine, and once it's known.
  String? why;

  /// Returns a shallow copy of this [AgentSignIn]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  AgentSignIn copyWith({
    _i36msw6e.AgentKind? agent,
    bool? signedIn,
    String? why,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'AgentSignIn',
      'agent': agent.toJson(),
      if (signedIn != null) 'signedIn': signedIn,
      if (why != null) 'why': why,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'AgentSignIn',
      'agent': agent.toJson(),
      if (signedIn != null) 'signedIn': signedIn,
      if (why != null) 'why': why,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _AgentSignInImpl extends AgentSignIn {
  _AgentSignInImpl({
    required _i36msw6e.AgentKind agent,
    bool? signedIn,
    String? why,
  }) : super._(
         agent: agent,
         signedIn: signedIn,
         why: why,
       );

  /// Returns a shallow copy of this [AgentSignIn]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  AgentSignIn copyWith({
    _i36msw6e.AgentKind? agent,
    Object? signedIn = _Undefined,
    Object? why = _Undefined,
  }) {
    return AgentSignIn(
      agent: agent ?? this.agent,
      signedIn: signedIn is bool? ? signedIn : this.signedIn,
      why: why is String? ? why : this.why,
    );
  }
}
