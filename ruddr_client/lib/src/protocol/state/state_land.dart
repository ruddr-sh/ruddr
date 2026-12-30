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
import '../state/state_land_unit.dart' as _i08wabfz;

/// A land of a coordinator's units as its state draws it (S367;
/// state.md, Today and Next): the coordinator's lane holds the land
/// queue, the land being checked ringed, then how many more, and To land
/// lists them, each with when its check started or how long it waited.
abstract class StateLand
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  StateLand._({
    required this.key,
    required this.units,
    required this.checking,
    this.checkingAt,
    this.quietSince,
    required this.queuedAt,
  });

  factory StateLand({
    required String key,
    required List<_i08wabfz.StateLandUnit> units,
    required bool checking,
    DateTime? checkingAt,
    DateTime? quietSince,
    required DateTime queuedAt,
  }) = _StateLandImpl;

  factory StateLand.fromJson(Map<String, dynamic> jsonSerialization) {
    return StateLand(
      key: jsonSerialization['key'] as String,
      units: _iiuo4gst.Protocol().deserialize<List<_i08wabfz.StateLandUnit>>(
        jsonSerialization['units'],
      ),
      checking: _isc.BoolJsonExtension.fromJson(jsonSerialization['checking']),
      checkingAt: jsonSerialization['checkingAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(
              jsonSerialization['checkingAt'],
            ),
      quietSince: jsonSerialization['quietSince'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(
              jsonSerialization['quietSince'],
            ),
      queuedAt: _isc.DateTimeJsonExtension.fromJson(
        jsonSerialization['queuedAt'],
      ),
    );
  }

  /// Its key, which names it from its call to its end (UnitLand.key).
  String key;

  /// Its units, in the order they land.
  List<_i08wabfz.StateLandUnit> units;

  /// Whether its check is under way, its commit after it included.
  bool checking;

  /// When its check started; null for one that waits its turn.
  DateTime? checkingAt;

  /// Since when its check's log says nothing new, once that was an hour
  /// (S905); null while it says more, for a check on another machine, whose
  /// log comes back as it ends, and for one that waits its turn.
  DateTime? quietSince;

  /// When it was queued, by `ruddr unit land`.
  DateTime queuedAt;

  /// Returns a shallow copy of this [StateLand]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  StateLand copyWith({
    String? key,
    List<_i08wabfz.StateLandUnit>? units,
    bool? checking,
    DateTime? checkingAt = const _isc.$UndefinedDateTime(),
    DateTime? quietSince = const _isc.$UndefinedDateTime(),
    DateTime? queuedAt,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'StateLand',
      'key': key,
      'units': units.toJson(valueToJson: (v) => v.toJson()),
      'checking': checking,
      if (checkingAt != null) 'checkingAt': checkingAt?.toJson(),
      if (quietSince != null) 'quietSince': quietSince?.toJson(),
      'queuedAt': queuedAt.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'StateLand',
      'key': key,
      'units': units.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      'checking': checking,
      if (checkingAt != null) 'checkingAt': checkingAt?.toJson(),
      if (quietSince != null) 'quietSince': quietSince?.toJson(),
      'queuedAt': queuedAt.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _StateLandImpl extends StateLand {
  _StateLandImpl({
    required String key,
    required List<_i08wabfz.StateLandUnit> units,
    required bool checking,
    DateTime? checkingAt,
    DateTime? quietSince,
    required DateTime queuedAt,
  }) : super._(
         key: key,
         units: units,
         checking: checking,
         checkingAt: checkingAt,
         quietSince: quietSince,
         queuedAt: queuedAt,
       );

  /// Returns a shallow copy of this [StateLand]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  StateLand copyWith({
    String? key,
    List<_i08wabfz.StateLandUnit>? units,
    bool? checking,
    DateTime? checkingAt = const _isc.$UndefinedDateTime(),
    DateTime? quietSince = const _isc.$UndefinedDateTime(),
    DateTime? queuedAt,
  }) {
    return StateLand(
      key: key ?? this.key,
      units: units ?? this.units.map((e0) => e0.copyWith()).toList(),
      checking: checking ?? this.checking,
      checkingAt: checkingAt is _isc.UndefinedSentinel
          ? this.checkingAt
          : checkingAt,
      quietSince: quietSince is _isc.UndefinedSentinel
          ? this.quietSince
          : quietSince,
      queuedAt: queuedAt ?? this.queuedAt,
    );
  }
}
