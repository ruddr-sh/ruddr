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

/// How your notes on a page reach its agent (S81; the owner,
/// team-protocol/p4, D): together once you send them, or each as you
/// write it.
enum PageNotes implements _isc.SerializableModel {
  /// Your notes and writes on the page, and your notes on its questions,
  /// wait until you send them (pages.sendNotes), then reach its agent in
  /// one watch line, a line each, in the order you wrote them. An answer
  /// goes at once.
  together,

  /// Each reaches its agent as you write it.
  atOnce,
  unknown;

  static PageNotes fromJson(String name) {
    switch (name) {
      case 'together':
        return PageNotes.together;
      case 'atOnce':
        return PageNotes.atOnce;
      case 'unknown':
        return PageNotes.unknown;
      default:
        return PageNotes.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
