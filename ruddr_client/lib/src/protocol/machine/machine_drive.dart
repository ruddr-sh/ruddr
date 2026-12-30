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

/// One of this PC's drives, as the machine's bar and its panel say it (S920;
/// machine.md, Machine).
abstract class MachineDrive
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  MachineDrive._({
    required this.name,
    required this.total,
    required this.free,
  });

  factory MachineDrive({
    required String name,
    required int total,
    required int free,
  }) = _MachineDriveImpl;

  factory MachineDrive.fromJson(Map<String, dynamic> jsonSerialization) {
    return MachineDrive(
      name: jsonSerialization['name'] as String,
      total: jsonSerialization['total'] as int,
      free: jsonSerialization['free'] as int,
    );
  }

  /// Its name, as its system names it, "C:".
  String name;

  /// Its size, in bytes.
  int total;

  /// Its free space, in bytes: what's used on it is [total] less this.
  int free;

  /// Returns a shallow copy of this [MachineDrive]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  MachineDrive copyWith({
    String? name,
    int? total,
    int? free,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'MachineDrive',
      'name': name,
      'total': total,
      'free': free,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'MachineDrive',
      'name': name,
      'total': total,
      'free': free,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _MachineDriveImpl extends MachineDrive {
  _MachineDriveImpl({
    required String name,
    required int total,
    required int free,
  }) : super._(
         name: name,
         total: total,
         free: free,
       );

  /// Returns a shallow copy of this [MachineDrive]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  MachineDrive copyWith({
    String? name,
    int? total,
    int? free,
  }) {
    return MachineDrive(
      name: name ?? this.name,
      total: total ?? this.total,
      free: free ?? this.free,
    );
  }
}
