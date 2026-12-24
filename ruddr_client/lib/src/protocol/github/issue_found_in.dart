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

/// Where Find matched an issue: its number, its title, its author, a
/// label, its opening post or one of its comments.
enum IssueFoundIn implements _isc.SerializableModel {
  number,
  title,
  author,
  label,
  post,
  comment,
  unknown;

  static IssueFoundIn fromJson(String name) {
    switch (name) {
      case 'number':
        return IssueFoundIn.number;
      case 'title':
        return IssueFoundIn.title;
      case 'author':
        return IssueFoundIn.author;
      case 'label':
        return IssueFoundIn.label;
      case 'post':
        return IssueFoundIn.post;
      case 'comment':
        return IssueFoundIn.comment;
      case 'unknown':
        return IssueFoundIn.unknown;
      default:
        return IssueFoundIn.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
