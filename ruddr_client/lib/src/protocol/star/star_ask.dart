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

/// Whether Ruddr asks you for a star on GitHub (S642; stars.md, The app
/// asks once), for the app's watch: now, then again at each change.
abstract class StarAsk
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  StarAsk._({
    this.login,
    required this.asks,
    required this.starred,
  });

  factory StarAsk({
    String? login,
    required bool asks,
    required bool starred,
  }) = _StarAskImpl;

  factory StarAsk.fromJson(Map<String, dynamic> jsonSerialization) {
    return StarAsk(
      login: jsonSerialization['login'] as String?,
      asks: _isc.BoolJsonExtension.fromJson(jsonSerialization['asks']),
      starred: _isc.BoolJsonExtension.fromJson(jsonSerialization['starred']),
    );
  }

  /// The GitHub login this machine's `gh` has, which a star goes as; none
  /// while it has none.
  String? login;

  /// Whether the ask's card may show: from your second day with this
  /// server, once ten messages or answers of yours went, while you never
  /// closed it, and once GitHub said [login] hasn't starred Ruddr. With no
  /// login, that can't be known, and it may show.
  bool asks;

  /// Whether you've starred Ruddr, from here or as GitHub said.
  bool starred;

  /// Returns a shallow copy of this [StarAsk]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  StarAsk copyWith({
    String? login,
    bool? asks,
    bool? starred,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'StarAsk',
      if (login != null) 'login': login,
      'asks': asks,
      'starred': starred,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'StarAsk',
      if (login != null) 'login': login,
      'asks': asks,
      'starred': starred,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _StarAskImpl extends StarAsk {
  _StarAskImpl({
    String? login,
    required bool asks,
    required bool starred,
  }) : super._(
         login: login,
         asks: asks,
         starred: starred,
       );

  /// Returns a shallow copy of this [StarAsk]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  StarAsk copyWith({
    Object? login = _Undefined,
    bool? asks,
    bool? starred,
  }) {
    return StarAsk(
      login: login is String? ? login : this.login,
      asks: asks ?? this.asks,
      starred: starred ?? this.starred,
    );
  }
}
