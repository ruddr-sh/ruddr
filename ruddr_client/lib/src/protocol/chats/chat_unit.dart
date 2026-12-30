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

/// The unit a member's agent is on, as its row tells it (A480; shell.md,
/// *A project's Overview*).
@_isc.immutable
abstract class ChatUnit
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  const ChatUnit._({
    required this.name,
    required this.title,
    required this.reviews,
  });

  const factory ChatUnit({
    required String name,
    required String title,
    required bool reviews,
  }) = _ChatUnitImpl;

  factory ChatUnit.fromJson(Map<String, dynamic> jsonSerialization) {
    return ChatUnit(
      name: jsonSerialization['name'] as String,
      title: jsonSerialization['title'] as String,
      reviews: _isc.BoolJsonExtension.fromJson(jsonSerialization['reviews']),
    );
  }

  /// Its name, as `S79`.
  final String name;

  /// Its title, as its brief's first line gives it.
  final String title;

  /// Whether it reads it as its reviewer; else it builds it, or fixes its
  /// findings.
  final bool reviews;

  /// Returns a shallow copy of this [ChatUnit]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ChatUnit copyWith({
    String? name,
    String? title,
    bool? reviews,
  });
  @override
  bool operator ==(Object other) {
    return identical(
          other,
          this,
        ) ||
        other.runtimeType == runtimeType &&
            other is ChatUnit &&
            (identical(
                  other.name,
                  name,
                ) ||
                other.name == name) &&
            (identical(
                  other.title,
                  title,
                ) ||
                other.title == title) &&
            (identical(
                  other.reviews,
                  reviews,
                ) ||
                other.reviews == reviews);
  }

  @override
  int get hashCode {
    return Object.hash(
      runtimeType,
      name,
      title,
      reviews,
    );
  }

  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ChatUnit',
      'name': name,
      'title': title,
      'reviews': reviews,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ChatUnit',
      'name': name,
      'title': title,
      'reviews': reviews,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _ChatUnitImpl extends ChatUnit {
  const _ChatUnitImpl({
    required String name,
    required String title,
    required bool reviews,
  }) : super._(
         name: name,
         title: title,
         reviews: reviews,
       );

  /// Returns a shallow copy of this [ChatUnit]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ChatUnit copyWith({
    String? name,
    String? title,
    bool? reviews,
  }) {
    return ChatUnit(
      name: name ?? this.name,
      title: title ?? this.title,
      reviews: reviews ?? this.reviews,
    );
  }
}
