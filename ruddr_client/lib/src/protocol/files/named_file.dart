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
import '../files/named_place.dart' as _ik6lqgy4;

/// Words of a text that name a file, as they were read (S741;
/// files.named). Words that name none are in no answer.
abstract class NamedFile
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  NamedFile._({
    required this.text,
    required this.words,
    required this.files,
    this.firstLine,
    this.lastLine,
  });

  factory NamedFile({
    required int text,
    required String words,
    required List<_ik6lqgy4.NamedPlace> files,
    int? firstLine,
    int? lastLine,
  }) = _NamedFileImpl;

  factory NamedFile.fromJson(Map<String, dynamic> jsonSerialization) {
    return NamedFile(
      text: jsonSerialization['text'] as int,
      words: jsonSerialization['words'] as String,
      files: _iiuo4gst.Protocol().deserialize<List<_ik6lqgy4.NamedPlace>>(
        jsonSerialization['files'],
      ),
      firstLine: jsonSerialization['firstLine'] as int?,
      lastLine: jsonSerialization['lastLine'] as int?,
    );
  }

  /// Which of the texts asked of, by its place among them, from 0.
  int text;

  /// The words, as they were asked.
  String words;

  /// The file they name: one; or, of a name several files have, none of
  /// which the chat's calls had touched by then, up to five of those, the
  /// shortest path first.
  List<_ik6lqgy4.NamedPlace> files;

  /// The line they give after the path, from 1, as `:42` or `#L42`, and
  /// the last of a range, as `:42-50`; null for none.
  int? firstLine;

  int? lastLine;

  /// Returns a shallow copy of this [NamedFile]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  NamedFile copyWith({
    int? text,
    String? words,
    List<_ik6lqgy4.NamedPlace>? files,
    int? firstLine,
    int? lastLine,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'NamedFile',
      'text': text,
      'words': words,
      'files': files.toJson(valueToJson: (v) => v.toJson()),
      if (firstLine != null) 'firstLine': firstLine,
      if (lastLine != null) 'lastLine': lastLine,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'NamedFile',
      'text': text,
      'words': words,
      'files': files.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (firstLine != null) 'firstLine': firstLine,
      if (lastLine != null) 'lastLine': lastLine,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _NamedFileImpl extends NamedFile {
  _NamedFileImpl({
    required int text,
    required String words,
    required List<_ik6lqgy4.NamedPlace> files,
    int? firstLine,
    int? lastLine,
  }) : super._(
         text: text,
         words: words,
         files: files,
         firstLine: firstLine,
         lastLine: lastLine,
       );

  /// Returns a shallow copy of this [NamedFile]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  NamedFile copyWith({
    int? text,
    String? words,
    List<_ik6lqgy4.NamedPlace>? files,
    Object? firstLine = _Undefined,
    Object? lastLine = _Undefined,
  }) {
    return NamedFile(
      text: text ?? this.text,
      words: words ?? this.words,
      files: files ?? this.files.map((e0) => e0.copyWith()).toList(),
      firstLine: firstLine is int? ? firstLine : this.firstLine,
      lastLine: lastLine is int? ? lastLine : this.lastLine,
    );
  }
}
