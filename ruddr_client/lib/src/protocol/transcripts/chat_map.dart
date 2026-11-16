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
import '../transcripts/map_day.dart' as _icz05m5n;
import '../transcripts/map_stretch.dart' as _inf4y1g2;

/// A chat's map (S119; scroll.md, Build notes): how long its history is
/// and where its days fall, so the thread's scrollbar measures the whole
/// chat and its line of days places every day before the history is read.
abstract class ChatMap
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ChatMap._({
    required this.first,
    required this.stretches,
    required this.days,
  });

  factory ChatMap({
    required int first,
    required List<_inf4y1g2.MapStretch> stretches,
    required List<_icz05m5n.MapDay> days,
  }) = _ChatMapImpl;

  factory ChatMap.fromJson(Map<String, dynamic> jsonSerialization) {
    return ChatMap(
      first: jsonSerialization['first'] as int,
      stretches: _iiuo4gst.Protocol().deserialize<List<_inf4y1g2.MapStretch>>(
        jsonSerialization['stretches'],
      ),
      days: _iiuo4gst.Protocol().deserialize<List<_icz05m5n.MapDay>>(
        jsonSerialization['days'],
      ),
    );
  }

  /// The index of its first stretch in the chat's whole map: 0 from
  /// chat.map; in a `map` event, the first that changed, the stretches
  /// before it as the app holds them. One past those the app holds: it
  /// reads the map again.
  int first;

  /// Its stretches from [first] on, the oldest first, as the history's
  /// pages read them: the last, with no cursor, is the newest, still
  /// growing.
  List<_inf4y1g2.MapStretch> stretches;

  /// Where each day starts, the oldest first, from the first day that
  /// starts in stretch [first] on.
  List<_icz05m5n.MapDay> days;

  /// Returns a shallow copy of this [ChatMap]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ChatMap copyWith({
    int? first,
    List<_inf4y1g2.MapStretch>? stretches,
    List<_icz05m5n.MapDay>? days,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ChatMap',
      'first': first,
      'stretches': stretches.toJson(valueToJson: (v) => v.toJson()),
      'days': days.toJson(valueToJson: (v) => v.toJson()),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ChatMap',
      'first': first,
      'stretches': stretches.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      'days': days.toJson(valueToJson: (v) => v.toJsonForProtocol()),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _ChatMapImpl extends ChatMap {
  _ChatMapImpl({
    required int first,
    required List<_inf4y1g2.MapStretch> stretches,
    required List<_icz05m5n.MapDay> days,
  }) : super._(
         first: first,
         stretches: stretches,
         days: days,
       );

  /// Returns a shallow copy of this [ChatMap]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ChatMap copyWith({
    int? first,
    List<_inf4y1g2.MapStretch>? stretches,
    List<_icz05m5n.MapDay>? days,
  }) {
    return ChatMap(
      first: first ?? this.first,
      stretches:
          stretches ?? this.stretches.map((e0) => e0.copyWith()).toList(),
      days: days ?? this.days.map((e0) => e0.copyWith()).toList(),
    );
  }
}
