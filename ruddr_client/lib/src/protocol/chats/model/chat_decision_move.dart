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
import 'package:ruddr_client/src/protocol/protocol.dart' as _iiuo4gst;
import 'package:serverpod_client/serverpod_client.dart' as _isc;
import '../../decisions/decision.dart' as _i8m96baj;
import '../../decisions/decision_entry.dart' as _iah2k1s0;
import '../../decisions/decision_version.dart' as _i3tg89ro;

/// What moved of a decision a card-taking stream holds (S527;
/// chat-open/p2 A): since that stream last told it, as its card reads it
/// (ChatModels' cards), none of what didn't move. The app applies it to
/// the card it holds, and to nothing else.
abstract class ChatDecisionMove
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ChatDecisionMove._({
    required this.decisionId,
    this.decision,
    this.version,
    this.entries,
  });

  factory ChatDecisionMove({
    required int decisionId,
    _i8m96baj.Decision? decision,
    _i3tg89ro.DecisionVersion? version,
    List<_iah2k1s0.DecisionEntry>? entries,
  }) = _ChatDecisionMoveImpl;

  factory ChatDecisionMove.fromJson(Map<String, dynamic> jsonSerialization) {
    return ChatDecisionMove(
      decisionId: jsonSerialization['decisionId'] as int,
      decision: jsonSerialization['decision'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_i8m96baj.Decision>(
              jsonSerialization['decision'],
            ),
      version: jsonSerialization['version'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_i3tg89ro.DecisionVersion>(
              jsonSerialization['version'],
            ),
      entries: jsonSerialization['entries'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_iah2k1s0.DecisionEntry>>(
              jsonSerialization['entries'],
            ),
    );
  }

  /// The decision that moved.
  int decisionId;

  /// Its row, as decisions.watch has it, once it moved; null while it
  /// stands as told.
  _i8m96baj.Decision? decision;

  /// Its latest version as its card reads it, once a patch or a capture
  /// moved it: its question, each option's id, title and mark, a check's
  /// context and code lines, and its captures' names, its options' words
  /// and its commits left to its own read (decisions.get); null while it
  /// stands as told.
  _i3tg89ro.DecisionVersion? version;

  /// Its thread's entries after those told, in order, each as its card
  /// reads it: its kind, id, time and what it points at, none of its
  /// words; null for none.
  List<_iah2k1s0.DecisionEntry>? entries;

  /// Returns a shallow copy of this [ChatDecisionMove]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ChatDecisionMove copyWith({
    int? decisionId,
    _i8m96baj.Decision? decision = const _UndefinedChatDecisionMove$decision(),
    _i3tg89ro.DecisionVersion? version =
        const _UndefinedChatDecisionMove$version(),
    List<_iah2k1s0.DecisionEntry>? entries =
        const _isc.$UndefinedList<_iah2k1s0.DecisionEntry>(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ChatDecisionMove',
      'decisionId': decisionId,
      if (decision != null) 'decision': decision?.toJson(),
      if (version != null) 'version': version?.toJson(),
      if (entries != null)
        'entries': entries?.toJson(valueToJson: (v) => v.toJson()),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ChatDecisionMove',
      'decisionId': decisionId,
      if (decision != null) 'decision': decision?.toJsonForProtocol(),
      if (version != null) 'version': version?.toJsonForProtocol(),
      if (entries != null)
        'entries': entries?.toJson(valueToJson: (v) => v.toJsonForProtocol()),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _UndefinedChatDecisionMove$decision extends _isc.UndefinedSentinel
    implements _i8m96baj.Decision {
  const _UndefinedChatDecisionMove$decision();
}

class _UndefinedChatDecisionMove$version extends _isc.UndefinedSentinel
    implements _i3tg89ro.DecisionVersion {
  const _UndefinedChatDecisionMove$version();
}

class _ChatDecisionMoveImpl extends ChatDecisionMove {
  _ChatDecisionMoveImpl({
    required int decisionId,
    _i8m96baj.Decision? decision,
    _i3tg89ro.DecisionVersion? version,
    List<_iah2k1s0.DecisionEntry>? entries,
  }) : super._(
         decisionId: decisionId,
         decision: decision,
         version: version,
         entries: entries,
       );

  /// Returns a shallow copy of this [ChatDecisionMove]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ChatDecisionMove copyWith({
    int? decisionId,
    _i8m96baj.Decision? decision = const _UndefinedChatDecisionMove$decision(),
    _i3tg89ro.DecisionVersion? version =
        const _UndefinedChatDecisionMove$version(),
    List<_iah2k1s0.DecisionEntry>? entries =
        const _isc.$UndefinedList<_iah2k1s0.DecisionEntry>(),
  }) {
    return ChatDecisionMove(
      decisionId: decisionId ?? this.decisionId,
      decision: decision is _isc.UndefinedSentinel
          ? this.decision?.copyWith()
          : decision,
      version: version is _isc.UndefinedSentinel
          ? this.version?.copyWith()
          : version,
      entries: entries is _isc.UndefinedSentinel
          ? this.entries?.map((e0) => e0.copyWith()).toList()
          : entries,
    );
  }
}
