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

/// An option as a decision's row names it (S46): its letter or number and
/// its title.
abstract class TitledOption
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  TitledOption._({
    required this.id,
    required this.title,
  });

  factory TitledOption({
    required String id,
    required String title,
  }) = _TitledOptionImpl;

  factory TitledOption.fromJson(Map<String, dynamic> jsonSerialization) {
    return TitledOption(
      id: jsonSerialization['id'] as String,
      title: jsonSerialization['title'] as String,
    );
  }

  /// Its letter, as `A`, or with several choices its number, as `1`.
  String id;

  /// Its title, its heading after the letter or number.
  String title;

  /// Returns a shallow copy of this [TitledOption]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  TitledOption copyWith({
    String? id,
    String? title,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'TitledOption',
      'id': id,
      'title': title,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'TitledOption',
      'id': id,
      'title': title,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _TitledOptionImpl extends TitledOption {
  _TitledOptionImpl({
    required String id,
    required String title,
  }) : super._(
         id: id,
         title: title,
       );

  /// Returns a shallow copy of this [TitledOption]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  TitledOption copyWith({
    String? id,
    String? title,
  }) {
    return TitledOption(
      id: id ?? this.id,
      title: title ?? this.title,
    );
  }
}
