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
import '../files/files_match.dart' as _ibrgqrj7;

/// The lines of a worktree's files holding some words (S132; Files'
/// Find), in its files' order.
abstract class FilesMatches
    implements _is.SerializableModel, _is.ProtocolSerialization {
  FilesMatches._({
    required this.matches,
    required this.more,
  });

  factory FilesMatches({
    required List<_ibrgqrj7.FilesMatch> matches,
    required bool more,
  }) = _FilesMatchesImpl;

  factory FilesMatches.fromJson(Map<String, dynamic> jsonSerialization) {
    return FilesMatches(
      matches: _i9eg9cwp.Protocol().deserialize<List<_ibrgqrj7.FilesMatch>>(
        jsonSerialization['matches'],
      ),
      more: _is.BoolJsonExtension.fromJson(jsonSerialization['more']),
    );
  }

  List<_ibrgqrj7.FilesMatch> matches;

  /// Whether more were found than these.
  bool more;

  /// Returns a shallow copy of this [FilesMatches]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  FilesMatches copyWith({
    List<_ibrgqrj7.FilesMatch>? matches,
    bool? more,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'FilesMatches',
      'matches': matches.toJson(valueToJson: (v) => v.toJson()),
      'more': more,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'FilesMatches',
      'matches': matches.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      'more': more,
    };
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _FilesMatchesImpl extends FilesMatches {
  _FilesMatchesImpl({
    required List<_ibrgqrj7.FilesMatch> matches,
    required bool more,
  }) : super._(
         matches: matches,
         more: more,
       );

  /// Returns a shallow copy of this [FilesMatches]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  FilesMatches copyWith({
    List<_ibrgqrj7.FilesMatch>? matches,
    bool? more,
  }) {
    return FilesMatches(
      matches: matches ?? this.matches.map((e0) => e0.copyWith()).toList(),
      more: more ?? this.more,
    );
  }
}
