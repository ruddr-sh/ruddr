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

/// An agent's answer you report to Ruddr's makers (S581; feedback.md, An
/// agent's answer), as the app hands it to your own server: the answer as
/// its form quotes it, what you say of it, its agent and its model. Nothing
/// in it names the chat, its project or a path, so nothing else can go.
abstract class AnsweredWrong
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  AnsweredWrong._({
    required this.quote,
    required this.words,
    required this.agent,
    this.model,
  });

  factory AnsweredWrong({
    required String quote,
    required String words,
    required _i36msw6e.AgentKind agent,
    String? model,
  }) = _AnsweredWrongImpl;

  factory AnsweredWrong.fromJson(Map<String, dynamic> jsonSerialization) {
    return AnsweredWrong(
      quote: jsonSerialization['quote'] as String,
      words: jsonSerialization['words'] as String,
      agent: _i36msw6e.AgentKind.fromJson(
        (jsonSerialization['agent'] as String),
      ),
      model: jsonSerialization['model'] as String?,
    );
  }

  /// The answer as the form quotes it, which you may have cut: 16,000
  /// characters at most, as Dart's String.length counts them.
  String quote;

  /// What you say is wrong with it, which may be empty: 4,000 characters
  /// at most.
  String words;

  /// The agent that wrote it, whose own name the server sends.
  _i36msw6e.AgentKind agent;

  /// Its model by its id, or none where the app doesn't know it.
  String? model;

  /// Returns a shallow copy of this [AnsweredWrong]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  AnsweredWrong copyWith({
    String? quote,
    String? words,
    _i36msw6e.AgentKind? agent,
    String? model,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'AnsweredWrong',
      'quote': quote,
      'words': words,
      'agent': agent.toJson(),
      if (model != null) 'model': model,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'AnsweredWrong',
      'quote': quote,
      'words': words,
      'agent': agent.toJson(),
      if (model != null) 'model': model,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _AnsweredWrongImpl extends AnsweredWrong {
  _AnsweredWrongImpl({
    required String quote,
    required String words,
    required _i36msw6e.AgentKind agent,
    String? model,
  }) : super._(
         quote: quote,
         words: words,
         agent: agent,
         model: model,
       );

  /// Returns a shallow copy of this [AnsweredWrong]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  AnsweredWrong copyWith({
    String? quote,
    String? words,
    _i36msw6e.AgentKind? agent,
    Object? model = _Undefined,
  }) {
    return AnsweredWrong(
      quote: quote ?? this.quote,
      words: words ?? this.words,
      agent: agent ?? this.agent,
      model: model is String? ? model : this.model,
    );
  }
}
