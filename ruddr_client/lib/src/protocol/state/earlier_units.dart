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

/// What a state sent with its team's recent units alone says of the week's
/// others (S924; state.md, *Today and Next*): those landed or dropped more
/// than a day ago, which `state.earlierUnits` reads as the panel opens.
abstract class EarlierUnits
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  EarlierUnits._({
    required this.mark,
    required this.since,
    required this.items,
  });

  factory EarlierUnits({
    required String mark,
    required DateTime since,
    required List<String> items,
  }) = _EarlierUnitsImpl;

  factory EarlierUnits.fromJson(Map<String, dynamic> jsonSerialization) {
    return EarlierUnits(
      mark: jsonSerialization['mark'] as String,
      since: _isc.DateTimeJsonExtension.fromJson(jsonSerialization['since']),
      items: _iiuo4gst.Protocol().deserialize<List<String>>(
        jsonSerialization['items'],
      ),
    );
  }

  /// Tells them from any others: another once one of them joined, left or
  /// changed, so that an app reads them again only then.
  String mark;

  /// The earliest step among them, in UTC: how far the day scrolls back.
  DateTime since;

  /// The coordinator's state items they're under, each once.
  List<String> items;

  /// Returns a shallow copy of this [EarlierUnits]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  EarlierUnits copyWith({
    String? mark,
    DateTime? since,
    List<String>? items,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'EarlierUnits',
      'mark': mark,
      'since': since.toJson(),
      'items': items.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'EarlierUnits',
      'mark': mark,
      'since': since.toJson(),
      'items': items.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _EarlierUnitsImpl extends EarlierUnits {
  _EarlierUnitsImpl({
    required String mark,
    required DateTime since,
    required List<String> items,
  }) : super._(
         mark: mark,
         since: since,
         items: items,
       );

  /// Returns a shallow copy of this [EarlierUnits]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  EarlierUnits copyWith({
    String? mark,
    DateTime? since,
    List<String>? items,
  }) {
    return EarlierUnits(
      mark: mark ?? this.mark,
      since: since ?? this.since,
      items: items ?? this.items.map((e0) => e0).toList(),
    );
  }
}
