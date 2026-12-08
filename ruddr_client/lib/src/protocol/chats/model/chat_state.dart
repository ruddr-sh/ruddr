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
import '../../state/state_block_view.dart' as _ilz38d13;
import '../../state/state_land.dart' as _ia0lh5gg;
import '../../state/state_unit.dart' as _i1vql7ot;

/// A chat's state as its model holds it (S154): what its strip and its
/// State panel draw in their first frame, as state.watch's snapshot has
/// it too (S193). state.block reads a block whole, its older lines and
/// its thread, as it opens.
abstract class ChatState
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ChatState._({
    required this.blocks,
    this.seenAt,
    required this.units,
    this.lands,
    this.closedAt,
  });

  factory ChatState({
    required List<_ilz38d13.StateBlockView> blocks,
    DateTime? seenAt,
    required List<_i1vql7ot.StateUnit> units,
    List<_ia0lh5gg.StateLand>? lands,
    DateTime? closedAt,
  }) = _ChatStateImpl;

  factory ChatState.fromJson(Map<String, dynamic> jsonSerialization) {
    return ChatState(
      blocks: _iiuo4gst.Protocol().deserialize<List<_ilz38d13.StateBlockView>>(
        jsonSerialization['blocks'],
      ),
      seenAt: jsonSerialization['seenAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['seenAt']),
      units: _iiuo4gst.Protocol().deserialize<List<_i1vql7ot.StateUnit>>(
        jsonSerialization['units'],
      ),
      lands: jsonSerialization['lands'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_ia0lh5gg.StateLand>>(
              jsonSerialization['lands'],
            ),
      closedAt: jsonSerialization['closedAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['closedAt']),
    );
  }

  /// Its blocks, facts and flags included but those dropped, which no
  /// frame draws (S352), in the order each was first written, each with
  /// its newest line alone and no thread; a fact titled `Released…` with
  /// its lines of the last 7 days, for Today.
  List<_ilz38d13.StateBlockView> blocks;

  /// The time of the newest version you were shown (state.seen), in UTC;
  /// null for none.
  DateTime? seenAt;

  /// A coordinator's team's units (S102), whole with their steps: those
  /// open, and those landed or dropped in the last 7 days; none for a
  /// chat with no team.
  List<_i1vql7ot.StateUnit> units;

  /// A coordinator's land queue (S367), in its order, as
  /// StateEvent.lands; none for a chat with no team, null from a server
  /// before S367.
  List<_ia0lh5gg.StateLand>? lands;

  /// When you last closed its State panel (state.closed), in UTC; null for
  /// never.
  DateTime? closedAt;

  /// Returns a shallow copy of this [ChatState]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ChatState copyWith({
    List<_ilz38d13.StateBlockView>? blocks,
    DateTime? seenAt = const _isc.$UndefinedDateTime(),
    List<_i1vql7ot.StateUnit>? units,
    List<_ia0lh5gg.StateLand>? lands =
        const _isc.$UndefinedList<_ia0lh5gg.StateLand>(),
    DateTime? closedAt = const _isc.$UndefinedDateTime(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ChatState',
      'blocks': blocks.toJson(valueToJson: (v) => v.toJson()),
      if (seenAt != null) 'seenAt': seenAt?.toJson(),
      'units': units.toJson(valueToJson: (v) => v.toJson()),
      if (lands != null) 'lands': lands?.toJson(valueToJson: (v) => v.toJson()),
      if (closedAt != null) 'closedAt': closedAt?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ChatState',
      'blocks': blocks.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (seenAt != null) 'seenAt': seenAt?.toJson(),
      'units': units.toJson(valueToJson: (v) => v.toJsonForProtocol()),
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

class _ChatStateImpl extends ChatState {
  _ChatStateImpl({
    required List<_ilz38d13.StateBlockView> blocks,
    DateTime? seenAt,
    required List<_i1vql7ot.StateUnit> units,
    List<_ia0lh5gg.StateLand>? lands,
    DateTime? closedAt,
  }) : super._(
         blocks: blocks,
         seenAt: seenAt,
         units: units,
         lands: lands,
         closedAt: closedAt,
       );

  /// Returns a shallow copy of this [ChatState]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ChatState copyWith({
    List<_ilz38d13.StateBlockView>? blocks,
    DateTime? seenAt = const _isc.$UndefinedDateTime(),
    List<_i1vql7ot.StateUnit>? units,
    List<_ia0lh5gg.StateLand>? lands =
        const _isc.$UndefinedList<_ia0lh5gg.StateLand>(),
    DateTime? closedAt = const _isc.$UndefinedDateTime(),
  }) {
    return ChatState(
      blocks: blocks ?? this.blocks.map((e0) => e0.copyWith()).toList(),
      seenAt: seenAt is _isc.UndefinedSentinel ? this.seenAt : seenAt,
      units: units ?? this.units.map((e0) => e0.copyWith()).toList(),
      lands: lands is _isc.UndefinedSentinel
          ? this.lands?.map((e0) => e0.copyWith()).toList()
          : lands,
      closedAt: closedAt is _isc.UndefinedSentinel ? this.closedAt : closedAt,
    );
  }
}
