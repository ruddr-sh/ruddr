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

/// A day that words of the server's name, beside the instant it's the day
/// of (S846): the words say it by the clock of the machine the server runs
/// on, and an app writes its reader's own day in its place, which near
/// midnight is another one in another time zone. Words with one read whole
/// without it too, as an app from before shows them.
abstract class SaidDay
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  SaidDay._({
    required this.said,
    required this.at,
  });

  factory SaidDay({
    required String said,
    required DateTime at,
  }) = _SaidDayImpl;

  factory SaidDay.fromJson(Map<String, dynamic> jsonSerialization) {
    return SaidDay(
      said: jsonSerialization['said'] as String,
      at: _isc.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
    );
  }

  /// The day as the words say it, each time they do: `Jan 5`.
  String said;

  DateTime at;

  /// Returns a shallow copy of this [SaidDay]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  SaidDay copyWith({
    String? said,
    DateTime? at,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'SaidDay',
      'said': said,
      'at': at.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'SaidDay',
      'said': said,
      'at': at.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _SaidDayImpl extends SaidDay {
  _SaidDayImpl({
    required String said,
    required DateTime at,
  }) : super._(
         said: said,
         at: at,
       );

  /// Returns a shallow copy of this [SaidDay]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  SaidDay copyWith({
    String? said,
    DateTime? at,
  }) {
    return SaidDay(
      said: said ?? this.said,
      at: at ?? this.at,
    );
  }
}
