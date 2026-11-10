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

/// When the server first made calls (S51), its one row written at that
/// start: what came before it never calls.
abstract class CallSince
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  CallSince._({
    this.id,
    required this.at,
  });

  factory CallSince({
    int? id,
    required DateTime at,
  }) = _CallSinceImpl;

  factory CallSince.fromJson(Map<String, dynamic> jsonSerialization) {
    return CallSince(
      id: jsonSerialization['id'] as int?,
      at: _isc.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
    );
  }

  /// The database id, set if the object has been inserted into the
  /// database or if it has been fetched from the database. Otherwise,
  /// the id will be null.
  int? id;

  DateTime at;

  /// Returns a shallow copy of this [CallSince]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  CallSince copyWith({
    int? id,
    DateTime? at,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'CallSince',
      if (id != null) 'id': id,
      'at': at.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'CallSince',
      if (id != null) 'id': id,
      'at': at.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _CallSinceImpl extends CallSince {
  _CallSinceImpl({
    int? id,
    required DateTime at,
  }) : super._(
         id: id,
         at: at,
       );

  /// Returns a shallow copy of this [CallSince]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  CallSince copyWith({
    Object? id = _Undefined,
    DateTime? at,
  }) {
    return CallSince(
      id: id is int? ? id : this.id,
      at: at ?? this.at,
    );
  }
}
