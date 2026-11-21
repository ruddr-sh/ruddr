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

/// A decision as a chat's model holds it (S154): what its card and its
/// lines draw.
abstract class ChatDecision
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ChatDecision._({
    required this.decision,
    required this.version,
    required this.thread,
  });

  factory ChatDecision({
    required _i8m96baj.Decision decision,
    required _i3tg89ro.DecisionVersion version,
    required List<_iah2k1s0.DecisionEntry> thread,
  }) = _ChatDecisionImpl;

  factory ChatDecision.fromJson(Map<String, dynamic> jsonSerialization) {
    return ChatDecision(
      decision: _iiuo4gst.Protocol().deserialize<_i8m96baj.Decision>(
        jsonSerialization['decision'],
      ),
      version: _iiuo4gst.Protocol().deserialize<_i3tg89ro.DecisionVersion>(
        jsonSerialization['version'],
      ),
      thread: _iiuo4gst.Protocol().deserialize<List<_iah2k1s0.DecisionEntry>>(
        jsonSerialization['thread'],
      ),
    );
  }

  /// Its row, as decisions.watch has it.
  _i8m96baj.Decision decision;

  /// Its latest version, as decisions.get's snapshot has it.
  _i3tg89ro.DecisionVersion version;

  /// Its thread's entries, in order.
  List<_iah2k1s0.DecisionEntry> thread;

  /// Returns a shallow copy of this [ChatDecision]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ChatDecision copyWith({
    _i8m96baj.Decision? decision,
    _i3tg89ro.DecisionVersion? version,
    List<_iah2k1s0.DecisionEntry>? thread,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ChatDecision',
      'decision': decision.toJson(),
      'version': version.toJson(),
      'thread': thread.toJson(valueToJson: (v) => v.toJson()),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ChatDecision',
      'decision': decision.toJsonForProtocol(),
      'version': version.toJsonForProtocol(),
      'thread': thread.toJson(valueToJson: (v) => v.toJsonForProtocol()),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _ChatDecisionImpl extends ChatDecision {
  _ChatDecisionImpl({
    required _i8m96baj.Decision decision,
    required _i3tg89ro.DecisionVersion version,
    required List<_iah2k1s0.DecisionEntry> thread,
  }) : super._(
         decision: decision,
         version: version,
         thread: thread,
       );

  /// Returns a shallow copy of this [ChatDecision]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ChatDecision copyWith({
    _i8m96baj.Decision? decision,
    _i3tg89ro.DecisionVersion? version,
    List<_iah2k1s0.DecisionEntry>? thread,
  }) {
    return ChatDecision(
      decision: decision ?? this.decision.copyWith(),
      version: version ?? this.version.copyWith(),
      thread: thread ?? this.thread.map((e0) => e0.copyWith()).toList(),
    );
  }
}
