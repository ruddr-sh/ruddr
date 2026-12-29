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

/// Where a picture of a note stands in its words (A608), as the app that
/// writes them shows it.
abstract class NotePlace
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  NotePlace._({
    required this.placement,
    required this.at,
  });

  factory NotePlace({
    required String placement,
    required int at,
  }) = _NotePlaceImpl;

  factory NotePlace.fromJson(Map<String, dynamic> jsonSerialization) {
    return NotePlace(
      placement: jsonSerialization['placement'] as String,
      at: jsonSerialization['at'] as int,
    );
  }

  /// Which of its pictures it is, as [NoteView.placements] names it.
  String placement;

  /// How many of the words' UTF-16 code units, as Dart counts them, stand
  /// before it, no picture's token among them.
  int at;

  /// Returns a shallow copy of this [NotePlace]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  NotePlace copyWith({
    String? placement,
    int? at,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'NotePlace',
      'placement': placement,
      'at': at,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'NotePlace',
      'placement': placement,
      'at': at,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _NotePlaceImpl extends NotePlace {
  _NotePlaceImpl({
    required String placement,
    required int at,
  }) : super._(
         placement: placement,
         at: at,
       );

  /// Returns a shallow copy of this [NotePlace]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  NotePlace copyWith({
    String? placement,
    int? at,
  }) {
    return NotePlace(
      placement: placement ?? this.placement,
      at: at ?? this.at,
    );
  }
}
