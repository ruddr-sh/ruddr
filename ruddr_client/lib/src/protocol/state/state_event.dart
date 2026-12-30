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
import '../state/earlier_units.dart' as _i2jeeyo9;
import '../state/state_block_view.dart' as _ikbrvii4;
import '../state/state_event_kind.dart' as _ib5jjhai;
import '../state/state_land.dart' as _ii2h7l49;
import '../state/state_unit.dart' as _iva2v3qy;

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
    this.units,
    this.earlierUnits,
    this.unit,
    this.lands,
    this.closedAt,
  });

  factory StateEvent({
    required _ib5jjhai.StateEventKind kind,
    List<_ikbrvii4.StateBlockView>? blocks,
    _ikbrvii4.StateBlockView? block,
    String? gone,
    DateTime? seenAt,
    List<_iva2v3qy.StateUnit>? units,
    _i2jeeyo9.EarlierUnits? earlierUnits,
    _iva2v3qy.StateUnit? unit,
    List<_ii2h7l49.StateLand>? lands,
    DateTime? closedAt,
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
      units: jsonSerialization['units'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_iva2v3qy.StateUnit>>(
              jsonSerialization['units'],
            ),
      earlierUnits: jsonSerialization['earlierUnits'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_i2jeeyo9.EarlierUnits>(
              jsonSerialization['earlierUnits'],
            ),
      unit: jsonSerialization['unit'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_iva2v3qy.StateUnit>(
              jsonSerialization['unit'],
            ),
      lands: jsonSerialization['lands'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_ii2h7l49.StateLand>>(
              jsonSerialization['lands'],
            ),
      closedAt: jsonSerialization['closedAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['closedAt']),
    );
  }

  _ib5jjhai.StateEventKind kind;

  /// snapshot: the chat's blocks, in the order each was first written,
  /// each as a ChatState's: state.block reads one whole (S193).
  List<_ikbrvii4.StateBlockView>? blocks;

  /// changed: the block as it is now, a new one included, as a
  /// ChatState's.
  _ikbrvii4.StateBlockView? block;

  /// gone: the id of the item that left the list: done and read, in a chat
  /// with no team (S367), or cleared.
  String? gone;

  /// snapshot and seen: the time of the newest version you were shown
  /// (state.seen), in UTC; null for none, when every block counts as
  /// changed.
  DateTime? seenAt;

  /// snapshot: the units of the chat's team, a coordinator's (S102): those
  /// open, and those landed or dropped in the last 7 days, or as a
  /// ChatState's for an app that takes the recent ones alone; none for a
  /// chat with no team.
  List<_iva2v3qy.StateUnit>? units;

  /// snapshot: as a ChatState's.
  _i2jeeyo9.EarlierUnits? earlierUnits;

  /// unit: one of them as it is now, after a step or a move.
  _iva2v3qy.StateUnit? unit;

  /// snapshot and lands: the land queue of the chat's team (S367), a
  /// coordinator's, in its order: the lands being checked first, then
  /// those that wait their turn; none for a chat with no team, or no land
  /// under way or queued.
  List<_ii2h7l49.StateLand>? lands;

  /// snapshot and closed: when you last closed the chat's State panel
  /// (state.closed), in UTC; null for never.
  DateTime? closedAt;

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
    List<_iva2v3qy.StateUnit>? units =
        const _isc.$UndefinedList<_iva2v3qy.StateUnit>(),
    _i2jeeyo9.EarlierUnits? earlierUnits =
        const _UndefinedStateEvent$earlierUnits(),
    _iva2v3qy.StateUnit? unit = const _UndefinedStateEvent$unit(),
    List<_ii2h7l49.StateLand>? lands =
        const _isc.$UndefinedList<_ii2h7l49.StateLand>(),
    DateTime? closedAt = const _isc.$UndefinedDateTime(),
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
      if (units != null) 'units': units?.toJson(valueToJson: (v) => v.toJson()),
      if (earlierUnits != null) 'earlierUnits': earlierUnits?.toJson(),
      if (unit != null) 'unit': unit?.toJson(),
      if (lands != null) 'lands': lands?.toJson(valueToJson: (v) => v.toJson()),
      if (closedAt != null) 'closedAt': closedAt?.toJson(),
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
      if (units != null)
        'units': units?.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (earlierUnits != null)
        'earlierUnits': earlierUnits?.toJsonForProtocol(),
      if (unit != null) 'unit': unit?.toJsonForProtocol(),
      if (lands != null)
        'lands': lands?.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (closedAt != null) 'closedAt': closedAt?.toJson(),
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

class _UndefinedStateEvent$earlierUnits extends _isc.UndefinedSentinel
    implements _i2jeeyo9.EarlierUnits {
  const _UndefinedStateEvent$earlierUnits();
}

class _UndefinedStateEvent$unit extends _isc.UndefinedSentinel
    implements _iva2v3qy.StateUnit {
  const _UndefinedStateEvent$unit();
}

class _StateEventImpl extends StateEvent {
  _StateEventImpl({
    required _ib5jjhai.StateEventKind kind,
    List<_ikbrvii4.StateBlockView>? blocks,
    _ikbrvii4.StateBlockView? block,
    String? gone,
    DateTime? seenAt,
    List<_iva2v3qy.StateUnit>? units,
    _i2jeeyo9.EarlierUnits? earlierUnits,
    _iva2v3qy.StateUnit? unit,
    List<_ii2h7l49.StateLand>? lands,
    DateTime? closedAt,
  }) : super._(
         kind: kind,
         blocks: blocks,
         block: block,
         gone: gone,
         seenAt: seenAt,
         units: units,
         earlierUnits: earlierUnits,
         unit: unit,
         lands: lands,
         closedAt: closedAt,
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
    List<_iva2v3qy.StateUnit>? units =
        const _isc.$UndefinedList<_iva2v3qy.StateUnit>(),
    _i2jeeyo9.EarlierUnits? earlierUnits =
        const _UndefinedStateEvent$earlierUnits(),
    _iva2v3qy.StateUnit? unit = const _UndefinedStateEvent$unit(),
    List<_ii2h7l49.StateLand>? lands =
        const _isc.$UndefinedList<_ii2h7l49.StateLand>(),
    DateTime? closedAt = const _isc.$UndefinedDateTime(),
  }) {
    return StateEvent(
      kind: kind ?? this.kind,
      blocks: blocks is _isc.UndefinedSentinel
          ? this.blocks?.map((e0) => e0.copyWith()).toList()
          : blocks,
      block: block is _isc.UndefinedSentinel ? this.block?.copyWith() : block,
      gone: gone is String? ? gone : this.gone,
      seenAt: seenAt is _isc.UndefinedSentinel ? this.seenAt : seenAt,
      units: units is _isc.UndefinedSentinel
          ? this.units?.map((e0) => e0.copyWith()).toList()
          : units,
      earlierUnits: earlierUnits is _isc.UndefinedSentinel
          ? this.earlierUnits?.copyWith()
          : earlierUnits,
      unit: unit is _isc.UndefinedSentinel ? this.unit?.copyWith() : unit,
      lands: lands is _isc.UndefinedSentinel
          ? this.lands?.map((e0) => e0.copyWith()).toList()
          : lands,
      closedAt: closedAt is _isc.UndefinedSentinel ? this.closedAt : closedAt,
    );
  }
}
