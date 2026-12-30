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

/// How large one of a decision's captures is, in pixels, as its header says
/// (A654).
abstract class CaptureSize
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  CaptureSize._({
    required this.name,
    required this.width,
    required this.height,
  });

  factory CaptureSize({
    required String name,
    required int width,
    required int height,
  }) = _CaptureSizeImpl;

  factory CaptureSize.fromJson(Map<String, dynamic> jsonSerialization) {
    return CaptureSize(
      name: jsonSerialization['name'] as String,
      width: jsonSerialization['width'] as int,
      height: jsonSerialization['height'] as int,
    );
  }

  /// The capture's file name.
  String name;

  int width;

  int height;

  /// Returns a shallow copy of this [CaptureSize]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  CaptureSize copyWith({
    String? name,
    int? width,
    int? height,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'CaptureSize',
      'name': name,
      'width': width,
      'height': height,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'CaptureSize',
      'name': name,
      'width': width,
      'height': height,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _CaptureSizeImpl extends CaptureSize {
  _CaptureSizeImpl({
    required String name,
    required int width,
    required int height,
  }) : super._(
         name: name,
         width: width,
         height: height,
       );

  /// Returns a shallow copy of this [CaptureSize]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  CaptureSize copyWith({
    String? name,
    int? width,
    int? height,
  }) {
    return CaptureSize(
      name: name ?? this.name,
      width: width ?? this.width,
      height: height ?? this.height,
    );
  }
}
