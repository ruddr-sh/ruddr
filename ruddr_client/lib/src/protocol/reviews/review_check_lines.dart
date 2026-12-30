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
import '../reviews/review_check_line.dart' as _ict17wyc;

/// Some lines of a check's log, one after another (S970).
abstract class ReviewCheckLines
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ReviewCheckLines._({
    required this.first,
    required this.lines,
  });

  factory ReviewCheckLines({
    required int first,
    required List<_ict17wyc.ReviewCheckLine> lines,
  }) = _ReviewCheckLinesImpl;

  factory ReviewCheckLines.fromJson(Map<String, dynamic> jsonSerialization) {
    return ReviewCheckLines(
      first: jsonSerialization['first'] as int,
      lines: _iiuo4gst.Protocol().deserialize<List<_ict17wyc.ReviewCheckLine>>(
        jsonSerialization['lines'],
      ),
    );
  }

  /// The number of the first of them in the log GitHub gave, from 1.
  int first;

  List<_ict17wyc.ReviewCheckLine> lines;

  /// Returns a shallow copy of this [ReviewCheckLines]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ReviewCheckLines copyWith({
    int? first,
    List<_ict17wyc.ReviewCheckLine>? lines,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ReviewCheckLines',
      'first': first,
      'lines': lines.toJson(valueToJson: (v) => v.toJson()),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ReviewCheckLines',
      'first': first,
      'lines': lines.toJson(valueToJson: (v) => v.toJsonForProtocol()),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _ReviewCheckLinesImpl extends ReviewCheckLines {
  _ReviewCheckLinesImpl({
    required int first,
    required List<_ict17wyc.ReviewCheckLine> lines,
  }) : super._(
         first: first,
         lines: lines,
       );

  /// Returns a shallow copy of this [ReviewCheckLines]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ReviewCheckLines copyWith({
    int? first,
    List<_ict17wyc.ReviewCheckLine>? lines,
  }) {
    return ReviewCheckLines(
      first: first ?? this.first,
      lines: lines ?? this.lines.map((e0) => e0.copyWith()).toList(),
    );
  }
}
