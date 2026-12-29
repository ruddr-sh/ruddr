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
import 'package:ruddr_server/src/generated/protocol.dart' as _i9eg9cwp;
import 'package:serverpod/serverpod.dart' as _is;

/// Where a thread on a file's lines stands in the file's text as it was
/// read (A617): on the lines it was written on, their numbers moved by
/// what came and went above them since; else outdated, one of them changed
/// or gone, or a line come between them.
abstract class FilesNoteLines
    implements _is.SerializableModel, _is.ProtocolSerialization {
  FilesNoteLines._({
    required this.thread,
    this.first,
    this.last,
    this.were,
  });

  factory FilesNoteLines({
    required int thread,
    int? first,
    int? last,
    List<String>? were,
  }) = _FilesNoteLinesImpl;

  factory FilesNoteLines.fromJson(Map<String, dynamic> jsonSerialization) {
    return FilesNoteLines(
      thread: jsonSerialization['thread'] as int,
      first: jsonSerialization['first'] as int?,
      last: jsonSerialization['last'] as int?,
      were: jsonSerialization['were'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<List<String>>(
              jsonSerialization['were'],
            ),
    );
  }

  /// Its row's id ([ChatThread]).
  int thread;

  /// Its first and last line in this text, from 1; null once it's outdated.
  int? first;

  int? last;

  /// Its lines as they were written on, once it's outdated, the first
  /// numbered as its row says ([ChatThread.firstLine]); null while they
  /// stand.
  List<String>? were;

  /// Returns a shallow copy of this [FilesNoteLines]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  FilesNoteLines copyWith({
    int? thread,
    int? first,
    int? last,
    List<String>? were = const _is.$UndefinedList<String>(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'FilesNoteLines',
      'thread': thread,
      if (first != null) 'first': first,
      if (last != null) 'last': last,
      if (were != null) 'were': were?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'FilesNoteLines',
      'thread': thread,
      if (first != null) 'first': first,
      if (last != null) 'last': last,
      if (were != null) 'were': were?.toJson(),
    };
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _FilesNoteLinesImpl extends FilesNoteLines {
  _FilesNoteLinesImpl({
    required int thread,
    int? first,
    int? last,
    List<String>? were,
  }) : super._(
         thread: thread,
         first: first,
         last: last,
         were: were,
       );

  /// Returns a shallow copy of this [FilesNoteLines]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  FilesNoteLines copyWith({
    int? thread,
    Object? first = _Undefined,
    Object? last = _Undefined,
    List<String>? were = const _is.$UndefinedList<String>(),
  }) {
    return FilesNoteLines(
      thread: thread ?? this.thread,
      first: first is int? ? first : this.first,
      last: last is int? ? last : this.last,
      were: were is _is.UndefinedSentinel
          ? this.were?.map((e0) => e0).toList()
          : were,
    );
  }
}
