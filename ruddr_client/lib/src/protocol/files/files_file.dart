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
import '../files/files_note_lines.dart' as _ilnu38x3;
import '../reviews/review_token.dart' as _i1rmwhk5;

/// A file of a worktree as Files reads it (S132; review.md, Round 3,
/// Files): its text as it stands there, its hash and its language; its
/// tokens come from their own call since S148 (`files.tokens`).
abstract class FilesFile
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  FilesFile._({
    required this.worktree,
    required this.path,
    required this.full,
    this.wslDistro,
    required this.size,
    this.text,
    this.hash,
    this.language,
    required this.tokens,
    this.notes,
  });

  factory FilesFile({
    required String worktree,
    required String path,
    required String full,
    String? wslDistro,
    required int size,
    String? text,
    String? hash,
    String? language,
    required List<_i1rmwhk5.ReviewToken> tokens,
    List<_ilnu38x3.FilesNoteLines>? notes,
  }) = _FilesFileImpl;

  factory FilesFile.fromJson(Map<String, dynamic> jsonSerialization) {
    return FilesFile(
      worktree: jsonSerialization['worktree'] as String,
      path: jsonSerialization['path'] as String,
      full: jsonSerialization['full'] as String,
      wslDistro: jsonSerialization['wslDistro'] as String?,
      size: jsonSerialization['size'] as int,
      text: jsonSerialization['text'] as String?,
      hash: jsonSerialization['hash'] as String?,
      language: jsonSerialization['language'] as String?,
      tokens: _iiuo4gst.Protocol().deserialize<List<_i1rmwhk5.ReviewToken>>(
        jsonSerialization['tokens'],
      ),
      notes: jsonSerialization['notes'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_ilnu38x3.FilesNoteLines>>(
              jsonSerialization['notes'],
            ),
    );
  }

  /// Its worktree, by its full path, and its path from there.
  String worktree;

  String path;

  /// Its full path, for Open in VS Code, at a line the app picks.
  String full;

  /// The WSL distro the server runs in, so that Open in VS Code on
  /// Windows reaches [full] there, as
  /// `vscode://vscode-remote/wsl+<distro><full>:<line>` (S141); null
  /// outside WSL.
  String? wslDistro;

  /// Its size, in bytes.
  int size;

  /// Its text; null for a binary file, one holding a NUL byte in its
  /// first 8000 bytes as git tells them, or one over 4 MB.
  String? text;

  /// Its text's hash, which `files.tokens` asks its tokens by: the SHA-256
  /// of its bytes, in hex; null for no text.
  String? hash;

  /// Its language's id, as LSP names it, as `dart`; null for none.
  String? language;

  /// None since S148: `files.tokens` gives them, by [hash]. Kept for the
  /// apps that read it until they ask that call.
  List<_i1rmwhk5.ReviewToken> tokens;

  /// Where each thread on its lines stands in this text (A617), so that one
  /// that isn't here came since it was read; null from a server before it.
  List<_ilnu38x3.FilesNoteLines>? notes;

  /// Returns a shallow copy of this [FilesFile]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  FilesFile copyWith({
    String? worktree,
    String? path,
    String? full,
    String? wslDistro,
    int? size,
    String? text,
    String? hash,
    String? language,
    List<_i1rmwhk5.ReviewToken>? tokens,
    List<_ilnu38x3.FilesNoteLines>? notes =
        const _isc.$UndefinedList<_ilnu38x3.FilesNoteLines>(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'FilesFile',
      'worktree': worktree,
      'path': path,
      'full': full,
      if (wslDistro != null) 'wslDistro': wslDistro,
      'size': size,
      if (text != null) 'text': text,
      if (hash != null) 'hash': hash,
      if (language != null) 'language': language,
      'tokens': tokens.toJson(valueToJson: (v) => v.toJson()),
      if (notes != null) 'notes': notes?.toJson(valueToJson: (v) => v.toJson()),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'FilesFile',
      'worktree': worktree,
      'path': path,
      'full': full,
      if (wslDistro != null) 'wslDistro': wslDistro,
      'size': size,
      if (text != null) 'text': text,
      if (hash != null) 'hash': hash,
      if (language != null) 'language': language,
      'tokens': tokens.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (notes != null)
        'notes': notes?.toJson(valueToJson: (v) => v.toJsonForProtocol()),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _FilesFileImpl extends FilesFile {
  _FilesFileImpl({
    required String worktree,
    required String path,
    required String full,
    String? wslDistro,
    required int size,
    String? text,
    String? hash,
    String? language,
    required List<_i1rmwhk5.ReviewToken> tokens,
    List<_ilnu38x3.FilesNoteLines>? notes,
  }) : super._(
         worktree: worktree,
         path: path,
         full: full,
         wslDistro: wslDistro,
         size: size,
         text: text,
         hash: hash,
         language: language,
         tokens: tokens,
         notes: notes,
       );

  /// Returns a shallow copy of this [FilesFile]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  FilesFile copyWith({
    String? worktree,
    String? path,
    String? full,
    Object? wslDistro = _Undefined,
    int? size,
    Object? text = _Undefined,
    Object? hash = _Undefined,
    Object? language = _Undefined,
    List<_i1rmwhk5.ReviewToken>? tokens,
    List<_ilnu38x3.FilesNoteLines>? notes =
        const _isc.$UndefinedList<_ilnu38x3.FilesNoteLines>(),
  }) {
    return FilesFile(
      worktree: worktree ?? this.worktree,
      path: path ?? this.path,
      full: full ?? this.full,
      wslDistro: wslDistro is String? ? wslDistro : this.wslDistro,
      size: size ?? this.size,
      text: text is String? ? text : this.text,
      hash: hash is String? ? hash : this.hash,
      language: language is String? ? language : this.language,
      tokens: tokens ?? this.tokens.map((e0) => e0.copyWith()).toList(),
      notes: notes is _isc.UndefinedSentinel
          ? this.notes?.map((e0) => e0.copyWith()).toList()
          : notes,
    );
  }
}
