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

/// One write of a box you write in, as the device that made it counts its own
/// (S832; chat.md, *Your draft follows you*): of two of one device's, the one
/// it made later stands, whichever reached the server last. When each was
/// typed goes on telling two devices' apart.
abstract class DraftWrite
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  DraftWrite._({
    required this.device,
    required this.count,
  });

  factory DraftWrite({
    required String device,
    required int count,
  }) = _DraftWriteImpl;

  factory DraftWrite.fromJson(Map<String, dynamic> jsonSerialization) {
    return DraftWrite(
      device: jsonSerialization['device'] as String,
      count: jsonSerialization['count'] as int,
    );
  }

  /// The device, by an id it made for this alone: it says nothing else of it,
  /// and a device that lost its count has another.
  String device;

  /// Its count of its writes, over every box and every start, which only
  /// rises.
  int count;

  /// Returns a shallow copy of this [DraftWrite]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  DraftWrite copyWith({
    String? device,
    int? count,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'DraftWrite',
      'device': device,
      'count': count,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'DraftWrite',
      'device': device,
      'count': count,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _DraftWriteImpl extends DraftWrite {
  _DraftWriteImpl({
    required String device,
    required int count,
  }) : super._(
         device: device,
         count: count,
       );

  /// Returns a shallow copy of this [DraftWrite]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  DraftWrite copyWith({
    String? device,
    int? count,
  }) {
    return DraftWrite(
      device: device ?? this.device,
      count: count ?? this.count,
    );
  }
}
