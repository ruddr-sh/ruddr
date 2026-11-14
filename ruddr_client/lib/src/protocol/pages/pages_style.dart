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

/// The style a list of pages takes (S93; pages.md, Three styles, one
/// button): a list, a row a page with no picture; pictures on the rows,
/// each row led by its page's picture; or a gallery of the pictures.
enum PagesStyle implements _isc.SerializableModel {
  list,
  pictures,
  gallery;

  static PagesStyle fromJson(String name) {
    switch (name) {
      case 'list':
        return PagesStyle.list;
      case 'pictures':
        return PagesStyle.pictures;
      case 'gallery':
        return PagesStyle.gallery;
      default:
        return PagesStyle.list;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
