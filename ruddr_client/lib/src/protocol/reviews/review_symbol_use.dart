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

/// How a symbol is used at one of its places (S198), as its language's
/// server tells it.
enum ReviewSymbolUse implements _isc.SerializableModel {
  unknown,

  /// Read there, as a variable's value or a method called.
  read,

  /// Written there, as an assignment's target or a declaration with a
  /// value.
  write,

  /// Neither said: its name there, as a server that tells no use marks it.
  text;

  static ReviewSymbolUse fromJson(String name) {
    switch (name) {
      case 'unknown':
        return ReviewSymbolUse.unknown;
      case 'read':
        return ReviewSymbolUse.read;
      case 'write':
        return ReviewSymbolUse.write;
      case 'text':
        return ReviewSymbolUse.text;
      default:
        return ReviewSymbolUse.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
