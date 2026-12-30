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
import 'package:ruddr_server/src/generated/protocol.dart' as _i9eg9cwp;
import 'package:serverpod/serverpod.dart' as _is;
import '../calls/device_platform.dart' as _i8jthai3;

/// Where an app is (S51; calls.watch): what it runs on, whether it's in
/// front, and the chat it reads, if any. It sends one at once, at each
/// change and every 60 s; the last one stands for 90 s, while its stream
/// does, and after that the app counts as behind.
abstract class AppPlace
    implements _is.SerializableModel, _is.ProtocolSerialization {
  AppPlace._({
    required this.platform,
    required this.front,
    this.chatId,
    this.reads,
    this.shown,
    this.unseen,
    this.asks,
  });

  factory AppPlace({
    required _i8jthai3.DevicePlatform platform,
    required bool front,
    int? chatId,
    List<String>? reads,
    List<int>? shown,
    List<int>? unseen,
    List<int>? asks,
  }) = _AppPlaceImpl;

  factory AppPlace.fromJson(Map<String, dynamic> jsonSerialization) {
    return AppPlace(
      platform: _i8jthai3.DevicePlatform.fromJson(
        (jsonSerialization['platform'] as String),
      ),
      front: _is.BoolJsonExtension.fromJson(jsonSerialization['front']),
      chatId: jsonSerialization['chatId'] as int?,
      reads: jsonSerialization['reads'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<List<String>>(
              jsonSerialization['reads'],
            ),
      shown: jsonSerialization['shown'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<List<int>>(
              jsonSerialization['shown'],
            ),
      unseen: jsonSerialization['unseen'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<List<int>>(
              jsonSerialization['unseen'],
            ),
      asks: jsonSerialization['asks'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<List<int>>(
              jsonSerialization['asks'],
            ),
    );
  }

  _i8jthai3.DevicePlatform platform;

  /// In front: on a desktop, its window has focus, and on Windows the PC
  /// had input in the last 5 minutes, unlocked; on a phone, the app shows.
  bool front;

  /// The chat it shows, in front or behind; null for none.
  int? chatId;

  /// The threads whose newest words stand on its screen (A674), each named
  /// as the client's `call_words.dart` names it: a chat's conversation while
  /// nothing covers it, and a side thread's, a page's note's or a decision's
  /// card while it's open. A call is read where one of its own is among them;
  /// none is, for none. Null from an app that doesn't tell, as one from
  /// before it, which reads all of [chatId]'s.
  List<String>? reads;

  /// The calls it has shown you, by their ids, the newest last (S834): as
  /// its quiet toast, or in the chat you read there. A call no app says it
  /// showed within 10 s goes on to your phone. Null from an app that
  /// doesn't tell, as one from before it, whose toast counts as shown as
  /// it's sent; an app tells it once this server said it hears it
  /// ([CallEventKind.hearsShown]).
  List<int>? shown;

  /// The calls it showed you while nobody was there, by their ids, of those
  /// no more in [shown] (S838): no key, click or touch came after them, as a
  /// desktop's PC says you've left, by its 5 minutes or a lock, or as the
  /// app left a phone's screen; until you're back. The server passes a
  /// desktop's on, those that still wait for you; a phone's stand as its own
  /// silent notifications, whose gone it sends. Null as [shown] is.
  List<int>? unseen;

  /// The calls it asks about, by their ids (A643): its notifications that
  /// stand, and those it showed with nobody there since. The server tells
  /// which of them have gone, at once and as each goes
  /// ([CallEventKind.gone]). Null from an app that doesn't ask, as one from
  /// before it; an app asks once this server said it tells them
  /// ([CallEvent.tellsGone]).
  List<int>? asks;

  /// Returns a shallow copy of this [AppPlace]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  AppPlace copyWith({
    _i8jthai3.DevicePlatform? platform,
    bool? front,
    int? chatId,
    List<String>? reads = const _is.$UndefinedList<String>(),
    List<int>? shown = const _is.$UndefinedList<int>(),
    List<int>? unseen = const _is.$UndefinedList<int>(),
    List<int>? asks = const _is.$UndefinedList<int>(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'AppPlace',
      'platform': platform.toJson(),
      'front': front,
      if (chatId != null) 'chatId': chatId,
      if (reads != null) 'reads': reads?.toJson(),
      if (shown != null) 'shown': shown?.toJson(),
      if (unseen != null) 'unseen': unseen?.toJson(),
      if (asks != null) 'asks': asks?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'AppPlace',
      'platform': platform.toJson(),
      'front': front,
      if (chatId != null) 'chatId': chatId,
      if (reads != null) 'reads': reads?.toJson(),
      if (shown != null) 'shown': shown?.toJson(),
      if (unseen != null) 'unseen': unseen?.toJson(),
      if (asks != null) 'asks': asks?.toJson(),
    };
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _AppPlaceImpl extends AppPlace {
  _AppPlaceImpl({
    required _i8jthai3.DevicePlatform platform,
    required bool front,
    int? chatId,
    List<String>? reads,
    List<int>? shown,
    List<int>? unseen,
    List<int>? asks,
  }) : super._(
         platform: platform,
         front: front,
         chatId: chatId,
         reads: reads,
         shown: shown,
         unseen: unseen,
         asks: asks,
       );

  /// Returns a shallow copy of this [AppPlace]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  AppPlace copyWith({
    _i8jthai3.DevicePlatform? platform,
    bool? front,
    Object? chatId = _Undefined,
    List<String>? reads = const _is.$UndefinedList<String>(),
    List<int>? shown = const _is.$UndefinedList<int>(),
    List<int>? unseen = const _is.$UndefinedList<int>(),
    List<int>? asks = const _is.$UndefinedList<int>(),
  }) {
    return AppPlace(
      platform: platform ?? this.platform,
      front: front ?? this.front,
      chatId: chatId is int? ? chatId : this.chatId,
      reads: reads is _is.UndefinedSentinel
          ? this.reads?.map((e0) => e0).toList()
          : reads,
      shown: shown is _is.UndefinedSentinel
          ? this.shown?.map((e0) => e0).toList()
          : shown,
      unseen: unseen is _is.UndefinedSentinel
          ? this.unseen?.map((e0) => e0).toList()
          : unseen,
      asks: asks is _is.UndefinedSentinel
          ? this.asks?.map((e0) => e0).toList()
          : asks,
    );
  }
}
