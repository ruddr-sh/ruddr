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

/// The lines of a check's log that hold some words (S970).
abstract class ReviewCheckFound
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ReviewCheckFound._({
    required this.lines,
    required this.all,
  });

  factory ReviewCheckFound({
    required List<int> lines,
    required int all,
  }) = _ReviewCheckFoundImpl;

  factory ReviewCheckFound.fromJson(Map<String, dynamic> jsonSerialization) {
    return ReviewCheckFound(
      lines: _iiuo4gst.Protocol().deserialize<List<int>>(
        jsonSerialization['lines'],
      ),
      all: jsonSerialization['all'] as int,
    );
  }

  /// Their numbers in the log, in order: the first 5000 of them.
  List<int> lines;

  /// How many there are in all: more than [lines] where not all are told.
  int all;

  /// Returns a shallow copy of this [ReviewCheckFound]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ReviewCheckFound copyWith({
    List<int>? lines,
    int? all,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ReviewCheckFound',
      'lines': lines.toJson(),
      'all': all,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ReviewCheckFound',
      'lines': lines.toJson(),
      'all': all,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _ReviewCheckFoundImpl extends ReviewCheckFound {
  _ReviewCheckFoundImpl({
    required List<int> lines,
    required int all,
  }) : super._(
         lines: lines,
         all: all,
       );

  /// Returns a shallow copy of this [ReviewCheckFound]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ReviewCheckFound copyWith({
    List<int>? lines,
    int? all,
  }) {
    return ReviewCheckFound(
      lines: lines ?? this.lines.map((e0) => e0).toList(),
      all: all ?? this.all,
    );
  }
}
