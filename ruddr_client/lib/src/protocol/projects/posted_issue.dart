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

/// The issue Post as an issue made of a note (S150; github.md, What Post
/// sends): its number in the project's repository, and its page.
abstract class PostedIssue
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  PostedIssue._({
    required this.number,
    required this.url,
    this.noteStays,
  });

  factory PostedIssue({
    required int number,
    required String url,
    bool? noteStays,
  }) = _PostedIssueImpl;

  factory PostedIssue.fromJson(Map<String, dynamic> jsonSerialization) {
    return PostedIssue(
      number: jsonSerialization['number'] as int,
      url: jsonSerialization['url'] as String,
      noteStays: jsonSerialization['noteStays'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['noteStays']),
    );
  }

  int number;

  /// Its page on GitHub, as `https://github.com/acme/app/issues/12`.
  String url;

  /// Whether its note stays, as it holds pictures, which GitHub takes none
  /// of (A618): null from a server before it, whose note goes.
  bool? noteStays;

  /// Returns a shallow copy of this [PostedIssue]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  PostedIssue copyWith({
    int? number,
    String? url,
    bool? noteStays,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'PostedIssue',
      'number': number,
      'url': url,
      if (noteStays != null) 'noteStays': noteStays,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'PostedIssue',
      'number': number,
      'url': url,
      if (noteStays != null) 'noteStays': noteStays,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _PostedIssueImpl extends PostedIssue {
  _PostedIssueImpl({
    required int number,
    required String url,
    bool? noteStays,
  }) : super._(
         number: number,
         url: url,
         noteStays: noteStays,
       );

  /// Returns a shallow copy of this [PostedIssue]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  PostedIssue copyWith({
    int? number,
    String? url,
    Object? noteStays = _Undefined,
  }) {
    return PostedIssue(
      number: number ?? this.number,
      url: url ?? this.url,
      noteStays: noteStays is bool? ? noteStays : this.noteStays,
    );
  }
}
