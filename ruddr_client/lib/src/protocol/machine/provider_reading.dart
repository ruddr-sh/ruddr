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
import '../agents/agent_kind.dart' as _i36msw6e;
import '../machine/provider_read_state.dart' as _ibsgd9lj;
import '../machine/provider_subscription.dart' as _iueqhv92;

/// A vendor's last reading (S145; machine.md, Providers): when the server
/// last heard its windows, from any of its sources, what its account holds
/// besides them, and how its usage stands (S285). A vendor not read yet,
/// with no subscriptions nor resets, has none.
abstract class ProviderReading
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ProviderReading._({
    this.vendor,
    this.readAt,
    this.resetsLeft,
    this.firstResetExpiresAt,
    this.subscriptions,
    this.state,
    this.failure,
    this.failedAt,
    this.loginSubscriptions,
    this.refusedSubscriptions,
  });

  factory ProviderReading({
    _i36msw6e.AgentKind? vendor,
    DateTime? readAt,
    int? resetsLeft,
    DateTime? firstResetExpiresAt,
    List<_iueqhv92.ProviderSubscription>? subscriptions,
    _ibsgd9lj.ProviderReadState? state,
    String? failure,
    DateTime? failedAt,
    List<_iueqhv92.ProviderSubscription>? loginSubscriptions,
    List<_iueqhv92.ProviderSubscription>? refusedSubscriptions,
  }) = _ProviderReadingImpl;

  factory ProviderReading.fromJson(Map<String, dynamic> jsonSerialization) {
    return ProviderReading(
      vendor: jsonSerialization['vendor'] == null
          ? null
          : _i36msw6e.AgentKind.fromJson(
              (jsonSerialization['vendor'] as String),
            ),
      readAt: jsonSerialization['readAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['readAt']),
      resetsLeft: jsonSerialization['resetsLeft'] as int?,
      firstResetExpiresAt: jsonSerialization['firstResetExpiresAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(
              jsonSerialization['firstResetExpiresAt'],
            ),
      subscriptions: jsonSerialization['subscriptions'] == null
          ? null
          : _iiuo4gst.Protocol()
                .deserialize<List<_iueqhv92.ProviderSubscription>>(
                  jsonSerialization['subscriptions'],
                ),
      state: jsonSerialization['state'] == null
          ? null
          : _ibsgd9lj.ProviderReadState.fromJson(
              (jsonSerialization['state'] as String),
            ),
      failure: jsonSerialization['failure'] as String?,
      failedAt: jsonSerialization['failedAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['failedAt']),
      loginSubscriptions: jsonSerialization['loginSubscriptions'] == null
          ? null
          : _iiuo4gst.Protocol()
                .deserialize<List<_iueqhv92.ProviderSubscription>>(
                  jsonSerialization['loginSubscriptions'],
                ),
      refusedSubscriptions: jsonSerialization['refusedSubscriptions'] == null
          ? null
          : _iiuo4gst.Protocol()
                .deserialize<List<_iueqhv92.ProviderSubscription>>(
                  jsonSerialization['refusedSubscriptions'],
                ),
    );
  }

  _i36msw6e.AgentKind? vendor;

  /// When its newest windows were read, for the panel's "read 2 min ago".
  DateTime? readAt;

  /// How many resets Codex's account holds, as its last read said; null
  /// for Claude, or before Codex's account was read.
  int? resetsLeft;

  /// When the first of Codex's resets expires, as its last read said
  /// (S363; machine.md, Codex's resets): the soonest of those it holds.
  /// Null when none expires, when its account gave only their count, for
  /// Claude, before Codex's account was read, and from a server before
  /// S363.
  DateTime? firstResetExpiresAt;

  /// Its subscriptions (S203), Main's first, each with its own windows,
  /// for an agent whose subscriptions are tokens (AgentCan.subscriptions),
  /// as Claude's; null for any other, as Codex and Grok.
  List<_iueqhv92.ProviderSubscription>? subscriptions;

  /// How its usage stands (S285; other-agents.md, Usage, read alike): read,
  /// its readAt when; failed, why in [failure]; or not on this machine.
  /// Null for an agent not read yet, and from a server before S285.
  _ibsgd9lj.ProviderReadState? state;

  /// Why its account's last read failed, in its reader's words, while its
  /// state is failed: a read that works again clears it. Its windows read
  /// before stand, with their readAt. Null otherwise.
  String? failure;

  /// When its account's last read failed, while its state is failed (S286):
  /// a newer failure moves it, and a read that works clears it, with
  /// [failure]. It tells the windows read since it from those read before.
  /// Null otherwise.
  DateTime? failedAt;

  /// Its subscriptions, Main's first, each with its own windows, for an
  /// agent whose subscriptions are login files (S383;
  /// AgentCan.loginSubscriptions), as Grok's; null for any other. Apart
  /// from [subscriptions], which an app from before S383 reads as
  /// Claude's.
  List<_iueqhv92.ProviderSubscription>? loginSubscriptions;

  /// Its subscriptions whose token Claude refused after they were added
  /// unconfirmed (S779), each its id, its name, its plan and the status it
  /// was refused with alone: Ruddr forgot their tokens, and Providers says
  /// why in their place, until you remove that or add one again under its
  /// name. Apart from [subscriptions], which an app from before S779 would
  /// offer a chat. Null for none.
  List<_iueqhv92.ProviderSubscription>? refusedSubscriptions;

  /// Returns a shallow copy of this [ProviderReading]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ProviderReading copyWith({
    _i36msw6e.AgentKind? vendor,
    DateTime? readAt = const _isc.$UndefinedDateTime(),
    int? resetsLeft,
    DateTime? firstResetExpiresAt = const _isc.$UndefinedDateTime(),
    List<_iueqhv92.ProviderSubscription>? subscriptions =
        const _isc.$UndefinedList<_iueqhv92.ProviderSubscription>(),
    _ibsgd9lj.ProviderReadState? state,
    String? failure,
    DateTime? failedAt = const _isc.$UndefinedDateTime(),
    List<_iueqhv92.ProviderSubscription>? loginSubscriptions =
        const _isc.$UndefinedList<_iueqhv92.ProviderSubscription>(),
    List<_iueqhv92.ProviderSubscription>? refusedSubscriptions =
        const _isc.$UndefinedList<_iueqhv92.ProviderSubscription>(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ProviderReading',
      if (vendor != null) 'vendor': vendor?.toJson(),
      if (readAt != null) 'readAt': readAt?.toJson(),
      if (resetsLeft != null) 'resetsLeft': resetsLeft,
      if (firstResetExpiresAt != null)
        'firstResetExpiresAt': firstResetExpiresAt?.toJson(),
      if (subscriptions != null)
        'subscriptions': subscriptions?.toJson(valueToJson: (v) => v.toJson()),
      if (state != null) 'state': state?.toJson(),
      if (failure != null) 'failure': failure,
      if (failedAt != null) 'failedAt': failedAt?.toJson(),
      if (loginSubscriptions != null)
        'loginSubscriptions': loginSubscriptions?.toJson(
          valueToJson: (v) => v.toJson(),
        ),
      if (refusedSubscriptions != null)
        'refusedSubscriptions': refusedSubscriptions?.toJson(
          valueToJson: (v) => v.toJson(),
        ),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ProviderReading',
      if (vendor != null) 'vendor': vendor?.toJson(),
      if (readAt != null) 'readAt': readAt?.toJson(),
      if (resetsLeft != null) 'resetsLeft': resetsLeft,
      if (firstResetExpiresAt != null)
        'firstResetExpiresAt': firstResetExpiresAt?.toJson(),
      if (subscriptions != null)
        'subscriptions': subscriptions?.toJson(
          valueToJson: (v) => v.toJsonForProtocol(),
        ),
      if (state != null) 'state': state?.toJson(),
      if (failure != null) 'failure': failure,
      if (failedAt != null) 'failedAt': failedAt?.toJson(),
      if (loginSubscriptions != null)
        'loginSubscriptions': loginSubscriptions?.toJson(
          valueToJson: (v) => v.toJsonForProtocol(),
        ),
      if (refusedSubscriptions != null)
        'refusedSubscriptions': refusedSubscriptions?.toJson(
          valueToJson: (v) => v.toJsonForProtocol(),
        ),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ProviderReadingImpl extends ProviderReading {
  _ProviderReadingImpl({
    _i36msw6e.AgentKind? vendor,
    DateTime? readAt,
    int? resetsLeft,
    DateTime? firstResetExpiresAt,
    List<_iueqhv92.ProviderSubscription>? subscriptions,
    _ibsgd9lj.ProviderReadState? state,
    String? failure,
    DateTime? failedAt,
    List<_iueqhv92.ProviderSubscription>? loginSubscriptions,
    List<_iueqhv92.ProviderSubscription>? refusedSubscriptions,
  }) : super._(
         vendor: vendor,
         readAt: readAt,
         resetsLeft: resetsLeft,
         firstResetExpiresAt: firstResetExpiresAt,
         subscriptions: subscriptions,
         state: state,
         failure: failure,
         failedAt: failedAt,
         loginSubscriptions: loginSubscriptions,
         refusedSubscriptions: refusedSubscriptions,
       );

  /// Returns a shallow copy of this [ProviderReading]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ProviderReading copyWith({
    Object? vendor = _Undefined,
    DateTime? readAt = const _isc.$UndefinedDateTime(),
    Object? resetsLeft = _Undefined,
    DateTime? firstResetExpiresAt = const _isc.$UndefinedDateTime(),
    List<_iueqhv92.ProviderSubscription>? subscriptions =
        const _isc.$UndefinedList<_iueqhv92.ProviderSubscription>(),
    Object? state = _Undefined,
    Object? failure = _Undefined,
    DateTime? failedAt = const _isc.$UndefinedDateTime(),
    List<_iueqhv92.ProviderSubscription>? loginSubscriptions =
        const _isc.$UndefinedList<_iueqhv92.ProviderSubscription>(),
    List<_iueqhv92.ProviderSubscription>? refusedSubscriptions =
        const _isc.$UndefinedList<_iueqhv92.ProviderSubscription>(),
  }) {
    return ProviderReading(
      vendor: vendor is _i36msw6e.AgentKind? ? vendor : this.vendor,
      readAt: readAt is _isc.UndefinedSentinel ? this.readAt : readAt,
      resetsLeft: resetsLeft is int? ? resetsLeft : this.resetsLeft,
      firstResetExpiresAt: firstResetExpiresAt is _isc.UndefinedSentinel
          ? this.firstResetExpiresAt
          : firstResetExpiresAt,
      subscriptions: subscriptions is _isc.UndefinedSentinel
          ? this.subscriptions?.map((e0) => e0.copyWith()).toList()
          : subscriptions,
      state: state is _ibsgd9lj.ProviderReadState? ? state : this.state,
      failure: failure is String? ? failure : this.failure,
      failedAt: failedAt is _isc.UndefinedSentinel ? this.failedAt : failedAt,
      loginSubscriptions: loginSubscriptions is _isc.UndefinedSentinel
          ? this.loginSubscriptions?.map((e0) => e0.copyWith()).toList()
          : loginSubscriptions,
      refusedSubscriptions: refusedSubscriptions is _isc.UndefinedSentinel
          ? this.refusedSubscriptions?.map((e0) => e0.copyWith()).toList()
          : refusedSubscriptions,
    );
  }
}
