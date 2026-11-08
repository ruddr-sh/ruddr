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

/// An agent's terminal as the screen view shows it (SPEC §12.3; shell.md,
/// The screen view stays on both).
abstract class ScreenView
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ScreenView._({
    required this.text,
    required this.readAt,
  });

  factory ScreenView({
    required String text,
    required DateTime readAt,
  }) = _ScreenViewImpl;

  factory ScreenView.fromJson(Map<String, dynamic> jsonSerialization) {
    return ScreenView(
      text: jsonSerialization['text'] as String,
      readAt: _isc.DateTimeJsonExtension.fromJson(jsonSerialization['readAt']),
    );
  }

  /// The screen as text (`terminal.read`).
  String text;

  /// When the server read it.
  DateTime readAt;

  /// Returns a shallow copy of this [ScreenView]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ScreenView copyWith({
    String? text,
    DateTime? readAt,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ScreenView',
      'text': text,
      'readAt': readAt.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ScreenView',
      'text': text,
      'readAt': readAt.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _ScreenViewImpl extends ScreenView {
  _ScreenViewImpl({
    required String text,
    required DateTime readAt,
  }) : super._(
         text: text,
         readAt: readAt,
       );

  /// Returns a shallow copy of this [ScreenView]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ScreenView copyWith({
    String? text,
    DateTime? readAt,
  }) {
    return ScreenView(
      text: text ?? this.text,
      readAt: readAt ?? this.readAt,
    );
  }
}
