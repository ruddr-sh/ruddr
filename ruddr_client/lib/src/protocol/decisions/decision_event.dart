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
import '../decisions/decision.dart' as _iufy9iea;
import '../decisions/decision_event_kind.dart' as _i2w5u85c;

/// The decisions' stream's one envelope (SPEC §12.1; decisions.watch): a
/// snapshot of the pointer rows first, then each change.
abstract class DecisionEvent
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  DecisionEvent._({
    required this.kind,
    this.decisions,
    this.decision,
  });

  factory DecisionEvent({
    required _i2w5u85c.DecisionEventKind kind,
    List<_iufy9iea.Decision>? decisions,
    _iufy9iea.Decision? decision,
  }) = _DecisionEventImpl;

  factory DecisionEvent.fromJson(Map<String, dynamic> jsonSerialization) {
    return DecisionEvent(
      kind: _i2w5u85c.DecisionEventKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      decisions: jsonSerialization['decisions'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_iufy9iea.Decision>>(
              jsonSerialization['decisions'],
            ),
      decision: jsonSerialization['decision'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_iufy9iea.Decision>(
              jsonSerialization['decision'],
            ),
    );
  }

  _i2w5u85c.DecisionEventKind kind;

  /// snapshot: every decision's row, in the order they were opened.
  List<_iufy9iea.Decision>? decisions;

  /// changed: the row as it is now, a new one included.
  _iufy9iea.Decision? decision;

  /// Returns a shallow copy of this [DecisionEvent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  DecisionEvent copyWith({
    _i2w5u85c.DecisionEventKind? kind,
    List<_iufy9iea.Decision>? decisions =
        const _isc.$UndefinedList<_iufy9iea.Decision>(),
    _iufy9iea.Decision? decision = const _UndefinedDecisionEvent$decision(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'DecisionEvent',
      'kind': kind.toJson(),
      if (decisions != null)
        'decisions': decisions?.toJson(valueToJson: (v) => v.toJson()),
      if (decision != null) 'decision': decision?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'DecisionEvent',
      'kind': kind.toJson(),
      if (decisions != null)
        'decisions': decisions?.toJson(
          valueToJson: (v) => v.toJsonForProtocol(),
        ),
      if (decision != null) 'decision': decision?.toJsonForProtocol(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _UndefinedDecisionEvent$decision extends _isc.UndefinedSentinel
    implements _iufy9iea.Decision {
  const _UndefinedDecisionEvent$decision();
}

class _DecisionEventImpl extends DecisionEvent {
  _DecisionEventImpl({
    required _i2w5u85c.DecisionEventKind kind,
    List<_iufy9iea.Decision>? decisions,
    _iufy9iea.Decision? decision,
  }) : super._(
         kind: kind,
         decisions: decisions,
         decision: decision,
       );

  /// Returns a shallow copy of this [DecisionEvent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  DecisionEvent copyWith({
    _i2w5u85c.DecisionEventKind? kind,
    List<_iufy9iea.Decision>? decisions =
        const _isc.$UndefinedList<_iufy9iea.Decision>(),
    _iufy9iea.Decision? decision = const _UndefinedDecisionEvent$decision(),
  }) {
    return DecisionEvent(
      kind: kind ?? this.kind,
      decisions: decisions is _isc.UndefinedSentinel
          ? this.decisions?.map((e0) => e0.copyWith()).toList()
          : decisions,
      decision: decision is _isc.UndefinedSentinel
          ? this.decision?.copyWith()
          : decision,
    );
  }
}
