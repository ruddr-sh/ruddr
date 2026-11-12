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
import '../state/state_block_view.dart' as _ikbrvii4;
import '../state/state_event_kind.dart' as _ib5jjhai;

/// A chat's state's stream's one envelope (SPEC §12.1; state.watch): a
/// snapshot of its blocks and of when you last looked, then each change.
abstract class StateEvent
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  StateEvent._({
    required this.kind,
    this.blocks,
    this.block,
    this.gone,
    this.seenAt,
  });

  factory StateEvent({
    required _ib5jjhai.StateEventKind kind,
    List<_ikbrvii4.StateBlockView>? blocks,
    _ikbrvii4.StateBlockView? block,
    String? gone,
    DateTime? seenAt,
  }) = _StateEventImpl;

  factory StateEvent.fromJson(Map<String, dynamic> jsonSerialization) {
    return StateEvent(
      kind: _ib5jjhai.StateEventKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      blocks: jsonSerialization['blocks'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_ikbrvii4.StateBlockView>>(
              jsonSerialization['blocks'],
            ),
      block: jsonSerialization['block'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_ikbrvii4.StateBlockView>(
              jsonSerialization['block'],
            ),
      gone: jsonSerialization['gone'] as String?,
      seenAt: jsonSerialization['seenAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['seenAt']),
    );
  }

  _ib5jjhai.StateEventKind kind;

  /// snapshot: the chat's blocks, in the order each was first written.
  List<_ikbrvii4.StateBlockView>? blocks;

  /// changed: the block as it is now, a new one included.
  _ikbrvii4.StateBlockView? block;

  /// gone: the id of the item that went, done and cleared (Clear all).
  String? gone;

  /// snapshot and seen: the time of the newest version you were shown
  /// (state.seen), in UTC; null for none, when every block counts as
  /// changed.
  DateTime? seenAt;

  /// Returns a shallow copy of this [StateEvent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  StateEvent copyWith({
    _ib5jjhai.StateEventKind? kind,
    List<_ikbrvii4.StateBlockView>? blocks =
        const _isc.$UndefinedList<_ikbrvii4.StateBlockView>(),
    _ikbrvii4.StateBlockView? block = const _UndefinedStateEvent$block(),
    String? gone,
    DateTime? seenAt = const _isc.$UndefinedDateTime(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'StateEvent',
      'kind': kind.toJson(),
      if (blocks != null)
        'blocks': blocks?.toJson(valueToJson: (v) => v.toJson()),
      if (block != null) 'block': block?.toJson(),
      if (gone != null) 'gone': gone,
      if (seenAt != null) 'seenAt': seenAt?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'StateEvent',
      'kind': kind.toJson(),
      if (blocks != null)
        'blocks': blocks?.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (block != null) 'block': block?.toJsonForProtocol(),
      if (gone != null) 'gone': gone,
      if (seenAt != null) 'seenAt': seenAt?.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UndefinedStateEvent$block extends _isc.UndefinedSentinel
    implements _ikbrvii4.StateBlockView {
  const _UndefinedStateEvent$block();
}

class _StateEventImpl extends StateEvent {
  _StateEventImpl({
    required _ib5jjhai.StateEventKind kind,
    List<_ikbrvii4.StateBlockView>? blocks,
    _ikbrvii4.StateBlockView? block,
    String? gone,
    DateTime? seenAt,
  }) : super._(
         kind: kind,
         blocks: blocks,
         block: block,
         gone: gone,
         seenAt: seenAt,
       );

  /// Returns a shallow copy of this [StateEvent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  StateEvent copyWith({
    _ib5jjhai.StateEventKind? kind,
    List<_ikbrvii4.StateBlockView>? blocks =
        const _isc.$UndefinedList<_ikbrvii4.StateBlockView>(),
    _ikbrvii4.StateBlockView? block = const _UndefinedStateEvent$block(),
    Object? gone = _Undefined,
    DateTime? seenAt = const _isc.$UndefinedDateTime(),
  }) {
    return StateEvent(
      kind: kind ?? this.kind,
      blocks: blocks is _isc.UndefinedSentinel
          ? this.blocks?.map((e0) => e0.copyWith()).toList()
          : blocks,
      block: block is _isc.UndefinedSentinel ? this.block?.copyWith() : block,
      gone: gone is String? ? gone : this.gone,
      seenAt: seenAt is _isc.UndefinedSentinel ? this.seenAt : seenAt,
    );
  }
}
