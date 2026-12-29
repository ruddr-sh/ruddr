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

/// The lines a note of yours on a file is on as you read them (A617), for
/// the server to find them in the file as it stands by the time the note
/// comes, its agent having written it since.
abstract class FilesNoted
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  FilesNoted._({
    required this.lines,
    required this.marks,
  });

  factory FilesNoted({
    required List<String> lines,
    required String marks,
  }) = _FilesNotedImpl;

  factory FilesNoted.fromJson(Map<String, dynamic> jsonSerialization) {
    return FilesNoted(
      lines: _iiuo4gst.Protocol().deserialize<List<String>>(
        jsonSerialization['lines'],
      ),
      marks: jsonSerialization['marks'] as String,
    );
  }

  /// Their text, each line's, as you read it.
  List<String> lines;

  /// The marks of all the lines of the file's text as you read it
  /// (`lineMarksOf`, in ruddr_client's line_marks.dart), which say where
  /// the note's own stand in a text since, and which of two alike they are.
  String marks;

  /// Returns a shallow copy of this [FilesNoted]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  FilesNoted copyWith({
    List<String>? lines,
    String? marks,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'FilesNoted',
      'lines': lines.toJson(),
      'marks': marks,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'FilesNoted',
      'lines': lines.toJson(),
      'marks': marks,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _FilesNotedImpl extends FilesNoted {
  _FilesNotedImpl({
    required List<String> lines,
    required String marks,
  }) : super._(
         lines: lines,
         marks: marks,
       );

  /// Returns a shallow copy of this [FilesNoted]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  FilesNoted copyWith({
    List<String>? lines,
    String? marks,
  }) {
    return FilesNoted(
      lines: lines ?? this.lines.map((e0) => e0).toList(),
      marks: marks ?? this.marks,
    );
  }
}
