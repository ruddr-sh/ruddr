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

/// Where one of a chat's days starts in its map (S119): its first item
/// the thread draws.
abstract class MapDay
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  MapDay._({
    required this.day,
    required this.stretch,
    required this.itemId,
    required this.at,
  });

  factory MapDay({
    required String day,
    required int stretch,
    required String itemId,
    required DateTime at,
  }) = _MapDayImpl;

  factory MapDay.fromJson(Map<String, dynamic> jsonSerialization) {
    return MapDay(
      day: jsonSerialization['day'] as String,
      stretch: jsonSerialization['stretch'] as int,
      itemId: jsonSerialization['itemId'] as String,
      at: _isc.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
    );
  }

  /// The day, by the server's local clock, as `2026-11-16`.
  String day;

  /// The stretch it starts in, by its index in the chat's whole map.
  int stretch;

  /// That first item's id, and when it came.
  String itemId;

  DateTime at;

  /// Returns a shallow copy of this [MapDay]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  MapDay copyWith({
    String? day,
    int? stretch,
    String? itemId,
    DateTime? at,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'MapDay',
      'day': day,
      'stretch': stretch,
      'itemId': itemId,
      'at': at.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'MapDay',
      'day': day,
      'stretch': stretch,
      'itemId': itemId,
      'at': at.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _MapDayImpl extends MapDay {
  _MapDayImpl({
    required String day,
    required int stretch,
    required String itemId,
    required DateTime at,
  }) : super._(
         day: day,
         stretch: stretch,
         itemId: itemId,
         at: at,
       );

  /// Returns a shallow copy of this [MapDay]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  MapDay copyWith({
    String? day,
    int? stretch,
    String? itemId,
    DateTime? at,
  }) {
    return MapDay(
      day: day ?? this.day,
      stretch: stretch ?? this.stretch,
      itemId: itemId ?? this.itemId,
      at: at ?? this.at,
    );
  }
}
