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

/// What a token of a review's code is, as the app highlights it (S116),
/// from its language server's token types.
enum ReviewTokenKind implements _isc.SerializableModel {
  /// A keyword or a modifier, `true` and `false` too.
  keyword,

  /// A type: a class, an enum, an interface, a type parameter.
  type,

  /// A function's or a method's name, as `main` or `toString`: Serverpod
  /// keeps `function` for itself.
  method,
  variable,
  parameter,

  /// A property, a field, an enum's value.
  property,

  /// A namespace, as an import's prefix.
  namespace,

  /// A string, a regular expression's too.
  string,
  number,
  comment,

  /// An annotation or a decorator.
  annotation,
  unknown;

  static ReviewTokenKind fromJson(String name) {
    switch (name) {
      case 'keyword':
        return ReviewTokenKind.keyword;
      case 'type':
        return ReviewTokenKind.type;
      case 'method':
        return ReviewTokenKind.method;
      case 'variable':
        return ReviewTokenKind.variable;
      case 'parameter':
        return ReviewTokenKind.parameter;
      case 'property':
        return ReviewTokenKind.property;
      case 'namespace':
        return ReviewTokenKind.namespace;
      case 'string':
        return ReviewTokenKind.string;
      case 'number':
        return ReviewTokenKind.number;
      case 'comment':
        return ReviewTokenKind.comment;
      case 'annotation':
        return ReviewTokenKind.annotation;
      case 'unknown':
        return ReviewTokenKind.unknown;
      default:
        return ReviewTokenKind.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
