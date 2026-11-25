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

/// A part of a file's code its language's server may lack (S198;
/// other-agents.md, Ten parts: a part it lacks is said once): told with
/// the file's code ([ReviewCode.lacks], [FilesCode.lacks]), so the app
/// asks it no more of that file.
enum ReviewCodePart implements _isc.SerializableModel {
  unknown,

  /// Its symbols ([ReviewSymbol]): the path bar's and the kept scopes'.
  symbols,

  /// A symbol's places ([ReviewSymbolPlace]): the cursor's boxes.
  places;

  static ReviewCodePart fromJson(String name) {
    switch (name) {
      case 'unknown':
        return ReviewCodePart.unknown;
      case 'symbols':
        return ReviewCodePart.symbols;
      case 'places':
        return ReviewCodePart.places;
      default:
        return ReviewCodePart.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
