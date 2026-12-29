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
import 'package:ruddr_client/src/protocol/protocol.dart' as _iiuo4gst;
import 'package:serverpod_client/serverpod_client.dart' as _isc;
import '../machine/room_window.dart' as _im272a0p;
import '../machine/subscription_plan.dart' as _idjx4ap3;
import '../machine/usage_window.dart' as _iig8yivk;

/// One of an agent's subscriptions, as Providers shows it (S203, S383;
/// subscriptions.md, Providers): its Main, the stored login, and each
/// other one added, Claude's with its token and Grok's with its login
/// file, in the order they were added.
abstract class ProviderSubscription
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ProviderSubscription._({
    this.id,
    this.name,
    this.windows,
    this.readAt,
    this.chats,
    this.tokenEndsAt,
    this.outUntil,
    this.weekOutUntil,
    this.weekOutWindow,
    this.modelsOutUntil,
    this.startsNew,
    this.plan,
    this.lookingSince,
    this.lookedAt,
    this.unconfirmedSince,
    this.refusedWith,
    this.broughtAt,
  });

  factory ProviderSubscription({
    int? id,
    String? name,
    List<_iig8yivk.UsageWindow>? windows,
    DateTime? readAt,
    int? chats,
    DateTime? tokenEndsAt,
    DateTime? outUntil,
    DateTime? weekOutUntil,
    _im272a0p.RoomWindow? weekOutWindow,
    Map<String, DateTime>? modelsOutUntil,
    bool? startsNew,
    _idjx4ap3.SubscriptionPlan? plan,
    DateTime? lookingSince,
    DateTime? lookedAt,
    DateTime? unconfirmedSince,
    int? refusedWith,
    DateTime? broughtAt,
  }) = _ProviderSubscriptionImpl;

  factory ProviderSubscription.fromJson(
    Map<String, dynamic> jsonSerialization,
  ) {
    return ProviderSubscription(
      id: jsonSerialization['id'] as int?,
      name: jsonSerialization['name'] as String?,
      windows: jsonSerialization['windows'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_iig8yivk.UsageWindow>>(
              jsonSerialization['windows'],
            ),
      readAt: jsonSerialization['readAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['readAt']),
      chats: jsonSerialization['chats'] as int?,
      tokenEndsAt: jsonSerialization['tokenEndsAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(
              jsonSerialization['tokenEndsAt'],
            ),
      outUntil: jsonSerialization['outUntil'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['outUntil']),
      weekOutUntil: jsonSerialization['weekOutUntil'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(
              jsonSerialization['weekOutUntil'],
            ),
      weekOutWindow: jsonSerialization['weekOutWindow'] == null
          ? null
          : _im272a0p.RoomWindow.fromJson(
              (jsonSerialization['weekOutWindow'] as String),
            ),
      modelsOutUntil: jsonSerialization['modelsOutUntil'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<Map<String, DateTime>>(
              jsonSerialization['modelsOutUntil'],
            ),
      startsNew: jsonSerialization['startsNew'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['startsNew']),
      plan: jsonSerialization['plan'] == null
          ? null
          : _idjx4ap3.SubscriptionPlan.fromJson(
              (jsonSerialization['plan'] as String),
            ),
      lookingSince: jsonSerialization['lookingSince'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(
              jsonSerialization['lookingSince'],
            ),
      lookedAt: jsonSerialization['lookedAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['lookedAt']),
      unconfirmedSince: jsonSerialization['unconfirmedSince'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(
              jsonSerialization['unconfirmedSince'],
            ),
      refusedWith: jsonSerialization['refusedWith'] as int?,
      broughtAt: jsonSerialization['broughtAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['broughtAt']),
    );
  }

  /// Its id in the store; null for Main.
  int? id;

  /// Its name: Main, or the one you gave it.
  String? name;

  /// Its windows as last read: Main's from its account and its chats'
  /// status lines, a token's from its chats' status lines alone (its
  /// account's read answers none under a token), a login file's from its
  /// account too (S319); none until one was read.
  List<_iig8yivk.UsageWindow>? windows;

  /// When its newest windows were read; null for none read yet, as for a
  /// subscription no chat ran on yet.
  DateTime? readAt;

  /// How many of the app's chats run on it now.
  int? chats;

  /// When its token ends; null for Main, and a login file's, which its
  /// agent refreshes itself.
  DateTime? tokenEndsAt;

  /// Until when it has no room, which counts nothing of it until then:
  /// the latest of its week's, its five hours' and a limit's of no known
  /// window ([Room.until]; [weekOutUntil] for its week alone); null while
  /// it has room.
  DateTime? outUntil;

  /// Until when its week is out (S221, A166; subscriptions.md, Pin a
  /// subscription): its week's reset, else a limit of no known window's,
  /// as a pick to it reads its room ([Room.weekBack]); null while its
  /// week has room, its five hours out or not. A chat's card grays it and
  /// takes no move to it until then.
  DateTime? weekOutUntil;

  /// The window out until [weekOutUntil], as a pick to it is refused naming
  /// it (S414, S421; [Room.weekOutWindow]): its week while that's out, else
  /// the one its account names a window of no kind of its own by, Claude's
  /// week, Grok's month; null while its week has room. A chat's card names
  /// it.
  _im272a0p.RoomWindow? weekOutWindow;

  /// Until when each model's own week holds it out (S500, A378;
  /// subscriptions.md, A model's own week counts for that model's chats),
  /// by the name that week goes by, as Fable: its reading's reset while
  /// that week is used up, else a limit's on that model, as the room new
  /// chats of that model start by reads it ([Room.modelOutUntil]). A
  /// model whose own week has room on it is left out, and so is one no
  /// reading nor limit of the agent's names; null from a server before
  /// A378. The app counts a token's part of that model's bar, which no
  /// reading of its reports, by it.
  Map<String, DateTime>? modelsOutUntil;

  /// Whether a new chat starts on it now (p1 A, limits/p2 A): the first
  /// with room in the order chats take them, the one whose week resets
  /// first, Providers' order on a tie; Main when none has.
  bool? startsNew;

  /// Its plan (S222): Main's as its login names it, another's as you gave
  /// it; null while unset or unknown. The app weighs its week by it.
  _idjx4ap3.SubscriptionPlan? plan;

  /// When Ruddr's look at it with no message under way started (S663;
  /// TokenReads), which Providers says as "reading…"; null while none is,
  /// for Main, and from a server before S663.
  DateTime? lookingSince;

  /// When Ruddr's last look at it with no message ended, while that look
  /// brought no windows and none came since (S663), which Providers' tip
  /// says; null otherwise, and from a server before S663.
  DateTime? lookedAt;

  /// Since when its token waits for Claude to confirm it (S779), added while
  /// Claude didn't answer, which Providers says as "token not confirmed
  /// yet"; null once Claude took it, for Main, and from a server before S779.
  DateTime? unconfirmedSince;

  /// The status Claude refused its token with, as 401 (S779), for one of
  /// ProviderReading.refusedSubscriptions; null for any other.
  int? refusedWith;

  /// When Ruddr's last look at it with no message ended, while that look
  /// brought its windows, the same figures or others (L660), which
  /// Providers says as "read just now" for a minute; null otherwise, and
  /// from a server before L660.
  DateTime? broughtAt;

  /// Returns a shallow copy of this [ProviderSubscription]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ProviderSubscription copyWith({
    int? id,
    String? name,
    List<_iig8yivk.UsageWindow>? windows =
        const _isc.$UndefinedList<_iig8yivk.UsageWindow>(),
    DateTime? readAt = const _isc.$UndefinedDateTime(),
    int? chats,
    DateTime? tokenEndsAt = const _isc.$UndefinedDateTime(),
    DateTime? outUntil = const _isc.$UndefinedDateTime(),
    DateTime? weekOutUntil = const _isc.$UndefinedDateTime(),
    _im272a0p.RoomWindow? weekOutWindow,
    Map<String, DateTime>? modelsOutUntil =
        const _isc.$UndefinedMap<String, DateTime>(),
    bool? startsNew,
    _idjx4ap3.SubscriptionPlan? plan,
    DateTime? lookingSince = const _isc.$UndefinedDateTime(),
    DateTime? lookedAt = const _isc.$UndefinedDateTime(),
    DateTime? unconfirmedSince = const _isc.$UndefinedDateTime(),
    int? refusedWith,
    DateTime? broughtAt = const _isc.$UndefinedDateTime(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ProviderSubscription',
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (windows != null)
        'windows': windows?.toJson(valueToJson: (v) => v.toJson()),
      if (readAt != null) 'readAt': readAt?.toJson(),
      if (chats != null) 'chats': chats,
      if (tokenEndsAt != null) 'tokenEndsAt': tokenEndsAt?.toJson(),
      if (outUntil != null) 'outUntil': outUntil?.toJson(),
      if (weekOutUntil != null) 'weekOutUntil': weekOutUntil?.toJson(),
      if (weekOutWindow != null) 'weekOutWindow': weekOutWindow?.toJson(),
      if (modelsOutUntil != null)
        'modelsOutUntil': modelsOutUntil?.toJson(
          valueToJson: (v) => v.toJson(),
        ),
      if (startsNew != null) 'startsNew': startsNew,
      if (plan != null) 'plan': plan?.toJson(),
      if (lookingSince != null) 'lookingSince': lookingSince?.toJson(),
      if (lookedAt != null) 'lookedAt': lookedAt?.toJson(),
      if (unconfirmedSince != null)
        'unconfirmedSince': unconfirmedSince?.toJson(),
      if (refusedWith != null) 'refusedWith': refusedWith,
      if (broughtAt != null) 'broughtAt': broughtAt?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ProviderSubscription',
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (windows != null)
        'windows': windows?.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (readAt != null) 'readAt': readAt?.toJson(),
      if (chats != null) 'chats': chats,
      if (tokenEndsAt != null) 'tokenEndsAt': tokenEndsAt?.toJson(),
      if (outUntil != null) 'outUntil': outUntil?.toJson(),
      if (weekOutUntil != null) 'weekOutUntil': weekOutUntil?.toJson(),
      if (weekOutWindow != null) 'weekOutWindow': weekOutWindow?.toJson(),
      if (modelsOutUntil != null)
        'modelsOutUntil': modelsOutUntil?.toJson(
          valueToJson: (v) => v.toJson(),
        ),
      if (startsNew != null) 'startsNew': startsNew,
      if (plan != null) 'plan': plan?.toJson(),
      if (lookingSince != null) 'lookingSince': lookingSince?.toJson(),
      if (lookedAt != null) 'lookedAt': lookedAt?.toJson(),
      if (unconfirmedSince != null)
        'unconfirmedSince': unconfirmedSince?.toJson(),
      if (refusedWith != null) 'refusedWith': refusedWith,
      if (broughtAt != null) 'broughtAt': broughtAt?.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ProviderSubscriptionImpl extends ProviderSubscription {
  _ProviderSubscriptionImpl({
    int? id,
    String? name,
    List<_iig8yivk.UsageWindow>? windows,
    DateTime? readAt,
    int? chats,
    DateTime? tokenEndsAt,
    DateTime? outUntil,
    DateTime? weekOutUntil,
    _im272a0p.RoomWindow? weekOutWindow,
    Map<String, DateTime>? modelsOutUntil,
    bool? startsNew,
    _idjx4ap3.SubscriptionPlan? plan,
    DateTime? lookingSince,
    DateTime? lookedAt,
    DateTime? unconfirmedSince,
    int? refusedWith,
    DateTime? broughtAt,
  }) : super._(
         id: id,
         name: name,
         windows: windows,
         readAt: readAt,
         chats: chats,
         tokenEndsAt: tokenEndsAt,
         outUntil: outUntil,
         weekOutUntil: weekOutUntil,
         weekOutWindow: weekOutWindow,
         modelsOutUntil: modelsOutUntil,
         startsNew: startsNew,
         plan: plan,
         lookingSince: lookingSince,
         lookedAt: lookedAt,
         unconfirmedSince: unconfirmedSince,
         refusedWith: refusedWith,
         broughtAt: broughtAt,
       );

  /// Returns a shallow copy of this [ProviderSubscription]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ProviderSubscription copyWith({
    Object? id = _Undefined,
    Object? name = _Undefined,
    List<_iig8yivk.UsageWindow>? windows =
        const _isc.$UndefinedList<_iig8yivk.UsageWindow>(),
    DateTime? readAt = const _isc.$UndefinedDateTime(),
    Object? chats = _Undefined,
    DateTime? tokenEndsAt = const _isc.$UndefinedDateTime(),
    DateTime? outUntil = const _isc.$UndefinedDateTime(),
    DateTime? weekOutUntil = const _isc.$UndefinedDateTime(),
    Object? weekOutWindow = _Undefined,
    Map<String, DateTime>? modelsOutUntil =
        const _isc.$UndefinedMap<String, DateTime>(),
    Object? startsNew = _Undefined,
    Object? plan = _Undefined,
    DateTime? lookingSince = const _isc.$UndefinedDateTime(),
    DateTime? lookedAt = const _isc.$UndefinedDateTime(),
    DateTime? unconfirmedSince = const _isc.$UndefinedDateTime(),
    Object? refusedWith = _Undefined,
    DateTime? broughtAt = const _isc.$UndefinedDateTime(),
  }) {
    return ProviderSubscription(
      id: id is int? ? id : this.id,
      name: name is String? ? name : this.name,
      windows: windows is _isc.UndefinedSentinel
          ? this.windows?.map((e0) => e0.copyWith()).toList()
          : windows,
      readAt: readAt is _isc.UndefinedSentinel ? this.readAt : readAt,
      chats: chats is int? ? chats : this.chats,
      tokenEndsAt: tokenEndsAt is _isc.UndefinedSentinel
          ? this.tokenEndsAt
          : tokenEndsAt,
      outUntil: outUntil is _isc.UndefinedSentinel ? this.outUntil : outUntil,
      weekOutUntil: weekOutUntil is _isc.UndefinedSentinel
          ? this.weekOutUntil
          : weekOutUntil,
      weekOutWindow: weekOutWindow is _im272a0p.RoomWindow?
          ? weekOutWindow
          : this.weekOutWindow,
      modelsOutUntil: modelsOutUntil is _isc.UndefinedSentinel
          ? this.modelsOutUntil?.map(
              (
                key0,
                value0,
              ) => MapEntry(
                key0,
                value0,
              ),
            )
          : modelsOutUntil,
      startsNew: startsNew is bool? ? startsNew : this.startsNew,
      plan: plan is _idjx4ap3.SubscriptionPlan? ? plan : this.plan,
      lookingSince: lookingSince is _isc.UndefinedSentinel
          ? this.lookingSince
          : lookingSince,
      lookedAt: lookedAt is _isc.UndefinedSentinel ? this.lookedAt : lookedAt,
      unconfirmedSince: unconfirmedSince is _isc.UndefinedSentinel
          ? this.unconfirmedSince
          : unconfirmedSince,
      refusedWith: refusedWith is int? ? refusedWith : this.refusedWith,
      broughtAt: broughtAt is _isc.UndefinedSentinel
          ? this.broughtAt
          : broughtAt,
    );
  }
}
