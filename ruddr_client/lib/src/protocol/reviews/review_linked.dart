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

/// Where an address in a review's Markdown file leads (S946), as
/// `reviews.linked` finds it.
abstract class ReviewLinked
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ReviewLinked._({
    required this.path,
    this.heading,
    this.text,
  });

  factory ReviewLinked({
    required String path,
    String? heading,
    String? text,
  }) = _ReviewLinkedImpl;

  factory ReviewLinked.fromJson(Map<String, dynamic> jsonSerialization) {
    return ReviewLinked(
      path: jsonSerialization['path'] as String,
      heading: jsonSerialization['heading'] as String?,
      text: jsonSerialization['text'] as String?,
    );
  }

  /// The file's path at that end, as [ReviewFile.path] names one: a base's may
  /// be a renamed file's [ReviewFile.from], or a file the review doesn't hold.
  String path;

  /// The heading it names, as its anchor is written; null for none.
  String? heading;

  /// The file's text at that end, where the address names a heading: the one
  /// the link was written against, for the heading to be found in once a later
  /// text renames it. Null for no heading, for a binary file, and for one of
  /// more than 4 MB.
  String? text;

  /// Returns a shallow copy of this [ReviewLinked]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ReviewLinked copyWith({
    String? path,
    String? heading,
    String? text,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ReviewLinked',
      'path': path,
      if (heading != null) 'heading': heading,
      if (text != null) 'text': text,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ReviewLinked',
      'path': path,
      if (heading != null) 'heading': heading,
      if (text != null) 'text': text,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ReviewLinkedImpl extends ReviewLinked {
  _ReviewLinkedImpl({
    required String path,
    String? heading,
    String? text,
  }) : super._(
         path: path,
         heading: heading,
         text: text,
       );

  /// Returns a shallow copy of this [ReviewLinked]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ReviewLinked copyWith({
    String? path,
    Object? heading = _Undefined,
    Object? text = _Undefined,
  }) {
    return ReviewLinked(
      path: path ?? this.path,
      heading: heading is String? ? heading : this.heading,
      text: text is String? ? text : this.text,
    );
  }
}
