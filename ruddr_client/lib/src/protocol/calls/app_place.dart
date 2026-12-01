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
import '../calls/device_platform.dart' as _i8jthai3;

/// Where an app is (S51; calls.watch): what it runs on, whether it's in
/// front, and the chat it reads, if any. It sends one at once, at each
/// change and every 60 s; the last one stands for 90 s, while its stream
/// does, and after that the app counts as behind.
abstract class AppPlace
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  AppPlace._({
    required this.platform,
    required this.front,
    this.chatId,
  });

  factory AppPlace({
    required _i8jthai3.DevicePlatform platform,
    required bool front,
    int? chatId,
  }) = _AppPlaceImpl;

  factory AppPlace.fromJson(Map<String, dynamic> jsonSerialization) {
    return AppPlace(
      platform: _i8jthai3.DevicePlatform.fromJson(
        (jsonSerialization['platform'] as String),
      ),
      front: _isc.BoolJsonExtension.fromJson(jsonSerialization['front']),
      chatId: jsonSerialization['chatId'] as int?,
    );
  }

  _i8jthai3.DevicePlatform platform;

  /// In front: on a desktop, its window has focus, and on Windows the PC
  /// had input in the last 5 minutes, unlocked; on a phone, the app shows.
  bool front;

  /// The chat it shows, in front or behind; null for none.
  int? chatId;

  /// Returns a shallow copy of this [AppPlace]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  AppPlace copyWith({
    _i8jthai3.DevicePlatform? platform,
    bool? front,
    int? chatId,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'AppPlace',
      'platform': platform.toJson(),
      'front': front,
      if (chatId != null) 'chatId': chatId,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'AppPlace',
      'platform': platform.toJson(),
      'front': front,
      if (chatId != null) 'chatId': chatId,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _AppPlaceImpl extends AppPlace {
  _AppPlaceImpl({
    required _i8jthai3.DevicePlatform platform,
    required bool front,
    int? chatId,
  }) : super._(
         platform: platform,
         front: front,
         chatId: chatId,
       );

  /// Returns a shallow copy of this [AppPlace]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  AppPlace copyWith({
    _i8jthai3.DevicePlatform? platform,
    bool? front,
    Object? chatId = _Undefined,
  }) {
    return AppPlace(
      platform: platform ?? this.platform,
      front: front ?? this.front,
      chatId: chatId is int? ? chatId : this.chatId,
    );
  }
}
